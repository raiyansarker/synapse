package synapse.bank.auth.dto;

import java.time.Instant;
import synapse.bank.user.dto.UserResponse;

public record AuthResponse(
    String accessToken,
    String tokenType,
    Instant expiresAt,
    UserResponse user
) {}
