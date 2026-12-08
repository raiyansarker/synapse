import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_colors.dart';
import '../utils/avatar_image.dart';
import '../../models/user_state.dart';
import 'app_state.dart';

Future<void> persistUserProfile(UserState u) async {
  final p = await SharedPreferences.getInstance();
  await p.setString('user_name', u.name);
  await p.setString('user_phone', u.phone);
  await p.setString('user_virtual_address', u.virtualAddress);
  if (u.avatarPath != null) {
    await p.setString('user_avatar', u.avatarPath!);
  } else {
    await p.remove('user_avatar');
  }
}

Future<void> loadStoredUserProfile() async {
  final prefs = await SharedPreferences.getInstance();
  final name = prefs.getString('user_name');
  final phone = prefs.getString('user_phone') ?? '';
  final address = prefs.getString('user_virtual_address') ?? kDefaultVirtualAddress;
  final avatar = prefs.getString('user_avatar');

  final base = userNotifier.value;
  userNotifier.value = base.copyWith(
    name: (name != null && name.isNotEmpty) ? name : base.name,
    phone: phone,
    virtualAddress: address,
    avatarPath: avatar,
  );
}

/// Forgets everything that belonged to the account that just signed out: the
/// saved profile fields and the cached photo. Without this, the next person to
/// sign in on this phone inherits the previous account's name and picture.
Future<void> clearStoredUserProfile() async {
  final prefs = await SharedPreferences.getInstance();
  final avatar = prefs.getString('user_avatar');
  for (final key in const [
    'user_name',
    'user_email',
    'user_phone',
    'user_virtual_address',
    'user_avatar',
  ]) {
    await prefs.remove(key);
  }
  await deleteAvatarFile(avatar);
  userNotifier.value = userNotifier.value.copyWith(avatarPath: null);
}
