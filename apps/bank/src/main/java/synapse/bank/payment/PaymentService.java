package synapse.bank.payment;

import java.math.BigDecimal;
import java.util.Optional;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import synapse.bank.BankIdentity;
import synapse.bank.account.AccountRepository;
import synapse.bank.payment.dto.SendRequest;
import synapse.bank.transaction.Transaction;
import synapse.bank.transaction.TransactionDirection;
import synapse.bank.transaction.TransactionRepository;
import synapse.bank.transaction.TransactionStatus;
import synapse.bank.transaction.dto.TransactionView;
import synapse.common.VirtualAddress;
import synapse.common.exception.BadRequestException;
import synapse.common.exception.ConflictException;
import synapse.common.exception.NotFoundException;

@Service
@RequiredArgsConstructor
public class PaymentService {

  private final TransactionRepository transactions;
  private final AccountRepository accounts;
  private final SwitchClient switchClient;
  private final BankIdentity identity;

  public SentPayment send(String username, String idempotencyKey, SendRequest request) {
    String sva = this.identity.address(username);
    String rva = payee(request.to());
    BigDecimal amount = request.amount();
    if (idempotencyKey == null || idempotencyKey.isBlank()) {
      throw new BadRequestException(
          "Missing Idempotency-Key", "The Idempotency-Key header is required.");
    }
    if (sva.equals(rva)) {
      throw new BadRequestException("Payment declined", "You cannot pay your own address.");
    }
    if (this.accounts.findByVirtualAddress(username).isEmpty()) {
      throw new NotFoundException("Account not found", "You have no account at this bank.");
    }

    Optional<Transaction> recorded =
        this.transactions.findByIdempotencyKeyAndDirection(
            idempotencyKey, TransactionDirection.OUTGOING);
    if (recorded.isPresent()) {
      return replay(recorded.get(), sva, rva, amount);
    }

    Transaction transaction;
    try {
      transaction = this.transactions.save(Transaction.outgoing(idempotencyKey, sva, rva, amount));
    } catch (DataIntegrityViolationException ex) {
      return replay(require(idempotencyKey), sva, rva, amount);
    }
    this.switchClient.publish(idempotencyKey, sva, rva, transaction.getAmount());
    return new SentPayment(view(transaction), true);
  }

  private SentPayment replay(Transaction transaction, String sva, String rva, BigDecimal amount) {
    if (!transaction.getSva().equals(sva) || !transaction.sameTransaction(sva, rva, amount)) {
      throw new ConflictException(
          "Idempotency key reused",
          "Idempotency key " + transaction.getIdempotencyKey() + " belongs to another payment.");
    }
    if (transaction.getStatus() == TransactionStatus.PENDING) {
      this.switchClient.publish(
          transaction.getIdempotencyKey(), sva, rva, transaction.getAmount());
    }
    return new SentPayment(view(transaction), false);
  }

  private Transaction require(String idempotencyKey) {
    return this.transactions
        .findByIdempotencyKeyAndDirection(idempotencyKey, TransactionDirection.OUTGOING)
        .orElseThrow(
            () ->
                new NotFoundException(
                    "Transaction not found",
                    "No transaction exists with idempotency key " + idempotencyKey));
  }

  private static TransactionView view(Transaction transaction) {
    return TransactionView.of(
        transaction.getIdempotencyKey(), Optional.of(transaction), Optional.empty());
  }

  private static String payee(String address) {
    try {
      return VirtualAddress.parse(address).toString();
    } catch (IllegalArgumentException ex) {
      throw new BadRequestException(
          "Invalid payee", "A payee looks like name@bank, for example raiyan@ucb.");
    }
  }

  public record SentPayment(TransactionView view, boolean created) {}
}
