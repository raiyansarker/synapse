import '../config/bank_app.dart';
import '../network/api_client.dart';

// =============================================================================
// PAYMENT SERVICE (the UPI switch)
// =============================================================================
// Money does not move between banks here; it is handed to the switch:
//
//   POST /api/pay       {sva, rva, amount} -> {idempotencyKey}
//   GET  /api/pay/{id}  -> {state}
//
// The switch then debits the payer's bank, credits the payee's and acknowledges,
// so a single POST says nothing about the outcome. [awaitCompletion] follows the
// key until the payment reaches a final state, reporting every move in between.
final PaymentService sharedPaymentService = PaymentService();

/// Every state the switch reports, in the order a healthy payment passes them.
enum PayState {
  accepted,
  debitAuthorizationPending,
  debitAuthorized,
  debitDeclined,
  debitAuthorizationFailed,
  creditAuthorizationPending,
  creditAuthorized,
  acknowledging,
  completed,
  reversalPending,
  reversed,
  reversalFailed,
  unknown;

  static PayState parse(Object? raw) => switch ('$raw') {
    'ACCEPTED' => PayState.accepted,
    'DEBIT_AUTHORIZATION_PENDING' => PayState.debitAuthorizationPending,
    'DEBIT_AUTHORIZED' => PayState.debitAuthorized,
    'DEBIT_DECLINED' => PayState.debitDeclined,
    'DEBIT_AUTHORIZATION_FAILED' => PayState.debitAuthorizationFailed,
    'CREDIT_AUTHORIZATION_PENDING' => PayState.creditAuthorizationPending,
    'CREDIT_AUTHORIZED' => PayState.creditAuthorized,
    'ACKNOWLEDGING' => PayState.acknowledging,
    'COMPLETED' => PayState.completed,
    'REVERSAL_PENDING' => PayState.reversalPending,
    'REVERSED' => PayState.reversed,
    'REVERSAL_FAILED' => PayState.reversalFailed,
    _ => PayState.unknown,
  };

  /// No further change is coming: the payment either landed or it did not.
  bool get isFinal => switch (this) {
    PayState.completed ||
    PayState.reversed ||
    PayState.debitDeclined ||
    PayState.debitAuthorizationFailed ||
    PayState.reversalFailed => true,
    _ => false,
  };

  bool get isSuccess => this == PayState.completed;

  /// Short line the send screen shows while it waits.
  String get progressLabel => switch (this) {
    PayState.accepted => 'Payment accepted by the switch',
    PayState.debitAuthorizationPending => 'Asking your bank to debit',
    PayState.debitAuthorized => 'Debited, crediting the recipient',
    PayState.creditAuthorizationPending => 'Waiting for the receiving bank',
    PayState.creditAuthorized => 'Recipient credited, settling',
    PayState.acknowledging => 'Settling with both banks',
    PayState.completed => 'Money sent',
    PayState.reversalPending => 'Reversing the payment',
    PayState.reversed => 'Payment reversed: money is back in your account',
    PayState.debitDeclined => 'Your bank declined the payment',
    PayState.debitAuthorizationFailed => 'Your bank could not be reached',
    PayState.reversalFailed => 'Payment failed and the reversal failed too',
    PayState.unknown => 'Waiting for the switch',
  };
}

class PaymentService {
  PaymentService({ApiClient? api})
    : _api =
          api ??
          ApiClient(
            baseUrl: kBankApp.switchBaseUrl,
            timeout: const Duration(seconds: 20),
          );

  final ApiClient _api;

  /// Asks the switch to move [amount] from [sva] to [rva]. Returns the key the
  /// switch uses for this payment, which is also what the bank knows it by.
  Future<String> pay({
    required String sva,
    required String rva,
    required double amount,
  }) async {
    if (sva.isEmpty || rva.isEmpty) {
      throw const ApiException(
        title: 'Missing address',
        detail: 'Both the payer and the recipient need a virtual address.',
      );
    }
    final data = await _api.post(
      'api/pay',
      body: {
        'sva': sva,
        'rva': rva,
        'amount': double.parse(amount.toStringAsFixed(2)),
      },
    );
    final key = data is Map ? '${data['idempotencyKey'] ?? ''}' : '';
    if (key.isEmpty) {
      throw const ApiException(
        title: 'Payment refused',
        detail: 'The switch answered without an idempotency key.',
      );
    }
    return key;
  }

  Future<PayState> state(String idempotencyKey) async {
    final data = await _api.get('api/pay/${Uri.encodeComponent(idempotencyKey)}');
    return PayState.parse(data is Map ? data['state'] : null);
  }

  /// Polls the key until the payment settles, so the screen can show the real
  /// steps instead of a spinner with a made-up duration.
  Future<PayState> awaitCompletion(
    String idempotencyKey, {
    Duration interval = const Duration(milliseconds: 900),
    Duration timeout = const Duration(seconds: 45),
    void Function(PayState state)? onProgress,
  }) async {
    final deadline = DateTime.now().add(timeout);
    var last = PayState.unknown;
    while (DateTime.now().isBefore(deadline)) {
      last = await state(idempotencyKey);
      onProgress?.call(last);
      if (last.isFinal) return last;
      await Future<void>.delayed(interval);
    }
    // Out of patience, not out of hope: the switch may still settle it, and the
    // transaction screen reads the bank's own record of the payment.
    return last;
  }
}

/// What the send screen should say when a payment never starts.
///
/// The switch's own wording is used when it explains itself (a refused payment,
/// a validation failure). A 5xx says nothing useful for a payer, and the honest
/// thing is that the money did not move: no key came back, so nothing was
/// recorded and nothing was debited.
String paymentFailureMessage(Object error) {
  if (error is ApiException) {
    if (error.statusCode == null) {
      return 'Could not reach the payment switch, so nothing was sent.';
    }
    if (error.statusCode! >= 500) {
      return 'The payment switch is having trouble, so nothing was sent. Try again in a moment.';
    }
    if (error.isAuthFailure) {
      return 'The switch refused this payment. Nothing was sent.';
    }
    return error.message;
  }
  return 'Could not start the payment. Nothing was sent.';
}
