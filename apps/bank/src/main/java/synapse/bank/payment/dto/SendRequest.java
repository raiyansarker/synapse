package synapse.bank.payment.dto;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import java.math.BigDecimal;
import synapse.common.validation.VirtualAddress;

public record SendRequest(
  @NotBlank
  @VirtualAddress
  String to,

  @NotNull
  @DecimalMin("0.01")
  @DecimalMax("1000000.00")
  @Digits(integer = 7, fraction = 2)
  BigDecimal amount,

  @NotBlank
  @Pattern(regexp = "[0-9]{5}", message = "pin must be 5 digits")
  String pin
) {}
