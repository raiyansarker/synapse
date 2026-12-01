package synapse.bank.upi;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import synapse.bank.upi.dto.CreditRequest;
import synapse.bank.upi.dto.OperationResponse;

@RestController
@RequestMapping("/api/upi")
@RequiredArgsConstructor
public class UpiController {

  private final UpiTransactionService upiTransactions;

  @PostMapping("/debit")
  public OperationResponse debit(
      @RequestHeader("Idempotency-Key")
      String idempotencyKey
  ) {
    return this.upiTransactions.debit(idempotencyKey);
  }

  @PostMapping("/credit")
  public OperationResponse credit(
      @Valid
      @RequestBody
      CreditRequest request,

      @RequestHeader("Idempotency-Key")
      String idempotencyKey
  ) {
    return this.upiTransactions.credit(idempotencyKey, request);
  }

  @PostMapping("/reversal")
  public OperationResponse reversal(
      @RequestHeader("Idempotency-Key")
      String idempotencyKey
  ) {
    return this.upiTransactions.reversal(idempotencyKey);
  }

  @PostMapping("/ack")
  public OperationResponse ack(
      @RequestHeader("Idempotency-Key")
      String idempotencyKey
  ) {
    return this.upiTransactions.ack(idempotencyKey);
  }
}
