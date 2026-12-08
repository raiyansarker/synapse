import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/auth/auth_service.dart';
import '../../core/constants/app_colors.dart';
import '../../core/transactions/bank_transaction.dart';
import '../../core/transactions/payment_service.dart';
import '../../core/transactions/transaction_history.dart';
import '../../core/transactions/transaction_log.dart';
import '../../core/user/profile_service.dart';
import '../../services/transaction_service.dart';
import '../../core/utils/formatters.dart';
import '../send/widgets/transfer_flow_ui.dart';
import 'success_page.dart';
import 'widgets/transfer_status_layout.dart';

/// The screen a confirmed transfer lands on. It owns the whole payment:
///
///  - sends it (the bank verifies the PIN and writes the row),
///  - polls the bank's own row until the status is final,
///  - and shows whatever went wrong *here*, never back on the amount screen.
///
/// Either [transactionId] is given (an existing payment to follow) or [pin] and
/// [to] are, which means this screen has to start the payment itself.
class TransferProcessingPage extends StatefulWidget {
  final double amount;
  final String recipientName;
  final String virtualAddress;
  final String? avatarUrl;

  /// An existing payment to follow.
  final String? transactionId;

  /// Or the material to start one.
  final String? to;
  final String? pin;

  /// Injectable for tests; the app uses the shared service.
  final PaymentService? payments;

  const TransferProcessingPage({
    super.key,
    required this.amount,
    required this.recipientName,
    required this.virtualAddress,
    this.avatarUrl,
    this.transactionId,
    this.to,
    this.pin,
    this.payments,
  });

  @override
  State<TransferProcessingPage> createState() => _TransferProcessingPageState();
}

class _TransferProcessingPageState extends State<TransferProcessingPage> {
  late final PaymentService _payments =
      widget.payments ?? sharedPaymentService;

  PaymentStatus _status = PaymentStatus.pending;
  String? _error;
  bool _started = false;
  bool _settled = false;

  @override
  void initState() {
    super.initState();
    _run();
  }

  /// Start (if needed) then follow the payment.
  Future<void> _run() async {
    setState(() {
      _started = true;
      _error = null;
      _settled = false;
      _status = PaymentStatus.pending;
    });
    try {
      final BankTransaction payment = widget.transactionId != null
          ? await _payments.status(widget.transactionId!)
          : await _payments.send(
              to: widget.to!,
              amount: widget.amount,
              pin: widget.pin!,
            );

      if (widget.transactionId == null) {
        // Remember it and let the list pick it up with its real status.
        await TransactionLog().add(payment.id);
        recordTransaction(transactionToRow(payment));
      }
      if (!mounted) return;
      setState(() => _status = payment.status);

      final settled = await _payments.awaitSettlement(
        payment.id,
        onProgress: (transaction) {
          if (mounted) setState(() => _status = transaction.status);
        },
      );
      if (!mounted) return;
      if (settled.status.isSuccess) {
        await _refreshBalance();
        if (!mounted) return;
        HapticFeedback.lightImpact();
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => SuccessPage(
              amount: widget.amount,
              recipientName: widget.recipientName,
              virtualAddress: widget.virtualAddress,
              avatarUrl: widget.avatarUrl,
            ),
          ),
        );
        return;
      }
      setState(() {
        _settled = true;
        _status = settled.status;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _settled = true;
        _error = paymentFailureMessage(error);
      });
    }
  }

  /// The balance is the bank's number, not ours.
  Future<void> _refreshBalance() async {
    try {
      final user = await sharedProfileService.refresh();
      if (user != null) AuthService.applyAccountToAppState(user);
    } catch (_) {
      // Offline: the receipt shows the cached balance.
    }
  }

  /// What the bank's status means for the person waiting.
  static String _progressLabel(PaymentStatus status) => switch (status) {
    PaymentStatus.pending => 'Waiting for the switch to collect the money',
    PaymentStatus.debited => 'Debited, crediting the recipient',
    PaymentStatus.settled => 'Money sent',
    PaymentStatus.credited => 'Recipient credited',
    PaymentStatus.declined => 'The bank declined this payment',
    PaymentStatus.reversed => 'Payment reversed: the money is back in your account',
    PaymentStatus.unknown => 'Waiting for your bank',
  };

  @override
  Widget build(BuildContext context) {
    final failed = _settled && (_error != null || !_status.isSuccess);

    return PopScope(
      canPop: false,
      child: TransferStatusLayout(
        statusVisual: SizedBox(
          width: 72,
          height: 72,
          child: failed
              ? const Icon(
                  Icons.error_outline_rounded,
                  size: 56,
                  color: Color(0xFFEF4444),
                )
              : const CircularProgressIndicator(
                  strokeWidth: 3,
                  color: kBlack,
                  backgroundColor: Color(0xFFE5E7EB),
                ),
        ),
        headline: failed ? 'Payment not completed' : 'Sending money',
        subheadline:
            _error ?? (_started ? _progressLabel(_status) : 'Contacting your bank'),
        recipientName: widget.recipientName,
        virtualAddress: widget.virtualAddress,
        avatarUrl: widget.avatarUrl,
        detailRows: [
          FlowReceiptRow(
            label: 'Status',
            value: failed ? 'Not sent' : _progressLabel(_status),
            valueColor: failed ? const Color(0xFFEF4444) : kTransferInk,
          ),
          FlowReceiptRow(label: 'Amount', value: formatMoney(widget.amount)),
        ],
        bottom: failed
            ? Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  children: [
                    SizedBox(
                      height: 52,
                      width: double.infinity,
                      child: TextButton(
                        onPressed: widget.pin == null ? null : _run,
                        style: TextButton.styleFrom(
                          backgroundColor: kBlack,
                          foregroundColor: kWhite,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26),
                          ),
                        ),
                        child: const Text(
                          'Try again',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).popUntil((route) => route.isFirst);
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF64748B),
                      ),
                      child: const Text('Back to home'),
                    ),
                  ],
                ),
              )
            : null,
      ),
    );
  }
}
