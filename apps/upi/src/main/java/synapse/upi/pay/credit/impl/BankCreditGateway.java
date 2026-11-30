package synapse.upi.pay.credit.impl;

import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;
import synapse.upi.bank.BankHttpClient;
import synapse.upi.bank.BankOperationResponse;
import synapse.upi.ledger.Ledger;
import synapse.upi.pay.credit.interfaces.CreditGateway;
import synapse.upi.pay.credit.interfaces.CreditResult;

@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = "upi.credit.mock", havingValue = "false")
public class BankCreditGateway implements CreditGateway {

  private final BankHttpClient banks;

  @Override
  public CreditResult credit(Ledger entry) {
    BankOperationResponse response = this.banks.credit(entry);
    return switch (response.status()) {
      case "APPROVED" -> new CreditResult.Approved();
      case "DECLINED" -> new CreditResult.Declined(response.reasonCodeOr("UNKNOWN"));
      default ->
          throw new IllegalStateException(
              "Unexpected credit status " + response.status() + " for key " + entry.getId());
    };
  }
}
