package synapse.bank.admin;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.math.BigDecimal;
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
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import synapse.bank.account.Account;
import synapse.bank.account.AccountRepository;
import synapse.bank.payment.SwitchClient;
import synapse.bank.user.Role;
import synapse.bank.user.User;
import synapse.bank.user.UserRepository;
import tools.jackson.databind.json.JsonMapper;

@SpringBootTest
@AutoConfigureMockMvc
class AdminUsersApiTests {

  private static final String PIN = "12345";
  private static final String ADMIN = "/api/admin/users";

  @Autowired MockMvc mvc;
  @Autowired JsonMapper json;
  @Autowired UserRepository users;
  @Autowired AccountRepository accounts;
  @Autowired PasswordEncoder passwordEncoder;

  @MockitoBean SwitchClient switchClient;

  private final List<String> usernames = new ArrayList<>();

  @AfterEach
  void removeCreatedRows() {
    for (String username : this.usernames) {
      this.users.findByUsername(username).ifPresent(this.users::delete);
      this.accounts.findByVirtualAddress(username).ifPresent(this.accounts::delete);
    }
    this.usernames.clear();
  }

  @Test
  void staffWalkTheDirectoryNewestFirstWithACursor() throws Exception {
    String token = staff();
    String prefix = "w" + UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    for (String suffix : List.of("a", "b", "c")) {
      register(prefix + suffix);
      Thread.sleep(5);
    }

    MvcResult first =
        this.mvc
            .perform(list(token).param("q", prefix).param("limit", "2"))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.data.items.length()").value(2))
            .andExpect(jsonPath("$.data.nextCursor").isNotEmpty())
            .andReturn();

    String newest = this.json.readTree(first.getResponse().getContentAsString())
        .get("data").get("items").get(0).get("username").asString();
    assertEquals(prefix + "c", newest);

    String cursor = this.json.readTree(first.getResponse().getContentAsString())
        .get("data").get("nextCursor").asString();

    this.mvc
        .perform(list(token).param("q", prefix).param("limit", "2").param("cursor", cursor))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.items.length()").value(1))
        .andExpect(jsonPath("$.data.items[0].username").value(prefix + "a"))
        .andExpect(jsonPath("$.data.nextCursor").doesNotExist());
  }

  @Test
  void theDirectoryCarriesTheAccountNotThePin() throws Exception {
    String token = staff();
    String customer = register();

    this.mvc
        .perform(list(token).param("q", customer))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.items.length()").value(1))
        .andExpect(jsonPath("$.data.items[0].username").value(customer))
        .andExpect(jsonPath("$.data.items[0].role").value("CUSTOMER"))
        .andExpect(jsonPath("$.data.items[0].account.virtualAddress").value(customer + "@city"))
        .andExpect(jsonPath("$.data.items[0].account.status").value("ACTIVE"))
        .andExpect(jsonPath("$.data.items[0].createdAt").isNotEmpty())
        .andExpect(jsonPath("$.data.items[0].pin").doesNotExist());
  }

  @Test
  void aCustomerTokenCannotReadTheDirectory() throws Exception {
    String customer = register();
    String token = login(customer, PIN);

    this.mvc.perform(list(token)).andExpect(status().isForbidden());
  }

  @Test
  void theDirectoryNeedsAToken() throws Exception {
    this.mvc.perform(get(ADMIN)).andExpect(status().isUnauthorized());
  }

  @Test
  void anUnknownFilterValueIsABadRequest() throws Exception {
    this.mvc
        .perform(list(staff()).param("status", "nonsense"))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.title").value("Bad Request"));
  }

  @Test
  void anUnknownCursorIsRefused() throws Exception {
    this.mvc
        .perform(list(staff()).param("cursor", UUID.randomUUID().toString()))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.title").value("Unknown cursor"));
  }

  @Test
  void freezingAnAccountEndsThatCustomersSession() throws Exception {
    String token = staff();
    String customer = register();
    String customerToken = login(customer, PIN);
    String id = idOfCustomer(customer);

    this.mvc
        .perform(update(token, id, Map.of("status", "FROZEN")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.account.status").value("FROZEN"));

    this.mvc
        .perform(
            get("/api/users/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + customerToken))
        .andExpect(status().isUnauthorized());

    this.mvc
        .perform(list(token).param("q", customer).param("status", "FROZEN"))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.items.length()").value(1));
  }

  @Test
  void unfreezingBringsTheAccountBack() throws Exception {
    String token = staff();
    String customer = register();
    String id = idOfCustomer(customer);

    this.mvc.perform(update(token, id, Map.of("status", "FROZEN"))).andExpect(status().isOk());
    this.mvc
        .perform(update(token, id, Map.of("status", "ACTIVE")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.account.status").value("ACTIVE"));
  }

  @Test
  void anAccountWithMoneyCannotClose() throws Exception {
    String token = staff();
    String customer = register();
    String id = idOfCustomer(customer);
    credit(customer, "25.00");

    this.mvc
        .perform(update(token, id, Map.of("status", "CLOSED")))
        .andExpect(status().isConflict())
        .andExpect(jsonPath("$.error.title").value("Account not empty"));
  }

  @Test
  void anEmptyAccountCloses() throws Exception {
    String token = staff();
    String customer = register();
    String id = idOfCustomer(customer);

    this.mvc
        .perform(update(token, id, Map.of("status", "CLOSED")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.account.status").value("CLOSED"));
  }

  @Test
  void anEmptyPatchIsRefused() throws Exception {
    String token = staff();

    this.mvc
        .perform(update(token, idOfCustomer(register()), Map.of()))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.title").value("Nothing to change"));
  }

  @Test
  void anUnknownUserIsNotFound() throws Exception {
    this.mvc
        .perform(update(staff(), UUID.randomUUID().toString(), Map.of("status", "FROZEN")))
        .andExpect(status().isNotFound());
  }

  @Test
  void aPinResetReplacesThePinAndDropsTheOldSession() throws Exception {
    String token = staff();
    String customer = register();
    String customerToken = login(customer, PIN);
    String id = idOfCustomer(customer);

    this.mvc
        .perform(
            post(ADMIN + "/" + id + "/pin-reset")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                .contentType(APPLICATION_JSON)
                .content(this.json.writeValueAsString(Map.of("pin", "54321"))))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.username").value(customer));

    this.mvc
        .perform(
            post("/api/auth/login")
                .contentType(APPLICATION_JSON)
                .content(this.json.writeValueAsString(Map.of("username", customer, "pin", PIN))))
        .andExpect(status().isUnauthorized());

    this.mvc
        .perform(
            get("/api/users/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + customerToken))
        .andExpect(status().isUnauthorized());

    login(customer, "54321");
  }

  @Test
  void aShortPinIsRefused() throws Exception {
    this.mvc
        .perform(
            post(ADMIN + "/" + idOfCustomer(register()) + "/pin-reset")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + staff())
                .contentType(APPLICATION_JSON)
                .content(this.json.writeValueAsString(Map.of("pin", "12"))))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.title").value("Bad Request"));
  }

  @Test
  void staffGrantTheStaffRoleAndItWorksImmediately() throws Exception {
    String token = staff();
    String customer = register();
    String customerToken = login(customer, PIN);

    this.mvc
        .perform(update(token, idOfCustomer(customer), Map.of("role", "STAFF")))
        .andExpect(status().isOk())
        .andExpect(jsonPath("$.data.role").value("STAFF"));

    this.mvc
        .perform(get(ADMIN).header(HttpHeaders.AUTHORIZATION, "Bearer " + customerToken))
        .andExpect(status().isOk());
  }

  @Test
  void staffCannotTakeTheirOwnRoleAway() throws Exception {
    String token = staff();

    this.mvc
        .perform(update(token, idOfToken(token), Map.of("role", "CUSTOMER")))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.title").value("Not allowed"));
  }

  @Test
  void anUnknownStatusOrRoleIsABadRequest() throws Exception {
    String token = staff();
    String id = idOfCustomer(register());

    this.mvc
        .perform(update(token, id, Map.of("status", "SLEEPING")))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.detail").value("status must be one of ACTIVE, FROZEN, CLOSED."));

    this.mvc
        .perform(update(token, id, Map.of("role", "MANAGER")))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.error.detail").value("role must be one of STAFF, CUSTOMER."));
  }

  private MockHttpServletRequestBuilder list(String token) {
    return get(ADMIN).header(HttpHeaders.AUTHORIZATION, "Bearer " + token);
  }

  private MockHttpServletRequestBuilder update(String token, String id, Map<String, String> body)
      throws Exception {
    return patch(ADMIN + "/" + id)
        .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
        .contentType(APPLICATION_JSON)
        .content(this.json.writeValueAsString(body));
  }

  private String staff() throws Exception {
    String username = username();
    User user = User.register(username, this.passwordEncoder.encode(PIN), Role.STAFF);
    Account account = Account.open(username);
    user.assignAccount(account);
    this.accounts.save(account);
    this.users.saveAndFlush(user);
    return login(username, PIN);
  }

  private String register() throws Exception {
    String username = username();
    register(username);
    return username;
  }

  private void register(String username) throws Exception {
    this.mvc
        .perform(
            post("/api/auth/register")
                .contentType(APPLICATION_JSON)
                .content(
                    this.json.writeValueAsString(Map.of("username", username, "pin", PIN))))
        .andExpect(status().isCreated());
  }

  private String login(String username, String pin) throws Exception {
    MvcResult result =
        this.mvc
            .perform(
                post("/api/auth/login")
                    .contentType(APPLICATION_JSON)
                    .content(this.json.writeValueAsString(Map.of("username", username, "pin", pin))))
            .andExpect(status().isOk())
            .andReturn();
    return this.json.readTree(result.getResponse().getContentAsString())
        .get("data").get("accessToken").asString();
  }

  private String idOfToken(String token) throws Exception {
    MvcResult result =
        this.mvc
            .perform(get("/api/users/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + token))
            .andExpect(status().isOk())
            .andReturn();
    return this.json.readTree(result.getResponse().getContentAsString())
        .get("data").get("id").asString();
  }

  private String idOfCustomer(String username) {
    return this.users.findByUsername(username).orElseThrow().getId();
  }

  private void credit(String username, String amount) {
    Account account = this.accounts.findByVirtualAddress(username).orElseThrow();
    account.credit(new BigDecimal(amount));
    this.accounts.save(account);
  }

  private String username() {
    String username = "t" + UUID.randomUUID().toString().replace("-", "").substring(0, 12);
    this.usernames.add(username);
    return username;
  }
}
