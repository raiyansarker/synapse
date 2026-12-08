package synapse.bank.auth.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import synapse.bank.user.User;

public record RegisterRequest(
    @NotBlank
    @Pattern(
        regexp = User.USERNAME_PATTERN,
        message = "username must be 1-64 characters of [a-z0-9]")
    String username,

    @NotBlank
    @Pattern(regexp = "[0-9]{5}", message = "pin must be 5 digits")
    String pin
) {}
