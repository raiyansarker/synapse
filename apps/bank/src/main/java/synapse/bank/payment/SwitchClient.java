package synapse.bank.payment;

import java.math.BigDecimal;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import synapse.common.exception.ServiceUnavailableException;

@Slf4j
@Component
public class SwitchClient {

  private static final String IDEMPOTENCY_KEY = "Idempotency-Key";
  private static final String PAY_PATH = "/api/pay";

  private final RestClient restClient;

  @Autowired
  public SwitchClient(@Value("${upi.base-url}") String baseUrl) {
    this(RestClient.builder(), baseUrl);
  }

  SwitchClient(RestClient.Builder builder, String baseUrl) {
    this.restClient = builder.baseUrl(baseUrl).build();
  }

  public void publish(String idempotencyKey, String sva, String rva, BigDecimal amount) {
    try {
      this.restClient
          .post()
          .uri(PAY_PATH)
          .header(IDEMPOTENCY_KEY, idempotencyKey)
          .contentType(MediaType.APPLICATION_JSON)
          .body(new SwitchPayment(sva, amount, rva))
          .retrieve()
          .toBodilessEntity();
    } catch (RestClientException ex) {
      log.warn("Publish failed key={} reason={}", idempotencyKey, ex.getMessage());
      throw new ServiceUnavailableException(
          "Switch unavailable",
          "The payment switch did not accept the payment. Retry with the same Idempotency-Key.");
    }
  }

  private record SwitchPayment(String sva, BigDecimal amount, String rva) {}
}
