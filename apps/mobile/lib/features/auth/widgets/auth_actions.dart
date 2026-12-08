import 'package:flutter/material.dart';

import 'auth_page_scaffold.dart';

// =============================================================================
// AUTH ACTIONS
// =============================================================================
// One pill and one text link, so every auth screen has the same height, radius
// and rhythm.
class AuthPrimaryButton extends StatelessWidget {
  final String label;
  final bool busy;
  final VoidCallback? onPressed;

  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AuthPalette.accent,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AuthPalette.surfaceDisabled,
        disabledForegroundColor: AuthPalette.muted,
        minimumSize: const Size.fromHeight(58),
        elevation: 0,
        shape: const StadiumBorder(),
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
      ),
      child: busy
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : Text(label),
    );
  }
}

class AuthLink extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color color;

  const AuthLink({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = AuthPalette.accent,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(foregroundColor: color),
      child: Text(
        label,
        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}
