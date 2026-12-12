package synapse.bank.admin.controller;

import io.swagger.v3.oas.annotations.tags.Tag;
import java.time.Instant;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import synapse.bank.admin.AdminTransactionService;
import synapse.bank.transaction.TransactionStatus;
import synapse.bank.transaction.dto.TransactionPage;

@RestController
@RequestMapping("/api/admin/transactions")
@RequiredArgsConstructor
@Tag(name = "admin")
public class AdminTransactions {

  private final AdminTransactionService adminTransactionService;

  @GetMapping
  public ResponseEntity<TransactionPage> list(
      @RequestParam(required = false)
      String customer,

      @RequestParam(required = false)
      TransactionStatus status,

      @RequestParam(required = false)
      @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME)
      Instant from,

      @RequestParam(required = false)
      @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME)
      Instant to,

      @RequestParam(required = false)
      Integer limit,

      @RequestParam(required = false)
      String cursor
  ) {
    return ResponseEntity.ok()
        .cacheControl(CacheControl.noStore())
        .body(this.adminTransactionService.list(customer, status, from, to, limit, cursor));
  }
}
