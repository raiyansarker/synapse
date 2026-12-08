import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

import '../constants/app_colors.dart';

ImageProvider userAvatarProvider(String? path) {
  if (path != null && File(path).existsSync()) {
    return FileImage(File(path));
  }
  return const NetworkImage(kDefaultAvatar) as ImageProvider;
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
