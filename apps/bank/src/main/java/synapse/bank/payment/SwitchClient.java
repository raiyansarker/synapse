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

  private static final String PAY_PATH = "/api/pay";

  private final RestClient restClient;

  @Autowired
  public SwitchClient(@Value("${upi.base-url}") String baseUrl) {
    this(RestClient.builder(), baseUrl);
  }

  SwitchClient(RestClient.Builder builder, String baseUrl) {
    this.restClient = builder.baseUrl(baseUrl).build();
  }

  /**
   * Hands the payment to the switch, which mints the reference that identifies it from then on.
   *
   * @return the reference the switch minted, to be stored against the bank's own transaction
   */
  public String publish(String sva, String rva, BigDecimal amount) {
    SwitchEnvelope envelope;
    try {
      envelope =
          this.restClient
              .post()
              .uri(PAY_PATH)
              .contentType(MediaType.APPLICATION_JSON)
              .body(new SwitchPayment(sva, amount, rva))
              .retrieve()
              .body(SwitchEnvelope.class);
    } catch (RestClientException ex) {
      log.warn("Publish failed sva={} rva={} reason={}", sva, rva, ex.getMessage());
      throw unavailable();
    }
    if (envelope == null || !envelope.success() || envelope.data() == null) {
      log.warn("Publish rejected sva={} rva={}", sva, rva);
      throw unavailable();
    }
    String reference = envelope.data().idempotencyKey();
    if (reference == null || reference.isBlank()) {
      log.warn("Publish answered without a reference sva={} rva={}", sva, rva);
      throw unavailable();
    }
    return reference;
  }

  private static ServiceUnavailableException unavailable() {
    return new ServiceUnavailableException(
        "Switch unavailable",
        "The payment switch did not accept the payment. It is recorded as pending, so check its"
            + " status before sending it again.");
  }

  private record SwitchPayment(String sva, BigDecimal amount, String rva) {}

  private record AcceptPayResponse(String idempotencyKey) {}

  private record SwitchEnvelope(boolean success, AcceptPayResponse data) {}
}
