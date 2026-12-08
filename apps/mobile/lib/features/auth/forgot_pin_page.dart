import 'package:flutter/material.dart';

import '../../core/config/bank_app.dart';
import 'widgets/auth_actions.dart';
import 'widgets/auth_page_scaffold.dart';

// =============================================================================
// FORGOT PIN
// =============================================================================
// The bank API has no PIN reset route, so this screen states the real options
// instead of showing a form that cannot work.
class ForgotPinPage extends StatelessWidget {
  const ForgotPinPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AuthPageScaffold(
      title: 'Forgot your PIN?',
      subtitle:
          'A PIN identifies you to ${kBankApp.name}, so it cannot be reset from '
          'the app yet.',
      children: [
        const _Option(
          icon: Icons.support_agent_rounded,
          title: 'Ask the bank',
          body:
              'Your branch or the support line can reset the PIN. The account '
              'and its balance stay as they are.',
        ),
        const SizedBox(height: 12),
        const _Option(
          icon: Icons.person_add_alt_1_rounded,
          title: 'Or start a new account',
          body:
              'For a demo, register a fresh username from the sign in screen '
              'and keep the PIN you choose. The old account stays on the server.',
        ),
        const SizedBox(height: 26),
        AuthPrimaryButton(
          label: 'Back to sign in',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F2F4),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AuthPageScaffold.ink),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AuthPageScaffold.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  body,
                  style: const TextStyle(
                    color: AuthPageScaffold.inkSoft,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
