package synapse.bank.admin.dto;

import java.util.List;

public record AdminUserPage(
  List<AdminUserView> items,
  String nextCursor
) {}
