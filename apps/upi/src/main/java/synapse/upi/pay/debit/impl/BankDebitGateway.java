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

  /**
   * The sender's bank has not stored this reference yet: it is still finishing the publish that
   * minted it. Transient by definition, so it is thrown for {@code @RetryQueue} to try again.
   */
  private static final String UNKNOWN_REFERENCE = "UNKNOWN_TRANSACTION";

  private final BankHttpClient banks;

  @Override
  public DebitResult debit(Ledger entry) {
    BankOperationResponse response = this.banks.debit(entry);
    return switch (response.status()) {
      case "APPROVED" -> new DebitResult.Approved();
      case "DECLINED" -> decline(entry, response.reasonCodeOr("UNKNOWN"));
      default ->
          throw new IllegalStateException(
              "Unexpected debit status " + response.status() + " for key " + entry.getId());
    };
  }

  private static DebitResult decline(Ledger entry, String reasonCode) {
    if (UNKNOWN_REFERENCE.equals(reasonCode)) {
      throw new IllegalStateException(
          "Sender bank does not know key " + entry.getId() + " yet");
    }
    return new DebitResult.Declined(reasonCode);
  }
}
