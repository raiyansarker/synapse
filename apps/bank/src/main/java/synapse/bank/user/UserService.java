package synapse.bank.user;

import java.io.IOException;
import lombok.RequiredArgsConstructor;
import org.springframework.security.core.Authentication;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import synapse.bank.BankIdentity;
import synapse.bank.account.Account;
import synapse.bank.account.dto.AccountResponse;
import synapse.bank.user.dto.UserResponse;
import synapse.common.exception.ForbiddenException;
import synapse.common.exception.NotFoundException;

@Service
@RequiredArgsConstructor
public class UserService {

  private static final String STAFF_AUTHORITY = "ROLE_" + Role.STAFF.name();

  private final UserRepository users;
  private final AvatarStorage avatars;
  private final BankIdentity identity;

  @Transactional(readOnly = true)
  public UserResponse view(String username) {
    return toResponse(findByUsername(username));
  }

  @Transactional(readOnly = true)
  public UserResponse view(String id, Authentication authentication) {
    User user = findById(id);
    requireSelfOrStaff(authentication, user);
    return toResponse(user);
  }

  @Transactional
  public UserResponse updateAvatar(String username, byte[] avatar) throws IOException {
    User user = findByUsername(username);
    this.avatars.store(user.getId(), avatar);
    return toResponse(user);
  }

  @Transactional(readOnly = true)
  public byte[] getAvatar(String id) throws IOException {
    return this.avatars.load(findById(id).getId());
  }

  private User findByUsername(String username) {
    return this.users
        .findByUsername(username)
        .orElseThrow(
            () ->
                new NotFoundException(
                    "User not found", "No user exists with username " + username));
  }

  private User findById(String id) {
    return this.users
        .findById(id)
        .orElseThrow(() -> new NotFoundException("User not found", "No user exists with id " + id));
  }

  private static void requireSelfOrStaff(Authentication authentication, User user) {
    boolean staff =
        authentication.getAuthorities().stream()
            .anyMatch(authority -> STAFF_AUTHORITY.equals(authority.getAuthority()));
    if (!staff && !user.getUsername().equals(authentication.getName())) {
      throw new ForbiddenException("Forbidden", "You may only read your own profile.");
    }
  }

  private UserResponse toResponse(User user) {
    Account account = user.getAccount();
    AccountResponse accountResponse =
        account == null
            ? null
            : new AccountResponse(
                this.identity.address(account.getVirtualAddress()),
                account.getBalance(),
                account.getStatus());
    return new UserResponse(user.getId(), user.getUsername(), user.getRole(), accountResponse);
  }
}
