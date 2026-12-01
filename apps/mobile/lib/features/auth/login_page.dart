import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/state/app_state.dart';
import 'register_page.dart';
import 'widgets/auth_scaffold.dart';
import 'widgets/pin_pad.dart';

// =============================================================================
// LOGIN — UPI address + 5-digit PIN on the app's gradient canvas, keypad
// docked in the sheet, auto-submits on the fifth digit. UI only for now:
// the API call lands when the backend is deployed (replaces the mock
// success below).
// =============================================================================
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _addressController = TextEditingController();
  String _pin = '';
  bool _busy = false;
  bool _hasError = false;
  String? _error;

  @override
  void dispose() {
    _addressController.dispose();
    super.dispose();
  }

  void _onDigit(String digit) {
    if (_busy || _pin.length >= 5) return;
    setState(() {
      _hasError = false;
      _error = null;
      _pin += digit;
    });
    if (_pin.length == 5) _signIn();
  }

  void _onBackspace() {
    if (_busy || _pin.isEmpty) return;
    setState(() {
      _hasError = false;
      _error = null;
      _pin = _pin.substring(0, _pin.length - 1);
    });
  }

  Future<void> _signIn() async {
    final address = _addressController.text.trim();
    final username = _accountPart(address);
    if (username == null) {
      setState(() {
        _pin = '';
        _hasError = true;
        _error = 'Enter your full address, e.g. raiyan@city.';
      });
      return;
    }

    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;

    // Mock success. Replace with the bank API call + basic auth session.
    mockUserPassword = _pin;
    userNotifier.value = userNotifier.value.copyWith(
      name: _displayName(username),
      email: '$username@synapse.app',
      virtualAddress: address,
    );
    authNotifier.value = true;
  }

  /// Returns the username part of `name@bank`, or null if malformed.
  static String? _accountPart(String address) {
    final match = RegExp(r'^([a-z0-9]{3,})@([a-z]+)$').firstMatch(address);
    return match?.group(1);
  }

  static String _displayName(String username) {
    if (username.isEmpty) return username;
    return username[0].toUpperCase() + username.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      title: 'Welcome back,',
      subtitle: 'Sign in to continue.',
      sheetChildren: [
        const Text(
          'UPI address',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
            color: kTextGrey,
          ),
        ),
        const SizedBox(height: 8),
        _AddressField(controller: _addressController, enabled: !_busy),
        const SizedBox(height: 24),
        PinDots(length: 5, filled: _pin.length, hasError: _hasError),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Center(child: AuthError(message: _error!)),
        ],
        const SizedBox(height: 20),
        PinPad(onDigit: _onDigit, onBackspace: _onBackspace),
        const SizedBox(height: 16),
        SizedBox(
          height: 40,
          child: Center(
            child: _busy
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: kBlack),
                  )
                : TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const RegisterPage()),
                    ),
                    style: TextButton.styleFrom(foregroundColor: kTextGrey),
                    child: const Text.rich(
                      TextSpan(
                        text: 'New here? ',
                        children: [
                          TextSpan(
                            text: 'Create an account',
                            style: TextStyle(
                              color: kBlack,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      style: TextStyle(fontSize: 14),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _AddressField extends StatelessWidget {
  final TextEditingController controller;
  final bool enabled;

  const _AddressField({required this.controller, required this.enabled});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      autofocus: true,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: TextInputType.emailAddress,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9@]')),
        TextInputFormatter.withFunction(
          (oldValue, newValue) => newValue.copyWith(text: newValue.text.toLowerCase()),
        ),
      ],
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: kBlack),
      decoration: InputDecoration(
        hintText: 'raiyan@city',
        hintStyle: const TextStyle(color: kTextGrey, fontWeight: FontWeight.w400),
        filled: true,
        fillColor: kBgGrey,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: kBlack, width: 1.5),
        ),
      ),
    );
  }
}
