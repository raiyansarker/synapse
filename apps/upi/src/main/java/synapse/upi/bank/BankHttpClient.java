package synapse.upi.bank;

import java.net.URI;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import synapse.common.VirtualAddress;
import synapse.upi.ledger.Ledger;

@Slf4j
@Component
@RequiredArgsConstructor
public class BankHttpClient {

  private static final String IDEMPOTENCY_KEY = "Idempotency-Key";
  private static final String DEBIT_PATH = "/api/upi/debit";
  private static final String CREDIT_PATH = "/api/upi/credit";
  private static final String REVERSAL_PATH = "/api/upi/reversal";
  private static final String ACK_PATH = "/api/upi/ack";

  private final BankService banks;
  private final RestClient restClient;

  public BankOperationResponse debit(Ledger entry) {
    return this.post(this.senderBank(entry), DEBIT_PATH, entry, null);
  }

  public BankOperationResponse credit(Ledger entry) {
    return this.post(
        this.receiverBank(entry),
        CREDIT_PATH,
        entry,
        new BankCreditRequest(entry.getSva(), entry.getRva(), entry.getAmount()));
  }

  public BankOperationResponse reversal(Ledger entry) {
    return this.post(this.senderBank(entry), REVERSAL_PATH, entry, null);
  }

  public BankOperationResponse ack(Ledger entry) {
    return this.post(this.senderBank(entry), ACK_PATH, entry, null);
  }

  private BankOperationResponse post(Bank bank, String path, Ledger entry, Object body) {
    try {
      RestClient.RequestBodySpec spec =
          this.restClient.post()
              .uri(URI.create(bank.getBaseUrl()).resolve(path))
              .header(IDEMPOTENCY_KEY, entry.getId());

      BankEnvelope envelope =
          body == null
              ? spec.retrieve().body(BankEnvelope.class)
              : spec.contentType(MediaType.APPLICATION_JSON)
                  .body(body)
                  .retrieve()
                  .body(BankEnvelope.class);
      if (envelope == null || !envelope.success() || envelope.data() == null) {
        throw new RuntimeException(
            "Unreadable response from bank " + bank.getIdentifier()
                + " for " + path + " key " + entry.getId());
      }
      return envelope.data();
    } catch (RestClientException ex) {
      log.warn("Bank call failed bank={} path={} key={} reason={}",
          bank.getIdentifier(), path, entry.getId(), ex.getMessage());
      throw new RuntimeException(
          "Bank " + bank.getIdentifier() + " failed for key " + entry.getId(), ex);
    }
  }

  private Bank senderBank(Ledger entry) {
    return this.banks.requireEnabled(VirtualAddress.parse(entry.getSva()).bankIdentifier());
  }

  private Bank receiverBank(Ledger entry) {
    return this.banks.requireEnabled(VirtualAddress.parse(entry.getRva()).bankIdentifier());
  }
}
