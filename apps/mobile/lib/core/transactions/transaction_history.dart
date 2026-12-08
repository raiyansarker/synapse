import 'package:flutter/material.dart';

import '../../models/transaction.dart';
import '../state/app_state.dart';
import 'bank_transaction.dart';
import 'payment_service.dart';

// =============================================================================
// TRANSACTION HISTORY
// =============================================================================
// `GET /api/transactions` answers the account's own rows: what it sent and what
// it received, newest first. The bank owns that list, so the app holds no index
// of its own any more — a payment that arrives on another phone shows up here
// just the same, and nothing falls off after a fixed number of rows.
const int kHistoryPageSize = 30;

/// Where the next page starts, or null when the bank said that was all.
String? _nextCursor;

/// Whether there is another page to ask for.
bool get hasMoreHistory => _nextCursor != null && _nextCursor!.isNotEmpty;

/// First page, replacing what is on screen.
Future<void> refreshTransactions({PaymentService? payments}) async {
  final service = payments ?? sharedPaymentService;
  final page = await service.history(limit: kHistoryPageSize);
  _nextCursor = page.nextCursor;
  transactionsNotifier.value = page.items.map(transactionToRow).toList();
}

/// Appends the page after the last row. Safe to call when there is none.
Future<void> loadMoreTransactions({PaymentService? payments}) async {
  final cursor = _nextCursor;
  if (cursor == null || cursor.isEmpty) return;
  final service = payments ?? sharedPaymentService;
  final page = await service.history(limit: kHistoryPageSize, cursor: cursor);
  _nextCursor = page.nextCursor;
  final known = {for (final tx in transactionsNotifier.value) tx.id};
  transactionsNotifier.value = [
    ...transactionsNotifier.value,
    ...page.items.map(transactionToRow).where((tx) => !known.contains(tx.id)),
  ];
}

/// One bank transaction as a wallet row. The id is kept, so opening the row reads
/// the payment from the bank again.
Tx transactionToRow(BankTransaction transaction) {
  final leg = transaction.leg!;
  final incoming = !transaction.isOutgoing;
  final handle = leg.counterpartyFor(null).split('@').first;
  return Tx(
    id: transaction.id,
    title: incoming ? 'Received from $handle' : 'Sent to $handle',
    subtitle: leg.status.label,
    amount: incoming ? leg.amount : -leg.amount,
    time: formatRowTime(leg.createdAt ?? leg.updatedAt),
    icon: incoming ? Icons.file_download_outlined : Icons.file_upload_outlined,
    isIncome: incoming,
  );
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
