import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/state/app_state.dart';
import '../../core/state/wallet_refresh.dart';
import '../../core/transactions/transaction_history.dart';
import '../../core/widgets/load_failed_state.dart';
import 'widgets/transaction_list_content.dart';

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({super.key});

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  final ScrollController _scroll = ScrollController();

  /// Guards the next page from being asked for twice while it is in flight.
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    refreshTransactions();
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  /// Reads the next page once the reader nears the end of what is loaded.
  void _onScroll() {
    if (_loadingMore || !_scroll.hasClients || !hasMoreHistory) return;
    if (_scroll.position.extentAfter > 320) return;
    _loadMore();
  }

  Future<void> _loadMore() async {
    setState(() => _loadingMore = true);
    try {
      await loadMoreTransactions();
    } catch (_) {
      // Offline: the list keeps what it has, and the next scroll tries again.
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom + 20;

    return Scaffold(
      backgroundColor: kWhite,
      appBar: AppBar(
        backgroundColor: kWhite,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: true,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        title: const Text(
          'Transactions',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF0F172A),
            letterSpacing: -0.3,
          ),
        ),
      ),
      // Pulling the list down re-reads the account and the payments from the
      // bank; the rows on screen stay until the answer arrives.
      body: RefreshIndicator(
        onRefresh: refreshWallet,
        color: const Color(0xFF2563EB),
        backgroundColor: kWhite,
        child: AnimatedBuilder(
          animation: Listenable.merge([
            transactionsNotifier,
            transactionsLoadingNotifier,
          ]),
          builder: (context, _) {
            final txs = transactionsNotifier.value;
            final padding = EdgeInsets.only(top: 4, bottom: bottomInset);
            // An empty list is only shown once a read has actually finished:
            // until then the screen holds the cached rows, or nothing.
            if (txs.isEmpty && transactionsFailedNotifier.value) {
              return ListView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: padding,
                children: [
                  LoadFailedState(
                    onRetry: () async {
                      try {
                        await refreshTransactions();
                      } catch (_) {
                        // Stays on the retry state until a read succeeds.
                      }
                    },
                  ),
                ],
              );
            }
            if (txs.isEmpty) {
              if (transactionsLoadingNotifier.value) {
                return ListView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: padding,
                );
              }
              return TransactionListEmptyScrollable(padding: padding);
            }
            return TransactionListContent(
              txs: txs,
              padding: padding,
              scrollController: _scroll,
            );
          },
        ),
      ),
    );
  }
}
