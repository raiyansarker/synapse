package synapse.bank.user.controller;

import java.io.IOException;
import lombok.RequiredArgsConstructor;
import org.springframework.http.MediaType;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import synapse.bank.user.UserService;
import synapse.bank.user.dto.UserCardResponse;
import synapse.bank.user.dto.UserResponse;

@RestController
@RequestMapping("/api/users")
@RequiredArgsConstructor
public class Users {

  private final UserService userService;

  @GetMapping("/me")
  public UserResponse me(
      Authentication authentication
  ) {
    return this.userService.view(authentication.getName());
  }

  @GetMapping("/lookup")
  public UserCardResponse lookup(
      @RequestParam("address")
      String address
  ) {
    return this.userService.lookup(address);
  }

  @GetMapping("/{id}")
  public UserResponse view(
      @PathVariable
      String id,

      Authentication authentication
  ) {
    return this.userService.view(id, authentication);
  }

  @PutMapping("/me/avatar")
  public UserResponse updateAvatar(
      @RequestParam("file")
      MultipartFile file,

      Authentication authentication
  ) throws IOException {
    return this.userService.updateAvatar(authentication.getName(), file.getBytes());
  }

  @GetMapping(value = "/{id}/avatar", produces = MediaType.APPLICATION_OCTET_STREAM_VALUE)
  public byte[] avatar(
      @PathVariable
      String id
  ) throws IOException {
    return this.userService.getAvatar(id);
  }
}
