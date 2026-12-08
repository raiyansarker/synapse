import '../auth/session_store.dart';
import '../network/api_client.dart';
import 'bank_transaction.dart';

// =============================================================================
// PAYMENT SERVICE (this bank)
// =============================================================================
// The app never talks to the UPI switch. It talks to its own bank, which owns
// the payment and the PIN check:
//
//   POST /api/transactions        {to, amount, pin} -> TransactionView
//   GET  /api/transactions/{id}                     -> TransactionView
//
// The bank writes the row, publishes the payment to the switch, keeps the
// switch's key on that row, and answers this app with the row's own state. So a
// single call is the whole transfer, and [awaitSettlement] follows the id until
// the bank reports a final status.
final PaymentService sharedPaymentService = PaymentService();

class PaymentService {
  PaymentService({ApiClient? api, SessionStore? store})
    : _api = api ?? ApiClient(),
      _store = store ?? SessionStore();

  final ApiClient _api;
  final SessionStore _store;

  /// Sends money to [to]. The PIN is verified by the bank, so a wrong one comes
  /// back as a 401 and no row is written.
  Future<BankTransaction> send({
    required String to,
    required double amount,
    required String pin,
  }) async {
    final session = await _store.read();
    if (session == null) {
      throw const ApiException(
        title: 'Not signed in',
        detail: 'Sign in again to send money.',
      );
    }
    final data = await _api.post(
      'api/transactions',
      body: {
        'to': to,
        'amount': double.parse(amount.toStringAsFixed(2)),
        'pin': pin,
      },
      authorization: session.authorization,
    );
    return _parse(data);
  }

  /// One payment as this bank recorded it.
  Future<BankTransaction> status(String transactionId) async {
    final session = await _store.read();
    if (session == null) {
      throw const ApiException(
        title: 'Not signed in',
        detail: 'Sign in again to see this payment.',
      );
    }
    final data = await _api.get(
      'api/transactions/${Uri.encodeComponent(transactionId)}',
      authorization: session.authorization,
    );
    return _parse(data);
  }

  /// Polls the bank until the payment reaches a final status. The switch moves
  /// the money after the bank accepts it, so only the bank's own row knows.
  Future<BankTransaction> awaitSettlement(
    String transactionId, {
    Duration interval = const Duration(milliseconds: 900),
    Duration timeout = const Duration(seconds: 45),
    void Function(BankTransaction transaction)? onProgress,
  }) async {
    final deadline = DateTime.now().add(timeout);
    var last = await status(transactionId);
    onProgress?.call(last);
    while (!last.status.isFinal && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(interval);
      last = await status(transactionId);
      onProgress?.call(last);
    }
    return last;
  }

  BankTransaction _parse(Object? data) {
    final transaction = BankTransaction.fromJson(data);
    if (!transaction.isKnown) {
      throw const ApiException(
        title: 'Payment not accepted',
        detail: 'The bank answered without a transaction.',
      );
    }
    return transaction;
  }
}

/// What the send screen should say when a payment never starts.
///
/// The bank's own wording is used whenever it explains itself — a wrong PIN, a
/// declined transfer, an amount out of range. Only an unexplained failure gets a
/// generic line, and that line says the honest thing: nothing was sent.
String paymentFailureMessage(Object error) {
  if (error is ApiException) {
    if (error.statusCode == null) {
      return 'Could not reach your bank, so nothing was sent.';
    }
    if (error.statusCode! >= 500) {
      return error.message;
    }
    return error.message;
  }
  return 'Could not start the payment. Nothing was sent.';
}
