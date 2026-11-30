package cr.deuna.api.notifications;

import cr.deuna.api.shared.CurrentUser;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import java.util.List;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/me/notifications")
@SecurityRequirement(name = "bearer")
public class NotificationController {

  private final NotificationService notifications;

  public NotificationController(NotificationService notifications) {
    this.notifications = notifications;
  }

  @GetMapping
  public List<NotificationService.Item> latest(@AuthenticationPrincipal Jwt jwt) {
    return notifications.latest(CurrentUser.id(jwt));
  }

  @GetMapping("/unread-count")
  public Map<String, Long> unread(@AuthenticationPrincipal Jwt jwt) {
    return Map.of("unread", notifications.unread(CurrentUser.id(jwt)));
  }

  @PostMapping("/read-all")
  @ResponseStatus(HttpStatus.NO_CONTENT)
  public void readAll(@AuthenticationPrincipal Jwt jwt) {
    notifications.markAllRead(CurrentUser.id(jwt));
  }
}
