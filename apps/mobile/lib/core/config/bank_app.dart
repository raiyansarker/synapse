import 'package:flutter/material.dart';

// =============================================================================
// BANK APP CONFIG
// =============================================================================
// One entry per wallet app. Every bank app ships the same code, the same app id
// and the same API contract; only the name, the endpoint and the colour change.
// To add an app: append a config below and point [kBankApp] at it.
@immutable
class BankApp {
  /// Bank name shown throughout the app, e.g. `BRAC Bank`.
  final String name;

  /// Bank handle used by the API and in handles like `raiyan@brac`.
  final String handle;

  /// Root URL of the UPI switch: payments between banks go through it, not
  /// through [apiBaseUrl]. One switch serves every bank in the network.
  final String switchBaseUrl;

  /// Root URL of this bank's API. Auth and the wallet read from it.
  final String apiBaseUrl;

  /// The app's brand colour.
  final Color primaryColor;

  const BankApp({
    required this.name,
    required this.handle,
    required this.apiBaseUrl,
    required this.switchBaseUrl,
    required this.primaryColor,
  });
}

const BankApp kBracBank = BankApp(
  name: 'BRAC Bank',
  handle: 'brac',
  apiBaseUrl: 'https://brac.synapse.raiyansarker.com/',
  switchBaseUrl: 'https://upi.synapse.raiyansarker.com/',
  primaryColor: Color(0xFFEAEAE8),
);

const BankApp kCityBank = BankApp(
  name: 'City Bank',
  handle: 'city',
  apiBaseUrl: 'https://city.synapse.raiyansarker.com/',
  switchBaseUrl: 'https://upi.synapse.raiyansarker.com/',
  primaryColor: Color(0xFFEAEAE8),
);

/// Every configured app, for pickers and build tooling.
const List<BankApp> kBankApps = [kBracBank, kCityBank];

/// Which app this build is: `--dart-define=BANK=city`, paired with the Gradle
/// flag `-Pbank=city` (which sets the bundle-id suffix and launcher name). A
/// plain build stays BRAC Bank with the original id.
const String kBankHandle = String.fromEnvironment('BANK', defaultValue: 'brac');

/// The app this build ships as.
const BankApp kBankApp = kBankHandle == 'city' ? kCityBank : kBracBank;
