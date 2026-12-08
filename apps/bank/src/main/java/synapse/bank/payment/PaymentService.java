package synapse.bank.payment;

import lombok.RequiredArgsConstructor;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.AuthenticationException;
import org.springframework.stereotype.Service;
import synapse.bank.BankIdentity;
import synapse.bank.account.AccountRepository;
import synapse.bank.payment.dto.SendRequest;
import synapse.bank.transaction.Transaction;
import synapse.bank.transaction.TransactionService;
import synapse.bank.transaction.dto.TransactionView;
import synapse.common.VirtualAddress;
import synapse.common.exception.BadRequestException;
import synapse.common.exception.NotFoundException;
import synapse.common.exception.UnauthorizedException;

/**
 * Sends money from the caller's account to another one.
 *
 * <p>The bank records the payment first, then hands it to the switch — which is the only party that
 * mints the reference identifying the payment from then on. The bank stores that reference against
 * its own transaction so it can recognise the switch's callbacks about it.
 */
@Service
@RequiredArgsConstructor
public class PaymentService {

  private final TransactionService transactionService;
  private final AccountRepository accounts;
  private final SwitchClient switchClient;
  private final BankIdentity identity;
  private final AuthenticationManager authenticationManager;

  public TransactionView send(String username, SendRequest request) {
    authorize(username, request.pin());
    String sva = this.identity.address(username);
    String rva = payee(request.to());
    if (sva.equals(rva)) {
      throw new BadRequestException("Payment declined", "You cannot pay your own address.");
    }
    if (this.accounts.findByVirtualAddress(username).isEmpty()) {
      throw new NotFoundException("Account not found", "You have no account at this bank.");
    }

    Transaction transaction = this.transactionService.open(sva, rva, request.amount());
    String reference = this.switchClient.publish(sva, rva, transaction.getAmount());
    return TransactionView.of(
        this.transactionService.assignIdempotencyKey(transaction.getId(), reference));
  }

  private void authorize(String username, String pin) {
    try {
      this.authenticationManager.authenticate(
          UsernamePasswordAuthenticationToken.unauthenticated(username, pin));
    } catch (AuthenticationException ex) {
      throw new UnauthorizedException("Unauthorized", "The pin is incorrect.");
    }
  }

  private static String payee(String address) {
    try {
      return VirtualAddress.parse(address).toString();
    } catch (IllegalArgumentException ex) {
      throw new BadRequestException(
          "Invalid payee", "A payee looks like name@bank, for example raiyan@ucb.");
    }
  }
}
