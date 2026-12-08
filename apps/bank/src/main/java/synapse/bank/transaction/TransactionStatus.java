package synapse.bank.transaction;

import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

public enum TransactionStatus {
  PENDING,
  DECLINED,
  DEBITED,
  REVERSED,
  SETTLED,
  CREDITED;

  @Converter(autoApply = true)
  static class AsString implements AttributeConverter<TransactionStatus, String> {
    @Override
    public String convertToDatabaseColumn(TransactionStatus status) {
      return status == null ? null : status.name();
    }

    @Override
    public TransactionStatus convertToEntityAttribute(String value) {
      return value == null ? null : TransactionStatus.valueOf(value);
    }
  }
}
