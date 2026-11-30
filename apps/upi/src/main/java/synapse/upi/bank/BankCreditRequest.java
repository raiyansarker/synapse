package synapse.upi.bank;

import java.math.BigDecimal;

public record BankCreditRequest(String sva, String rva, BigDecimal amount) {}
