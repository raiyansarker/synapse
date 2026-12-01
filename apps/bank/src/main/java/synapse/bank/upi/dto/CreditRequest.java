package synapse.bank.upi.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import synapse.common.validation.VirtualAddress;

public record CreditRequest(
  @NotBlank
  @VirtualAddress
  String sva,

  @NotBlank
  @VirtualAddress
  String rva,

  @NotNull
  @DecimalMin("0.01")
  @Digits(integer = 17, fraction = 2)
  BigDecimal amount
) {}
