package synapse.bank.transaction.dto;

import java.math.BigDecimal;
import java.time.Instant;
import synapse.bank.transaction.TransactionDirection;
import synapse.bank.transaction.TransactionStatus;

public record ParticipationView(
  TransactionDirection direction,
  String sva,
  String rva,
  BigDecimal amount,
  TransactionStatus status,
  Instant createdAt,
  Instant updatedAt
) {}
