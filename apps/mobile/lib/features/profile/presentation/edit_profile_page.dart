import 'package:flutter/material.dart';

import '../../../core/services/app_services.dart';
import '../../../core/services/session_address_lookup.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../data/services/firebase_status.dart';
import '../../doctor/domain/location_service.dart';
import '../domain/address_lookup.dart';
import 'avatar_picker.dart';
import 'profile_avatar.dart';
import 'profile_summary.dart';

/// What the page shows and writes. [email] is display-only.
class EditProfileData {
  const EditProfileData({
    this.name = '',
    this.age = '',
    this.address = '',
    this.email,
    this.avatarId,
    this.loadFailed = false,
  });

  final String name;
  final String age;
  final String address;
  final String? email;

  /// The chosen character, or null for the initials avatar.
  final String? avatarId;

  /// The saved details could not be read; the other fields hold whatever the
  /// auth profile supplied.
  final bool loadFailed;
}

/// A save that cannot start, with a message that is safe to show as is.
class EditProfileException implements Exception {
  const EditProfileException(this.message);

  final String message;
}

typedef EditProfileLoader = Future<EditProfileData> Function();
typedef EditProfileSaver = Future<void> Function(EditProfileData data);

/// Matches `EditProfile_Page`: the editable fields shown on the profile card.
///
/// Only the fields that exist today are shown (decision D5). [loadProfile] and
/// [saveProfile] default to [ProfileRepository] reads and writes; tests inject
/// fakes, or a [profileRepository] and [uid] to run the default path.
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({
    super.key,
    this.loadProfile,
    this.saveProfile,
    this.profileRepository,
    this.uid,
  });

  final EditProfileLoader? loadProfile;
  final EditProfileSaver? saveProfile;
  final ProfileRepository? profileRepository;

  /// The signed-in user's id; defaults to the Auth current user.
  final String? uid;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _address = TextEditingController();
  final _email = TextEditingController();

  bool _loading = true;
  bool _saving = false;

  /// The character the user picked or loaded; null shows the initials.
  String? _avatarId;

  /// The user picked (or cleared) a character, so a retry load keeps it.
  bool _avatarChosen = false;

  /// The last load failed, so the stored details are unknown and a save would
  /// overwrite them (avatar, age, address). Cleared by a successful Retry.
  bool _loadFailed = false;

  /// The address lookup runs at most once per open (contract, ELE-103).
  bool _lookupStarted = false;

  /// The user changed the address text, so a lookup result must not replace it.
  /// Set for any change, even one that leaves the field empty again.
  bool _addressTouched = false;

  /// A lookup is running; the address field says so until it ends or the user
  /// types.
  bool _lookingUp = false;

  /// The address text the page itself last put in the field.
  String _addressSeen = '';

  @override
  void initState() {
    super.initState();
    // Field validation follows the text as it is typed.
    for (final c in [_name, _age, _address]) {
      c.addListener(_onEdited);
    }
    _address.addListener(_onAddressChanged);
    _load();
  }

  void _onEdited() {
    if (mounted) setState(() {});
  }

  void _onAddressChanged() {
    if (_address.text == _addressSeen) return;
    _addressSeen = _address.text;
    _addressTouched = true;
  }

  ScaffoldMessengerState? _messenger;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
  }

  @override
  void dispose() {
    // This page's notice should not linger over the page it returns to.
    hideAppNoticeAfterDispose(_messenger);
    _name.dispose();
    _age.dispose();
    _address.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    // Not on the first load: a context lookup is not allowed in initState.
    if (!_loading) hideAppNotice(context);
    setState(() => _loading = true);

    EditProfileData data;
    try {
      data = await (widget.loadProfile ?? _defaultLoad)();
    } catch (_) {
      data = const EditProfileData(loadFailed: true);
    }
    if (!mounted) return;

    // A retry must not overwrite what the user already typed.
    void fill(TextEditingController c, String value) {
      if (c.text.isEmpty) c.text = value;
    }

    fill(_name, data.name);
    fill(_age, data.age);
    if (_address.text.isEmpty && data.address.isNotEmpty) {
      // Not the user's edit: it must not count as touching the field.
      _addressSeen = data.address;
    }
    fill(_address, data.address);
    _email.text = data.email ?? '';
    if (!_avatarChosen) _avatarId = parseAvatarId(data.avatarId);

    setState(() {
      _loading = false;
      _loadFailed = data.loadFailed;
    });
    // Non-blocking: the fields stay editable under the notice.
    if (data.loadFailed) {
      _showLoadFailedNotice();
      return;
    }
    // A failed load leaves the saved address unknown, and filling over it on
    // the next Save would lose it.
    _prefillAddress();
  }

  bool get _canPrefill =>
      mounted && !_saving && !_addressTouched && _address.text.isEmpty;

  /// Pre-fills an empty address from the device location (ELE-103): only when
  /// permission is already granted (never asked for here), once per open, and
  /// only into a field the user has not touched. Every failure is silent:
  /// the field stays editable and Save works as before. The app asks the
  /// geocoder once per session (ELE-112); later opens reuse its answer.
  Future<void> _prefillAddress() async {
    if (_lookupStarted || !_canPrefill) return;
    _lookupStarted = true;
    final services = AppServices.of(context);
    try {
      final location = services.locationService;
      if (await location.status() != LocationStatus.granted) return;
      if (!_canPrefill) return;
      final lookup = services.addressLookup;
      final kept = lookup is SessionAddressLookup ? lookup.settled : null;
      if (kept == null) {
        setState(() => _lookingUp = true);
      }
      final result = kept ?? await lookup.addressFor(await location.current());
      if (!_canPrefill) return;
      if (result case AddressFound(:final address)) {
        _addressSeen = address;
        _address.value = TextEditingValue(
          text: address,
          selection: TextSelection.collapsed(offset: address.length),
        );
      }
    } catch (_) {
      // No fix, no permission change, no answer: manual entry still works.
    } finally {
      if (mounted && _lookingUp) setState(() => _lookingUp = false);
    }
  }

  Future<void> _chooseAvatar() async {
    final choice = await showAvatarPicker(context, selectedId: _avatarId);
    if (choice == null || !mounted) return;
    setState(() {
      _avatarId = choice.id;
      _avatarChosen = true;
    });
  }

  void _showLoadFailedNotice() => showAppNotice(
    context,
    'Could not load your saved details.',
    actionLabel: 'Retry',
    onAction: _load,
  );

  Future<void> _save() async {
    // A second tap before the rebuild disables the button must not save twice.
    if (_saving) return;
    // Unknown stored details: saving would clear or overwrite them.
    if (_loadFailed) {
      _showLoadFailedNotice();
      return;
    }
    final route = ModalRoute.of(context);
    hideAppNotice(context);
    setState(() => _saving = true);

    final data = EditProfileData(
      name: _name.text.trim(),
      age: _age.text.trim(),
      address: _address.text.trim(),
      avatarId: _avatarId,
    );

    try {
      await (widget.saveProfile ?? _defaultSave)(data);
      if (!mounted) return;
      // Back to the page that opened this one, which shows the saved values.
      // _saving stays true so the button cannot save or pop again while the
      // route animates out.
      if (route != null && route.isCurrent) {
        Navigator.of(context).pop();
      } else if (route != null && route.isActive) {
        Navigator.of(context).removeRoute(route);
      }
      return;
    } on EditProfileException catch (e) {
      if (mounted) showAppNotice(context, e.message);
    } catch (_) {
      if (mounted) {
        showAppNotice(
          context,
          'Could not save your changes. Please try again.',
        );
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  ProfileRepository get _repository =>
      widget.profileRepository ?? FirestoreProfileRepository();

  Future<EditProfileData> _defaultLoad() async {
    final user = AuthRepository().currentUser;
    final uid = widget.uid ?? user?.uid;
    var age = '';
    var address = '';
    var storedName = '';
    String? avatarId;
    var loadFailed = false;

    if (uid != null) {
      try {
        final profile = await _repository.load(uid);
        storedName = profile?.displayName ?? '';
        age = profile?.age ?? '';
        address = profile?.address ?? '';
        avatarId = profile?.avatarId;
      } catch (_) {
        // Offline or unconfigured Firebase: fall back to the auth profile and
        // let the page offer a retry.
        loadFailed = true;
      }
    }

    return EditProfileData(
      name: blankToNull(user?.displayName) ?? storedName,
      age: age,
      address: address,
      email: user?.email,
      avatarId: avatarId,
      loadFailed: loadFailed,
    );
  }

  Future<void> _defaultSave(EditProfileData data) async {
    final user = AuthRepository().currentUser;
    final uid = widget.uid ?? user?.uid;
    if (uid == null) {
      throw EditProfileException(
        FirebaseStatus.isReady
            ? 'You are not signed in.'
            : FirebaseStatus.notConfiguredMessage,
      );
    }

    await user?.updateDisplayName(data.name);
    await _repository.save(
      uid,
      displayName: data.name,
      age: data.age,
      address: data.address,
      avatarId: data.avatarId,
    );
  }

  /// Required, once trimmed.
  String? get _nameError =>
      _name.text.trim().isEmpty ? 'Enter a username.' : null;

  /// Optional; when present, a whole number from 1 to 120.
  String? get _ageError {
    final text = _age.text.trim();
    if (text.isEmpty) return null;
    final value = int.tryParse(text);
    if (value == null || value < 1 || value > 120) {
      return 'Enter an age from 1 to 120.';
    }
    return null;
  }

  bool get _valid => _nameError == null && _ageError == null;

  @override
  Widget build(BuildContext context) {
    final canSave = !_loading && !_saving && _valid;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: const AppTopBar(title: 'Edit Profile'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageGutter,
            AppSpacing.xl,
            AppSpacing.pageGutter,
            AppSpacing.xl,
          ),
          child: _loading ? const _FieldSkeletons() : _form(canSave),
        ),
      ),
    );
  }

  Widget _form(bool canSave) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Column(
            children: [
              ProfileAvatar(
                initials: profileInitials(_name.text, _email.text),
                avatarId: _avatarId,
                size: 72,
              ),
              const SizedBox(height: AppSpacing.xs),
              TextButton.icon(
                onPressed: _saving ? null : _chooseAvatar,
                icon: const Icon(Icons.face_outlined, size: 18),
                label: const Text('Choose avatar'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppInputField(
          label: 'Username',
          controller: _name,
          card: true,
          prefixIcon: Icons.badge_outlined,
          errorText: _nameError,
          enabled: !_saving,
        ),
        AppInputField(
          label: 'Email Address',
          controller: _email,
          card: true,
          readOnly: true,
          prefixIcon: Icons.mail_outline,
          suffixIcon: const Icon(Icons.lock_outline),
          keyboardType: TextInputType.emailAddress,
        ),
        AppInputField(
          label: 'Age',
          controller: _age,
          card: true,
          prefixIcon: Icons.cake_outlined,
          keyboardType: TextInputType.number,
          errorText: _ageError,
          enabled: !_saving,
        ),
        AppInputField(
          label: 'Address',
          controller: _address,
          card: true,
          prefixIcon: Icons.location_on_outlined,
          multiline: true,
          keyboardType: TextInputType.streetAddress,
          enabled: !_saving,
          helperText: _lookingUp && !_addressTouched
              ? 'Finding your address...'
              : null,
        ),
        const SizedBox(height: AppSpacing.md),
        PrimaryButton(
          label: 'Save Changes',
          icon: Icons.check,
          iconTrailing: true,
          tone: PrimaryButtonTone.action,
          loading: _saving,
          onPressed: canSave ? _save : null,
        ),
        const SizedBox(height: AppSpacing.xs),
        Center(
          child: TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).maybePop(),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.onSurfaceVariant,
              minimumSize: const Size(48, 48),
              textStyle: AppTypography.button,
            ),
            child: const Text('Cancel'),
          ),
        ),
      ],
    );
  }
}

/// Four field-shaped placeholders while the profile loads.
class _FieldSkeletons extends StatelessWidget {
  const _FieldSkeletons();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading profile',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < 4; i++) ...[
            Container(
              width: 80,
              height: 12,
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(AppSpacing.xxs),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Container(
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(AppSpacing.xxs),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ],
      ),
    );
  }
}
