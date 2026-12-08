package synapse.bank.user.dto;

/**
 * Another customer as this bank can describe them: no balance, no email, just
 * what the wallet needs to render a person they can pay.
 */
public record UserCardResponse(
  String id,
  String username,
  String virtualAddress,
  boolean hasAvatar
) {}
