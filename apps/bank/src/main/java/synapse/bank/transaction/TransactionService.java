package synapse.bank.transaction;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Objects;
import java.util.stream.Stream;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.security.core.Authentication;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import synapse.bank.BankIdentity;
import synapse.bank.transaction.dto.TransactionPage;
import synapse.bank.transaction.dto.TransactionView;
import synapse.bank.user.Role;
import synapse.common.exception.BadRequestException;
import synapse.common.exception.ForbiddenException;
import synapse.common.exception.NotFoundException;

@Service
@RequiredArgsConstructor
public class TransactionService {

  private static final String STAFF_AUTHORITY = "ROLE_" + Role.STAFF.name();
  private static final int DEFAULT_PAGE_SIZE = 20;
  private static final int MAX_PAGE_SIZE = 100;
  private static final Comparator<Transaction> NEWEST_FIRST =
      Comparator.comparing(Transaction::getCreatedAt)
          .thenComparing(Transaction::getId)
          .reversed();

  private final TransactionRepository transactions;
  private final BankIdentity identity;

  @Transactional
  public Transaction open(String sva, String rva, BigDecimal amount) {
    return this.transactions.save(Transaction.outgoing(sva, rva, amount));
  }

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

  @Transactional(readOnly = true)
  public TransactionPage list(String username, Integer limit, String cursor) {
    String mine = this.identity.address(username);
    int size = limit == null ? DEFAULT_PAGE_SIZE : Math.max(1, Math.min(MAX_PAGE_SIZE, limit));
    Pageable page = PageRequest.of(0, size + 1);

    List<Transaction> rows = this.page(mine, cursor, page);
    boolean more = rows.size() > size;
    List<Transaction> shown = more ? rows.subList(0, size) : rows;
    return new TransactionPage(
        shown.stream().map(TransactionView::of).toList(),
        more ? shown.get(shown.size() - 1).getId() : null);
  }

  private List<Transaction> page(String mine, String cursor, Pageable page) {
    List<Transaction> merged = new ArrayList<>();
    if (cursor == null || cursor.isBlank()) {
      merged.addAll(this.transactions.sent(TransactionDirection.OUTGOING, mine, page));
      merged.addAll(this.transactions.received(TransactionDirection.INCOMING, mine, page));
    } else {
      Instant at = cursorAt(cursor);
      merged.addAll(
          this.transactions.sentBefore(TransactionDirection.OUTGOING, mine, at, cursor, page));
      merged.addAll(
          this.transactions.receivedBefore(TransactionDirection.INCOMING, mine, at, cursor, page));
    }
    merged.sort(NEWEST_FIRST);
    return merged;
  }

  private Instant cursorAt(String cursor) {
    return this.transactions
        .findById(cursor)
        .map(Transaction::getCreatedAt)
        .orElseThrow(
            () ->
                new BadRequestException(
                    "Unknown cursor", "No transaction exists with id " + cursor));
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
