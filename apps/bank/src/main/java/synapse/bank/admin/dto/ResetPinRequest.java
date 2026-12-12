package synapse.bank.admin.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

public record ResetPinRequest(
  @NotBlank
  @Pattern(regexp = "[0-9]{5}", message = "pin must be 5 digits")
  String pin
) {}
