import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/auth/auth_service.dart';

import '../../core/transactions/transaction_history.dart';
import '../../core/notifications/app_notification.dart';
import '../../core/transactions/wallet_cache.dart';
import '../../core/user/contact.dart';
import '../../core/user/profile_service.dart';
import '../../core/constants/app_colors.dart';
import '../../core/state/app_state.dart';
import '../../core/state/wallet_refresh.dart';
import '../../core/state/user_profile_persistence.dart';
import '../../services/transaction_service.dart';
import '../../shell/app_shell.dart';
import 'login_page.dart';

// =============================================================================
// AUTH WRAPPER
// =============================================================================
// Set to true to skip the login screen while testing the wallet.
const bool _bypassLoginForTesting = false;

class AuthWrapper extends StatefulWidget {
  /// Injectable for tests; the app uses the shared service.
  final AuthService? authService;

  const AuthWrapper({super.key, this.authService});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> with WidgetsBindingObserver {
  late final AuthService _auth = widget.authService ?? sharedAuthService;

  bool _isLoading = true;

  /// Guards the sign out listener from re-entry.
  bool _dropping = false;

  @override
  void initState() {
    super.initState();
    // Anything that signs the user out (the profile screen flips this flag)
    // must also drop the stored token, or the next cold start would restore it.
    authNotifier.addListener(_onAuthGateChanged);
    WidgetsBinding.instance.addObserver(this);
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    authNotifier.removeListener(_onAuthGateChanged);
    super.dispose();
  }

  /// Coming back to the app re-reads the account and its payments, so a payment
  /// that moved while the app was away is already current.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && authNotifier.value) {
      unawaited(refreshWallet());
    }
  }

  void _onAuthGateChanged() {
    if (authNotifier.value) {
      // Signed in, on a cold start or from the sign in screen: pull the account
      // and its photo, which belong to the account and not to this phone.
      walletLoadingNotifier.value = true;
      unawaited(primeReadIds(userNotifier.value.virtualAddress));
      unawaited(refreshWallet());
      unawaited(_syncAvatar());
      return;
    }
    if (_dropping) return;
    _dropping = true;
    // Sign out on the server and forget this account's cached name and photo,
    // so the next sign in on this phone starts clean.
    sharedContactService.forget();
    unawaited(clearCachedRows());
    unawaited(clearNotificationCache());
    forgetReadIds();
    _auth
        .signOut()
        .then((_) => clearStoredUserProfile())
        .then((_) => sharedProfileService.setAvatarHidden(false))
        .whenComplete(() => _dropping = false);
  }

  Future<void> _bootstrap() async {
    await loadStoredUserProfile();

    // A saved bearer token is what keeps the user signed in. It survives until
    // the user signs out (which revokes it) or the backend refuses it, so every
    // cold start re-proves the token against `GET /api/users/me` and picks up a
    // fresh account. Offline is not a refusal: the app still opens on the cached
    // session.
    final session = await _auth.restore();
    var signedIn = false;
    if (session != null) {
      // The saved session already holds the handle and the balance the bank
      // gave last time: show those, and the rows from last run, before asking
      // again. Nothing flashes, nothing is invented.
      AuthService.applySessionToAppState(session);
      await primeTransactionsFromCache(session.user.virtualAddress ?? '');
      await primeNotificationsFromCache(session.user.virtualAddress ?? '');
      // Read state too, so opening the notifications tab paints the right rows
      // on its first frame instead of tinting them all and correcting itself.
      await primeReadIds(session.user.virtualAddress ?? '');
    }
    if (session != null) {
      final refreshed = await _auth.verify(session);
      if (refreshed != null) {
        AuthService.applySessionToAppState(refreshed);
        signedIn = true;
        // The gate is already true on a cold start, so the listener below will
        // not fire: read the account and its payments here instead.
        unawaited(_syncAvatar());
        unawaited(refreshWallet());
      } else {
        // The backend refused the token: sign out but keep the cached profile
        // name, which the next sign in overwrites.
        await _auth.signOut();
      }
    }
    authNotifier.value = _bypassLoginForTesting || signedIn;
    if (!authNotifier.value) {
      // Nobody to read: stop the skeletons, an empty wallet is the truth here.
      walletLoadingNotifier.value = false;
    }

    if (mounted) {
      setState(() => _isLoading = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        checkLoanAutoDeduction();
        checkSavingsAutoCut();
      });
    }
  }

  Future<void> _syncAvatar() async {
    try {
      final path = await sharedProfileService.downloadAvatarToDisk(
        replacePath: userNotifier.value.avatarPath,
      );
      if (path != null) {
        userNotifier.value = userNotifier.value.copyWith(avatarPath: path);
      }
    } catch (_) {
      // Offline: the cached photo (or the default one) stays.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_bypassLoginForTesting) {
      return const AppShell();
    }
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator(color: kBlack)),
      );
    }
    return ValueListenableBuilder<bool>(
      valueListenable: authNotifier,
      builder: (context, isSignedIn, _) =>
          isSignedIn ? const AppShell() : const LoginPage(),
    );
  }
}
