import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/state/app_state.dart';
import 'widgets/auth_scaffold.dart';
import 'widgets/pin_pad.dart';

// =============================================================================
// REGISTER — three steps: choose the handle, create the PIN, confirm it.
// Mirrors the bank contract: username is [a-z0-9]+, pin is 5 digits.
// UI only for now: the POST /api/users call lands when the backend is
// deployed (replaces the mock success below).
// =============================================================================
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  static const int _pinLength = 5;

  final _usernameController = TextEditingController();

  String? _address;
  int _step = 0;
  String _pin = '';
  String _confirm = '';
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  void _continueFromHandle() {
    final address = _usernameController.text.trim();
    final username = _accountPart(address);
    if (username == null || username.length < 3) {
      setState(
        () => _error = 'Use a full address like raiyan@city — at least 3 characters before the @.',
      );
      return;
    }
    setState(() {
      _error = null;
      _address = address;
      _step = 1;
    });
  }

  /// Returns the username part of `name@bank`, or null if malformed.
  static String? _accountPart(String address) {
    final match = RegExp(r'^([a-z0-9]{3,})@([a-z]+)$').firstMatch(address);
    return match?.group(1);
  }

  void _onDigit(String digit) {
    if (_busy) return;
    setState(() {
      _error = null;
      if (_step == 1) {
        _pin += digit;
        if (_pin.length == _pinLength) _step = 2;
      } else if (_step == 2) {
        _confirm += digit;
        if (_confirm.length == _pinLength) _register();
      }
    });
  }

  void _onBackspace() {
    if (_busy) return;
    setState(() {
      _error = null;
      if (_step == 2 && _confirm.isNotEmpty) {
        _confirm = _confirm.substring(0, _confirm.length - 1);
      } else if (_pin.isNotEmpty) {
        _pin = _pin.substring(0, _pin.length - 1);
      }
    });
  }

  Future<void> _register() async {
    if (_confirm != _pin) {
      setState(() {
        _confirm = '';
        _error = 'PINs don\'t match. Enter it again.';
      });
      return;
    }

    final username = _accountPart(_address ?? '') ?? '';
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;

    // Mock success. Replace with POST /api/users {username, pin}.
    mockUserPassword = _pin;
    userNotifier.value = userNotifier.value.copyWith(
      name: username[0].toUpperCase() + username.substring(1),
      email: '$username@synapse.app',
      virtualAddress: _address,
    );
    authNotifier.value = true;
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: _busy ? null : () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: kBlack),
                      ),
                      const SizedBox(width: 4),
                      const AuthWordmark(),
                    ],
                  ),
                  const SizedBox(height: 32),
                  _StepDots(current: _step),
                  const SizedBox(height: 16),
                  AuthHeading(
                    title: switch (_step) {
                      0 => 'Claim your address',
                      1 => 'Create a PIN',
                      _ => 'Confirm your PIN',
                    },
                    subtitle: switch (_step) {
                      0 => 'Your UPI address — it\'s how people pay you. Like raiyan@city.',
                      1 => '5 digits. You\'ll use it every time you sign in.',
                      _ => 'One more time, to be sure.',
                    },
                  ),
                  const SizedBox(height: 28),
                  if (_step == 0) ...[
                    _AddressField(controller: _usernameController, enabled: !_busy),
                    const SizedBox(height: 12),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _usernameController,
                      builder: (context, value, _) =>
                          _HandlePreview(address: value.text.trim()),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      AuthError(message: _error!),
                    ],
                    const SizedBox(height: 28),
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: _busy ? null : _continueFromHandle,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kBlack,
                          foregroundColor: kWhite,
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('Continue', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ] else ...[
                    PinSlots(length: _pinLength, filled: _step == 1 ? _pin.length : _confirm.length),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      AuthError(message: _error!),
                    ],
                  ],
                ],
              ),
            ),
          ),
          if (_step != 0) ...[
            PinPad(onDigit: _onDigit, onBackspace: _onBackspace),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _StepDots extends StatelessWidget {
  final int current;

  const _StepDots({required this.current});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(3, (index) {
        final done = index < current;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.only(right: 6),
          height: 6,
          width: done || index == current ? 22 : 6,
          decoration: BoxDecoration(
            color: index <= current ? kBlack : const Color(0xFFD1D5DB),
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }
}

class _HandlePreview extends StatelessWidget {
  final String address;

  const _HandlePreview({required this.address});

  @override
  Widget build(BuildContext context) {
    final valid = RegExp(r'^[a-z0-9]{3,}@[a-z]+$').hasMatch(address);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: valid ? const Color(0xFFECFDF5) : kWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: valid ? const Color(0xFFA7F3D0) : Colors.transparent),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            valid ? Icons.check_circle_outline_rounded : Icons.alternate_email_rounded,
            size: 16,
            color: valid ? const Color(0xFF059669) : kTextGrey,
          ),
          const SizedBox(width: 8),
          Text(
            address.isEmpty ? 'your address appears here' : address,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: valid ? const Color(0xFF065F46) : kTextGrey,
            ),
          ),
        ],
      ),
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
        fillColor: kWhite,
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
