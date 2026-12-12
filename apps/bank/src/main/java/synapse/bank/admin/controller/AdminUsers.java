package synapse.bank.admin.controller;

import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import synapse.bank.account.AccountStatus;
import synapse.bank.admin.AdminUserService;
import synapse.bank.admin.dto.AdminUserPage;
import synapse.bank.admin.dto.AdminUserView;
import synapse.bank.admin.dto.ResetPinRequest;
import synapse.bank.admin.dto.UpdateUserRequest;

@RestController
@RequestMapping("/api/admin/users")
@RequiredArgsConstructor
@Tag(name = "admin")
public class AdminUsers {

  private final AdminUserService adminUserService;

  @GetMapping
  public ResponseEntity<AdminUserPage> list(
      @RequestParam(required = false)
      String q,

      @RequestParam(required = false)
      AccountStatus status,

      @RequestParam(required = false)
      Integer limit,

      @RequestParam(required = false)
      String cursor
  ) {
    return ResponseEntity.ok()
        .cacheControl(CacheControl.noStore())
        .body(this.adminUserService.list(q, status, limit, cursor));
  }

  @PatchMapping("/{id}")
  public ResponseEntity<AdminUserView> update(
      @PathVariable
      String id,

      @Valid
      @RequestBody
      UpdateUserRequest request,

      Authentication authentication
  ) {
    return ResponseEntity.ok()
        .cacheControl(CacheControl.noStore())
        .body(this.adminUserService.update(id, request, authentication));
  }

  @PostMapping("/{id}/pin-reset")
  public ResponseEntity<AdminUserView> resetPin(
      @PathVariable
      String id,

      @Valid
      @RequestBody
      ResetPinRequest request
  ) {
    return ResponseEntity.ok()
        .cacheControl(CacheControl.noStore())
        .body(this.adminUserService.resetPin(id, request.pin()));
  }
}
