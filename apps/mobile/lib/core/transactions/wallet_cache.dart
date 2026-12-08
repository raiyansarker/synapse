import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/transaction.dart';

// =============================================================================
// WALLET CACHE
// =============================================================================
// The last thing the bank told us, kept on the phone so a launch opens on real
// rows and a real balance instead of grey placeholders that flash and vanish.
//
// It is only ever an echo of an answer: every screen still refreshes behind it,
// and a read that fails leaves the cache showing what it last knew rather than
// claiming the account is empty.
const String _rowsPrefix = 'tx_rows:';

String _rowsKey(String account) => '$_rowsPrefix${account.toLowerCase()}';

/// The rows this account last saw. Empty when nothing was ever stored.
Future<List<Tx>> loadCachedRows(String account) async {
  if (account.isEmpty) return const [];
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(_rowsKey(account));
  if (raw == null || raw.isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return [
      for (final item in decoded)
        if (item is Map) _rowFromJson(item),
    ];
  } catch (_) {
    return const [];
  }
}

Future<void> saveCachedRows(String account, List<Tx> rows) async {
  if (account.isEmpty) return;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    _rowsKey(account),
    jsonEncode([for (final row in rows) _rowToJson(row)]),
  );
}

/// Forgets every account's cached rows: called on sign out.
Future<void> clearCachedRows() async {
  final prefs = await SharedPreferences.getInstance();
  for (final key in prefs.getKeys().where((key) => key.startsWith(_rowsPrefix)).toList()) {
    await prefs.remove(key);
  }
}

Map<String, Object?> _rowToJson(Tx row) => {
  'id': row.id,
  'title': row.title,
  'subtitle': row.subtitle,
  'amount': row.amount,
  'time': row.time,
  'income': row.isIncome,
  'tone': row.tone.name,
};

Tx _rowFromJson(Map<dynamic, dynamic> json) {
  final income = json['income'] == true;
  return Tx(
    id: '${json['id'] ?? ''}',
    title: '${json['title'] ?? ''}',
    subtitle: '${json['subtitle'] ?? ''}',
    amount: switch (json['amount']) {
      num value => value.toDouble(),
      String value => double.tryParse(value) ?? 0,
      _ => 0,
    },
    time: '${json['time'] ?? ''}',
    isIncome: income,
    icon: income ? Icons.file_download_outlined : Icons.file_upload_outlined,
    tone: TxTone.values.firstWhere(
      (tone) => tone.name == '${json['tone']}',
      orElse: () => income ? TxTone.credited : TxTone.spent,
    ),
  );
}
