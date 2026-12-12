package synapse.bank.push.controller;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import synapse.bank.push.PushService;
import synapse.bank.push.dto.DeviceResponse;
import synapse.bank.push.dto.RegisterDeviceRequest;

@RestController
@RequestMapping("/api/me")
@RequiredArgsConstructor
public class Devices {

  private final PushService pushService;

  @PostMapping("/devices")
  public DeviceResponse register(
      @Valid
      @RequestBody
      RegisterDeviceRequest request,

      Authentication authentication
  ) {
    return this.pushService.register(authentication.getName(), request.token(), request.platform());
  }
}
