package synapse.bank.transaction;

import jakarta.persistence.LockModeType;
import jakarta.persistence.QueryHint;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.jpa.repository.QueryHints;

public interface TransactionRepository extends JpaRepository<Transaction, String> {
  Optional<Transaction> findByIdempotencyKeyAndDirection(
      String idempotencyKey, TransactionDirection direction);

  @Lock(LockModeType.PESSIMISTIC_WRITE)
  @QueryHints(@QueryHint(name = "jakarta.persistence.lock.timeout", value = "3000"))
  @Query(
      "select t from Transaction t where t.idempotencyKey = :idempotencyKey and t.direction = :direction")
  Optional<Transaction> lockByIdempotencyKeyAndDirection(
      String idempotencyKey, TransactionDirection direction);
}
