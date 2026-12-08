package synapse.bank.contact;

import java.util.ArrayList;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import synapse.bank.BankIdentity;
import synapse.bank.user.User;
import synapse.bank.user.UserRepository;
import synapse.bank.user.UserService;
import synapse.bank.user.dto.UserCardResponse;
import synapse.common.VirtualAddress;
import synapse.common.exception.NotFoundException;

@Service
@RequiredArgsConstructor
public class ContactService {

  private final ContactRepository contacts;
  private final UserRepository users;
  private final UserService userService;
  private final BankIdentity identity;

  /**
   * Remembers {@code counterparty} as somebody {@code ownerUsername} deals with.
   * Only people of this bank can be resolved, so a payment to another bank
   * records nothing: there would be no name or photo to show for it.
   */
  @Transactional
  public void record(String ownerUsername, String counterparty) {
    User owner = this.users.findByUsername(ownerUsername).orElse(null);
    if (owner == null) {
      return;
    }
    String normalized;
    try {
      normalized = VirtualAddress.parse(counterparty).toString();
    } catch (IllegalArgumentException ex) {
      return;
    }
    if (!this.identity.owns(normalized)) {
      return;
    }
    String username = VirtualAddress.parse(normalized).username();
    if (username.equals(owner.getUsername())) {
      return;
    }
    if (this.users.findByUsername(username).isEmpty()) {
      return;
    }
    if (this.contacts.findByOwnerIdAndVirtualAddress(owner.getId(), normalized).isPresent()) {
      return;
    }
    this.contacts.save(Contact.of(owner, normalized));
  }

  /** The people this account has dealt with, newest first, with photos. */
  @Transactional(readOnly = true)
  public List<UserCardResponse> listFor(String ownerUsername) {
    User owner =
        this.users
            .findByUsername(ownerUsername)
            .orElseThrow(
                () ->
                    new NotFoundException(
                        "User not found", "No user exists with username " + ownerUsername));

    List<UserCardResponse> cards = new ArrayList<>();
    for (Contact contact : this.contacts.findByOwnerIdOrderByCreatedAtDesc(owner.getId())) {
      String username = VirtualAddress.parse(contact.getVirtualAddress()).username();
      this.users.findByUsername(username).ifPresent(user -> cards.add(this.userService.cardOf(username)));
    }
    return cards;
  }
}
