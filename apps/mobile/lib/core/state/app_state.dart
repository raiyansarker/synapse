import 'package:flutter/material.dart';
import '../config/bank_app.dart';
import '../constants/app_brand_theme.dart';
import '../constants/app_colors.dart';
import '../../models/user_state.dart';
import '../../models/transaction.dart';

// =============================================================================
// GLOBAL STATE NOTIFIERS
// =============================================================================
// Auth state (defaulted to true for testing to bypass login)
final ValueNotifier<bool> authNotifier = ValueNotifier(true);
final ValueNotifier<int> shellTabIndex = ValueNotifier(0);
// Brand look: set warmGrey, coral or purple here (no in-app toggle).
/// Starts on the palette of the bank this build ships as.
final ValueNotifier<AppBrandVariant> appBrandVariantNotifier =
    ValueNotifier(kBankApp.brandVariant);
final ValueNotifier<UserState> userNotifier = ValueNotifier(
  const UserState(name: kHardcodedName),
);
String mockUserPassword = 'password';

// --- DYNAMIC DATA NOTIFIERS ---
final ValueNotifier<List<Tx>> transactionsNotifier = ValueNotifier<List<Tx>>([]);

final ValueNotifier<double> balanceNotifier = ValueNotifier(84250.80);

// --- LOAN STATE ---
final ValueNotifier<double> loanNotifier = ValueNotifier(0.0);
final ValueNotifier<DateTime?> loanDueDateNotifier = ValueNotifier(null);

// --- SUBSCRIPTION & PRO STATE ---
final ValueNotifier<bool> isProNotifier = ValueNotifier(false);
final ValueNotifier<List<String>> purchasedSubsNotifier = ValueNotifier([]);

// --- SAVINGS STATE ---
final ValueNotifier<double> savingsBalanceNotifier = ValueNotifier(0.0);
final ValueNotifier<bool> savingsEnabledNotifier = ValueNotifier(false);
final ValueNotifier<DateTime?> savingsStartDateNotifier = ValueNotifier(null);
final ValueNotifier<DateTime?> lastSavingsCutNotifier = ValueNotifier(null);
final ValueNotifier<bool> missedSavingsNotifier = ValueNotifier(false);
