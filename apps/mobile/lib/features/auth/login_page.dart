import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/auth/auth_service.dart';
import '../../core/config/bank_app.dart';
import '../../core/network/api_client.dart';
import '../../core/state/app_state.dart';
import 'forgot_pin_page.dart';
import 'register_page.dart';
import 'widgets/auth_actions.dart';
import 'widgets/auth_field.dart';
import 'widgets/auth_message.dart';
import 'widgets/auth_page_scaffold.dart';

// =============================================================================
// LOGIN
// =============================================================================
// White canvas, brand mark, one big centred title, grey capsules, one ink pill.
// Nothing animates and the widget tree never changes with the keyboard (only
// spacing does), so focus is never dropped while typing.
class LoginPage extends StatefulWidget {
  final AuthService? authService;

  const LoginPage({super.key, this.authService});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _username = TextEditingController();
  final _pin = TextEditingController();
  final _pinFocus = FocusNode();

  late final AuthService _auth = widget.authService ?? sharedAuthService;

  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _pin.dispose();
    _pinFocus.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final username = _username.text.trim();
    final pin = _pin.text;

    if (username.isEmpty) {
      setState(() => _error = 'Enter your username.');
      return;
    }
    if (!AuthService.usernamePattern.hasMatch(username)) {
      setState(
        () => _error = 'Usernames use lowercase letters and numbers only.',
      );
      return;
    }
    if (!AuthService.pinPattern.hasMatch(pin)) {
      setState(
        () => _error = 'Your PIN is the five digits you registered with.',
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _busy = true;
    });

    try {
      final user = await _auth.login(username: username, pin: pin);
      if (!mounted) return;
      AuthService.applyToAppState(user);
      setState(() => _busy = false);
      authNotifier.value = true;
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.isAuthFailure ? 'Wrong username or PIN.' : error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not sign in. Try again.';
      });
    }
  }

  void _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    return AuthPageScaffold(
      showBack: false,
      title: 'Welcome back',
      subtitle:
          'Sign in to your ${kBankApp.name} account with your username and PIN.',
      children: [
        AuthField(
          controller: _username,
          hint: 'Username',
          enabled: !_busy,
          autofillHints: const [AutofillHints.username],
          // Sign in keeps whatever is typed: a bad pattern is reported as a
          // message instead of the field silently eating characters.
          inputFormatters: [LengthLimitingTextInputFormatter(24)],
          onSubmitted: (_) => _pinFocus.requestFocus(),
        ),
        const SizedBox(height: 12),
        AuthField(
          controller: _pin,
          hint: 'PIN',
          obscure: true,
          enabled: !_busy,
          focusNode: _pinFocus,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(5),
          ],
          onSubmitted: (_) => _login(),
        ),
        AuthMessage(message: _error),
        const SizedBox(height: 22),
        AuthPrimaryButton(label: 'Log in', busy: _busy, onPressed: _login),
        const SizedBox(height: 22),
        Center(
          child: AuthLink(
            label: 'Forgot PIN?',
            onPressed: _busy ? null : () => _push(const ForgotPinPage()),
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'New to ${kBankApp.name}?',
                style: const TextStyle(fontSize: 14, color: AuthPalette.muted),
              ),
              AuthLink(
                label: 'Create account',
                onPressed: _busy
                    ? null
                    : () =>
                          _push(RegisterPage(authService: widget.authService)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
