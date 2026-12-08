package synapse.bank.transaction.controller;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import synapse.bank.payment.PaymentService;
import synapse.bank.payment.dto.SendRequest;
import synapse.bank.transaction.TransactionService;
import synapse.bank.transaction.dto.TransactionView;

@RestController
@RequestMapping("/api/transactions")
@RequiredArgsConstructor
public class Transactions {

  private final TransactionService transactionService;
  private final PaymentService paymentService;

  @PostMapping
  public ResponseEntity<TransactionView> send(
      @Valid
      @RequestBody
      SendRequest request,

      @RequestHeader(value = "Idempotency-Key", required = false)
      String idempotencyKey,

      Authentication authentication
  ) {
    PaymentService.SentPayment sent =
        this.paymentService.send(authentication.getName(), idempotencyKey, request);
    return ResponseEntity.status(sent.created() ? HttpStatus.ACCEPTED : HttpStatus.OK)
        .cacheControl(CacheControl.noStore())
        .body(sent.view());
  }

  @GetMapping("/{idempotencyKey}")
  public TransactionView transaction(
      @PathVariable
      String idempotencyKey,

      Authentication authentication
  ) {
    return this.transactionService.view(idempotencyKey, authentication);
  }
}
