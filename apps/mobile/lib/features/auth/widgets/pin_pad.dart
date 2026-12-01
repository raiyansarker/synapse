import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';

/// The five PIN slots. Filled slots show a solid dot, the active slot
/// breathes so the entry point is always visible.
class PinSlots extends StatelessWidget {
  final int length;
  final int filled;
  final bool obscure;

  const PinSlots({
    super.key,
    required this.length,
    required this.filled,
    this.obscure = true,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(length, (index) {
        final isFilled = index < filled;
        final isActive = index == filled;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 60,
              decoration: BoxDecoration(
                color: kWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isActive ? kBlack : Colors.transparent,
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: kBlack.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: isFilled
                  ? Text(
                      obscure ? '•' : '',
                      style: const TextStyle(fontSize: 26, height: 1, color: kBlack),
                    )
                  : null,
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

  static const _keys = <List<String?>>[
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
        for (final row in _keys)
          Row(
            children: [
              for (final key in row)
                Expanded(child: _PadKey(label: key, onDigit: onDigit, onBackspace: onBackspace)),
            ],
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tap,
      child: SizedBox(
        height: 62,
        child: Center(
          child: label == 'back'
              ? const Icon(Icons.backspace_outlined, size: 22, color: kTextGrey)
              : Text(
                  label ?? '',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w500,
                    color: kBlack,
                  ),
                ),
        ),
      ),
    );
  }
}
