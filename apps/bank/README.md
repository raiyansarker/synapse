# bank

Spring Boot service. PostgreSQL settings live in `src/main/resources/application.yaml` and are filled from environment variables.

Each deployment is one bank: set `BANK_IDENTIFIER` (e.g. `city`, `ucb`, `brac`) and `BANK_NAME`. Addresses at this bank look like `name@<identifier>`.

## Environment

Copy the example file and edit it:

```bash
cp .env.example .env
```

`.env` is gitignored. `.env.example` is the committed template.

| Variable | Purpose |
| --- | --- |
| `SPRING_DATASOURCE_URL` | JDBC URL, including the database name |
| `SPRING_DATASOURCE_USERNAME` | Database user |
| `SPRING_DATASOURCE_PASSWORD` | Database password |
| `FIREBASE_SERVICE_ACCOUNT` | Path to the Firebase service-account JSON key for push notifications — or the JSON itself inline (multiline). Leave empty to disable push. |
| `AVATAR_STORAGE_DIR` | Directory for uploaded avatars. Mount a persistent volume here in deployment. |
| `UPI_BASE_URL` | Where the switch listens, used when a customer sends money. Defaults to `http://localhost:8080`. |

`application.yaml` references those names directly:

```yaml
spring:
  datasource:
    url: ${SPRING_DATASOURCE_URL}
    username: ${SPRING_DATASOURCE_USERNAME}
    password: ${SPRING_DATASOURCE_PASSWORD}
```

Hibernate uses `ddl-auto: update`, so the schema is updated from entities on startup.

### Local Postgres

`.env.example` targets a database named `bank` on localhost:

```
SPRING_DATASOURCE_URL=jdbc:postgresql://localhost:5432/bank?sslmode=require
SPRING_DATASOURCE_USERNAME=postgres
SPRING_DATASOURCE_PASSWORD=postgres
```

Create that database before starting the app. Drop `sslmode=require` if the local server does not use TLS.

### Neon

Put the host and database in the URL. Keep the user and password in their own variables:

```
SPRING_DATASOURCE_URL=jdbc:postgresql://<host>/<database>?sslmode=require&channelBinding=require
SPRING_DATASOURCE_USERNAME=<user>
SPRING_DATASOURCE_PASSWORD=<password>
```

## Docker

Build from the repository root — the image build needs `libs/common`:

```bash
docker build -f apps/bank/Dockerfile -t synapse/bank .
```

Run with the same environment variables as `bootRun` (see Environment above).
Avatars are written under `AVATAR_STORAGE_DIR` (default `data/avatars`) — mount
a persistent volume there in deployment, the container filesystem is ephemeral.

## Authentication

Registration and sign-in live under `/api/auth`. Both answer with an access token, a UUID kept in the `users` table, valid for `bank.auth.token-ttl` (12 hours). Send it back as `Authorization: Bearer <token>`; it is checked on every request and stops working at `expiresAt` or after logout. One session per customer: signing in again replaces the token.

| Endpoint | Answer |
| --- | --- |
| `POST /api/auth/register` | `201`, `Location: /api/users/me`, body `{ accessToken, tokenType, expiresAt, user }`. `409` if the username is taken, `400` if the body is invalid. |
| `POST /api/auth/login` | `200` with the same body. `401` for a wrong username or pin, and the answer does not say which one was wrong. |
| `POST /api/auth/logout` | `204`. The token is revoked. |

## Staff routes

`/api/admin/**` is granted to `ROLE_STAFF` alone: a customer token is authenticated and still answered `403`. There is no route that creates a staff account — a row in `users` with `role = 'STAFF'` is the only way in, which is what `PATCH` below is for once one exists.

All three are newest first and keyset paged on `(createdAt, id)`: pass `limit` (1–100, default 50) and send back the `nextCursor` you were given to walk on. An unknown cursor is `400 Unknown cursor`.

| Endpoint | Answer |
| --- | --- |
| `GET /api/admin/users` | `{ items: [{ id, username, role, account, createdAt, updatedAt }], nextCursor }`. Filters: `q` (part of a username, case insensitive), `status` (`ACTIVE`, `FROZEN`, `CLOSED`). |
| `GET /api/admin/transactions` | `{ items: TransactionView[], nextCursor }` for the whole bank. Filters: `customer` (a username or an address at this bank; another bank's address is `404`), `status`, `from` and `to` (ISO instants, `to` exclusive). |
| `PATCH /api/admin/users/{id}` | Body `{ "status": ..., "role": ... }`, either field optional. `ACTIVE`/`FROZEN`/`CLOSED` map to `unfreeze`/`freeze`/`close`; closing an account that still holds money is `409 Account not empty`; freezing or closing ends that user's session. Granting and revoking `STAFF` is the same call, and demoting yourself is `400 Not allowed`. |
| `POST /api/admin/users/{id}/pin-reset` | Body `{ "pin": "12345" }`. Replaces the PIN and ends the user's session, so the old PIN and any token already issued stop working. Answers with the updated user. |

A query value that does not fit its parameter (`status=nope`) is `400 Bad Request`, not `500`.

## Sending money

`POST /api/transactions` moves money out of the signed-in customer's account. The only body it takes is `{ "to": "name@bank", "amount": 250.00, "pin": "12345" }` — the pin authorizes this one payment.

```bash
curl -i -X POST localhost:9090/api/transactions \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: application/json' \
  -d '{"to":"raiyan@ucb","amount":250.00,"pin":"12345"}'
```

The answer is `202` with `{ transactionId, outgoing: { sva, rva, amount, status, ... } }`. The bank records the payment `PENDING`, hands it to the switch, and stores the reference the switch mints for it. The switch debits this account, credits the payee and acknowledges asynchronously. Poll `GET /api/transactions/{transactionId}` — the bank's own id, never the switch's reference — until the status settles:

| Status | Meaning |
| --- | --- |
| `PENDING` | Accepted here, the switch has not finished. |
| `DECLINED` | The debit bounced, for example not enough money. Nothing moved. |
| `DEBITED` | Money left the account, the payee's credit is in flight. |
| `SETTLED` | The switch acknowledged; the payment is complete. |
| `REVERSED` | The payee's credit failed and the debit was returned. |

A wrong pin answers `401` and no payment is recorded. A switch that cannot be reached answers `503`; the payment stays `PENDING`, so read it back by `transactionId` before sending again — a fresh `POST` is a fresh payment.

Requests without a usable token answer `401` with `WWW-Authenticate: Bearer`; a request by a signed-in customer for another customer's profile answers `403`. `/api/users/me` and `/api/users/me/avatar` are the only self-service profile routes. `/api/upi/**` stays open, for the switch.

## Run

From this directory:

```bash
./gradlew bootRun
```

`bootRun` reads `.env` and exports each `KEY=VALUE` line into the process. Lines that are empty, comments, or missing `=` are skipped.

The app listens on port 9090. Set `SERVER_PORT` to use another port.

Running from an IDE does not load `.env`. Export the same three variables in the run configuration, or start the app with `./gradlew bootRun`.
