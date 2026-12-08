package synapse.bank.transaction;

import java.math.BigDecimal;
import java.util.Objects;
import java.util.stream.Stream;
import lombok.RequiredArgsConstructor;
import org.springframework.security.core.Authentication;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import synapse.bank.BankIdentity;
import synapse.bank.transaction.dto.TransactionView;
import synapse.bank.user.Role;
import synapse.common.exception.ForbiddenException;
import synapse.common.exception.NotFoundException;

@Service
@RequiredArgsConstructor
public class TransactionService {

  private static final String STAFF_AUTHORITY = "ROLE_" + Role.STAFF.name();

  private final TransactionRepository transactions;
  private final BankIdentity identity;

  /**
   * Writes the bank's own record of an outgoing payment and commits it before the switch is told
   * anything, so the payment exists by the time the switch calls back about it.
   */
  @Transactional
  public Transaction open(String sva, String rva, BigDecimal amount) {
    return this.transactions.save(Transaction.outgoing(sva, rva, amount));
  }

  /** Stores the reference the switch minted for a payment that has just been published. */
  @Transactional
  public Transaction assignIdempotencyKey(String transactionId, String reference) {
    Transaction transaction =
        this.transactions
            .findById(transactionId)
            .orElseThrow(
                () ->
                    new NotFoundException(
                        "Transaction not found",
                        "No transaction exists with id " + transactionId));
    transaction.assignIdempotencyKey(reference);
    return this.transactions.save(transaction);
  }

  @Transactional(readOnly = true)
  public TransactionView view(String transactionId, Authentication authentication) {
    Transaction transaction =
        this.transactions
            .findById(transactionId)
            .orElseThrow(
                () ->
                    new NotFoundException(
                        "Transaction not found",
                        "No transaction exists with id " + transactionId));
    TransactionView view = TransactionView.of(transaction);
    requireParty(authentication, view);
    return view;
  }

  private void requireParty(Authentication authentication, TransactionView view) {
    boolean staff =
        authentication.getAuthorities().stream()
            .anyMatch(authority -> STAFF_AUTHORITY.equals(authority.getAuthority()));
    if (staff) {
      return;
    }
    String mine = this.identity.address(authentication.getName());
    boolean involved =
        Stream.of(view.outgoing(), view.incoming())
            .filter(Objects::nonNull)
            .anyMatch(party -> mine.equals(party.sva()) || mine.equals(party.rva()));
    if (!involved) {
      throw new ForbiddenException(
          "Forbidden", "You may only read transactions you take part in.");
    }
  }
}
