package synapse.bank.transaction.dto;

import java.util.List;

public record TransactionPage(
  List<TransactionView> items,
  String nextCursor
) {}
