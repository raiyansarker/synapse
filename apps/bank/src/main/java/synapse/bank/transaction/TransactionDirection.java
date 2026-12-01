package synapse.bank.transaction;

import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

public enum TransactionDirection {
  OUTGOING,
  INCOMING;

  @Converter(autoApply = true)
  static class AsString implements AttributeConverter<TransactionDirection, String> {
    @Override
    public String convertToDatabaseColumn(TransactionDirection direction) {
      return direction == null ? null : direction.name();
    }

    @Override
    public TransactionDirection convertToEntityAttribute(String value) {
      return value == null ? null : TransactionDirection.valueOf(value);
    }
  }
}
