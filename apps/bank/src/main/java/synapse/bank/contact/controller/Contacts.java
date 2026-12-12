package synapse.bank.contact.controller;

import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import synapse.bank.contact.ContactService;
import synapse.bank.user.dto.UserCardResponse;

@RestController
@RequestMapping("/api/me/contacts")
@RequiredArgsConstructor
public class Contacts {

  private final ContactService contactService;

  @GetMapping
  public List<UserCardResponse> list(
      Authentication authentication
  ) {
    return this.contactService.listFor(authentication.getName());
  }
}
