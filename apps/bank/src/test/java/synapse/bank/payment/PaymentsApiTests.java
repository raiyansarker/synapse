package synapse.bank.payment;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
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
import synapse.bank.transaction.TransactionDirection;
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
  private final List<String> keys = new ArrayList<>();

  @AfterEach
  void removeCreatedRows() {
    for (String key : this.keys) {
      this.transactions
          .findByIdempotencyKeyAndDirection(key, TransactionDirection.OUTGOING)
          .ifPresent(this.transactions::delete);
    }
    for (String username : this.usernames) {
      this.users.findByUsername(username).ifPresent(this.users::delete);
      this.accounts.findByVirtualAddress(username).ifPresent(this.accounts::delete);
    }
    this.keys.clear();
    this.usernames.clear();
  }

  @Test
  void sendAnswers202WithAPendingPayment() throws Exception {
    String payer = username();
    String token = register(payer);
    String key = key();

    this.mvc
        .perform(send(token, key, PAYEE, "250.00"))
        .andExpect(status().isAccepted())
        .andExpect(jsonPath("$.data.idempotencyKey").value(key))
        .andExpect(jsonPath("$.data.outgoing.sva").value(payer + "@city"))
        .andExpect(jsonPath("$.data.outgoing.rva").value(PAYEE))
        .andExpect(jsonPath("$.data.outgoing.amount").value(250.00))
        .andExpect(jsonPath("$.data.outgoing.status").value("PENDING"))
        .andExpect(jsonPath("$.data.incoming").doesNotExist());

    verify(this.switchClient)
        .publish(eq(key), eq(payer + "@city"), eq(PAYEE), eq(new BigDecimal("250.00")));
  }

  @Test
  void theSameKeyASecondTimeAnswers200WithoutANewPayment() throws Exception {
    String payer = username();
    String token = register(payer);
    String key = key();

    this.mvc.perform(send(token, key, PAYEE, "250.00")).andExpect(status().isAccepted());
    this.mvc
        .perform(send(token, key, PAYEE, "250.00"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.outgoing.status").value("PENDING"));

    verify(this.switchClient, times(2)).publish(any(), any(), any(), any());
    this.mvc
        .perform(get("/api/transactions/" + key).header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.outgoing.amount").value(250.00));
  }

  @Test
  void theSameKeyForAnotherAmountIsAConflict() throws Exception {
    String payer = username();
    String token = register(payer);
    String key = key();

    this.mvc.perform(send(token, key, PAYEE, "250.00")).andExpect(status().isAccepted());
    this.mvc
        .perform(send(token, key, PAYEE, "999.00"))
        .andExpect(status().isConflict())
        .andExpect(jsonPath("$.error.title").value("Idempotency key reused"));
  }

  @Test
  void sendNeedsAnIdempotencyKey() throws Exception {
    String token = register(username());

    this.mvc
        .perform(
            post("/api/transactions")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                .contentType(APPLICATION_JSON)
                .content(body(PAYEE, "10.00")))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.title").value("Missing Idempotency-Key"));
  }

  @Test
  void sendRejectsYourOwnAddress() throws Exception {
    String payer = username();
    String token = register(payer);

    this.mvc
        .perform(send(token, key(), payer + "@city", "10.00"))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.detail").value("You cannot pay your own address."));
  }

  @Test
  void sendRejectsSomethingThatIsNotAnAddress() throws Exception {
    String token = register(username());

    this.mvc
        .perform(send(token, key(), "not-an-address", "10.00"))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.reasons[0].field").value("to"));
  }

  @Test
  void sendAnswers503WhenTheSwitchIsDownAndKeepsThePayment() throws Exception {
    String payer = username();
    String token = register(payer);
    String key = key();
    doThrow(new ServiceUnavailableException("Switch unavailable", "Switch is down."))
        .when(this.switchClient)
        .publish(any(), any(), any(), any());

    this.mvc
        .perform(send(token, key, PAYEE, "250.00"))
        .andExpect(status().isServiceUnavailable())
        .andExpect(jsonPath("$.error.title").value("Switch unavailable"));

    this.mvc
        .perform(get("/api/transactions/" + key).header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.outgoing.status").value("PENDING"));
  }

  @Test
  void aBouncedDebitShowsUpAsDeclined() throws Exception {
    String payer = username();
    String token = register(payer);
    String key = key();
    this.mvc.perform(send(token, key, PAYEE, "250.00")).andExpect(status().isAccepted());

    this.mvc
        .perform(
            post("/api/upi/debit")
                .header("Idempotency-Key", key)
                .header("X-Request-Id", "debit-" + key))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.status").value("DECLINED"))
        .andExpect(jsonPath("$.data.reasonCode").value("INSUFFICIENT_FUNDS"));

    this.mvc
        .perform(get("/api/transactions/" + key).header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.outgoing.status").value("DECLINED"));
  }

  @Test
  void anotherCustomerCannotReadThePayment() throws Exception {
    String token = register(username());
    String key = key();
    this.mvc.perform(send(token, key, PAYEE, "250.00")).andExpect(status().isAccepted());
    String strangerToken = register(username());

    this.mvc
        .perform(
            get("/api/transactions/" + key)
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + strangerToken))
        .andExpect(status().isForbidden());
  }

  private String username() {
    String username = "t" + UUID.randomUUID().toString().replace("-", "").substring(0, 12);
    this.usernames.add(username);
    return username;
  }

  private String key() {
    String key = UUID.randomUUID().toString();
    this.keys.add(key);
    return key;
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

  private org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder send(
      String token, String key, String to, String amount
  ) {
    return post("/api/transactions")
        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
        .header("Idempotency-Key", key)
        .contentType(APPLICATION_JSON)
        .content(body(to, amount));
  }

  private String body(String to, String amount) {
    return "{\"to\":\"" + to + "\",\"amount\":" + amount + "}";
  }

  private JsonNode body(MvcResult result) throws Exception {
    return this.json.readTree(result.getResponse().getContentAsString());
  }
}
