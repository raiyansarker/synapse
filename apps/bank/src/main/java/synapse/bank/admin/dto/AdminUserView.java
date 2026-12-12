package synapse.bank.admin.dto;

import java.time.Instant;
import synapse.bank.BankIdentity;
import synapse.bank.account.Account;
import synapse.bank.account.dto.AccountResponse;
import synapse.bank.user.Role;
import synapse.bank.user.User;

public record AdminUserView(
  String id,
  String username,
  Role role,
  AccountResponse account,
  Instant createdAt,
  Instant updatedAt
) {

  public static AdminUserView of(User user, BankIdentity identity) {
    Account account = user.getAccount();
    AccountResponse accountResponse =
        account == null
            ? null
            : new AccountResponse(
                identity.address(account.getVirtualAddress()),
                account.getBalance(),
                account.getStatus());
    return new AdminUserView(
        user.getId(),
        user.getUsername(),
        user.getRole(),
        accountResponse,
        user.getCreatedAt(),
        user.getUpdatedAt());
  }
}
