import 'package:flutter/material.dart';

import '../../models/transaction.dart';
import '../state/app_state.dart';
import 'bank_transaction.dart';
import 'payment_service.dart';
import 'transaction_log.dart';

// =============================================================================
// TRANSACTION HISTORY
// =============================================================================
// Fills the wallet's list with the bank's own rows. There is no list route, so
// the page shows the payments this app made: each id in [TransactionLog] is read
// back from `GET /api/transactions/{id}`, which is why a row shows the bank's
// status and not a guess.
//
// A payment that cannot be read (offline, or gone) is left out rather than shown
// with invented values.
Future<void> refreshTransactions({
  PaymentService? payments,
  TransactionLog? log,
}) async {
  final ids = await (log ?? TransactionLog()).ids();
  if (ids.isEmpty) {
    transactionsNotifier.value = const [];
    return;
  }

  final service = payments ?? sharedPaymentService;
  final rows = <Tx>[];
  for (final id in ids) {
    try {
      rows.add(transactionToRow(await service.status(id)));
    } catch (_) {
      // Offline or unknown: skip it, do not invent it.
    }
  }
  transactionsNotifier.value = rows;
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
