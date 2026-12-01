import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';

// =============================================================================
// PIN ENTRY — dots that pop as they fill, and a keypad that mirrors the
// send-money AmountKeypad (same key metrics, same numerals) so signing in
// feels like every other number entry in the app.
// =============================================================================

class PinDots extends StatelessWidget {
  final int length;
  final int filled;
  final bool hasError;

  const PinDots({
    super.key,
    required this.length,
    required this.filled,
    this.hasError = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(length, (index) {
        final isFilled = index < filled;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutBack,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          height: isFilled ? 16 : 12,
          width: isFilled ? 16 : 12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isFilled ? (hasError ? kRed : kBlack) : Colors.transparent,
            border: Border.all(
              color: hasError ? kRed : kTextGrey,
              width: 1.5,
            ),
          ),
        );
      }),
    );
  }
}

/// Docked numeric keypad. [onDigit] fires 0-9, [onBackspace] deletes.
class PinPad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;

  const PinPad({super.key, required this.onDigit, required this.onBackspace});

  static const _rows = <List<String?>>[
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    [null, '0', 'back'],
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in _rows)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final key in row)
                  _PadKey(label: key, onDigit: onDigit, onBackspace: onBackspace),
              ],
            ),
          ),
      ],
    );
  }
}

class _PadKey extends StatelessWidget {
  final String? label;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;

  const _PadKey({required this.label, required this.onDigit, required this.onBackspace});

  void _tap() {
    HapticFeedback.selectionClick();
    final value = label;
    if (value == 'back') {
      onBackspace();
    } else if (value != null) {
      onDigit(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _tap,
        customBorder: const StadiumBorder(),
        child: SizedBox(
          width: 76,
          height: 52,
          child: Center(
            child: label == 'back'
                ? const Icon(Icons.backspace_outlined, color: kBlack, size: 26)
                : Text(
                    label ?? '',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w500,
                      color: kBlack,
                      height: 1,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
