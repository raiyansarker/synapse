package synapse.bank.upi.dto;

import com.fasterxml.jackson.annotation.JsonInclude;

@JsonInclude(JsonInclude.Include.NON_NULL)
public record OperationResponse(String status, String reasonCode) {

  public static OperationResponse approved() {
    return new OperationResponse("APPROVED", null);
  }

  public static OperationResponse declined(String reasonCode) {
    return new OperationResponse("DECLINED", reasonCode);
  }

  public static OperationResponse reversed() {
    return new OperationResponse("REVERSED", null);
  }

  public static OperationResponse failed(String reasonCode) {
    return new OperationResponse("FAILED", reasonCode);
  }

  public static OperationResponse notified() {
    return new OperationResponse("NOTIFIED", null);
  }
}
