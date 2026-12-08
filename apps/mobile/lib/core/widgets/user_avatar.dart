import 'dart:io';

import 'package:flutter/material.dart';

// =============================================================================
// USER AVATAR
// =============================================================================
// The account's photo when there is one, and a neutral person icon when there is
// not — the honest placeholder for "this is a person", instead of a stock photo
// of a stranger that pretends to be the user.
//
// Every surface (hero header, nav bar, QR page, profile, edit profile) draws the
// same widget so the fallback cannot drift between screens.
class UserAvatar extends StatelessWidget {
  final String? path;
  final double radius;
  final Color background;
  final Color foreground;

  const UserAvatar({
    super.key,
    required this.path,
    required this.radius,
    this.background = const Color(0xFFF1F5F9),
    this.foreground = const Color(0xFF94A3B8),
  });

  @override
  Widget build(BuildContext context) {
    final file = (path != null && path!.isNotEmpty) ? File(path!) : null;
    if (file != null && file.existsSync()) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: background,
        backgroundImage: FileImage(file),
      );
    }
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(
        Icons.person_rounded,
        size: radius * 1.25,
        color: foreground,
      ),
    );
  }
}
