package synapse.bank.payment;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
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
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpHeaders;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import synapse.bank.account.AccountRepository;
import synapse.bank.transaction.Transaction;
import synapse.bank.transaction.TransactionRepository;
import synapse.bank.user.UserRepository;
import synapse.common.exception.ServiceUnavailableException;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

@SpringBootTest
@AutoConfigureMockMvc
class PaymentsApiTests {

  private static final String PIN = "12345";
  private static final String PAYEE = "bristy@ucb";

  @Autowired MockMvc mvc;
  @Autowired JsonMapper json;
  @Autowired UserRepository users;
  @Autowired AccountRepository accounts;
  @Autowired TransactionRepository transactions;

  @MockitoBean SwitchClient switchClient;

  private final List<String> usernames = new ArrayList<>();
  private final List<String> transactionIds = new ArrayList<>();

  /** The reference the switch mints for this test's payment. */
  private String reference;

  @BeforeEach
  void mintAReference() {
    this.reference = UUID.randomUUID().toString();
    when(this.switchClient.publish(any(), any(), any())).thenReturn(this.reference);
  }

  @AfterEach
  void removeCreatedRows() {
    for (String id : this.transactionIds) {
      this.transactions.findById(id).ifPresent(this.transactions::delete);
    }
    this.transactions.findAll().stream()
        .filter(
            transaction ->
                this.usernames.stream()
                    .anyMatch(
                        username ->
                            transaction.getSva().equals(username + "@city")
                                || transaction.getRva().equals(username + "@city")))
        .forEach(this.transactions::delete);
    for (String username : this.usernames) {
      this.users.findByUsername(username).ifPresent(this.users::delete);
      this.accounts.findByVirtualAddress(username).ifPresent(this.accounts::delete);
    }
    this.transactionIds.clear();
    this.usernames.clear();
  }

  @Test
  void sendAnswers202WithAPendingPaymentUnderTheBanksOwnId() throws Exception {
    String payer = username();
    String token = register(payer);

    MvcResult result =
        this.mvc
            .perform(send(token, PAYEE, "250.00"))
            .andExpect(status().isAccepted())
            .andExpect(jsonPath("$.data.transactionId").isNotEmpty())
            .andExpect(jsonPath("$.data.outgoing.sva").value(payer + "@city"))
            .andExpect(jsonPath("$.data.outgoing.rva").value(PAYEE))
            .andExpect(jsonPath("$.data.outgoing.amount").value(250.00))
            .andExpect(jsonPath("$.data.outgoing.status").value("PENDING"))
            .andExpect(jsonPath("$.data.incoming").doesNotExist())
            .andReturn();
    this.transactionIds.add(idOf(result));

    verify(this.switchClient)
        .publish(eq(payer + "@city"), eq(PAYEE), eq(new BigDecimal("250.00")));
  }

  @Test
  void theReferenceMintedByTheSwitchIsStoredOnThePayment() throws Exception {
    String token = register(username());

    MvcResult result =
        this.mvc
            .perform(send(token, PAYEE, "250.00"))
            .andExpect(status().isAccepted())
            .andReturn();
    String id = idOf(result);
    this.transactionIds.add(id);

    Transaction stored = this.transactions.findById(id).orElseThrow();
    assertEquals(this.reference, stored.getIdempotencyKey());
    assertEquals("PENDING", stored.getStatus().name());
  }

  @Test
  void theStatusIsReadableByTransactionId() throws Exception {
    String token = register(username());
    MvcResult result =
        this.mvc
            .perform(send(token, PAYEE, "250.00"))
            .andExpect(status().isAccepted())
            .andReturn();
    String id = idOf(result);
    this.transactionIds.add(id);

    this.mvc
        .perform(get("/api/transactions/" + id).header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.transactionId").value(id))
        .andExpect(jsonPath("$.data.outgoing.amount").value(250.00));
  }

  @Test
  void aWrongPinSendsNothing() throws Exception {
    String payer = username();
    String token = register(payer);

    this.mvc
        .perform(send(token, PAYEE, "250.00", "99999"))
        .andExpect(status().isUnauthorized())
        .andExpect(jsonPath("$.error.detail").value("The pin is incorrect."));
  }

  @Test
  void sendNeedsAPin() throws Exception {
    String token = register(username());

    this.mvc
        .perform(
            post("/api/transactions")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                .contentType(APPLICATION_JSON)
                .content("{\"to\":\"" + PAYEE + "\",\"amount\":10.00}"))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.reasons[0].field").value("pin"));
  }

  @Test
  void sendRejectsYourOwnAddress() throws Exception {
    String payer = username();
    String token = register(payer);

    this.mvc
        .perform(send(token, payer + "@city", "10.00"))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.detail").value("You cannot pay your own address."));
  }

  @Test
  void sendRejectsSomethingThatIsNotAnAddress() throws Exception {
    String token = register(username());

    this.mvc
        .perform(send(token, "not-an-address", "10.00"))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.reasons[0].field").value("to"));
  }

  @Test
  void sendAnswers503WhenTheSwitchIsDownAndKeepsThePayment() throws Exception {
    String payer = username();
    String token = register(payer);
    doThrow(new ServiceUnavailableException("Switch unavailable", "Switch is down."))
        .when(this.switchClient)
        .publish(any(), any(), any());

    this.mvc
        .perform(send(token, PAYEE, "250.00"))
        .andExpect(status().isServiceUnavailable())
        .andExpect(jsonPath("$.error.title").value("Switch unavailable"));

    Transaction stored =
        this.transactions.findAll().stream()
            .filter(transaction -> transaction.getSva().equals(payer + "@city"))
            .findFirst()
            .orElseThrow();
    this.transactionIds.add(stored.getId());
    assertEquals("PENDING", stored.getStatus().name());
    assertNull(stored.getIdempotencyKey());
  }

  @Test
  void aBouncedDebitShowsUpAsDeclined() throws Exception {
    String token = register(username());
    MvcResult result =
        this.mvc.perform(send(token, PAYEE, "250.00")).andExpect(status().isAccepted()).andReturn();
    String id = idOf(result);
    this.transactionIds.add(id);

    this.mvc
        .perform(
            post("/api/upi/debit")
                .header("Idempotency-Key", this.reference)
                .header("X-Request-Id", "debit-" + id))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.status").value("DECLINED"))
        .andExpect(jsonPath("$.data.reasonCode").value("INSUFFICIENT_FUNDS"));

    this.mvc
        .perform(get("/api/transactions/" + id).header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.outgoing.status").value("DECLINED"));
  }

  @Test
  void anotherCustomerCannotReadThePayment() throws Exception {
    String token = register(username());
    MvcResult result =
        this.mvc.perform(send(token, PAYEE, "250.00")).andExpect(status().isAccepted()).andReturn();
    String id = idOf(result);
    this.transactionIds.add(id);
    String strangerToken = register(username());

    this.mvc
        .perform(
            get("/api/transactions/" + id)
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + strangerToken))
        .andExpect(status().isForbidden());
  }

  @Test
  void sendNeedsAToken() throws Exception {
    this.mvc
        .perform(
            post("/api/transactions")
                .contentType(APPLICATION_JSON)
                .content(body(PAYEE, "10.00", PIN)))
        .andExpect(status().isUnauthorized());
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
    return body(result).get("data").get("accessToken").asString();
  }

  private MockHttpServletRequestBuilder send(String token, String to, String amount) {
    return send(token, to, amount, PIN);
  }

  private MockHttpServletRequestBuilder send(
      String token, String to, String amount, String pin) {
    return post("/api/transactions")
        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
        .contentType(APPLICATION_JSON)
        .content(body(to, amount, pin));
  }

  private String body(String to, String amount, String pin) {
    return "{\"to\":\"" + to + "\",\"amount\":" + amount + ",\"pin\":\"" + pin + "\"}";
  }

  private String idOf(MvcResult result) throws Exception {
    return body(result).get("data").get("transactionId").asString();
  }

  private JsonNode body(MvcResult result) throws Exception {
    return this.json.readTree(result.getResponse().getContentAsString());
  }
}
