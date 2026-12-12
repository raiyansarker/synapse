package synapse.bank.admin;

import jakarta.persistence.criteria.JoinType;
import jakarta.persistence.criteria.Predicate;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.security.core.Authentication;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import synapse.bank.BankIdentity;
import synapse.bank.account.Account;
import synapse.bank.account.AccountStatus;
import synapse.bank.admin.dto.AdminUserPage;
import synapse.bank.admin.dto.AdminUserView;
import synapse.bank.admin.dto.UpdateUserRequest;
import synapse.bank.user.Role;
import synapse.bank.user.User;
import synapse.bank.user.UserRepository;
import synapse.common.exception.BadRequestException;
import synapse.common.exception.ConflictException;
import synapse.common.exception.NotFoundException;

@Service
@RequiredArgsConstructor
public class AdminUserService {

  private static final int DEFAULT_PAGE_SIZE = 50;
  private static final int MAX_PAGE_SIZE = 100;
  private static final Sort NEWEST_FIRST =
      Sort.by(Sort.Order.desc("createdAt"), Sort.Order.desc("id"));

  private final UserRepository users;
  private final PasswordEncoder passwordEncoder;
  private final BankIdentity identity;

  @Transactional(readOnly = true)
  public AdminUserPage list(String q, AccountStatus status, Integer limit, String cursor) {
    int size = pageSize(limit);
    String needle = q == null || q.isBlank() ? null : "%" + q.trim().toLowerCase() + "%";
    Cursor before = cursor(cursor);

    Specification<User> spec = filter(needle, status, before);
    List<User> rows =
        this.users.findBy(spec, query -> query.sortBy(NEWEST_FIRST).limit(size + 1).all());
    boolean more = rows.size() > size;
    List<User> shown = more ? rows.subList(0, size) : rows;
    return new AdminUserPage(
        shown.stream().map(this::view).toList(),
        more ? shown.get(shown.size() - 1).getId() : null);
  }

  @Transactional
  public AdminUserView resetPin(String id, String pin) {
    User user = find(id);
    user.changePin(this.passwordEncoder.encode(pin));
    this.users.save(user);
    return view(user);
  }

  @Transactional
  public AdminUserView update(String id, UpdateUserRequest request, Authentication authentication) {
    if (request.isEmpty()) {
      throw new BadRequestException("Nothing to change", "Send a status, a role, or both.");
    }
    User user = find(id);
    boolean self = user.getUsername().equals(authentication.getName());

    if (request.role() != null) {
      Role role = role(request.role());
      if (self && role != Role.STAFF) {
        throw new BadRequestException(
            "Not allowed", "You cannot take the staff role off your own account.");
      }
      user.changeRole(role);
    }

    if (request.status() != null) {
      apply(user, status(request.status()));
    }

    this.users.save(user);
    return view(user);
  }

  private void apply(User user, AccountStatus target) {
    Account account = user.getAccount();
    if (account == null) {
      throw new BadRequestException("No account", "This user has no account to change.");
    }
    if (account.getStatus() == target) {
      return;
    }
    switch (target) {
      case ACTIVE -> account.unfreeze();
      case FROZEN -> account.freeze();
      case CLOSED -> close(account);
    }
    if (target != AccountStatus.ACTIVE) {
      user.endSession();
    }
  }

  private static void close(Account account) {
    try {
      account.close();
    } catch (IllegalStateException ex) {
      throw new ConflictException(
          "Account not empty",
          "The balance must be zero before " + account.getVirtualAddress() + " can close.");
    }
  }

  private static Specification<User> filter(
      String needle, AccountStatus status, Cursor before) {
    return (root, query, cb) -> {
      List<Predicate> where = new ArrayList<>();
      if (needle != null) {
        where.add(cb.like(cb.lower(root.get("username")), needle));
      }
      if (status != null) {
        where.add(cb.equal(root.join("account", JoinType.INNER).get("status"), status));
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

  private AdminUserView view(User user) {
    return AdminUserView.of(user, this.identity);
  }

  private User find(String id) {
    return this.users
        .findById(id)
        .orElseThrow(() -> new NotFoundException("User not found", "No user exists with id " + id));
  }

  private Cursor cursor(String cursor) {
    if (cursor == null || cursor.isBlank()) {
      return new Cursor(null, null);
    }
    return this.users
        .findById(cursor)
        .map(user -> new Cursor(user.getCreatedAt(), user.getId()))
        .orElseThrow(
            () ->
                new BadRequestException(
                    "Unknown cursor", "No user exists with id " + cursor));
  }

  private static int pageSize(Integer limit) {
    if (limit == null) {
      return DEFAULT_PAGE_SIZE;
    }
    return Math.max(1, Math.min(MAX_PAGE_SIZE, limit));
  }

  private static AccountStatus status(String value) {
    try {
      return AccountStatus.valueOf(value);
    } catch (IllegalArgumentException ex) {
      throw new BadRequestException(
          "Bad Request", "status must be one of ACTIVE, FROZEN, CLOSED.");
    }
  }

  private static Role role(String value) {
    try {
      return Role.valueOf(value);
    } catch (IllegalArgumentException ex) {
      throw new BadRequestException("Bad Request", "role must be one of STAFF, CUSTOMER.");
    }
  }

  private record Cursor(Instant createdAt, String id) {}
}
