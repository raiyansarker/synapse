package synapse.upi.bank;

public record BankOperationResponse(String status, String reasonCode) {

  public String reasonCodeOr(String fallback) {
    return reasonCode == null ? fallback : reasonCode;
  }
}
