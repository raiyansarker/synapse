import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/transaction.dart';
import '../auth/session_store.dart';
import '../state/app_state.dart';
import 'wallet_cache.dart';
import 'bank_transaction.dart';
import 'payment_service.dart';

// =============================================================================
// TRANSACTION HISTORY
// =============================================================================
// `GET /api/transactions` answers the account's own rows: what it sent and what
// it received, newest first. The bank owns that list, so the app holds no index
// of its own — a payment that arrives on another phone shows up here just the
// same, and nothing falls off after a fixed number of rows.
const int kHistoryPageSize = 30;

/// While a payment is still moving, the list is re-read this often, so a status
/// changes on its own instead of waiting for the reader to pull down.
const Duration kStatusPoll = Duration(seconds: 4);

/// Where the next page starts, or null when the bank said that was all.
String? _nextCursor;

bool _inFlight = false;
Timer? _poll;

/// Whether there is another page to ask for.
bool get hasMoreHistory => _nextCursor != null && _nextCursor!.isNotEmpty;

/// First page, replacing what is on screen.
Future<void> refreshTransactions({PaymentService? payments}) async {
  if (_inFlight) return;
  _inFlight = true;
  if (transactionsNotifier.value.isEmpty) {
    transactionsLoadingNotifier.value = true;
  }
  try {
    final service = payments ?? sharedPaymentService;
    final page = await service.history(limit: kHistoryPageSize);
    _nextCursor = page.nextCursor;
    transactionsNotifier.value = page.items.map(transactionToRow).toList();
    transactionsFailedNotifier.value = false;
    final account = (await SessionStore().read())?.user.virtualAddress ?? '';
    if (account.isNotEmpty) {
      // Kept so the next launch opens on these rows instead of placeholders.
      await saveCachedRows(account, transactionsNotifier.value);
    }
  } catch (_) {
    // Offline or refused: the rows stay as they were, and the screens say so
    // instead of claiming the account has no payments.
    transactionsFailedNotifier.value = true;
    rethrow;
  } finally {
    _inFlight = false;
    transactionsLoadingNotifier.value = false;
  }
  _pollWhileMoving();
}

/// Appends the page after the last row. Safe to call when there is none.
Future<void> loadMoreTransactions({PaymentService? payments}) async {
  final cursor = _nextCursor;
  if (cursor == null || cursor.isEmpty || _inFlight) return;
  _inFlight = true;
  try {
    final service = payments ?? sharedPaymentService;
    final page = await service.history(limit: kHistoryPageSize, cursor: cursor);
    _nextCursor = page.nextCursor;
    final known = {for (final tx in transactionsNotifier.value) tx.id};
    transactionsNotifier.value = [
      ...transactionsNotifier.value,
      ...page.items.map(transactionToRow).where((tx) => !known.contains(tx.id)),
    ];
  } finally {
    _inFlight = false;
  }
}

/// Puts the rows from the last run on screen before the network is asked, so a
/// launch never shows grey shapes where the reader's own payments will be.
Future<void> primeTransactionsFromCache(String account) async {
  final cached = await loadCachedRows(account);
  if (cached.isEmpty) return;
  if (transactionsNotifier.value.isNotEmpty) return;
  transactionsNotifier.value = cached;
  transactionsLoadingNotifier.value = false;
}

/// Starts the status poll when the list shows a payment that is still moving.
void ensureStatusPolling() => _pollWhileMoving();

/// Stops following a payment once nothing is moving, and starts again when the
/// list shows something that is.
void _pollWhileMoving() {
  final moving = transactionsNotifier.value.any((tx) => tx.tone == TxTone.pending);
  if (!moving) {
    _poll?.cancel();
    _poll = null;
    return;
  }
  _poll ??= Timer.periodic(kStatusPoll, (_) async {
    if (!transactionsNotifier.value.any((tx) => tx.tone == TxTone.pending)) {
      _poll?.cancel();
      _poll = null;
      return;
    }
    try {
      await refreshTransactions();
    } catch (_) {
      // Offline: the poll tries again, the rows stay as they are.
    }
  });
}

/// One bank transaction as a wallet row. The id is kept, so opening the row reads
/// the payment from the bank again.
Tx transactionToRow(BankTransaction transaction) {
  final leg = transaction.leg!;
  final incoming = !transaction.isOutgoing;
  final handle = leg.counterpartyFor(null).split('@').first;
  final tone = _toneFor(incoming, leg.status);

  // Only money that actually left the account is drawn as a debit. A payment
  // that is still moving, or that was declined or reversed, is not — that is
  // the whole point of the tone.
  final amount = switch (tone) {
    TxTone.credited => leg.amount.abs(),
    TxTone.spent || TxTone.pending => -leg.amount.abs(),
    TxTone.voided => leg.amount.abs(),
  };

  return Tx(
    id: transaction.id,
    title: incoming ? 'Received from $handle' : 'Sent to $handle',
    subtitle: leg.status.label,
    amount: amount,
    time: formatRowTime(leg.createdAt ?? leg.updatedAt),
    icon: incoming ? Icons.file_download_outlined : Icons.file_upload_outlined,
    isIncome: incoming,
    tone: tone,
  );
}

TxTone _toneFor(bool incoming, PaymentStatus status) {
  if (incoming) return TxTone.credited;
  return switch (status) {
    PaymentStatus.pending || PaymentStatus.debited => TxTone.pending,
    PaymentStatus.settled => TxTone.spent,
    PaymentStatus.declined || PaymentStatus.reversed => TxTone.voided,
    PaymentStatus.credited => TxTone.credited,
    PaymentStatus.unknown => TxTone.pending,
  };
}

/// `Today, 14:05` / `Yesterday, 09:12` / `3/12 18:40`, in local time.
String formatRowTime(DateTime? at) {
  if (at == null) return '';
  final local = at.toLocal();
  final now = DateTime.now();
  final hm =
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  final day = DateTime(local.year, local.month, local.day);
  final today = DateTime(now.year, now.month, now.day);
  final difference = today.difference(day).inDays;
  if (difference == 0) return 'Today, $hm';
  if (difference == 1) return 'Yesterday, $hm';
  return '${local.day}/${local.month} $hm';
}
