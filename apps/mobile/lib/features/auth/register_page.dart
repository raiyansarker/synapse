import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/auth/auth_service.dart';
import '../../core/config/bank_app.dart';
import '../../core/network/api_client.dart';
import '../../core/state/app_state.dart';
import 'widgets/auth_actions.dart';
import 'widgets/auth_field.dart';
import 'widgets/auth_message.dart';
import 'widgets/auth_page_scaffold.dart';

// =============================================================================
// CREATE ACCOUNT
// =============================================================================
class RegisterPage extends StatefulWidget {
  final AuthService? authService;

  const RegisterPage({super.key, this.authService});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _username = TextEditingController();
  final _pin = TextEditingController();
  final _confirm = TextEditingController();
  final _pinFocus = FocusNode();
  final _confirmFocus = FocusNode();

  late final AuthService _auth = widget.authService ?? sharedAuthService;

  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _pin.dispose();
    _confirm.dispose();
    _pinFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    final username = _username.text.trim();
    final pin = _pin.text;
    final confirm = _confirm.text;

    if (!AuthService.usernamePattern.hasMatch(username)) {
      setState(
        () => _error = 'Usernames use lowercase letters and numbers only.',
      );
      return;
    }
    if (!AuthService.pinPattern.hasMatch(pin)) {
      setState(() => _error = 'Your PIN must be exactly five digits.');
      return;
    }
    if (pin != confirm) {
      setState(() => _error = 'The two PINs do not match.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _busy = true;
    });

    try {
      final user = await _auth.register(username: username, pin: pin);
      if (!mounted) return;
      AuthService.applyToAppState(user);
      setState(() => _busy = false);
      authNotifier.value = true;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.isConflict
            ? 'That username is already registered.'
            : error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not create the account. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPageScaffold(
      title: 'Create your account',
      subtitle:
          'A ${kBankApp.name} account is a username and a five digit PIN. That '
          'PIN is how you sign in, so keep it safe.',
      children: [
        AuthField(
          controller: _username,
          hint: 'Username',
          enabled: !_busy,
          autofillHints: const [AutofillHints.newUsername],
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[a-z0-9]')),
            LengthLimitingTextInputFormatter(24),
          ],
          onSubmitted: (_) => _pinFocus.requestFocus(),
        ),
        const SizedBox(height: 12),
        AuthField(
          controller: _pin,
          hint: 'PIN (5 digits)',
          obscure: true,
          enabled: !_busy,
          focusNode: _pinFocus,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(5),
          ],
          onSubmitted: (_) => _confirmFocus.requestFocus(),
        ),
        const SizedBox(height: 12),
        AuthField(
          controller: _confirm,
          hint: 'Confirm PIN',
          obscure: true,
          enabled: !_busy,
          focusNode: _confirmFocus,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(5),
          ],
          onSubmitted: (_) => _register(),
        ),
        AuthMessage(message: _error),
        const SizedBox(height: 22),
        AuthPrimaryButton(
          label: 'Create account',
          busy: _busy,
          onPressed: _register,
        ),
        const SizedBox(height: 18),
        Center(
          child: AuthLink(
            label: 'I already have an account',
            color: AuthPalette.inkSoft,
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
          ),
        ),
      ],
    );
  }
}
