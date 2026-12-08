import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

/// Phone photos run to several megabytes; the bank takes ten. Scale the long
/// side down to [size] and re-encode before uploading: sharp on a phone screen,
/// small enough to upload over mobile data, and never near the bank's limit.
Future<Uint8List> shrinkAvatar(Uint8List bytes, {int size = 1024}) async {
  if (bytes.isEmpty) return bytes;
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final longest = descriptor.width > descriptor.height
        ? descriptor.width
        : descriptor.height;
    // Already small enough: re-encoding would only lose quality.
    if (longest <= size) {
      descriptor.dispose();
      buffer.dispose();
      return bytes;
    }
    final codec = await descriptor.instantiateCodec(
      targetWidth: descriptor.width >= descriptor.height ? size : null,
      targetHeight: descriptor.height > descriptor.width ? size : null,
    );
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    codec.dispose();
    descriptor.dispose();
    buffer.dispose();
    if (data == null) return bytes;
    final shrunk = data.buffer.asUint8List();
    return shrunk.length < bytes.length ? shrunk : bytes;
  } catch (_) {
    // Undecodable: let the bank answer, it has its own size check.
    return bytes;
  }
}

Future<void> deleteAvatarFile(String? path) async {
  if (path == null) return;
  final file = File(path);
  if (file.existsSync()) {
    imageCache.evict(FileImage(file));
    try {
      await file.delete();
    } catch (_) {}
  }
}

/// Writes the account's server photo to one stable file, so repeated opens
/// overwrite it instead of filling the disk with copies.
Future<String> persistRemoteAvatar(Uint8List bytes, {String? replacePath}) async {
  final dir = await getApplicationDocumentsDirectory();
  final dest = File('${dir.path}/profile_avatar_api.img');
  await dest.writeAsBytes(bytes, flush: true);
  // Same path means the widget's key never changes, so drop the decoded copy.
  imageCache.evict(FileImage(dest));
  if (replacePath != null && replacePath != dest.path) {
    await deleteAvatarFile(replacePath);
  }
  return dest.path;
}

Future<String> persistAvatarBytes(Uint8List bytes, {String? replacePath}) async {
  await deleteAvatarFile(replacePath);
  final dir = await getApplicationDocumentsDirectory();
  final dest = File('${dir.path}/profile_avatar_${DateTime.now().millisecondsSinceEpoch}.jpg');
  await dest.writeAsBytes(bytes, flush: true);
  return dest.path;
}
