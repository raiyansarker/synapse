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
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import synapse.bank.payment.PaymentService;
import synapse.bank.payment.dto.SendRequest;
import synapse.bank.transaction.TransactionService;
import synapse.bank.transaction.dto.TransactionPage;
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

      Authentication authentication
  ) {
    return ResponseEntity.status(HttpStatus.ACCEPTED)
        .cacheControl(CacheControl.noStore())
        .body(this.paymentService.send(authentication.getName(), request));
  }

  @GetMapping
  public TransactionPage list(
      @RequestParam(required = false)
      Integer limit,

      @RequestParam(required = false)
      String cursor,

      Authentication authentication
  ) {
    return this.transactionService.list(authentication.getName(), limit, cursor);
  }

  @GetMapping("/{transactionId}")
  public TransactionView transaction(
      @PathVariable
      String transactionId,

      Authentication authentication
  ) {
    return this.transactionService.view(transactionId, authentication);
  }
}
