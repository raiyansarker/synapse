package synapse.bank.push;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EntityListeners;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import org.springframework.data.annotation.CreatedDate;
import org.springframework.data.annotation.LastModifiedDate;
import org.springframework.data.jpa.domain.support.AuditingEntityListener;
import synapse.bank.user.User;

@Entity
@Table(
    name = "device_tokens",
    uniqueConstraints = @UniqueConstraint(name = "uk_device_tokens_token", columnNames = "token"))
@EntityListeners(AuditingEntityListener.class)
@Getter
public class DeviceToken {

  @Id
  @Column(nullable = false, updatable = false, length = 36)
  private String id;

  @ManyToOne(fetch = FetchType.LAZY, optional = false)
  @JoinColumn(name = "user_id", nullable = false)
  private User user;

  @Column(nullable = false, length = 512)
  private String token;

  @Column(nullable = false, length = 16)
  private String platform;

  @CreatedDate
  @Column(nullable = false, updatable = false)
  private Instant createdAt;

  @LastModifiedDate
  @Column(nullable = false)
  private Instant updatedAt;

  protected DeviceToken() {}

  private DeviceToken(String id, User user, String token, String platform) {
    this.id = id;
    this.user = user;
    this.token = token;
    this.platform = platform;
  }

  public static DeviceToken of(User user, String token, String platform) {
    if (user == null) {
      throw new IllegalArgumentException("user is required");
    }
    if (token == null || token.isBlank()) {
      throw new IllegalArgumentException("token is required");
    }
    return new DeviceToken(
        UUID.randomUUID().toString(), user, token, platform == null ? "android" : platform);
  }

  /** Re-owns a token when a device registers again under another account. */
  void attach(User user) {
    this.user = user;
  }
}
