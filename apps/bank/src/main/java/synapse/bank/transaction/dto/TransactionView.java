package synapse.bank.transaction.dto;

import java.util.Optional;
import synapse.bank.transaction.Transaction;

public record TransactionView(
  String idempotencyKey,
  ParticipationView outgoing,
  ParticipationView incoming
) {

  public static TransactionView of(
      String idempotencyKey,
      Optional<Transaction> outgoing,
      Optional<Transaction> incoming
  ) {
    return new TransactionView(
        idempotencyKey,
        outgoing.map(TransactionView::toView).orElse(null),
        incoming.map(TransactionView::toView).orElse(null));
  }

  private static ParticipationView toView(Transaction transaction) {
    return new ParticipationView(
        transaction.getDirection(),
        transaction.getSva(),
        transaction.getRva(),
        transaction.getAmount(),
        transaction.getStatus(),
        transaction.getCreatedAt(),
        transaction.getUpdatedAt());
  }
}
