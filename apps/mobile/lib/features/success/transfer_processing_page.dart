import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/auth/auth_service.dart';
import '../../core/constants/app_colors.dart';
import '../../core/network/api_client.dart';
import '../../core/transactions/bank_transaction.dart';
import '../../core/transactions/payment_service.dart';
import '../../core/user/profile_service.dart';
import '../../core/utils/formatters.dart';
import '../send/widgets/transfer_flow_ui.dart';
import 'success_page.dart';
import 'widgets/transfer_status_layout.dart';

/// Follows a payment through the UPI switch until it settles.
///
/// A `POST /api/pay` only means the switch accepted the instruction; the money
/// moves in the banks afterwards. So the screen polls the switch's own state for
/// this key and shows where the payment actually is, instead of a timer that
/// pretends to know.
class TransferProcessingPage extends StatefulWidget {
  final double amount;
  final String recipientName;
  final String virtualAddress;
  final String? avatarUrl;

  /// The bank's id for this payment.
  final String transactionId;

  /// Injectable for tests; the app uses the shared service.
  final PaymentService? payments;

  const TransferProcessingPage({
    super.key,
    required this.amount,
    required this.recipientName,
    required this.virtualAddress,
    required this.transactionId,
    this.avatarUrl,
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
  bool _settled = false;
  Timer? _navTimer;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  Future<void> _follow() async {
    try {
      final settled = await _payments.awaitSettlement(
        widget.transactionId,
        onProgress: (transaction) {
          if (mounted) setState(() => _status = transaction.status);
        },
      );
      if (!mounted) return;
      if (settled.status.isSuccess) {
        await _refreshBalance();
        if (!mounted) return;
        HapticFeedback.lightImpact();
        _goToSuccess();
        return;
      }
      setState(() {
        _settled = true;
        _status = settled.status;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _settled = true;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _settled = true;
        _error = 'Lost contact with the switch. The payment may still settle.';
      });
    }
  }

  /// The balance is the bank's number, not ours: ask for it once the money has
  /// actually moved.
  Future<void> _refreshBalance() async {
    try {
      final user = await sharedProfileService.refresh();
      if (user != null) AuthService.applyAccountToAppState(user);
    } catch (_) {
      // Offline: the next screen shows the cached balance.
    }
  }

  void _goToSuccess() {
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
  }

  /// What the bank's own status means for the person waiting.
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
  void dispose() {
    _navTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final failed = _settled && (_error != null || !_status.isSuccess);
    final headline = failed ? 'Payment not completed' : 'Sending money';
    final subheadline = _error ?? _progressLabel(_status);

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
        headline: headline,
        subheadline: subheadline,
        recipientName: widget.recipientName,
        virtualAddress: widget.virtualAddress,
        avatarUrl: widget.avatarUrl,
        detailRows: [
          FlowReceiptRow(
            label: 'Status',
            value: _progressLabel(_status),
            valueColor: failed ? const Color(0xFFEF4444) : kTransferInk,
          ),
          FlowReceiptRow(label: 'Amount', value: formatMoney(widget.amount)),
        ],
        bottom: failed
            ? Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  height: 52,
                  child: TextButton(
                    onPressed: () {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    },
                    style: TextButton.styleFrom(
                      backgroundColor: kBlack,
                      foregroundColor: kWhite,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(26),
                      ),
                    ),
                    child: const Text(
                      'Back to home',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}
