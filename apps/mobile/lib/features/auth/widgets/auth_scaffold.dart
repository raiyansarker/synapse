import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_brand_theme.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/state/app_state.dart';

// =============================================================================
// AUTH SHELL — the app's home canvas before you're in: the animated brand
// gradient up top, and the white docked sheet (like the home activity panel)
// holding the actual inputs.
// =============================================================================

class AuthShell extends StatefulWidget {
  final String title;
  final String subtitle;
  final List<Widget> sheetChildren;

  const AuthShell({
    super.key,
    required this.title,
    required this.subtitle,
    required this.sheetChildren,
  });

  @override
  State<AuthShell> createState() => _AuthShellState();
}

class _AuthShellState extends State<AuthShell> with SingleTickerProviderStateMixin {
  late final AnimationController _gradientController;
  late final Animation<double> _gradientAnimation;

  @override
  void initState() {
    super.initState();
    _gradientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
    _gradientAnimation = CurvedAnimation(
      parent: _gradientController,
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _gradientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppBrandVariant>(
      valueListenable: appBrandVariantNotifier,
      builder: (context, variant, _) {
        final brand = brandPaletteFor(variant);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.dark,
          child: Scaffold(
            backgroundColor: brand.gradientDark,
            body: AnimatedBuilder(
              animation: _gradientAnimation,
              builder: (context, _) {
                final t = _gradientAnimation.value;
                final color1 = Color.lerp(brand.animColor1A, brand.animColor1B, t)!;
                final color2 = Color.lerp(brand.animColor2A, brand.animColor2B, t)!;
                final color3 = Color.lerp(brand.animColor3A, brand.animColor3B, t)!;

                return Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(-0.6 + 0.8 * t, -1.0),
                      end: Alignment(0.6 - 0.8 * t, 1.0),
                      colors: [color1, color2, color3],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                          child: const AuthWordmark(),
                        ),
                        const Spacer(),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            child: Column(
                              key: ValueKey(widget.title),
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.title,
                                  style: TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -1.0,
                                    height: 1.1,
                                    color: brand.heroTitleColor,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  widget.subtitle,
                                  style: TextStyle(
                                    fontSize: 15,
                                    height: 1.4,
                                    color: brand.heroMutedColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: brand.activitySheet,
                              borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                            ),
                            child: SafeArea(
                              top: false,
                              minimum: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                              child: SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: widget.sheetChildren,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class AuthWordmark extends StatelessWidget {
  const AuthWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          height: 38,
          width: 38,
          decoration: BoxDecoration(
            color: kBlack,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.bolt_rounded, color: kWhite, size: 22),
        ),
        const SizedBox(width: 10),
        const Text(
          'synapse',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            color: kBlack,
          ),
        ),
      ],
    );
  }
}

/// Inline field error. Errors never apologize; they say what to fix.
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
          child: Text(message, style: const TextStyle(fontSize: 13, color: kRed)),
        ),
      ],
    );
  }
}
