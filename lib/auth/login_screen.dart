import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../services/auth_service.dart';
import '../services/backend.dart';
import '../services/demo_data.dart';
import 'auth_gate.dart';
import '../widgets/common.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  /// Web dashboard login: only admins and security officers, no self-registration.
  final bool adminMode;
  const LoginScreen({super.key, this.adminMode = false});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hide = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Demo mode: one-click login as each kind of user.
  Widget _demoPanel() {
    Future<void> go(String email, {required bool mobilePreview}) async {
      AuthGate.previewMobile = kIsWeb && mobilePreview;
      _email.text = email;
      _password.text = DemoData.password;
      await _login();
    }

    return Container(
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.amber.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.amber)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Row(children: [
          Icon(Icons.science, color: Colors.brown),
          SizedBox(width: 8),
          Expanded(child: Text('DEMO MODE', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.brown))),
        ]),
        const SizedBox(height: 4),
        const Text(
          'Firebase is not connected yet. The app is running on sample data that resets when the page reloads. '
          'All passwords: ${DemoData.password}',
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => go('admin@vvu.demo', mobilePreview: false),
          icon: const Icon(Icons.dashboard),
          label: Text(kIsWeb ? 'Admin dashboard (admin@vvu.demo)' : 'Administrator (admin@vvu.demo)'),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => go('officer@vvu.demo', mobilePreview: true),
          icon: const Icon(Icons.local_police),
          label: const Text('Security officer app (officer@vvu.demo)'),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => go('student@vvu.demo', mobilePreview: true),
          icon: const Icon(Icons.school),
          label: const Text('Student app (student@vvu.demo)'),
        ),
      ]),
    );
  }

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await AuthService.login(
        _email.text,
        _password.text,
        requireRoles: widget.adminMode ? [Roles.admin, Roles.security] : null,
      );
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    final c = TextEditingController(text: _email.text);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Reset password'),
        content: TextField(controller: c, decoration: const InputDecoration(labelText: 'Email'), keyboardType: TextInputType.emailAddress),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Send link')),
        ],
      ),
    );
    if (ok != true || c.text.trim().isEmpty) return;
    try {
      await AuthService.sendPasswordReset(c.text);
      if (mounted) showSnack(context, 'Password reset link sent to ${c.text.trim()}.');
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [kPrimary, Color(0xFF1B5E9C)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _form,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      const Icon(Icons.shield, size: 64, color: kPrimary),
                      const SizedBox(height: 8),
                      Text(kAppName, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
                      Text(
                        widget.adminMode ? 'Security & Administration Dashboard' : 'Valley View University, Oyibi',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.grey),
                      ),
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email)),
                        validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _password,
                        obscureText: _hide,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock),
                          suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => _hide = !_hide)),
                        ),
                        validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
                        onFieldSubmitted: (_) => _login(),
                      ),
                      Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _forgot, child: const Text('Forgot password?'))),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: _busy ? null : _login,
                        child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Log in'),
                      ),
                      if (!widget.adminMode) ...[
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
                          child: const Text('New here? Register with your VVU ID'),
                        ),
                      ],
                      if (Backend.demo) _demoPanel(),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
