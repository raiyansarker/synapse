import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/state/app_state.dart';
import '../../core/state/wallet_refresh.dart';
import '../../core/transactions/transaction_history.dart';
import '../../models/transaction.dart';
import 'widgets/transaction_list_content.dart';

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({super.key});

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  @override
  void initState() {
    super.initState();
    refreshTransactions();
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
        child: ValueListenableBuilder<List<Tx>>(
          valueListenable: transactionsNotifier,
          builder: (context, txs, _) {
            final padding = EdgeInsets.only(top: 4, bottom: bottomInset);
            if (txs.isEmpty) {
              return TransactionListEmptyScrollable(padding: padding);
            }
            return TransactionListContent(txs: txs, padding: padding);
          },
        ),
      ),
    );
  }
}
