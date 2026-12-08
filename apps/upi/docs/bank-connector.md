# Bank connector — switch-to-bank HTTP contract

**Status: implemented on the `bank` branch.** The four `Bank*Gateway` classes in `apps/upi` call these routes over HTTP through a shared `BankHttpClient` when `upi.<op>.mock=false`, and the bank exposes the routes from `apps/bank`.

## How a payment flows

A payment **originates at the bank**. The bank creates its own transaction, asks the switch to run it, and maps the switch's **idempotency key** onto that transaction. Every later switch→bank call carries only that key in the `Idempotency-Key` header — the bank resolves the accounts, amount, and counterparties from its own record. *Which account a payment refers to is the bank's concern, not the switch's.*

```mermaid
sequenceDiagram
  participant W as Wallet
  participant B1 as Sender bank (city :9090)
  participant S as UPI switch (:8080)
  participant B2 as Receiver bank (ucb :9091)

  W->>B1: pay raiyan@city -> bristy@ucb 250.00
  B1->>B1: create Transaction (PENDING)
  B1->>S: POST /api/pay {sva, rva, amount}
  S-->>B1: {idempotencyKey}
  B1->>B1: Transaction.idempotencyKey = key

  S->>B1: POST /api/upi/debit  (Idempotency-Key)
  B1-->>S: 200 {status: APPROVED}
  S->>B2: POST /api/upi/credit (Idempotency-Key) {sva, rva, amount}
  B2-->>S: 200 {status: APPROVED}
  S->>B1: POST /api/upi/ack (Idempotency-Key)
  B1-->>S: 200 {status: NOTIFIED}
```

A credit decline sends a reversal to the sender bank instead of an ack.

Phases:

1. **Bank routes** — the `/api/upi` routes + `Transaction` model below. Implemented on the `bank` branch; verified live (credit + idempotent replay move money once, unknown keys decline, no-auth access).
2. **Bank, done** — the origination route (`POST /api/transactions` on the bank: create `Transaction`, call the switch's `POST /api/pay`, store the returned key, answer with the bank's own `transactionId`).
3. **Switch, done** — the four `Bank*Gateway` classes call these routes over HTTP when `upi.<op>.mock=false`: `BankService.requireEnabled` resolves the bank from the virtual address, one shared `BankHttpClient` (`RestClient`, 5s timeouts) posts the calls, and business outcomes map onto the sealed gateway results.

## Base URL

- Routes live under the bank's `baseUrl` in the **`/api/upi`** namespace — machine-to-machine, separate from the human/mobile routes.
- No authentication. The whole network runs local, off the internet — the switch talks to each bank over plain HTTP on localhost or the LAN.

## Routes

The idempotency key is the operation's identity — **there is no payment id in any path**. It travels in the `Idempotency-Key` header on every call.

| Route | Body | Purpose | Caller |
| --- | --- | --- | --- |
| `POST /api/upi/debit` | — | Debit the sender's account of that payment | `DebitAuthorizationConsumer` |
| `POST /api/upi/credit` | `{sva, rva, amount}` | Credit the receiver's account | `CreditAuthorizationConsumer` |
| `POST /api/upi/reversal` | — | Undo the debit of that payment | `ReversalConsumer` |
| `POST /api/upi/ack` | — | Settlement notice; sender gets a notification | `AcknowledgmentConsumer` |

- **Debit / reversal / ack have no body.** The sender bank originated the payment; the key resolves its `Transaction`, which knows the account, amount, and counterparties. The bank re-declines anything it cannot resolve — the switch never tells it *who* or *how much*.
- **Credit carries a body**, because the receiver bank did not originate anything: it must be told which account to credit (`rva`), how much, and from whom (`sva`, for its own transaction record and the receiver's notification). The key still identifies the operation for idempotency.
- The `Idempotency-Key` header is **required on every operation route**; missing or blank answers `400` in the shared error envelope.
- The bank-side read of a transaction lives outside the UPI surface: `GET /api/transactions/{transactionId}` in the bank's own namespace, requiring bank auth. **The wallet polls by the bank's transaction id, never by the switch's key** — the key is the switch network's private handle on the payment.

### Credit request

```json
{
  "sva": "raiyan@city",
  "rva": "bristy@ucb",
  "amount": 250.00
}
```

- `sva`, `rva`: full virtual addresses, validated with the shared `@VirtualAddress` constraint.
- `amount`: positive, exact to 2 decimal places (same scale as the switch ledger).
- The receiver bank resolves `rva`'s username against its own `accounts.virtual_address`.

### Response

Every response goes through the shared `ApiResponse` envelope (`{success, data, error, meta}`). The business outcome is always **HTTP 200** in `data.status`:

```json
{ "success": true, "data": { "status": "APPROVED" }, "meta": { "requestId": "..." } }
```

A decline/failure adds a machine-readable `reasonCode`:

```json
{ "success": true, "data": { "status": "DECLINED", "reasonCode": "INSUFFICIENT_FUNDS" }, "meta": { "requestId": "..." } }
```

| Route | Happy status | Failure status | Gateway result |
| --- | --- | --- | --- |
| debit | `APPROVED` | `DECLINED` | `DebitResult.Approved` / `.Declined(reasonCode)` |
| credit | `APPROVED` | `DECLINED` | `CreditResult.Approved` / `.Declined(reasonCode)` |
| reversal | `REVERSED` | `FAILED` | `ReversalResult.Reversed` / `.Failed(reasonCode)` |
| ack | `NOTIFIED` | `FAILED` | `AckResult.Succeeded` / `.Failed(reasonCode)` |

Reason codes:

| Code | Meaning |
| --- |
| `INSUFFICIENT_FUNDS` | debit would overdraw the account |
| `ACCOUNT_NOT_FOUND` | the virtual address' username has no account at this bank |
| `ACCOUNT_INACTIVE` | account is `FROZEN` or `CLOSED` |
| `UNKNOWN_TRANSACTION` | no payment maps to this idempotency key *yet* — the switch treats it as transient and retries |
| `ALREADY_REVERSED` | debit replayed after the payment was reversed |
| `ALREADY_SETTLED` | debit replayed after the payment settled |
| `NOTHING_TO_REVERSE` | reversal for a payment that was never debited |
| `NOT_DEBITED` | ack for a payment that was never debited |

## Error semantics — what the switch does with each outcome

The retry queue (`@RetryQueue`, 3 attempts, 3s delay) needs a sharp line between *business* results and *transient* failures:

| Bank behaviour | HTTP | Switch gateway | Ledger effect |
| --- | --- | --- | --- |
| Approved / Reversed / Notified | 200 | result record | advance state |
| Declined / Failed (+ reason) | 200 | result record | terminal decline / reversal failed |
| Timeout, connection refused, 5xx, malformed | non-2xx / error | **throw** `RuntimeException` | retry ×3, then the consumer's exhausted state |
| Replay of an already-applied operation | 200 | idempotent result | no double effect |

Non-2xx (including the shared error envelope: 400 validation, 401/403 auth, 500) is always treated as transient by the switch: it throws and lets the queue retry. That is safe because a failed attempt never moves money twice.

## Idempotency — the bank-side state model

Queue retries and RabbitMQ redeliveries make every call a potential duplicate, so the bank keeps one **`Transaction`** row per participation in a payment — package `synapse.bank.transaction`, table `transactions`. This is the bank's own transaction aggregate (the origination flow of phase 2 creates it); the `upi` package only holds the routes that mutate it.

Columns: `id` (bank UUID, the id the wallet sees), `idempotencyKey` (36, unique **with** direction, **null until the switch mints it**), `direction` (`OUTGOING` \| `INCOMING`), `sva`, `rva`, `amount`, `status`, audit timestamps.

Only the switch mints `idempotencyKey`. The bank writes the `OUTGOING` row first and stores the key on it once `POST /api/pay` answers — which is why the column is nullable.

Status per direction:

| Direction | Lifecycle |
| --- | --- |
| `OUTGOING` | `PENDING` (created at origination) → `DEBITED` → `REVERSED` \| `SETTLED` |
| `INCOMING` | `CREDITED` (created at the credit call) |

The unique key is `(idempotencyKey, direction)` — an intra-bank transfer (`raiyan@city` → `bristy@city`) legitimately produces both an `OUTGOING` and an `INCOMING` row for the same key.

Transitions per route:

| Route | Fresh | Replay |
| --- | --- | --- |
| debit | key → `OUTGOING` `PENDING`: validate + debit account → append bank `ledger` DEBIT (reference = key) → `DEBITED` → `APPROVED` | `DEBITED` → `APPROVED` without touching money; `REVERSED` → `DECLINED`/`ALREADY_REVERSED`; `SETTLED` → `DECLINED`/`ALREADY_SETTLED`; unknown key → `DECLINED`/`UNKNOWN_TRANSACTION` |
| credit | resolve `rva` → create `INCOMING` row → credit account → append `ledger` CREDIT (reference = key) → `CREDITED` + receiver notification ("Received 250.00 from raiyan@city") → `APPROVED` | `CREDITED` → `APPROVED`, no duplicate money or notification |
| reversal | `DEBITED` → credit the amount back → append `ledger` CREDIT (reference = key) → `REVERSED` → `REVERSED` | `REVERSED` → `REVERSED`; no debit recorded → `FAILED`/`NOTHING_TO_REVERSE`; settled → `FAILED`/`ALREADY_SETTLED`; unknown key → `FAILED`/`UNKNOWN_TRANSACTION` |
| ack | `DEBITED` → `SETTLED` + sender notification ("Sent 250.00 to bristy@ucb") → `NOTIFIED` | `SETTLED` → `NOTIFIED`, no duplicate notification; never debited → `FAILED`/`NOT_DEBITED`; reversed → `FAILED`/`ALREADY_REVERSED`; unknown key → `FAILED`/`UNKNOWN_TRANSACTION` |

Declines never create rows or move money — only success paths mutate.

Bank ledger semantics: debit and reversal are balance-direction entries (`DEBIT` / `CREDIT`); the `reference` column stores the idempotency key, and the `Transaction` row carries the protocol meaning. No new `EntryType` values.

## Implementation checklist

**Bank routes (phase 1 — done on the `bank` branch):**

1. `synapse.bank.transaction`: `Transaction`, `TransactionRepository`, status/direction enums as plain-varchar converters (matches `EntryType`, `AccountStatus`).
2. `synapse.bank.upi`: `UpiController` (`/api/upi`, the four POSTs), `UpiTransactionService`, dto records (`CreditRequest`, `OperationResponse`). The `Idempotency-Key` header is required on every operation route; missing or blank answers `400` in the shared envelope.
3. `synapse.bank.transaction`: the bank-side `GET /api/transactions/{transactionId}` (`TransactionService`, `Transactions` controller, `TransactionView`/`ParticipationView`) — not part of the UPI surface, requires bank auth.
4. Reason-code mapping: `InsufficientFundsException` → `INSUFFICIENT_FUNDS`, missing account → `ACCOUNT_NOT_FOUND`, frozen/closed → `ACCOUNT_INACTIVE`.
5. `SecurityConfig`: `/api/upi/**` permitted without authentication — the network is local and off the internet.
6. Controller/service tests: every fresh path, every reason code, every idempotent replay, intra-bank (both rows), missing header. Test fixtures create `Transaction` rows directly — the origination route does not exist yet (phase 2).

**Phase 2 (bank — done):** origination — `POST /api/transactions` takes `{to, amount, pin}`, verifies the pin, creates the `OUTGOING` `PENDING` Transaction, calls the switch `POST /api/pay`, stores the returned key, and answers `202` with its own `transactionId`. `POST /api/pay` mints the key itself; a key offered by the caller is ignored.

**Phase 3 (switch — done in `apps/upi`):** `BankService.requireEnabled` lookup, one shared `BankHttpClient` (`RestClient` from `BankClientConfig`, 5s connect/read timeouts), the four `Bank*Gateway` classes map 2xx envelope statuses onto the sealed results and throw `RuntimeException` on everything else, `upi.<op>.mock=false` activates them.

**Deliberately out of scope:** two-phase holds (current state machine is debit-now/reverse-later), per-bank credentials, signed requests, bank→switch callbacks.
