import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/services/firebase_status.dart';

/// Matches `EditProfile_Page`: the editable fields shown on the profile card.
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _address = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  String? _message;

  User? get _user => AuthRepository().currentUser;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final user = _user;
    _name.text = user?.displayName ?? '';

    if (user != null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        final data = doc.data();
        _age.text = data?['age']?.toString() ?? '';
        _address.text = data?['address'] as String? ?? '';
      } catch (_) {
        // Offline or unconfigured Firebase — fall back to the auth profile.
      }
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final user = _user;
    if (user == null) {
      setState(
        () => _message = FirebaseStatus.isReady
            ? 'You are not signed in.'
            : FirebaseStatus.notConfiguredMessage,
      );
      return;
    }

    setState(() {
      _saving = true;
      _message = null;
    });

    try {
      await user.updateDisplayName(_name.text.trim());
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({
            'displayName': _name.text.trim(),
            'age': _age.text.trim(),
            'address': _address.text.trim(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
      if (mounted) setState(() => _message = 'Saved.');
    } catch (e) {
      if (mounted) setState(() => _message = 'Could not save: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: AppColors.surface,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Edit Profile'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppInputField(label: 'Username', controller: _name),
              AppInputField(
                label: 'Age',
                controller: _age,
                keyboardType: TextInputType.number,
              ),
              AppInputField(label: 'Address', controller: _address),
              if (_message != null) ...[
                Text(_message!, style: AppTypography.caption),
                const SizedBox(height: AppSpacing.sm),
              ],
              const SizedBox(height: AppSpacing.md),
              PrimaryButton(
                label: 'Save Changes',
                loading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
