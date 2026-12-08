import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../user/contact.dart';

// =============================================================================
// PERSON AVATAR
// =============================================================================
// A real person, drawn the only two honest ways: their photo from the bank when
// they have one, and their initial when they do not. Cross-bank counterparties
// have no photo to fetch, so they always land on the initial.
class PersonAvatar extends StatefulWidget {
  final String? userId;
  final String name;
  final double radius;
  final bool hasAvatar;
  final Color background;
  final Color foreground;

  const PersonAvatar({
    super.key,
    required this.name,
    this.userId,
    this.radius = 24,
    this.hasAvatar = true,
    this.background = const Color(0xFFF1F5F9),
    this.foreground = const Color(0xFF0F172A),
  });

  @override
  State<PersonAvatar> createState() => _PersonAvatarState();
}

class _PersonAvatarState extends State<PersonAvatar> {
  Uint8List? _photo;
  Future<Uint8List?>? _request;

  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(PersonAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _photo = null;
      _ask();
    }
  }

  void _ask() {
    final id = widget.userId;
    if (id == null || id.isEmpty || !widget.hasAvatar) return;
    _request = sharedContactService.photo(id);
  }

  @override
  Widget build(BuildContext context) {
    final request = _request;
    if (request == null) return _initial();
    return FutureBuilder<Uint8List?>(
      future: request,
      initialData: _photo,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null || bytes.isEmpty) return _initial();
        _photo = bytes;
        return CircleAvatar(
          radius: widget.radius,
          backgroundColor: widget.background,
          backgroundImage: MemoryImage(bytes),
        );
      },
    );
  }

  Widget _initial() {
    final name = widget.name;
    final letter = name.isEmpty ? '?' : name[0].toUpperCase();
    return Container(
      width: widget.radius * 2,
      height: widget.radius * 2,
      decoration: BoxDecoration(color: widget.background, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          fontSize: widget.radius * 0.8,
          fontWeight: FontWeight.w700,
          color: widget.foreground,
        ),
      ),
    );
  }
}
