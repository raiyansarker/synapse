package synapse.bank.notification;

import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import synapse.bank.notification.dto.NotificationResponse;
import synapse.bank.push.PushService;
import synapse.bank.user.User;
import synapse.bank.user.UserRepository;
import synapse.common.exception.NotFoundException;

@Service
@RequiredArgsConstructor
public class NotificationService {
  private final NotificationRepository notifications;
  private final UserRepository users;
  private final PushService push;

  @Transactional
  public Notification notify(String userId, String title, String message) {
    Notification notification = this.notifications.save(Notification.of(findUser(userId), title, message));
    this.push.sendAfterCommit(userId, title, message);
    return notification;
  }

  @Transactional(readOnly = true)
  public List<NotificationResponse> listFor(String username) {
    User user = findUserByUsername(username);
    return this.notifications.findByUserIdOrderByCreatedAtDesc(user.getId()).stream()
        .map(NotificationService::toResponse)
        .toList();
  }

  private User findUser(String userId) {
    return this.users
        .findById(userId)
        .orElseThrow(() -> new NotFoundException("User not found", "No user exists with id " + userId));
  }

  private User findUserByUsername(String username) {
    return this.users
        .findByUsername(username)
        .orElseThrow(
            () ->
                new NotFoundException(
                    "User not found", "No user exists with username " + username));
  }

  private static NotificationResponse toResponse(Notification notification) {
    return new NotificationResponse(
        notification.getId(), notification.getTitle(), notification.getMessage(),
        notification.getCreatedAt());
  }
}
