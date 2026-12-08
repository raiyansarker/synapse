package synapse.bank;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

@Component
public class BankIdentity {

  private final String identifier;
  private final String name;

  public BankIdentity(
      @Value("${bank.identifier:}") String identifier,
      @Value("${bank.name:}") String name
  ) {
    if (identifier == null || !identifier.matches("[a-z]+")) {
      throw new IllegalStateException(
          "BANK_IDENTIFIER must be set to this bank's identifier ([a-z]+), e.g. \"city\"");
    }
    if (name == null || name.isBlank()) {
      throw new IllegalStateException("BANK_NAME must be set to this bank's display name.");
    }
    this.identifier = identifier;
    this.name = name;
  }

  public String identifier() {
    return this.identifier;
  }

  public String name() {
    return this.name;
  }

  public String address(String username) {
    return username + "@" + this.identifier;
  }

  public boolean owns(String virtualAddress) {
    return this.identifier.equals(bankOf(virtualAddress));
  }

  private static String bankOf(String virtualAddress) {
    try {
      return synapse.common.VirtualAddress.parse(virtualAddress).bankIdentifier();
    } catch (IllegalArgumentException ex) {
      return null;
    }
  }
}
