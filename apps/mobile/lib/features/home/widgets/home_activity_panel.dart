import 'package:flutter/material.dart';

import '../../../core/state/app_state.dart';
import '../../../core/transactions/transaction_history.dart';
import '../../../core/state/wallet_refresh.dart';
import '../../../core/widgets/load_failed_state.dart';
import '../../transactions/widgets/transaction_list_content.dart';

/// Full-width squircle sheet: no scroll; shows only rows that fit on screen.
class HomeActivityPanel extends StatelessWidget {
  const HomeActivityPanel({super.key});

  static const BorderRadius _sheetTopSquircle = BorderRadius.vertical(
    top: Radius.circular(36),
  );

  static const double _sectionLabelHeight = 34;
  static const double _rowHeight = 69;

  static int _maxVisibleItems(double listHeight) {
    if (listHeight <= _sectionLabelHeight) return 0;
    final forRows = listHeight - _sectionLabelHeight;
    return (forRows / _rowHeight).floor().clamp(0, 24);
  }

  @override
  Widget build(BuildContext context) {
    return ClipRSuperellipse(
      borderRadius: _sheetTopSquircle,
      child: ColoredBox(
        color: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 8, 4),
              child: Row(
                children: [
                  const Text(
                    'Recent transactions',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => shellTabIndex.value = 1,
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF64748B),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('View all'),
                        SizedBox(width: 2),
                        Icon(Icons.chevron_right_rounded, size: 18),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final maxItems = _maxVisibleItems(constraints.maxHeight);
                  return RefreshIndicator(
                    onRefresh: refreshWallet,
                    color: const Color(0xFF2563EB),
                    backgroundColor: Colors.white,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([
                        transactionsNotifier,
                        transactionsLoadingNotifier,
                      ]),
                      builder: (context, _) {
                        final txs = transactionsNotifier.value;
                        if (txs.isEmpty && transactionsFailedNotifier.value) {
                          return LoadFailedState(
                            compact: true,
                            onRetry: () async {
                              try {
                                await refreshTransactions();
                              } catch (_) {
                                // The retry state holds until a read succeeds.
                              }
                            },
                          );
                        }
                        if (txs.isEmpty && transactionsLoadingNotifier.value) {
                          // Nothing cached yet and the read is still running:
                          // hold the sheet rather than announce an empty wallet.
                          return const SizedBox.shrink();
                        }
                        if (txs.isEmpty) {
                          return ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(
                                height: constraints.maxHeight,
                                child: const Center(
                                  child: Text(
                                    'No transactions yet',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF94A3B8),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }

                        final preview = txs.take(maxItems).toList();
                        // A real scroll view rather than a shrink-wrapped
                        // preview: the pull-to-refresh gesture needs something
                        // it can overscroll, and the rows still fit the sheet.
                        return ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(top: 4, bottom: 8),
                          children: [
                            TransactionListContent(
                              txs: preview,
                              shrinkWrap: true,
                              padding: EdgeInsets.zero,
                            ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
