package synapse.bank.push.dto;

import java.time.Instant;

public record DeviceResponse(String id, String platform, Instant registeredAt) {}
