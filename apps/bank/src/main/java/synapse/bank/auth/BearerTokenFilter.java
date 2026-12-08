package synapse.bank.auth;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.time.Instant;
import java.util.List;
import org.springframework.http.HttpHeaders;
import org.springframework.security.authentication.AnonymousAuthenticationToken;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContext;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.filter.OncePerRequestFilter;
import synapse.bank.user.User;
import synapse.bank.user.UserRepository;

public class BearerTokenFilter extends OncePerRequestFilter {

  private static final String SCHEME = "Bearer";

  private final UserRepository users;

  public BearerTokenFilter(UserRepository users) {
    this.users = users;
  }

  @Override
  protected void doFilterInternal(
      HttpServletRequest request,
      HttpServletResponse response,
      FilterChain filterChain
  ) throws ServletException, IOException {
    String token = token(request.getHeader(HttpHeaders.AUTHORIZATION));
    if (token != null && anonymous()) {
      this.users
          .findByToken(token)
          .filter(user -> user.getTokenExpiresAt().isAfter(Instant.now()))
          .ifPresent(
              user -> {
                SecurityContext context = SecurityContextHolder.createEmptyContext();
                context.setAuthentication(authentication(user));
                SecurityContextHolder.setContext(context);
              });
    }
    filterChain.doFilter(request, response);
  }

  public static String token(String authorization) {
    if (authorization == null) {
      return null;
    }
    String value = authorization.trim();
    if (value.length() <= SCHEME.length()
        || !value.regionMatches(true, 0, SCHEME, 0, SCHEME.length())
        || !Character.isWhitespace(value.charAt(SCHEME.length()))) {
      return null;
    }
    String token = value.substring(SCHEME.length()).trim();
    return token.isEmpty() ? null : token;
  }

  private static Authentication authentication(User user) {
    return UsernamePasswordAuthenticationToken.authenticated(
        user.getUsername(), null, List.of(new SimpleGrantedAuthority("ROLE_" + user.getRole().name())));
  }

  private static boolean anonymous() {
    Authentication current = SecurityContextHolder.getContext().getAuthentication();
    return current == null || current instanceof AnonymousAuthenticationToken;
  }
}
