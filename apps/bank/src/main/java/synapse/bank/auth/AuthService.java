package synapse.bank.auth;

import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.AuthenticationException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import synapse.bank.account.Account;
import synapse.bank.account.AccountRepository;
import synapse.bank.auth.dto.AuthResponse;
import synapse.bank.auth.dto.LoginRequest;
import synapse.bank.auth.dto.RegisterRequest;
import synapse.bank.user.User;
import synapse.bank.user.UserRepository;
import synapse.bank.user.UserService;
import synapse.common.exception.ConflictException;
import synapse.common.exception.NotFoundException;
import synapse.common.exception.UnauthorizedException;

@Service
@RequiredArgsConstructor
public class AuthService {

  private static final String TOKEN_TYPE = "Bearer";

  private final UserRepository users;
  private final AccountRepository accounts;
  private final PasswordEncoder passwordEncoder;
  private final AuthenticationManager authenticationManager;
  private final UserService userService;

  @Value("${bank.auth.token-ttl:PT12H}")
  private Duration tokenTtl;

  @Transactional
  public AuthResponse register(RegisterRequest request) {
    String username = request.username();
    if (this.users.existsByUsername(username)) {
      throw taken(username);
    }
    User user = User.register(username, this.passwordEncoder.encode(request.pin()));
    Account account = Account.open(username);
    user.assignAccount(account);
    try {
      this.accounts.save(account);
      this.users.saveAndFlush(user);
    } catch (DataIntegrityViolationException ex) {
      throw taken(username);
    }
    return session(username);
  }

  public AuthResponse login(LoginRequest request) {
    String username = request.username().trim();
    try {
      this.authenticationManager.authenticate(
          UsernamePasswordAuthenticationToken.unauthenticated(username, request.pin()));
    } catch (AuthenticationException ex) {
      throw new UnauthorizedException("Unauthorized", "The username or pin is incorrect.");
    }
    return session(username);
  }

  @Transactional
  public void logout(String token) {
    this.users.findByToken(token).ifPresent(User::endSession);
  }

  private AuthResponse session(String username) {
    User user = find(username);
    Instant expiresAt = Instant.now().plus(this.tokenTtl);
    user.startSession(UUID.randomUUID().toString(), expiresAt);
    this.users.save(user);
    return new AuthResponse(
        user.getToken(), TOKEN_TYPE, expiresAt, this.userService.view(username));
  }

  private User find(String username) {
    return this.users
        .findByUsername(username)
        .orElseThrow(
            () -> new NotFoundException("User not found", "No user exists with username " + username));
  }

  private static ConflictException taken(String username) {
    return new ConflictException(
        "Username unavailable", "The username " + username + " is already taken.");
  }
}
