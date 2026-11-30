package synapse.upi.pay.reversal.impl;

import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;
import synapse.upi.bank.BankHttpClient;
import synapse.upi.bank.BankOperationResponse;
import synapse.upi.ledger.Ledger;
import synapse.upi.pay.reversal.interfaces.ReversalGateway;
import synapse.upi.pay.reversal.interfaces.ReversalResult;

@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = "upi.reversal.mock", havingValue = "false")
public class BankReversalGateway implements ReversalGateway {

  private final BankHttpClient banks;

  @Override
  public ReversalResult reverse(Ledger entry) {
    BankOperationResponse response = this.banks.reversal(entry);
    return switch (response.status()) {
      case "REVERSED" -> new ReversalResult.Reversed();
      case "FAILED" -> new ReversalResult.Failed(response.reasonCodeOr("UNKNOWN"));
      default ->
          throw new IllegalStateException(
              "Unexpected reversal status " + response.status() + " for key " + entry.getId());
    };
  }
}
