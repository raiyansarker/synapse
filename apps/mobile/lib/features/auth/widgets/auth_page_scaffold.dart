import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/config/bank_app.dart';

// =============================================================================
// AUTH PALETTE
// =============================================================================
// The accent is the reference blue (sampled #0359D0): it carries the primary
// pill, the links, the focused capsule border and the brand mark. Ink stays for
// type, so the screens keep their black-on-white calm.
abstract final class AuthPalette {
  static const accent = Color(0xFF0359D0);
  static const ink = Color(0xFF0B0C0E);
  static const inkSoft = Color(0xFF5F656E);
  static const muted = Color(0xFF9BA1AA);
  static const line = Color(0xFFE6E8EC);
  static const surface = Color(0xFFF1F2F4);
  static const surfaceDisabled = Color(0xFFE7E9ED);
  static const negative = Color(0xFFD92D20);
}

// =============================================================================
// AUTH PAGE SCAFFOLD
// =============================================================================
// The shared white sign-in canvas: a circular back button pinned to the top
// left, the brand mark, a big centred title, a grey subtitle, then whatever the
// page puts below (fields, options, actions).
//
// The column is top aligned, never vertically centred, so nothing shifts when
// the keyboard opens and the page keeps the generous white space of the design.
// Children only change size, never structure, so focus survives typing.
class AuthPageScaffold extends StatelessWidget {
  const AuthPageScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.showBack = true,
    this.logoHeight = 56,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final bool showBack;
  final double logoHeight;

  static const ink = AuthPalette.ink;
  static const inkSoft = AuthPalette.inkSoft;
  static const muted = AuthPalette.muted;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (showBack) ...[
                          const SizedBox(
                            height: 40,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _BackButton(),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ] else
                          const SizedBox(height: 36),
                        Center(
                          child: SvgPicture.asset(
                            'assets/images/logo.svg',
                            height: logoHeight,
                            colorFilter: const ColorFilter.mode(
                              AuthPalette.accent,
                              BlendMode.srcIn,
                            ),
                            semanticsLabel: kBankApp.name,
                          ),
                        ),
                        const SizedBox(height: 36),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: ink,
                            fontSize: 32,
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -1.1,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            subtitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: inkSoft,
                              fontSize: 15.5,
                              height: 1.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 30),
                        ...children,
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 14,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: IconButton(
        onPressed: () => Navigator.of(context).maybePop(),
        padding: EdgeInsets.zero,
        iconSize: 20,
        color: AuthPageScaffold.ink,
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
      ),
    );
  }
}
