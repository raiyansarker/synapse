package synapse.bank.transaction;

import java.util.Objects;
import java.util.Optional;
import java.util.stream.Stream;
import lombok.RequiredArgsConstructor;
import org.springframework.security.core.Authentication;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import synapse.bank.BankIdentity;
import synapse.bank.transaction.dto.ParticipationView;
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

  @Transactional(readOnly = true)
  public TransactionView view(String idempotencyKey, Authentication authentication) {
    Optional<Transaction> outgoing =
        this.transactions.findByIdempotencyKeyAndDirection(idempotencyKey, TransactionDirection.OUTGOING);
    Optional<Transaction> incoming =
        this.transactions.findByIdempotencyKeyAndDirection(idempotencyKey, TransactionDirection.INCOMING);
    if (outgoing.isEmpty() && incoming.isEmpty()) {
      throw new NotFoundException(
          "Transaction not found", "No transaction exists with idempotency key " + idempotencyKey);
    }
    TransactionView view = TransactionView.of(idempotencyKey, outgoing, incoming);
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
