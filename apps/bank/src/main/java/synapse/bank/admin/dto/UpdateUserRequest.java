package synapse.bank.admin.dto;

public record UpdateUserRequest(
  String status,
  String role
) {

  public UpdateUserRequest {
    status = normalise(status);
    role = normalise(role);
  }

  public boolean isEmpty() {
    return status == null && role == null;
  }

  private static String normalise(String value) {
    if (value == null || value.isBlank()) {
      return null;
    }
    return value.trim().toUpperCase();
  }
}
