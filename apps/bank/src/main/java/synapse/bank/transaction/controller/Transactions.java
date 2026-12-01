package synapse.bank.transaction.controller;

import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import synapse.bank.transaction.TransactionService;
import synapse.bank.transaction.dto.TransactionView;

@RestController
@RequestMapping("/api/transactions")
@RequiredArgsConstructor
public class Transactions {

  private final TransactionService transactionService;

  @GetMapping("/{idempotencyKey}")
  public TransactionView transaction(
      @PathVariable
      String idempotencyKey
  ) {
    return this.transactionService.view(idempotencyKey);
  }
}
