import '../auth/session_store.dart';
import '../network/api_client.dart';
import 'bank_transaction.dart';

// =============================================================================
// TRANSACTION SERVICE
// =============================================================================
// One call, `GET /api/transactions/{idempotencyKey}`: the bank answers with the
// leg of that payment that touched this account. The store holds the bearer
// token, so screens ask for a key and get plain data back.
//
// There is no list route in the service yet, so this is a lookup, not a feed:
// the app can only open a transaction it already holds a key for.
final TransactionService sharedTransactionService = TransactionService();

class TransactionService {
  TransactionService({ApiClient? api, SessionStore? store})
    : _api = api ?? ApiClient(),
      _store = store ?? SessionStore();

  final ApiClient _api;
  final SessionStore _store;

  Future<BankTransaction> view(String idempotencyKey) async {
    final key = idempotencyKey.trim();
    if (key.isEmpty) {
      throw const ApiException(
        title: 'No transaction',
        detail: 'A transaction key is needed to look a payment up.',
      );
    }
    final session = await _store.read();
    if (session == null) {
      throw const ApiException(
        title: 'Not signed in',
        detail: 'Sign in again to see this transaction.',
      );
    }
    final data = await _api.get(
      'api/transactions/${Uri.encodeComponent(key)}',
      authorization: session.authorization,
    );
    final transaction = BankTransaction.fromJson(data);
    if (!transaction.isKnown) {
      throw const ApiException(
        title: 'Transaction not found',
        detail: 'The bank answered without a transaction.',
      );
    }
    return transaction;
  }
}
