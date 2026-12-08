import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/network/api_client.dart';
import '../../core/transactions/bank_transaction.dart';
import '../../core/transactions/payment_service.dart';
import '../../core/utils/formatters.dart';
import '../../models/transaction.dart';
import 'widgets/transaction_details_modal.dart';

// =============================================================================
// BANK TRANSACTION SHEET
// =============================================================================
// The real thing: a payment looked up from `GET /api/transactions/{key}` and
// rendered with both ends, the bank's own status and its timestamps.
//
// Rows that are seeded demo data (`TX-10482`) can never resolve, so callers send
// those to the local modal instead — see [showTransactionFor].
class BankTransactionSheet extends StatefulWidget {
  final String transactionId;

  /// Injectable for tests; the app uses the shared service.
  final PaymentService? service;

  const BankTransactionSheet({
    super.key,
    required this.transactionId,
    this.service,
  });

  @override
  State<BankTransactionSheet> createState() => _BankTransactionSheetState();
}

class _BankTransactionSheetState extends State<BankTransactionSheet> {
  late final PaymentService _service = widget.service ?? sharedPaymentService;

  BankTransaction? _transaction;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final transaction = await _service.status(widget.transactionId);
      if (!mounted) return;
      setState(() {
        _transaction = transaction;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load this transaction. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: kWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (_loading) const _Loading(),
              if (!_loading && _error != null)
                _Failure(message: _error!, onRetry: _load),
              if (!_loading && _error == null && _transaction != null)
                _Details(transaction: _transaction!),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the API sheet when the row carries a real idempotency key, and the
/// local sheet for seeded demo rows that no bank knows about.
void showTransactionFor(BuildContext context, {required String id, Tx? demo}) {
  if (BankTransaction.looksLikeKey(id)) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 200),
        reverseDuration: Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
      ),
      builder: (_) => BankTransactionSheet(transactionId: id),
    );
    return;
  }
  if (demo != null) showTransactionDetailsModal(context, demo);
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: Color(0xFF0F172A),
            ),
          ),
          SizedBox(height: 14),
          Text(
            'Reading the transaction from the bank…',
            style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
          ),
        ],
      ),
    );
  }
}

class _Failure extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _Failure({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          const Icon(
            Icons.receipt_long_outlined,
            size: 30,
            color: Color(0xFF94A3B8),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              height: 1.4,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF0F172A),
            ),
            child: const Text(
              'Try again',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _Details extends StatelessWidget {
  final BankTransaction transaction;

  const _Details({required this.transaction});

  static const Color _muted = Color(0xFF94A3B8);

  @override
  Widget build(BuildContext context) {
    final leg = transaction.leg!;
    final outgoing = transaction.isOutgoing;
    final status = leg.status;
    final tint = switch (status) {
      PaymentStatus.settled || PaymentStatus.credited => kGreen,
      PaymentStatus.reversed => const Color(0xFFEF4444),
      _ => const Color(0xFFB45309),
    };

    // The same reading as the list: money that arrived is green, money that
    // actually left is red, money still moving is amber, and a payment that was
    // declined or reversed carries no sign because nothing left the account.
    final voided =
        status == PaymentStatus.declined || status == PaymentStatus.reversed;
    final spent =
        outgoing && (status == PaymentStatus.settled || status == PaymentStatus.debited);
    final sign = voided ? '' : (outgoing ? '−' : '+');
    final amountText = '$sign${formatMoney(leg.amount.abs())}';
    final amountInk = voided
        ? _muted
        : outgoing
            ? (spent ? const Color(0xFFDC2626) : const Color(0xFFD97706))
            : kGreen;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: outgoing ? const Color(0xFFF1F5F9) : const Color(0xFFECFDF5),
            shape: BoxShape.circle,
          ),
          child: Icon(
            outgoing
                ? Icons.north_east_rounded
                : Icons.south_west_rounded,
            size: 24,
            color: outgoing ? const Color(0xFF1E293B) : kGreen,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          amountText,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: amountInk,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          outgoing ? 'Payment sent' : 'Payment received',
          style: const TextStyle(fontSize: 13, color: _muted),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            status.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: tint,
            ),
          ),
        ),
        const SizedBox(height: 22),
        _Row(label: 'From', value: leg.sva),
        const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: _Divider()),
        _Row(label: 'To', value: leg.rva),
        const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: _Divider()),
        _Row(
          label: 'Started',
          value: _time(leg.createdAt),
        ),
        const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: _Divider()),
        _Row(label: 'Updated', value: _time(leg.updatedAt)),
        const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: _Divider()),
        _Row(
          label: 'Reference',
          value: transaction.id,
          small: true,
        ),
        if (status == PaymentStatus.reversed) ...[
          const SizedBox(height: 16),
          const Text(
            'This payment was reversed: the money went back to the sender.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, height: 1.4, color: Color(0xFFB91C1C)),
          ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }

  static String _time(DateTime? value) {
    if (value == null) return '—';
    final local = value.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${formatDate(local)} · $hh:$mm';
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => Container(
    height: 1,
    color: const Color(0xFFF1F5F9),
  );
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  final bool small;

  const _Row({required this.label, required this.value, this.small = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: small ? 11.5 : 13.5,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF0F172A),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
