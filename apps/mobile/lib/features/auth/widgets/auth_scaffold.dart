import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';

/// Shared chrome for the auth flow: wordmark, heading, and subheading.
class AuthScaffold extends StatelessWidget {
  final Widget body;

  const AuthScaffold({super.key, required this.body});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBgGrey,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: body,
        ),
      ),
    );
  }
}

class AuthWordmark extends StatelessWidget {
  const AuthWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 8),
      child: Row(
        children: [
          _WordmarkTile(),
          SizedBox(width: 10),
          Text(
            'synapse',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: kBlack,
            ),
          ),
        ],
      ),
    );
  }
}

class _WordmarkTile extends StatelessWidget {
  const _WordmarkTile();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      width: 38,
      decoration: BoxDecoration(
        color: kBlack,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.bolt_rounded, color: kWhite, size: 22),
    );
  }
}

class AuthHeading extends StatelessWidget {
  final String title;
  final String subtitle;

  const AuthHeading({super.key, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.8,
            height: 1.15,
            color: kBlack,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 15, height: 1.4, color: kTextGrey),
        ),
      ],
    );
  }
}

/// Inline field error, replacing the old snackbar feedback.
class AuthError extends StatelessWidget {
  final String message;

  const AuthError({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.error_outline_rounded, size: 16, color: kRed),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(fontSize: 13, color: kRed),
          ),
        ),
      ],
    );
  }
}
