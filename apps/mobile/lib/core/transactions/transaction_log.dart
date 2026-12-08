import 'package:shared_preferences/shared_preferences.dart';

// =============================================================================
// TRANSACTION LOG
// =============================================================================
// The bank has no "list my transactions" route, so the app remembers the ids of
// the payments it made. That list is only an index: every row is read back from
// `GET /api/transactions/{id}`, so the status, amount and counterparty are the
// bank's, not the app's memory of them.
//
// This is the one thing that has to live on the phone until the service grows a
// list route; nothing else about a transaction is stored here.
class TransactionLog {
  static const _key = 'tx_ids';

  /// Newest first, capped so the list cannot grow without bound.
  static const _limit = 50;

  Future<List<String>> ids() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_key) ?? const [];
  }

  Future<void> add(String id) async {
    if (id.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getStringList(_key) ?? const <String>[];
    final next = [id, ...current.where((e) => e != id)].take(_limit).toList();
    await prefs.setStringList(_key, next);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
