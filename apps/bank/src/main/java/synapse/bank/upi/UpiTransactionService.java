package synapse.bank.upi;

import java.math.BigDecimal;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import synapse.bank.account.Account;
import synapse.bank.contact.ContactService;
import synapse.bank.account.AccountRepository;
import synapse.bank.account.InsufficientFundsException;
import synapse.bank.ledger.Ledger;
import synapse.bank.ledger.LedgerRepository;
import synapse.bank.notification.NotificationService;
import synapse.bank.transaction.Transaction;
import synapse.bank.transaction.TransactionDirection;
import synapse.bank.transaction.TransactionRepository;
import synapse.bank.transaction.TransactionStatus;
import synapse.bank.upi.dto.CreditRequest;
import synapse.bank.upi.dto.OperationResponse;
import synapse.bank.user.UserRepository;
import synapse.bank.BankIdentity;
import synapse.common.VirtualAddress;
import synapse.common.exception.BadRequestException;
import synapse.common.exception.ConflictException;

@Slf4j
@Service
@RequiredArgsConstructor
public class UpiTransactionService {

  private final TransactionRepository transactions;
  private final AccountRepository accounts;
  private final LedgerRepository ledger;
  private final NotificationService notifications;
  private final UserRepository users;
  private final BankIdentity identity;
  private final ContactService contacts;

  @Transactional
  public OperationResponse debit(String idempotencyKey) {
    requireKey(idempotencyKey);
    Transaction transaction = this.lockOutgoing(idempotencyKey);
    if (transaction == null) {
      return OperationResponse.declined("UNKNOWN_TRANSACTION");
    }
    return switch (transaction.getStatus()) {
      case PENDING -> this.debitNow(transaction);
      case DECLINED -> OperationResponse.declined("ALREADY_DECLINED");
      case DEBITED -> this.replay(transaction, "debit");
      case REVERSED -> OperationResponse.declined("ALREADY_REVERSED");
      case SETTLED -> OperationResponse.declined("ALREADY_SETTLED");
      case CREDITED -> throw illegalDirection(transaction);
    };
  }

  @Transactional
  public OperationResponse credit(String idempotencyKey, CreditRequest request) {
    requireKey(idempotencyKey);
    Transaction existing =
        this.transactions
            .findByIdempotencyKeyAndDirection(idempotencyKey, TransactionDirection.INCOMING)
            .orElse(null);
    if (existing != null) {
      if (existing.sameTransaction(request.sva(), request.rva(), request.amount())) {
        log.info("Replay of credit for key={} rva={}", idempotencyKey, request.rva());
        return OperationResponse.approved();
      }
      throw new ConflictException(
          "Transaction conflict",
          "Idempotency key " + idempotencyKey + " already credits a different transaction.");
    }

    Account account = this.account(request.rva());
    if (account == null) {
      return OperationResponse.declined("ACCOUNT_NOT_FOUND");
    }
    try {
      this.ledger.save(Ledger.credit(account, request.amount(), idempotencyKey));
    } catch (IllegalStateException ex) {
      log.info("Credit declined for key={} account={}", idempotencyKey, account.getVirtualAddress());
      return OperationResponse.declined("ACCOUNT_INACTIVE");
    }

    this.transactions.save(
        Transaction.incoming(idempotencyKey, request.sva(), request.rva(), request.amount()));
    this.notify(
        account.getVirtualAddress(),
        "Payment received",
        "Received " + amount(request.amount()) + " from " + request.sva());
    this.contacts.record(VirtualAddress.parse(request.rva()).username(), request.sva());
    log.info("Credit applied for key={} rva={} amount={}",
        idempotencyKey, request.rva(), request.amount());
    return OperationResponse.approved();
  }

  @Transactional
  public OperationResponse reversal(String idempotencyKey) {
    requireKey(idempotencyKey);
    Transaction transaction = this.lockOutgoing(idempotencyKey);
    if (transaction == null) {
      return OperationResponse.failed("UNKNOWN_TRANSACTION");
    }
    return switch (transaction.getStatus()) {
      case PENDING, DECLINED -> OperationResponse.failed("NOTHING_TO_REVERSE");
      case DEBITED -> {
        Account account = this.requireAccount(transaction.getSva());
        this.ledger.save(Ledger.credit(account, transaction.getAmount(), idempotencyKey));
        transaction.markReversed();
        this.transactions.save(transaction);
        log.info("Reversed transaction key={} sva={}", idempotencyKey, transaction.getSva());
        yield OperationResponse.reversed();
      }
      case REVERSED -> this.replay(transaction, "reversal");
      case SETTLED -> OperationResponse.failed("ALREADY_SETTLED");
      case CREDITED -> throw illegalDirection(transaction);
    };
  }

  @Transactional
  public OperationResponse ack(String idempotencyKey) {
    requireKey(idempotencyKey);
    Transaction transaction = this.lockOutgoing(idempotencyKey);
    if (transaction == null) {
      return OperationResponse.failed("UNKNOWN_TRANSACTION");
    }
    return switch (transaction.getStatus()) {
      case PENDING, DECLINED -> OperationResponse.failed("NOT_DEBITED");
      case DEBITED -> {
        transaction.markSettled();
        this.transactions.save(transaction);
        this.notify(
            usernameOf(transaction.getSva()),
            "Payment sent",
            "Sent " + amount(transaction.getAmount()) + " to " + transaction.getRva());
        log.info("Settled transaction key={} sva={}", idempotencyKey, transaction.getSva());
        yield OperationResponse.notified();
      }
      case SETTLED -> this.replay(transaction, "ack");
      case REVERSED -> OperationResponse.failed("ALREADY_REVERSED");
      case CREDITED -> throw illegalDirection(transaction);
    };
  }

  private OperationResponse debitNow(Transaction transaction) {
    Account account = this.account(transaction.getSva());
    if (account == null) {
      return decline(transaction, "ACCOUNT_NOT_FOUND");
    }
    try {
      this.ledger.save(Ledger.debit(account, transaction.getAmount(), transaction.getIdempotencyKey()));
    } catch (InsufficientFundsException ex) {
      log.info("Debit declined for key={} sva={}", transaction.getIdempotencyKey(), transaction.getSva());
      return decline(transaction, "INSUFFICIENT_FUNDS");
    } catch (IllegalStateException ex) {
      log.info("Debit declined for key={} account={}",
          transaction.getIdempotencyKey(), account.getVirtualAddress());
      return decline(transaction, "ACCOUNT_INACTIVE");
    }
    transaction.markDebited();
    this.transactions.save(transaction);
    log.info("Debited transaction key={} sva={} amount={}",
        transaction.getIdempotencyKey(), transaction.getSva(), transaction.getAmount());
    return OperationResponse.approved();
  }

  private OperationResponse decline(Transaction transaction, String reasonCode) {
    transaction.markDeclined();
    this.transactions.save(transaction);
    return OperationResponse.declined(reasonCode);
  }

  private OperationResponse replay(Transaction transaction, String operation) {
    log.info("Replay of {} for key={} status={}",
        operation, transaction.getIdempotencyKey(), transaction.getStatus());
    return switch (transaction.getStatus()) {
      case DEBITED -> OperationResponse.approved();
      case SETTLED -> OperationResponse.notified();
      case REVERSED -> OperationResponse.reversed();
      default -> throw illegalDirection(transaction);
    };
  }

  private Transaction lockOutgoing(String idempotencyKey) {
    return this.transactions
        .lockByIdempotencyKeyAndDirection(idempotencyKey, TransactionDirection.OUTGOING)
        .orElse(null);
  }

  private Account account(String virtualAddress) {
    if (!this.identity.owns(virtualAddress)) {
      return null;
    }
    return this.accounts
        .findByVirtualAddress(VirtualAddress.parse(virtualAddress).username())
        .orElse(null);
  }

  private Account requireAccount(String virtualAddress) {
    Account account = this.account(virtualAddress);
    if (account == null) {
      throw new IllegalStateException(
          "Account " + usernameOf(virtualAddress) + " disappeared after a recorded money move");
    }
    return account;
  }

  private void notify(String username, String title, String message) {
    this.users
        .findByUsername(username)
        .ifPresent(user -> this.notifications.notify(user.getId(), title, message));
  }

  private static void requireKey(String idempotencyKey) {
    if (idempotencyKey == null || idempotencyKey.isBlank()) {
      throw new BadRequestException(
          "Missing Idempotency-Key", "The Idempotency-Key header is required.");
    }
  }

  private static String usernameOf(String virtualAddress) {
    return VirtualAddress.parse(virtualAddress).username();
  }

  private static String amount(BigDecimal value) {
    return value.setScale(2).toPlainString();
  }

  private static IllegalStateException illegalDirection(Transaction transaction) {
    return new IllegalStateException(
        "OUTGOING transaction " + transaction.getIdempotencyKey()
            + " is in state " + transaction.getStatus());
  }
}
