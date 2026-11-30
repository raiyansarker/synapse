package synapse.upi.bank;

public record BankEnvelope(boolean success, BankOperationResponse data) {}
