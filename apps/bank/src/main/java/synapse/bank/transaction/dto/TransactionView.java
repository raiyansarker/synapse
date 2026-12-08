package synapse.bank.transaction.dto;

import synapse.bank.transaction.Transaction;
import synapse.bank.transaction.TransactionDirection;

public record TransactionView(
  String transactionId,
  ParticipationView outgoing,
  ParticipationView incoming
) {

  public static TransactionView of(Transaction transaction) {
    ParticipationView participation = toView(transaction);
    boolean outgoing = transaction.getDirection() == TransactionDirection.OUTGOING;
    return new TransactionView(
        transaction.getId(),
        outgoing ? participation : null,
        outgoing ? null : participation);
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
