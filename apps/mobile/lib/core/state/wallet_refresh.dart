import '../auth/auth_service.dart';
import '../network/api_client.dart';
import '../notifications/app_notification.dart';
import '../transactions/transaction_history.dart';
import '../user/profile_service.dart';
import 'app_state.dart';

// =============================================================================
// WALLET REFRESH
// =============================================================================
// What pull-to-refresh runs. Two sources are read from the bank at once: the
// account (which carries the balance) and the payments this app made. Each is
// guarded on its own, so being offline keeps the values already on screen
// instead of blanking them.
Future<void> refreshWallet({ProfileService? profile}) async {
  final service = profile ?? sharedProfileService;
  try {
    await Future.wait<void>([
      _refreshAccount(service),
      _refreshTransactions(),
      refreshNotifications(),
    ]);
  } finally {
    // Offline or answered: either way the skeletons have done their job, and
    // what is on screen is what the app actually knows.
    walletLoadingNotifier.value = false;
  }
}

Future<void> _refreshAccount(ProfileService service) async {
  try {
    final user = await service.refresh();
    if (user != null) {
      // Handle and balance are the bank's; the display name stays this phone's.
      AuthService.applyAccountToAppState(user);
    }
  } on ApiException {
    // Offline or a refused token: the cached account stays.
  }

  try {
    final path = await service.downloadAvatarToDisk(
      replacePath: userNotifier.value.avatarPath,
    );
    if (path != null) {
      userNotifier.value = userNotifier.value.copyWith(avatarPath: path);
    }
  } on ApiException {
    // No photo, no network: keep the local one.
  }
}

Future<void> _refreshTransactions() async {
  try {
    await refreshTransactions();
  } catch (_) {
    // Offline: the list keeps the rows it already had.
  }
  ensureStatusPolling();
}
