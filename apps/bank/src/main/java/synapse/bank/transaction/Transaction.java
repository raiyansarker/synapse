package synapse.bank.transaction;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EntityListeners;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import org.springframework.data.annotation.CreatedDate;
import org.springframework.data.annotation.LastModifiedDate;
import org.springframework.data.jpa.domain.support.AuditingEntityListener;
import synapse.common.VirtualAddress;

@Entity
@Table(
    name = "transactions",
    uniqueConstraints =
        @UniqueConstraint(name = "uk_transactions_key_direction", columnNames = {"idempotency_key", "direction"}))
@EntityListeners(AuditingEntityListener.class)
@Getter
public class Transaction {
  private static final BigDecimal CENT = new BigDecimal("0.01");

  @Id
  @Column(nullable = false, updatable = false, length = 36)
  private String id;

  /**
   * The reference the switch minted for this payment. It is null until the payment has been
   * published, because the switch — not the bank — decides it.
   */
  @Column(length = 36)
  private String idempotencyKey;

  @Column(nullable = false, length = 16)
  private TransactionDirection direction;

  @Column(nullable = false, length = 320)
  private String sva;

  @Column(nullable = false, length = 320)
  private String rva;

  @Column(nullable = false, precision = 19, scale = 2)
  private BigDecimal amount;

  @Column(nullable = false, length = 32)
  private TransactionStatus status;

  @CreatedDate
  @Column(nullable = false, updatable = false)
  private Instant createdAt;

  @LastModifiedDate
  @Column(nullable = false)
  private Instant updatedAt;

  protected Transaction() {}

  private Transaction(
      String id,
      String idempotencyKey,
      TransactionDirection direction,
      String sva,
      String rva,
      BigDecimal amount,
      TransactionStatus status
  ) {
    this.id = id;
    this.idempotencyKey = idempotencyKey;
    this.direction = direction;
    this.sva = sva;
    this.rva = rva;
    this.amount = amount;
    this.status = status;
  }

  public static Transaction outgoing(String sva, String rva, BigDecimal amount) {
    return new Transaction(
        UUID.randomUUID().toString(),
        null,
        TransactionDirection.OUTGOING,
        address(sva, "sva"),
        address(rva, "rva"),
        amount(amount),
        TransactionStatus.PENDING);
  }

  public static Transaction incoming(String idempotencyKey, String sva, String rva, BigDecimal amount) {
    return new Transaction(
        UUID.randomUUID().toString(),
        key(idempotencyKey),
        TransactionDirection.INCOMING,
        address(sva, "sva"),
        address(rva, "rva"),
        amount(amount),
        TransactionStatus.CREDITED);
  }

  /**
   * Records the reference the switch minted for this payment. Called once, right after the payment
   * has been published, so the bank can recognise the switch's callbacks about it.
   */
  public void assignIdempotencyKey(String minted) {
    String reference = key(minted);
    if (this.idempotencyKey != null && !this.idempotencyKey.equals(reference)) {
      throw new IllegalStateException(
          "transaction " + this.id + " already carries switch reference " + this.idempotencyKey);
    }
    this.idempotencyKey = reference;
  }

  public void markDeclined() {
    this.requireStatus(TransactionStatus.PENDING, "decline");
    this.status = TransactionStatus.DECLINED;
  }

  public void markDebited() {
    this.requireStatus(TransactionStatus.PENDING, "debit");
    this.status = TransactionStatus.DEBITED;
  }

  public void markReversed() {
    this.requireStatus(TransactionStatus.DEBITED, "reverse");
    this.status = TransactionStatus.REVERSED;
  }

  public void markSettled() {
    this.requireStatus(TransactionStatus.DEBITED, "settle");
    this.status = TransactionStatus.SETTLED;
  }

  public boolean sameTransaction(String sva, String rva, BigDecimal amount) {
    return this.sva.equals(sva)
        && this.rva.equals(rva)
        && this.amount.compareTo(amount) == 0;
  }

  private void requireStatus(TransactionStatus expected, String operation) {
    if (this.status != expected) {
      throw new IllegalStateException(
          "cannot " + operation + " transaction " + this.id + " in state " + this.status);
    }
  }

  private static String key(String idempotencyKey) {
    if (idempotencyKey == null || idempotencyKey.isBlank() || idempotencyKey.length() > 36) {
      throw new IllegalArgumentException("idempotency key is required (max 36 characters)");
    }
    return idempotencyKey;
  }

  private static String address(String value, String name) {
    if (!VirtualAddress.matches(value)) {
      throw new IllegalArgumentException(name + " must look like name@bank");
    }
    return value;
  }

  private static BigDecimal amount(BigDecimal value) {
    if (value == null || value.signum() <= 0) {
      throw new IllegalArgumentException("amount must be positive");
    }
    if (value.remainder(CENT).signum() != 0) {
      throw new IllegalArgumentException("amount must be exact to 2 decimal places");
    }
    return value;
  }
}
