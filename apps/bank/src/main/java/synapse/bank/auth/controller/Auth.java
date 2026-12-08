package synapse.bank.auth.controller;

import jakarta.validation.Valid;
import java.net.URI;
import lombok.RequiredArgsConstructor;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpHeaders;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import synapse.bank.auth.AuthService;
import synapse.bank.auth.BearerTokenFilter;
import synapse.bank.auth.dto.AuthResponse;
import synapse.bank.auth.dto.LoginRequest;
import synapse.bank.auth.dto.RegisterRequest;
import synapse.common.exception.UnauthorizedException;

@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
public class Auth {

  private static final URI CURRENT_USER = URI.create("/api/users/me");

  private final AuthService authService;

  @PostMapping("/register")
  public ResponseEntity<AuthResponse> register(
      @Valid
      @RequestBody
      RegisterRequest request
  ) {
    return ResponseEntity.created(CURRENT_USER)
        .cacheControl(CacheControl.noStore())
        .body(this.authService.register(request));
  }

  @PostMapping("/login")
  public ResponseEntity<AuthResponse> login(
      @Valid
      @RequestBody
      LoginRequest request
  ) {
    return ResponseEntity.ok()
        .cacheControl(CacheControl.noStore())
        .body(this.authService.login(request));
  }

  @PostMapping("/logout")
  public ResponseEntity<Void> logout(
      @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false)
      String authorization
  ) {
    String token = BearerTokenFilter.token(authorization);
    if (token == null) {
      throw new UnauthorizedException("Unauthorized", "A bearer token is required.");
    }
    this.authService.logout(token);
    return ResponseEntity.noContent().cacheControl(CacheControl.noStore()).build();
  }
}
