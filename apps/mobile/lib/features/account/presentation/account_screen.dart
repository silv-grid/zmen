import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Profile view/edit for `/users/{uid}` (docs/FIRESTORE_SCHEMA.md).
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _name = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String? _message;

  User? get _user => FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    _name.text = _user?.displayName ?? '';
    setState(() => _loading = false);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final user = _user;
    if (user == null) return;

    setState(() {
      _saving = true;
      _message = null;
    });

    try {
      await user.updateDisplayName(_name.text.trim());
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
        'displayName': _name.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      setState(() => _message = 'Saved.');
    } catch (e) {
      setState(() => _message = 'Could not save: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppInputField(label: 'Display name', controller: _name),
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Text(
                _user?.email ?? '',
                style: AppTypography.caption,
              ),
            ),
            if (_message != null) ...[
              Text(_message!, style: AppTypography.caption),
              const SizedBox(height: AppSpacing.sm),
            ],
            PrimaryButton(label: 'Save', loading: _saving, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
