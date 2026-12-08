package synapse.bank.push.dto;

import jakarta.validation.constraints.NotBlank;

public record RegisterDeviceRequest(
    @NotBlank
    String token,

    String platform
) {}
