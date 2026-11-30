package synapse.upi.pay.ack.impl;

import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;
import synapse.upi.bank.BankHttpClient;
import synapse.upi.bank.BankOperationResponse;
import synapse.upi.ledger.Ledger;
import synapse.upi.pay.ack.interfaces.AckGateway;
import synapse.upi.pay.ack.interfaces.AckResult;

@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = "upi.ack.mock", havingValue = "false")
public class BankAckGateway implements AckGateway {

  private final BankHttpClient banks;

  @Override
  public AckResult acknowledge(Ledger entry) {
    BankOperationResponse response = this.banks.ack(entry);
    return switch (response.status()) {
      case "NOTIFIED" -> new AckResult.Succeeded();
      case "FAILED" -> new AckResult.Failed(response.reasonCodeOr("UNKNOWN"));
      default ->
          throw new IllegalStateException(
              "Unexpected ack status " + response.status() + " for key " + entry.getId());
    };
  }
}
