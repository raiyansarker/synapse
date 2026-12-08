package synapse.bank.contact;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpHeaders;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import synapse.bank.account.AccountRepository;
import synapse.bank.ledger.LedgerRepository;
import synapse.bank.notification.NotificationRepository;
import synapse.bank.payment.SwitchClient;
import synapse.bank.transaction.TransactionRepository;
import synapse.bank.user.UserRepository;
import tools.jackson.databind.json.JsonMapper;

@SpringBootTest
@AutoConfigureMockMvc
class ContactsApiTests {

  private static final String PIN = "12345";

  @Autowired MockMvc mvc;
  @Autowired JsonMapper json;
  @Autowired UserRepository users;
  @Autowired AccountRepository accounts;
  @Autowired TransactionRepository transactions;
  @Autowired ContactRepository contacts;
  @Autowired LedgerRepository ledger;
  @Autowired NotificationRepository notifications;

  @MockitoBean SwitchClient switchClient;

  private final List<String> usernames = new ArrayList<>();

  @BeforeEach
  void mintAReference() {
    when(this.switchClient.publish(any(), any(), any()))
        .thenReturn(UUID.randomUUID().toString());
  }

  @AfterEach
  void removeCreatedRows() {
    for (String username : this.usernames) {
      this.users
          .findByUsername(username)
          .ifPresent(
              user ->
                  this.contacts
                      .findByOwnerIdOrderByCreatedAtDesc(user.getId())
                      .forEach(this.contacts::delete));
      this.transactions.findAll().stream()
          .filter(
              row ->
                  row.getSva().equals(username + "@city")
                      || row.getRva().equals(username + "@city"))
          .forEach(this.transactions::delete);
      this.users
          .findByUsername(username)
          .ifPresent(
              user -> {
                this.notifications
                    .findByUserIdOrderByCreatedAtDesc(user.getId())
                    .forEach(this.notifications::delete);
                this.users.delete(user);
              });
      this.accounts
          .findByVirtualAddress(username)
          .ifPresent(
              account -> {
                this.ledger
                    .findByAccountIdOrderByCreatedAtDesc(account.getId())
                    .forEach(this.ledger::delete);
                this.accounts.delete(account);
              });
    }
    this.usernames.clear();
  }

  @Test
  void lookupAnswersTheCardOfSomebodyAtThisBank() throws Exception {
    String token = register(username());
    String payee = username();
    register(payee);

    this.mvc
        .perform(
            get("/api/users/lookup")
                .param("address", address(payee))
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))

        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.username").value(payee))
        .andExpect(jsonPath("$.data.virtualAddress").value(address(payee)))
        .andExpect(jsonPath("$.data.hasAvatar").value(false));
  }

  @Test
  void lookupOfAnotherBanksCustomerAnswersLikeAnUnknownHandle() throws Exception {
    String token = register(username());

    this.mvc
        .perform(
            get("/api/users/lookup")
                .param("address", "nusrat@ucb")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
        .andExpect(status().isNotFound())
        .andExpect(jsonPath("$.error.title").value("User not found"));
  }

  @Test
  void lookupOfAnUnknownHandleIsNotFound() throws Exception {
    String token = register(username());

    this.mvc
        .perform(
            get("/api/users/lookup")
                .param("address", address("nobodyhere"))
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
        .andExpect(status().isNotFound());
  }

  @Test
  void sendingRecordsThePayeeAndReceivingRecordsThePayer() throws Exception {
    String alice = username();
    String aliceToken = register(alice);
    String bob = username();
    register(bob);

    this.mvc
        .perform(
            post("/api/transactions")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + aliceToken)
                .contentType(APPLICATION_JSON)
                .content(
                    this.json.writeValueAsString(
                        Map.of("to", address(bob), "amount", 10.00, "pin", PIN))))
        .andExpect(status().isAccepted());

    this.mvc
        .perform(get("/api/me/contacts").header(HttpHeaders.AUTHORIZATION, "Bearer " + aliceToken))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].username").value(bob));

    this.mvc
        .perform(
            post("/api/upi/credit")
                .header("Idempotency-Key", UUID.randomUUID().toString())
                .contentType(APPLICATION_JSON)
                .content(
                    this.json.writeValueAsString(
                        Map.of("sva", address(alice), "rva", address(bob), "amount", 25.00))))
        .andExpect(status().isOk());

    String bobToken = login(bob);
    this.mvc
        .perform(get("/api/me/contacts").header(HttpHeaders.AUTHORIZATION, "Bearer " + bobToken))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(1))
        .andExpect(jsonPath("$.data[0].username").value(alice));
  }

  @Test
  void aPaymentToAnotherBankRecordsNoContact() throws Exception {
    String token = register(username());

    this.mvc
        .perform(
            post("/api/transactions")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                .contentType(APPLICATION_JSON)
                .content(
                    this.json.writeValueAsString(
                        Map.of("to", "nusrat@ucb", "amount", 10.00, "pin", PIN))))
        .andExpect(status().isAccepted());

    this.mvc
        .perform(get("/api/me/contacts").header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(0));
  }

  @Test
  void contactsAreTheAccountsOwn() throws Exception {
    String alice = username();
    String aliceToken = register(alice);
    String bob = username();
    register(bob);

    this.mvc
        .perform(
            post("/api/transactions")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + aliceToken)
                .contentType(APPLICATION_JSON)
                .content(
                    this.json.writeValueAsString(
                        Map.of("to", address(bob), "amount", 10.00, "pin", PIN))))
        .andExpect(status().isAccepted());

    String strangerToken = register(username());
    this.mvc
        .perform(get("/api/me/contacts").header(HttpHeaders.AUTHORIZATION, "Bearer " + strangerToken))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.length()").value(0));
  }

  @Test
  void contactsNeedAToken() throws Exception {
    this.mvc.perform(get("/api/me/contacts")).andExpect(status().isUnauthorized());
  }

  @Test
  void theOldIdAddressedRouteIsGone() throws Exception {
    String token = register(username());

    this.mvc
        .perform(
            get("/api/users/" + UUID.randomUUID() + "/contacts")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
        .andExpect(status().isNotFound());
  }

  private String address(String username) {
    return username + "@city";
  }

  private String username() {
    String username = "t" + UUID.randomUUID().toString().replace("-", "").substring(0, 12);
    this.usernames.add(username);
    return username;
  }

  private String register(String username) throws Exception {
    MvcResult result =
        this.mvc
            .perform(
                post("/api/auth/register")
                    .contentType(APPLICATION_JSON)
                    .content(
                        this.json.writeValueAsString(
                            Map.of("username", username, "pin", PIN))))
            .andExpect(status().isCreated())
            .andReturn();
    return this.json
        .readTree(result.getResponse().getContentAsString())
        .get("data")
        .get("accessToken")
        .asString();
  }

  private String login(String username) throws Exception {
    MvcResult result =
        this.mvc
            .perform(
                post("/api/auth/login")
                    .contentType(APPLICATION_JSON)
                    .content(
                        this.json.writeValueAsString(
                            Map.of("username", username, "pin", PIN))))
            .andExpect(status().isOk())
            .andReturn();
    return this.json
        .readTree(result.getResponse().getContentAsString())
        .get("data")
        .get("accessToken")
        .asString();
  }
}
