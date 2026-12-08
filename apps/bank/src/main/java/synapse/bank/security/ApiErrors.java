package synapse.bank.security;

import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.web.access.AccessDeniedHandler;
import org.springframework.security.web.AuthenticationEntryPoint;
import org.springframework.stereotype.Component;
import synapse.common.api.ApiError;
import synapse.common.api.ApiMetaFactory;
import synapse.common.api.ApiResponse;
import tools.jackson.databind.json.JsonMapper;

@Component
@RequiredArgsConstructor
public class ApiErrors {

  private static final String CHALLENGE = "Bearer realm=\"synapse\"";

  private final ApiMetaFactory metaFactory;
  private final JsonMapper jsonMapper;

  public AuthenticationEntryPoint unauthorized(String detail) {
    return (request, response, exception) ->
        write(response, HttpStatus.UNAUTHORIZED, "Unauthorized", detail);
  }

  public AccessDeniedHandler forbidden(String detail) {
    return (request, response, exception) ->
        write(response, HttpStatus.FORBIDDEN, "Forbidden", detail);
  }

  private void write(
      HttpServletResponse response,
      HttpStatus status,
      String title,
      String detail
  ) throws IOException {
    response.setStatus(status.value());
    response.setHeader(HttpHeaders.CACHE_CONTROL, "no-store");
    response.setContentType(MediaType.APPLICATION_JSON_VALUE);
    if (status == HttpStatus.UNAUTHORIZED) {
      response.setHeader(HttpHeaders.WWW_AUTHENTICATE, CHALLENGE);
    }
    this.jsonMapper.writeValue(
        response.getWriter(),
        ApiResponse.fail(
            ApiError.builder().title(title).detail(detail).build(), this.metaFactory.current()));
  }
}
