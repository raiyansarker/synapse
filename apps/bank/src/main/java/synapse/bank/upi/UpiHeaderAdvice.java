package synapse.bank.upi;

import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.MissingRequestHeaderException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import synapse.common.api.ApiError;
import synapse.common.api.ApiMetaFactory;
import synapse.common.api.ApiResponse;

@RestControllerAdvice
@RequiredArgsConstructor
public class UpiHeaderAdvice {

  private final ApiMetaFactory metaFactory;

  @ExceptionHandler(MissingRequestHeaderException.class)
  public ResponseEntity<ApiResponse<Void>> handle(MissingRequestHeaderException ex) {
    ApiError error =
        ApiError.builder()
            .title("Missing request header")
            .detail("The " + ex.getHeaderName() + " header is required.")
            .build();
    return ResponseEntity.status(HttpStatus.BAD_REQUEST)
        .body(ApiResponse.fail(error, this.metaFactory.current()));
  }
}
