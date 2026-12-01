package synapse.bank.push;

import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.messaging.AndroidConfig;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingException;
import com.google.firebase.messaging.Message;
import com.google.firebase.messaging.MessagingErrorCode;
import jakarta.annotation.PostConstruct;
import jakarta.transaction.Transactional;
import java.io.ByteArrayInputStream;
import java.io.FileInputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.List;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import synapse.bank.push.dto.DeviceResponse;
import synapse.bank.user.User;
import synapse.bank.user.UserRepository;
import synapse.common.exception.NotFoundException;

/**
 * Registers the FCM device tokens of authenticated users and pushes notifications to them through
 * Firebase Cloud Messaging. Push is best-effort: the saved {@code Notification} row is the source
 * of truth, a failed send never fails the payment that produced it.
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class PushService {

  private final DeviceTokenRepository deviceTokens;
  private final UserRepository users;

  @Value("${bank.push.service-account:}")
  private String serviceAccount;

  private boolean firebaseReady = false;

  @PostConstruct
  void initFirebase() {
    if (this.serviceAccount == null || this.serviceAccount.isBlank()) {
      log.info("Push disabled: no Firebase service account configured (FIREBASE_SERVICE_ACCOUNT)");
      return;
    }
    try {
      if (FirebaseApp.getApps().isEmpty()) {
        GoogleCredentials credentials = this.credentials(this.serviceAccount);
        FirebaseOptions options = FirebaseOptions.builder().setCredentials(credentials).build();
        FirebaseApp.initializeApp(options);
      }
      this.firebaseReady = true;
      log.info("Firebase push initialized");
    } catch (IOException | RuntimeException ex) {
      log.warn(
          "Push disabled: failed to initialize Firebase ({}: {})",
          ex.getClass().getSimpleName(),
          ex.getMessage());
    }
  }

  /** Accepts a path to the service-account JSON file, or the JSON itself inline. */
  private GoogleCredentials credentials(String serviceAccount) throws IOException {
    if (serviceAccount.trim().startsWith("{")) {
      return GoogleCredentials.fromStream(
          new ByteArrayInputStream(serviceAccount.getBytes(StandardCharsets.UTF_8)));
    }
    return GoogleCredentials.fromStream(new FileInputStream(serviceAccount));
  }

  @Transactional
  public DeviceResponse register(String username, String token, String platform) {
    User user = this.requireUser(username);
    DeviceToken device = this.deviceTokens.findByToken(token).orElse(null);
    if (device == null) {
      device = DeviceToken.of(user, token, platform);
    } else {
      device.attach(user);
    }
    device = this.deviceTokens.save(device);
    log.info("Registered device id={} platform={} user={}", device.getId(), device.getPlatform(), username);
    return new DeviceResponse(device.getId(), device.getPlatform(), device.getCreatedAt());
  }

  /** Sends a push for a notification after the surrounding transaction commits. */
  public void sendAfterCommit(String userId, String title, String message) {
    if (!this.firebaseReady) {
      return;
    }
    Runnable send = () -> this.send(userId, title, message);
    if (TransactionSynchronizationManager.isSynchronizationActive()) {
      TransactionSynchronizationManager.registerSynchronization(
          new TransactionSynchronization() {
            @Override
            public void afterCommit() {
              send.run();
            }
          });
    } else {
      send.run();
    }
  }

  private void send(String userId, String title, String message) {
    List<DeviceToken> devices = this.deviceTokens.findByUserId(userId);
    if (devices.isEmpty()) {
      return;
    }
    FirebaseMessaging messaging = FirebaseMessaging.getInstance();
    for (DeviceToken device : devices) {
      try {
        messaging.send(
            Message.builder()
                .setToken(device.getToken())
                .setNotification(
                    com.google.firebase.messaging.Notification.builder()
                        .setTitle(title)
                        .setBody(message)
                        .build())
                .putData("type", "payment")
                .setAndroidConfig(AndroidConfig.builder().setPriority(AndroidConfig.Priority.HIGH).build())
                .build());
      } catch (FirebaseMessagingException ex) {
        if (ex.getMessagingErrorCode() == MessagingErrorCode.UNREGISTERED) {
          this.deviceTokens.delete(device);
          log.info("Removed unregistered device id={}", device.getId());
        } else {
          log.warn(
              "Push failed for device id={} ({}: {})",
              device.getId(),
              ex.getMessagingErrorCode(),
              ex.getMessage());
        }
      } catch (RuntimeException ex) {
        log.warn(
            "Push failed for device id={} ({}: {})",
            device.getId(),
            ex.getClass().getSimpleName(),
            ex.getMessage());
      }
    }
  }

  private User requireUser(String username) {
    return this.users
        .findByUsername(username)
        .orElseThrow(
            () ->
                new NotFoundException(
                    "User not found", "No user exists with username " + username));
  }
}
