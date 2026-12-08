import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../auth/session_store.dart';
import '../network/api_client.dart';

// =============================================================================
// PUSH
// =============================================================================
// The bank sends through Firebase Cloud Messaging to whatever token this phone
// registered at `POST /api/me/devices`. The notification is a nudge only: the
// message itself lives in the bank, and the app reads it from
// `GET /api/me/notifications`, so a missed push never loses a payment.
//
// One Firebase project (`synapse-1b85d`) serves both wallet builds. The city
// build ships under its own package id, which Firebase does not need for FCM:
// the token is minted per install and the bank addresses it by token, never by
// package name.
//
// These values are the public client half of the project, the same ones that
// would sit in google-services.json. The private service account key stays in
// the banks, never here.
//
// Cloud Messaging only draws a notification by itself while the app is closed.
// With the app open the message arrives on `onMessage` and nothing appears, so
// the same title and body are posted to the phone's own notification list here:
// the payment always shows up at the top of the screen, open app or not.
const FirebaseOptions _options = FirebaseOptions(
  apiKey: 'AIzaSyCnxKEqfGz7BdalQ0vhAgWNYnS5hDvmp8U',
  appId: '1:937471540266:android:60f2c4c2b9003346ffd753',
  messagingSenderId: '937471540266',
  projectId: 'synapse-1b85d',
  storageBucket: 'synapse-1b85d.firebasestorage.app',
);

class PushService {
  PushService({ApiClient? api, SessionStore? store})
    : _api = api ?? ApiClient(),
      _store = store ?? SessionStore();

  final ApiClient _api;
  final SessionStore _store;

  static bool _started = false;
  static bool _ready = false;

  /// The channel a payment lands on: high importance, so Android shows it as a
  /// heads-up banner at the top rather than silently in the shade.
  static const AndroidNotificationChannel channel = AndroidNotificationChannel(
    'synapse_payments',
    'Payments',
    description: 'Money received and money sent from this account.',
    importance: Importance.high,
    playSound: true,
    enableVibration: true,
  );

  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  /// Ids are handed out one per posted notification so a new payment replaces
  /// nothing and two payments in a row are two rows.
  static int _nextId = 1;
  static StreamSubscription<RemoteMessage>? _foregroundSub;
  static StreamSubscription<RemoteMessage>? _openSub;
  static StreamSubscription<String>? _registrationSub;

  /// The message that arrived while the app was open, for the shell to show.
  static final ValueNotifier<RemoteMessage?> foregroundMessage = ValueNotifier(
    null,
  );

  /// Flips when the reader taps a push, so the shell can open the payments tab
  /// and re-read them. A push carries no transaction id, so there is nothing
  /// finer to open yet.
  static final ValueNotifier<int> openRequests = ValueNotifier(0);

  /// Sets Firebase up once, then registers this phone for the signed in account.
  /// Safe to call from `main`: a phone without Play services, or offline, just
  /// ends up with no push instead of a broken launch.
  static Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      await Firebase.initializeApp(options: _options);
      _ready = true;
    } catch (error) {
      debugPrint('Push disabled: Firebase did not initialize ($error)');
      return;
    }

    await _startLocalNotifications();
    await FirebaseMessaging.instance.requestPermission();
    await FirebaseMessaging.instance
        .setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );

    _foregroundSub ??= FirebaseMessaging.onMessage.listen(_onForeground);
    _openSub ??= FirebaseMessaging.onMessageOpenedApp.listen(
      (_) => openRequests.value++,
    );
    // The registration this phone uses changes on reinstall, restore and token
    // rotation; each new one is handed to the bank.
    _registrationSub ??= FirebaseMessaging.instance.onRegistered.listen((_) {
      unawaited(PushService().registerForCurrentUser());
    });

    // Launched by a tap on a notification while the app was closed.
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null) openRequests.value++;

    await PushService().registerForCurrentUser();
  }

  /// Sets up the local notification side: the channel a payment is posted on and
  /// what a tap on one does.
  static Future<void> _startLocalNotifications() async {
    try {
      await _local.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/launcher_icon'),
        ),
        onDidReceiveNotificationResponse: (_) => openRequests.value++,
      );
      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(channel);
    } catch (error) {
      debugPrint('Local notifications unavailable ($error)');
    }
  }

  /// A payment while the app is open: post it as a real notification, at the top
  /// of the screen, exactly as it would look if the app were closed.
  static Future<void> _onForeground(RemoteMessage message) async {
    foregroundMessage.value = message;
    final notification = message.notification;
    final title = notification?.title ?? message.data['title'] ?? 'Synapse';
    final body = notification?.body ?? message.data['body'] ?? '';
    if (body.isEmpty) return;
    try {
      await _local.show(
        _nextId++,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            channel.id,
            channel.name,
            channelDescription: channel.description,
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/launcher_icon',
            styleInformation: BigTextStyleInformation(body),
          ),
        ),
      );
    } catch (error) {
      debugPrint('Could not post the payment notification ($error)');
    }
  }

  /// Tells the bank this phone is a destination for the signed in account.
  /// Called at launch, after sign in and whenever the registration changes.
  Future<void> registerForCurrentUser() async {
    if (!_ready) return;
    final session = await _store.read();
    if (session == null) return;
    try {
      final messaging = FirebaseMessaging.instance;
      // The registration token is what the bank's Cloud Messaging send targets.
      // firebase_messaging 17 deprecates it in favour of the installation id, but
      // the bank sends with `message.token`, so this is the one it has to receive.
      // ignore: deprecated_member_use
      var token = await messaging.getToken();
      if (token == null || token.isEmpty) {
        // Nothing cached yet: register, and take the id the plugin hands back.
        final registered = messaging.onRegistered.first.timeout(
          const Duration(seconds: 10),
        );
        unawaited(messaging.register());
        token = await registered;
      }
      if (token.isEmpty) return;
      await _api.post(
        'api/me/devices',
        body: {'token': token, 'platform': kPushPlatform},
        authorization: session.authorization,
      );
    } catch (error) {
      debugPrint('Push registration failed ($error)');
    }
  }

  /// Forgets this phone on sign out. Deleting the token is what stops the bank
  /// pushing to a device that is no longer signed in: its next send comes back
  /// UNREGISTERED and the row is dropped on the server.
  Future<void> forgetDevice() async {
    if (!_ready) return;
    try {
      // Deleting the token is what makes the bank's next send come back
      // UNREGISTERED, so it drops the row instead of pushing to a device that is
      // no longer signed in.
      // ignore: deprecated_member_use
      await FirebaseMessaging.instance.deleteToken();
      await FirebaseMessaging.instance.unregister();
    } catch (error) {
      debugPrint('Push token delete failed ($error)');
    }
  }
}

/// The platform label the bank stores beside the token. Android only for now.
const String kPushPlatform = 'android';
