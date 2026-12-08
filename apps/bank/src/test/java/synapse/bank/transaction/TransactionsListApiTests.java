package synapse.bank.transaction;

import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.math.BigDecimal;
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
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import synapse.bank.account.AccountRepository;
import synapse.bank.payment.SwitchClient;
import synapse.bank.user.UserRepository;
import tools.jackson.databind.json.JsonMapper;

@SpringBootTest
@AutoConfigureMockMvc
class TransactionsListApiTests {

  private static final String PIN = "12345";

  @Autowired MockMvc mvc;
  @Autowired JsonMapper json;
  @Autowired UserRepository users;
  @Autowired AccountRepository accounts;
  @Autowired TransactionRepository transactions;

  @MockitoBean SwitchClient switchClient;

  private final List<String> usernames = new ArrayList<>();
  private final List<String> transactionIds = new ArrayList<>();

  @AfterEach
  void removeCreatedRows() {
    this.transactionIds.forEach(
        id -> this.transactions.findById(id).ifPresent(this.transactions::delete));
    for (String username : this.usernames) {
      this.transactions.findAll().stream()
          .filter(
              row ->
                  row.getSva().equals(username + "@city")
                      || row.getRva().equals(username + "@city"))
          .forEach(this.transactions::delete);
      this.users.findByUsername(username).ifPresent(this.users::delete);
      this.accounts.findByVirtualAddress(username).ifPresent(this.accounts::delete);
    }
    this.transactionIds.clear();
    this.usernames.clear();
  }

  @Test
  void listsThePaymentsSentAndReceivedNewestFirst() throws Exception {
    String alice = username();
    String bob = username();
    String token = register(alice);

    String sent = seed(Transaction.outgoing(address(alice), address(bob), money("10.00")));
    String received = seed(Transaction.incoming(UUID.randomUUID().toString(), address(bob), address(alice), money("5.00")));

    this.mvc
        .perform(list(token))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.items.length()").value(2))
        .andExpect(jsonPath("$.data.nextCursor").doesNotExist())
        .andExpect(jsonPath("$.data.items[0].transactionId").value(received))
        .andExpect(jsonPath("$.data.items[0].incoming.status").value("CREDITED"))
        .andExpect(jsonPath("$.data.items[0].incoming.rva").value(address(alice)))
        .andExpect(jsonPath("$.data.items[1].transactionId").value(sent))
        .andExpect(jsonPath("$.data.items[1].outgoing.rva").value(address(bob)));
  }

  @Test
  void aRowIsNotListedTwiceForASameBankTransfer() throws Exception {
    String alice = username();
    String bob = username();
    String token = register(alice);

    seed(Transaction.outgoing(address(alice), address(bob), money("10.00")));
    seed(Transaction.incoming(UUID.randomUUID().toString(), address(alice), address(bob), money("10.00")));

    this.mvc
        .perform(list(token))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.items.length()").value(1))
        .andExpect(jsonPath("$.data.items[0].outgoing.sva").value(address(alice)));
  }

  @Test
  void theCursorWalksTheListWithoutRepeatingOrSkipping() throws Exception {
    String alice = username();
    String token = register(alice);
    for (int i = 0; i < 3; i++) {
      seed(Transaction.outgoing(address(alice), "bristy@ucb", money("1.00")));
      Thread.sleep(5);
    }

    MvcResult first =
        this.mvc
            .perform(list(token).param("limit", "2"))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.data.items.length()").value(2))
            .andExpect(jsonPath("$.data.nextCursor").isNotEmpty())
            .andReturn();
    String cursor = cursorOf(first);

    this.mvc
        .perform(list(token).param("limit", "2").param("cursor", cursor))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.items.length()").value(1))
        .andExpect(jsonPath("$.data.nextCursor").doesNotExist());
  }

  @Test
  void anUnknownCursorIsRefused() throws Exception {
    String token = register(username());

    this.mvc
        .perform(list(token).param("cursor", UUID.randomUUID().toString()))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.title").value("Unknown cursor"));
  }

  @Test
  void anotherCustomersRowsStayOutOfTheList() throws Exception {
    String alice = username();
    String bob = username();
    seed(Transaction.outgoing(address(bob), "bristy@ucb", money("10.00")));

    this.mvc
        .perform(list(register(alice)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.items.length()").value(0));
  }

  @Test
  void theListNeedsAToken() throws Exception {
    this.mvc.perform(get("/api/transactions")).andExpect(status().isUnauthorized());
  }

  private String seed(Transaction transaction) {
    String id = this.transactions.save(transaction).getId();
    this.transactionIds.add(id);
    return id;
  }

  private org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder list(
      String token) {
    return get("/api/transactions").header(HttpHeaders.AUTHORIZATION, "Bearer " + token);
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

  private String cursorOf(MvcResult result) throws Exception {
    return this.json
        .readTree(result.getResponse().getContentAsString())
        .get("data")
        .get("nextCursor")
        .asString();
  }
}
