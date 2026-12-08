import 'package:flutter/material.dart';

import '../../../core/utils/formatters.dart';
import '../../../models/transaction.dart';
import '../transaction_visual.dart';
import '../bank_transaction_sheet.dart';

/// Grouped transaction list used on the Transactions tab.
class TransactionListContent extends StatelessWidget {
  final List<Tx> txs;
  final ScrollController? scrollController;
  final EdgeInsetsGeometry padding;

  /// When true, height follows content and defers scrolling to a parent [ScrollView].
  final bool shrinkWrap;

  const TransactionListContent({
    super.key,
    required this.txs,
    this.scrollController,
    this.padding = const EdgeInsets.only(top: 4),
    this.shrinkWrap = false,
  });

  @override
  Widget build(BuildContext context) {
    if (txs.isEmpty) {
      // Inside a shrinking list the parent does the scrolling; on its own the
      // empty state still has to scroll, or pull-to-refresh could not fire.
      return shrinkWrap ? const TransactionListEmpty() : const TransactionListEmptyScrollable();
    }

    final today = <Tx>[];
    final yesterday = <Tx>[];
    final earlier = <Tx>[];
    for (final tx in txs) {
      final when = tx.time;
      if (when.startsWith('Today') || when == 'Just now') {
        today.add(tx);
      } else if (when.startsWith('Yesterday')) {
        yesterday.add(tx);
      } else {
        earlier.add(tx);
      }
    }

    return ListView(
      controller: scrollController,
      padding: padding,
      shrinkWrap: shrinkWrap,
      // Always scrollable so a short list still answers the pull-to-refresh
      // gesture, which needs an overscroll to fire.
      physics: shrinkWrap
          ? const NeverScrollableScrollPhysics()
          : const AlwaysScrollableScrollPhysics(),
      children: [
        if (today.isNotEmpty) ...[
          const TransactionSectionLabel('Today'),
          ..._buildGroupedTiles(today),
        ],
        if (yesterday.isNotEmpty) ...[
          const TransactionSectionLabel('Yesterday'),
          ..._buildGroupedTiles(yesterday),
        ],
        if (earlier.isNotEmpty) ...[
          const TransactionSectionLabel('Earlier'),
          ..._buildGroupedTiles(earlier),
        ],
      ],
    );
  }

  List<Widget> _buildGroupedTiles(List<Tx> items) {
    final widgets = <Widget>[];
    for (int i = 0; i < items.length; i++) {
      widgets.add(TransactionListTile(items[i]));
      if (i < items.length - 1) {
        widgets.add(
          const Divider(
            height: 1,
            thickness: 1,
            indent: 76,
            endIndent: 20,
            color: Color(0xFFF8FAFC),
          ),
        );
      }
    }
    return widgets;
  }
}

class TransactionListTile extends StatelessWidget {
  final Tx tx;

  const TransactionListTile(this.tx, {super.key});

  @override
  Widget build(BuildContext context) {
    final (sign, amountColor, amountStyle) = switch (tx.tone) {
      // Money arrived.
      TxTone.credited => ('+', const Color(0xFF059669), FontWeight.w700),
      // Money left the account for good.
      TxTone.spent => ('−', const Color(0xFFDC2626), FontWeight.w700),
      // Still moving: the amount is not final yet, so it is not drawn as lost.
      TxTone.pending => ('−', const Color(0xFFD97706), FontWeight.w600),
      // Never left: declined or reversed.
      TxTone.voided => ('', const Color(0xFF94A3B8), FontWeight.w500),
    };
    final amount = '$sign${formatMoney(tx.amount.abs())}';
    final (bgColor, iconColor) = transactionIconColors(tx);

    return InkWell(
      onTap: () => showTransactionFor(context, id: tx.id, demo: tx),
      splashColor: const Color(0xFFF1F5F9),
      highlightColor: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: bgColor,
                shape: BoxShape.circle,
              ),
              child: Icon(tx.displayIcon, size: 20, color: iconColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${tx.subtitle} • ${tx.time}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              amount,
              style: TextStyle(
                fontSize: 15,
                fontWeight: amountStyle,
                letterSpacing: -0.2,
                color: amountColor,
                decoration: tx.tone == TxTone.voided ? TextDecoration.lineThrough : null,
                decorationColor: const Color(0xFFCBD5E1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TransactionSectionLabel extends StatelessWidget {
  final String title;

  const TransactionSectionLabel(this.title, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Color(0xFF94A3B8),
          letterSpacing: 0.1,
        ),
      ),
    );
  }
}

/// The empty state wrapped in a scrollable that fills the viewport, so the pull
/// gesture that refreshes the list works with nothing in it.
class TransactionListEmptyScrollable extends StatelessWidget {
  final EdgeInsetsGeometry padding;

  const TransactionListEmptyScrollable({super.key, this.padding = EdgeInsets.zero});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: padding,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: const TransactionListEmpty(),
        ),
      ),
    );
  }
}

class TransactionListEmpty extends StatelessWidget {
  const TransactionListEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 130,
            height: 130,
            child: DecoratedBox(
              decoration: BoxDecoration(color: Color(0xFFF8FAFC), shape: BoxShape.circle),
              child: Center(
                child: SizedBox(
                  width: 96,
                  height: 96,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: Color(0xFFF1F5F9), shape: BoxShape.circle),
                    child: Icon(Icons.receipt_long_outlined, size: 52, color: Color(0xFF94A3B8)),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: 24),
          Text(
            'No transactions yet',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}
