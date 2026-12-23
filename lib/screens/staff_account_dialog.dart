import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/app_state.dart';
import '../widgets/ui.dart';

class StaffAccountDialog extends StatefulWidget {
  const StaffAccountDialog({super.key});

  @override
  State<StaffAccountDialog> createState() => _StaffAccountDialogState();
}

class _StaffAccountDialogState extends State<StaffAccountDialog> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hidePassword = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!_form.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; });
    try {
      await context.read<AppState>().createStaffAccount(
        email: _email.text,
        password: _password.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.all(26),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Create staff account', style: sans(22, w: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('The staff member can use these credentials to sign in on a device.',
                style: sans(13.5, color: c.muted)),
            const SizedBox(height: 20),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Staff email'),
              validator: (v) => v == null || !v.contains('@') ? 'Enter a valid email address' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              obscureText: _hidePassword,
              decoration: InputDecoration(
                labelText: 'Temporary password',
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _hidePassword = !_hidePassword),
                  icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                ),
              ),
              validator: (v) => v == null || v.length < 8 ? 'Use at least 8 characters' : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: sans(13, color: c.accent)),
            ],
            const SizedBox(height: 22),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              SecondaryButton(label: 'Cancel', height: 48,
                  onPressed: _busy ? null : () => Navigator.pop(context, false)),
              const SizedBox(width: 12),
              PrimaryButton(label: _busy ? 'Creating…' : 'Create account',
                  icon: Icons.person_add_alt_1_rounded,
                  height: 48,
                  onPressed: _busy ? null : _create),
            ]),
          ],
        ),
      ),
    );
  }
}
