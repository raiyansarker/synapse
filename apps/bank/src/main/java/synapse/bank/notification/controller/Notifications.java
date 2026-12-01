package synapse.bank.notification.controller;

import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import synapse.bank.notification.NotificationService;
import synapse.bank.notification.dto.NotificationResponse;

@RestController
@RequestMapping("/api/me/notifications")
@RequiredArgsConstructor
public class Notifications {

  private final NotificationService notificationService;

  @GetMapping
  public List<NotificationResponse> list(
      Authentication authentication
  ) {
    return this.notificationService.listFor(authentication.getName());
  }
}
