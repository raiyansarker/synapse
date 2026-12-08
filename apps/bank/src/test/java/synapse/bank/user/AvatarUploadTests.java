package synapse.bank.user;

import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.hamcrest.Matchers.containsString;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpHeaders;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.MockMultipartHttpServletRequestBuilder;
import synapse.bank.account.AccountRepository;
import tools.jackson.databind.json.JsonMapper;

@SpringBootTest
@AutoConfigureMockMvc
class AvatarUploadTests {

  private static final String PIN = "12345";

  @Autowired MockMvc mvc;
  @Autowired JsonMapper json;
  @Autowired UserRepository users;
  @Autowired AccountRepository accounts;
  @Autowired AvatarStorage avatars;

  private final List<String> usernames = new ArrayList<>();

  @AfterEach
  void removeCreatedRows() {
    for (String username : this.usernames) {
      this.users
          .findByUsername(username)
          .ifPresent(
              user -> {
                this.avatars.delete(user.getId());
                this.users.delete(user);
              });
      this.accounts.findByVirtualAddress(username).ifPresent(this.accounts::delete);
    }
    this.usernames.clear();
  }

  @Test
  void aPhotoTheBankCannotTakeSaysSoInsteadOfFailingOddly() throws Exception {
    String token = register(username());

    MockMultipartHttpServletRequestBuilder request =
        multipart("/api/users/me/avatar")
            .file(
                new MockMultipartFile(
                    "file", "big.png", "image/png", new byte[11 * 1024 * 1024]))
            .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
            .with(
                call -> {
                  call.setMethod("PUT");
                  return call;
                });

    // Tomcat answers 413 before the request reaches us; the storage's own 10 MB
    // check answers 400. Either way the reader is told what happened, which is
    // the point: this used to be an opaque "unexpected error".
    this.mvc
        .perform(request)
        .andExpect(status().is4xxClientError())
        .andExpect(jsonPath("$.error.title", containsString("too large")))
        .andExpect(jsonPath("$.error.detail", containsString("MB")));
  }

  private String username() {
    String username = "t" + UUID.randomUUID().toString().replace("-", "").substring(0, 12);
    this.usernames.add(username);
    return username;
  }

  private String register(String username) throws Exception {
    MvcResult result =
        this.mvc
            .perform(
                post("/api/auth/register")
                    .contentType(APPLICATION_JSON)
                    .content(
                        this.json.writeValueAsString(Map.of("username", username, "pin", PIN))))
            .andExpect(status().isCreated())
            .andReturn();
    return this.json
        .readTree(result.getResponse().getContentAsString())
        .get("data")
        .get("accessToken")
        .asString();
  }
}
