package synapse.bank.auth;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.hamcrest.Matchers;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpHeaders;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import synapse.bank.account.AccountRepository;
import synapse.bank.user.UserRepository;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

@SpringBootTest
@AutoConfigureMockMvc
class AuthApiTests {

  private static final String PIN = "12345";

  @Autowired MockMvc mvc;
  @Autowired JsonMapper json;
  @Autowired UserRepository users;
  @Autowired AccountRepository accounts;

  private final List<String> usernames = new ArrayList<>();

  @AfterEach
  void removeCreatedUsers() {
    for (String username : this.usernames) {
      this.users.findByUsername(username).ifPresent(this.users::delete);
      this.accounts.findByVirtualAddress(username).ifPresent(this.accounts::delete);
    }
    this.usernames.clear();
  }

  @Test
  void registerAnswers201WithABearerToken() throws Exception {
    String username = username();
    MvcResult result =
        this.mvc
            .perform(
                post("/api/auth/register")
                    .contentType(APPLICATION_JSON)
                    .content(credentials(username, PIN)))
            .andExpect(status().isCreated())
            .andExpect(header().string(HttpHeaders.LOCATION, "/api/users/me"))
            .andExpect(header().string(HttpHeaders.CACHE_CONTROL, Matchers.containsString("no-store")))
            .andExpect(jsonPath("$.success").value(true))
            .andExpect(jsonPath("$.data.tokenType").value("Bearer"))
            .andExpect(jsonPath("$.data.expiresAt").isNotEmpty())
            .andExpect(jsonPath("$.data.user.username").value(username))
            .andExpect(jsonPath("$.data.user.account.virtualAddress").value(username + "@city"))
            .andExpect(jsonPath("$.data.user.pin").doesNotExist())
            .andReturn();

    assertEquals(36, token(result).length());
  }

  @Test
  void registerRejectsATakenUsername() throws Exception {
    String username = username();
    register(username);

    this.mvc
        .perform(post("/api/auth/register").contentType(APPLICATION_JSON).content(credentials(username, "54321")))
        .andExpect(status().isConflict())
        .andExpect(jsonPath("$.success").value(false))
        .andExpect(jsonPath("$.error.title").value("Username unavailable"));
  }

  @Test
  void registerRejectsAnInvalidPin() throws Exception {
    this.mvc
        .perform(post("/api/auth/register").contentType(APPLICATION_JSON).content(credentials(username(), "12")))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.title").value("Bad Request"))
        .andExpect(jsonPath("$.error.reasons[0].field").value("pin"));
  }

  @Test
  void loginIssuesATokenThatReadsTheCurrentUser() throws Exception {
    String username = username();
    register(username);

    MvcResult login =
        this.mvc
            .perform(post("/api/auth/login").contentType(APPLICATION_JSON).content(credentials(username, PIN)))
            .andExpect(status().isOk())
            .andExpect(header().string(HttpHeaders.CACHE_CONTROL, Matchers.containsString("no-store")))
            .andExpect(jsonPath("$.data.accessToken").isNotEmpty())
            .andReturn();

    this.mvc
        .perform(get("/api/users/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + token(login)))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.username").value(username));
  }

  @Test
  void aWrongPinIs401AndLooksLikeAnUnknownUser() throws Exception {
    String username = username();
    register(username);

    MvcResult wrongPin =
        this.mvc
            .perform(post("/api/auth/login").contentType(APPLICATION_JSON).content(credentials(username, "00000")))
            .andExpect(status().isUnauthorized())
            .andExpect(header().string(HttpHeaders.WWW_AUTHENTICATE, Matchers.startsWith("Bearer")))
            .andExpect(jsonPath("$.success").value(false))
            .andExpect(jsonPath("$.error.title").value("Unauthorized"))
            .andReturn();

    MvcResult unknownUser =
        this.mvc
            .perform(post("/api/auth/login").contentType(APPLICATION_JSON).content(credentials(username(), PIN)))
            .andExpect(status().isUnauthorized())
            .andReturn();

    assertEquals(detail(wrongPin), detail(unknownUser));
    assertFalse(detail(wrongPin).contains(username));
  }

  @Test
  void logoutRevokesTheToken() throws Exception {
    String token = register(username());

    this.mvc
        .perform(post("/api/auth/logout").header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
        .andExpect(status().isNoContent());

    this.mvc
        .perform(get("/api/users/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
        .andExpect(status().isUnauthorized());
  }

  @Test
  void protectedRoutesAskForCredentials() throws Exception {
    this.mvc
        .perform(get("/api/users/me"))
        .andExpect(status().isUnauthorized())
        .andExpect(header().string(HttpHeaders.WWW_AUTHENTICATE, Matchers.startsWith("Bearer")))
        .andExpect(jsonPath("$.success").value(false));

    this.mvc
        .perform(get("/api/users/me").header(HttpHeaders.AUTHORIZATION, "Bearer unknown-token"))
        .andExpect(status().isUnauthorized());
  }

  @Test
  void anotherCustomersProfileIsForbidden() throws Exception {
    String alice = username();
    String bob = username();
    MvcResult aliceRegistration = registerResult(alice, PIN);
    String bobToken = register(bob);

    String aliceId = body(aliceRegistration).get("data").get("user").get("id").asString();
    String aliceToken = token(aliceRegistration);

    this.mvc
        .perform(get("/api/users/" + aliceId).header(HttpHeaders.AUTHORIZATION, "Bearer " + bobToken))
        .andExpect(status().isForbidden());

    this.mvc
        .perform(get("/api/users/" + aliceId).header(HttpHeaders.AUTHORIZATION, "Bearer " + aliceToken))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.username").value(alice));
  }

  @Test
  void registrationNoLongerLivesUnderUsers() throws Exception {
    String token = register(username());

    this.mvc
        .perform(
            post("/api/users")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                .contentType(APPLICATION_JSON)
                .content(credentials(username(), PIN)))
        .andExpect(status().isNotFound());
  }

  private String username() {
    String username = "t" + UUID.randomUUID().toString().replace("-", "").substring(0, 12);
    this.usernames.add(username);
    return username;
  }

  private String register(String username) throws Exception {
    return token(registerResult(username, PIN));
  }

  private MvcResult registerResult(String username, String pin) throws Exception {
    return this.mvc
        .perform(post("/api/auth/register").contentType(APPLICATION_JSON).content(credentials(username, pin)))
        .andExpect(status().isCreated())
        .andReturn();
  }

  private String credentials(String username, String pin) throws Exception {
    return this.json.writeValueAsString(Map.of("username", username, "pin", pin));
  }

  private JsonNode body(MvcResult result) throws Exception {
    return this.json.readTree(result.getResponse().getContentAsString());
  }

  private String token(MvcResult result) throws Exception {
    String token = body(result).get("data").get("accessToken").asString();
    assertTrue(token != null && !token.isBlank());
    return token;
  }

  private String detail(MvcResult result) throws Exception {
    return body(result).get("error").get("detail").asString();
  }
}
