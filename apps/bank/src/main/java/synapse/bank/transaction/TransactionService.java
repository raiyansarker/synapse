package synapse.bank.transaction;

import java.util.Optional;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import synapse.bank.transaction.dto.TransactionView;
import synapse.common.exception.NotFoundException;

@Service
@RequiredArgsConstructor
public class TransactionService {

  private final TransactionRepository transactions;

  @Transactional(readOnly = true)
  public TransactionView view(String idempotencyKey) {
    Optional<Transaction> outgoing =
        this.transactions.findByIdempotencyKeyAndDirection(idempotencyKey, TransactionDirection.OUTGOING);
    Optional<Transaction> incoming =
        this.transactions.findByIdempotencyKeyAndDirection(idempotencyKey, TransactionDirection.INCOMING);
    if (outgoing.isEmpty() && incoming.isEmpty()) {
      throw new NotFoundException(
          "Transaction not found", "No transaction exists with idempotency key " + idempotencyKey);
    }
    return TransactionView.of(idempotencyKey, outgoing, incoming);
  }
}
