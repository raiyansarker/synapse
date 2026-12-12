package synapse.bank.transaction;

import jakarta.persistence.LockModeType;
import jakarta.persistence.QueryHint;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.jpa.repository.QueryHints;
import org.springframework.data.repository.query.Param;

public interface TransactionRepository extends JpaRepository<Transaction, String>, JpaSpecificationExecutor<Transaction> {
  String NEWEST_FIRST = " order by t.createdAt desc, t.id desc";
  String SENT = "select t from Transaction t where t.direction = :direction and t.sva = :mine";
  String RECEIVED = "select t from Transaction t where t.direction = :direction and t.rva = :mine";
  String BEFORE = " and (t.createdAt < :at or (t.createdAt = :at and t.id < :id))";

  Optional<Transaction> findByIdempotencyKeyAndDirection(
      String idempotencyKey, TransactionDirection direction);

  @Lock(LockModeType.PESSIMISTIC_WRITE)
  @QueryHints(@QueryHint(name = "jakarta.persistence.lock.timeout", value = "3000"))
  @Query(
      "select t from Transaction t where t.idempotencyKey = :idempotencyKey and t.direction = :direction")
  Optional<Transaction> lockByIdempotencyKeyAndDirection(
      String idempotencyKey, TransactionDirection direction);

  @Query(SENT + NEWEST_FIRST)
  List<Transaction> sent(
      @Param("direction") TransactionDirection direction,
      @Param("mine") String mine,
      Pageable page);

  @Query(SENT + BEFORE + NEWEST_FIRST)
  List<Transaction> sentBefore(
      @Param("direction") TransactionDirection direction,
      @Param("mine") String mine,
      @Param("at") Instant at,
      @Param("id") String id,
      Pageable page);

  @Query(RECEIVED + NEWEST_FIRST)
  List<Transaction> received(
      @Param("direction") TransactionDirection direction,
      @Param("mine") String mine,
      Pageable page);

  @Query(RECEIVED + BEFORE + NEWEST_FIRST)
  List<Transaction> receivedBefore(
      @Param("direction") TransactionDirection direction,
      @Param("mine") String mine,
      @Param("at") Instant at,
      @Param("id") String id,
      Pageable page);

}
