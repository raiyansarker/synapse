package synapse.bank.payment;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.content;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.method;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withServerError;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

import java.math.BigDecimal;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;
import synapse.common.exception.ServiceUnavailableException;

class SwitchClientTest {

  private static final String SWITCH = "http://switch:8080";

  private MockRestServiceServer server;
  private SwitchClient client;

  @BeforeEach
  void setUp() {
    RestClient.Builder builder = RestClient.builder();
    this.server = MockRestServiceServer.bindTo(builder).build();
    this.client = new SwitchClient(builder, SWITCH);
  }

  @Test
  void publishesThePaymentAndReturnsTheReferenceTheSwitchMinted() {
    this.server
        .expect(requestTo(SWITCH + "/api/pay"))
        .andExpect(method(HttpMethod.POST))
        .andExpect(
            content()
                .json(
                    """
                    {"sva":"raiyan@city","amount":250.00,"rva":"bristy@ucb"}
                    """,
                    true))
        .andRespond(
            withSuccess(
                """
                {"success":true,"data":{"idempotencyKey":"minted-by-the-switch"}}
                """,
                MediaType.APPLICATION_JSON));

    String reference = this.client.publish("raiyan@city", "bristy@ucb", new BigDecimal("250.00"));

    assertEquals("minted-by-the-switch", reference);
    this.server.verify();
  }

  @Test
  void answers503WhenTheSwitchFails() {
    this.server.expect(requestTo(SWITCH + "/api/pay")).andRespond(withServerError());

    assertThrows(
        ServiceUnavailableException.class,
        () -> this.client.publish("raiyan@city", "bristy@ucb", new BigDecimal("1.00")));
  }

  @Test
  void answers503WhenTheSwitchMintsNothing() {
    this.server
        .expect(requestTo(SWITCH + "/api/pay"))
        .andRespond(
            withSuccess(
                """
                {"success":false,"data":null}
                """,
                MediaType.APPLICATION_JSON));

    assertThrows(
        ServiceUnavailableException.class,
        () -> this.client.publish("raiyan@city", "bristy@ucb", new BigDecimal("1.00")));
  }
}
