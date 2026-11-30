package synapse.upi.pay.debit.impl;

import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;
import synapse.upi.bank.BankHttpClient;
import synapse.upi.bank.BankOperationResponse;
import synapse.upi.ledger.Ledger;
import synapse.upi.pay.debit.interfaces.DebitGateway;
import synapse.upi.pay.debit.interfaces.DebitResult;

@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = "upi.debit.mock", havingValue = "false")
public class BankDebitGateway implements DebitGateway {

  private final BankHttpClient banks;

  @Override
  public DebitResult debit(Ledger entry) {
    BankOperationResponse response = this.banks.debit(entry);
    return switch (response.status()) {
      case "APPROVED" -> new DebitResult.Approved();
      case "DECLINED" -> new DebitResult.Declined(response.reasonCodeOr("UNKNOWN"));
      default ->
          throw new IllegalStateException(
              "Unexpected debit status " + response.status() + " for key " + entry.getId());
    };
  }
}
