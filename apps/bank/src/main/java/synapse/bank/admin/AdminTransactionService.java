package synapse.bank.admin;

import jakarta.persistence.criteria.Predicate;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import synapse.bank.BankIdentity;
import synapse.bank.transaction.Transaction;
import synapse.bank.transaction.TransactionRepository;
import synapse.bank.transaction.TransactionStatus;
import synapse.bank.transaction.dto.TransactionPage;
import synapse.bank.transaction.dto.TransactionView;
import synapse.common.VirtualAddress;
import synapse.common.exception.BadRequestException;
import synapse.common.exception.NotFoundException;

@Service
@RequiredArgsConstructor
public class AdminTransactionService {

  private static final int DEFAULT_PAGE_SIZE = 50;
  private static final int MAX_PAGE_SIZE = 100;
  private static final Sort NEWEST_FIRST =
      Sort.by(Sort.Order.desc("createdAt"), Sort.Order.desc("id"));

  private final TransactionRepository transactions;
  private final BankIdentity identity;

  @Transactional(readOnly = true)
  public TransactionPage list(
      String customer,
      TransactionStatus status,
      Instant from,
      Instant to,
      Integer limit,
      String cursor
  ) {
    if (from != null && to != null && !from.isBefore(to)) {
      throw new BadRequestException("Bad window", "from must be earlier than to.");
    }
    int size = pageSize(limit);
    String address = address(customer);
    Cursor before = cursor(cursor);

    Specification<Transaction> spec = filter(status, from, to, address, before);
    List<Transaction> rows =
        this.transactions.findBy(spec, query -> query.sortBy(NEWEST_FIRST).limit(size + 1).all());
    boolean more = rows.size() > size;
    List<Transaction> shown = more ? rows.subList(0, size) : rows;
    return new TransactionPage(
        shown.stream().map(TransactionView::of).toList(),
        more ? shown.get(shown.size() - 1).getId() : null);
  }

  private static Specification<Transaction> filter(
      TransactionStatus status,
      Instant from,
      Instant to,
      String address,
      Cursor before
  ) {
    return (root, query, cb) -> {
      List<Predicate> where = new ArrayList<>();
      if (status != null) {
        where.add(cb.equal(root.get("status"), status));
      }
      if (from != null) {
        where.add(cb.greaterThanOrEqualTo(root.get("createdAt"), from));
      }
      if (to != null) {
        where.add(cb.lessThan(root.get("createdAt"), to));
      }
      if (address != null) {
        where.add(
            cb.or(cb.equal(root.get("sva"), address), cb.equal(root.get("rva"), address)));
      }
      if (before.createdAt() != null) {
        where.add(
            cb.or(
                cb.lessThan(root.get("createdAt"), before.createdAt()),
                cb.and(
                    cb.equal(root.get("createdAt"), before.createdAt()),
                    cb.lessThan(root.get("id"), before.id()))));
      }
      return where.isEmpty() ? cb.conjunction() : cb.and(where.toArray(Predicate[]::new));
    };
  }

  private String address(String customer) {
    if (customer == null || customer.isBlank()) {
      return null;
    }
    String value = customer.trim().toLowerCase();
    if (!value.contains("@")) {
      value = this.identity.address(value);
    }
    if (!VirtualAddress.matches(value)) {
      throw new BadRequestException(
          "Bad customer",
          "customer must be a username or an address like name@" + this.identity.identifier());
    }
    if (!this.identity.owns(value)) {
      throw new NotFoundException("User not found", "No user exists with address " + value);
    }
    return value;
  }

  private Cursor cursor(String cursor) {
    if (cursor == null || cursor.isBlank()) {
      return new Cursor(null, null);
    }
    return this.transactions
        .findById(cursor)
        .map(transaction -> new Cursor(transaction.getCreatedAt(), transaction.getId()))
        .orElseThrow(
            () ->
                new BadRequestException(
                    "Unknown cursor", "No transaction exists with id " + cursor));
  }

  private static int pageSize(Integer limit) {
    if (limit == null) {
      return DEFAULT_PAGE_SIZE;
    }
    return Math.max(1, Math.min(MAX_PAGE_SIZE, limit));
  }

  private record Cursor(Instant createdAt, String id) {}
}
