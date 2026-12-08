import 'package:flutter/material.dart';

// =============================================================================
// LOAD FAILED
// =============================================================================
// A read that failed is not an empty account, so it gets its own small state
// with a way to try again. Cached rows stay on screen underneath this, so this
// only appears when there was nothing to show in the first place.
/// What a list says when the read failed, with a way to try again.
class LoadFailedState extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;
  final bool compact;

  const LoadFailedState({
    super.key,
    this.message = 'Could not read your payments.',
    required this.onRetry,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(compact ? 16 : 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: compact ? 26 : 38, color: const Color(0xFF94A3B8)),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: compact ? 13 : 15,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => onRetry(),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF0F172A),
                textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
