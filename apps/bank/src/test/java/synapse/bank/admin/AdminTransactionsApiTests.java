package synapse.bank.admin;

import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpHeaders;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import synapse.bank.account.Account;
import synapse.bank.account.AccountRepository;
import synapse.bank.payment.SwitchClient;
import synapse.bank.transaction.Transaction;
import synapse.bank.transaction.TransactionRepository;
import synapse.bank.user.Role;
import synapse.bank.user.User;
import synapse.bank.user.UserRepository;
import tools.jackson.databind.json.JsonMapper;

@SpringBootTest
@AutoConfigureMockMvc
class AdminTransactionsApiTests {

  private static final String PIN = "12345";
  private static final String ADMIN = "/api/admin/transactions";

  @Autowired MockMvc mvc;
  @Autowired JsonMapper json;
  @Autowired UserRepository users;
  @Autowired AccountRepository accounts;
  @Autowired TransactionRepository transactions;
  @Autowired PasswordEncoder passwordEncoder;

  @MockitoBean SwitchClient switchClient;

  private final List<String> usernames = new ArrayList<>();
  private final List<String> transactionIds = new ArrayList<>();

  @AfterEach
  void removeCreatedRows() {
    this.transactionIds.forEach(id -> this.transactions.findById(id).ifPresent(this.transactions::delete));
    for (String username : this.usernames) {
      this.users.findByUsername(username).ifPresent(this.users::delete);
      this.accounts.findByVirtualAddress(username).ifPresent(this.accounts::delete);
    }
    this.transactionIds.clear();
    this.usernames.clear();
  }

  @Test
  void staffReadEveryCustomersRows() throws Exception {
    String token = staff();
    String alice = register();
    String bob = register();
    String sent = seed(Transaction.outgoing(address(alice), "bristy@ucb", money("10.00")));
    String received =
        seed(Transaction.incoming(UUID.randomUUID().toString(), "bristy@ucb", address(bob), money("5.00")));

    this.mvc
        .perform(list(token).param("customer", alice))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.items.length()").value(1))
        .andExpect(jsonPath("$.data.items[0].transactionId").value(sent))
        .andExpect(jsonPath("$.data.items[0].outgoing.sva").value(address(alice)));

    this.mvc
        .perform(list(token).param("customer", address(bob)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.items.length()").value(1))
        .andExpect(jsonPath("$.data.items[0].transactionId").value(received))
        .andExpect(jsonPath("$.data.items[0].incoming.rva").value(address(bob)));
  }

  @Test
  void aUsernameBecomesThisBanksAddress() throws Exception {
    String token = staff();
    String alice = register();
    String id = seed(Transaction.outgoing(address(alice), "bristy@ucb", money("1.00")));

    this.mvc
        .perform(list(token).param("customer", alice))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.items[0].transactionId").value(id));
  }

  @Test
  void anotherBanksCustomerIsNotFound() throws Exception {
    this.mvc
        .perform(list(staff()).param("customer", "someone@ucb"))
        .andExpect(status().isNotFound())
        .andExpect(jsonPath("$.error.title").value("User not found"));
  }

  @Test
  void aCustomerTokenCannotReadTheWholeLedger() throws Exception {
    String customer = register();
    this.mvc
        .perform(list(login(customer, PIN)))
        .andExpect(status().isForbidden());
  }

  @Test
  void theLedgerNeedsAToken() throws Exception {
    this.mvc.perform(get(ADMIN)).andExpect(status().isUnauthorized());
  }

  @Test
  void filtersByStatus() throws Exception {
    String token = staff();
    String alice = register();
    Transaction declined = Transaction.outgoing(address(alice), "bristy@ucb", money("2.00"));
    declined.markDeclined();
    String declinedId = seed(declined);
    seed(Transaction.outgoing(address(alice), "bristy@ucb", money("3.00")));

    this.mvc
        .perform(list(token).param("customer", alice).param("status", "DECLINED"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.items.length()").value(1))
        .andExpect(jsonPath("$.data.items[0].transactionId").value(declinedId))
        .andExpect(jsonPath("$.data.items[0].outgoing.status").value("DECLINED"));
  }

  @Test
  void filtersByAWindowWithAnExclusiveEnd() throws Exception {
    String token = staff();
    String alice = register();
    seed(Transaction.outgoing(address(alice), "bristy@ucb", money("4.00")));

    Instant soon = Instant.now().plusSeconds(3600);
    this.mvc
        .perform(
            list(token)
                .param("customer", alice)
                .param("from", Instant.now().minusSeconds(300).toString())
                .param("to", soon.toString()))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.items.length()").value(1));

    this.mvc
        .perform(list(token).param("customer", alice).param("from", soon.toString()))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.items.length()").value(0));
  }

  @Test
  void aWindowThatEndsBeforeItStartsIsRefused() throws Exception {
    Instant now = Instant.now();
    this.mvc
        .perform(list(staff()).param("from", now.toString()).param("to", now.minusSeconds(60).toString()))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.title").value("Bad window"));
  }

  @Test
  void theCursorWalksTheLedgerWithoutRepeatingOrSkipping() throws Exception {
    String token = staff();
    String alice = register();
    for (int i = 0; i < 3; i++) {
      seed(Transaction.outgoing(address(alice), "bristy@ucb", money("1.00")));
      Thread.sleep(5);
    }

    MvcResult first =
        this.mvc
            .perform(list(token).param("customer", alice).param("limit", "2"))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.data.items.length()").value(2))
            .andExpect(jsonPath("$.data.nextCursor").isNotEmpty())
            .andReturn();
    String cursor =
        this.json.readTree(first.getResponse().getContentAsString())
            .get("data").get("nextCursor").asString();

    this.mvc
        .perform(list(token).param("customer", alice).param("limit", "2").param("cursor", cursor))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.items.length()").value(1))
        .andExpect(jsonPath("$.data.nextCursor").doesNotExist());
  }

  @Test
  void anUnknownCursorIsRefused() throws Exception {
    this.mvc
        .perform(list(staff()).param("cursor", UUID.randomUUID().toString()))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.title").value("Unknown cursor"));
  }

  @Test
  void anUnknownStatusIsABadRequest() throws Exception {
    this.mvc
        .perform(list(staff()).param("status", "SLEEPING"))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.title").value("Bad Request"));
  }

  private MockHttpServletRequestBuilder list(String token) {
    return get(ADMIN).header(HttpHeaders.AUTHORIZATION, "Bearer " + token);
  }

  private String seed(Transaction transaction) {
    String id = this.transactions.save(transaction).getId();
    this.transactionIds.add(id);
    return id;
  }

  private String staff() throws Exception {
    String username = username();
    User user = User.register(username, this.passwordEncoder.encode(PIN), Role.STAFF);
    Account account = Account.open(username);
    user.assignAccount(account);
    this.accounts.save(account);
    this.users.saveAndFlush(user);
    return login(username, PIN);
  }

  private String register() throws Exception {
    String username = username();
    this.mvc
        .perform(
            post("/api/auth/register")
                .contentType(APPLICATION_JSON)
                .content(this.json.writeValueAsString(Map.of("username", username, "pin", PIN))))
        .andExpect(status().isCreated());
    return username;
  }

  private String login(String username, String pin) throws Exception {
    MvcResult result =
        this.mvc
            .perform(
                post("/api/auth/login")
                    .contentType(APPLICATION_JSON)
                    .content(this.json.writeValueAsString(Map.of("username", username, "pin", pin))))
            .andExpect(status().isOk())
            .andReturn();
    return this.json.readTree(result.getResponse().getContentAsString())
        .get("data").get("accessToken").asString();
  }

  private static BigDecimal money(String value) {
    return new BigDecimal(value);
  }

  private String address(String username) {
    return username + "@city";
  }

  private String username() {
    String username = "t" + UUID.randomUUID().toString().replace("-", "").substring(0, 12);
    this.usernames.add(username);
    return username;
  }
}
