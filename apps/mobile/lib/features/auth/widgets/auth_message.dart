import 'package:flutter/material.dart';

/// Inline message under the auth fields. It only changes height when the text
/// itself changes, so it never animates the form's layout.
class AuthMessage extends StatelessWidget {
  static const _negative = Color(0xFFD92D20);

  final String? message;

  const AuthMessage({super.key, this.message});

  @override
  Widget build(BuildContext context) {
    if (message == null || message!.isEmpty) return const SizedBox(height: 10);

    return Padding(
      padding: const EdgeInsets.only(top: 12, left: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.error_outline_rounded,
              size: 15,
              color: _negative,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message!,
              style: const TextStyle(
                color: _negative,
                fontSize: 13,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
