# admin

The City Bank operator console. [TanStack Start](https://tanstack.com/start) (React), TanStack Router, Query and Table, Tailwind v4, and shadcn/ui components only (copied into `src/components/ui`, no other component library).

It is the back office for the bank behind `@city` addresses: sign in with a staff username and PIN, then read customers, the ledger and the day's figures. It is **not** the switch console, and there is no registration page — the bank creates accounts.

## Run

```bash
cd apps/admin
npm install
cp .env.example .env
npm run dev
```

Opens on http://localhost:3000. For production: `npm run build`, then `npm start`.

| Variable | Purpose |
| --- | --- |
| `CITY_BANK_URL` | The City Bank deployment to read. Defaults to `https://city.synapse.raiyansarker.com`. Server-side only. |

`npm start` does not read `.env`; give it real environment variables.

## Staff only

`POST /api/auth/login` authenticates any City Bank account, staff or customer. This console is for staff, so:

- a customer's correct username and PIN is refused with `Forbidden`, and the token the bank issued is revoked immediately;
- a session cookie that belongs to a customer is dropped on the next load;
- the cookie is `httpOnly`, `sameSite=lax`, `secure` on https, and lasts as long as the bank's 12 hour token.

A staff account is a row in the bank's `users` table with `role = 'STAFF'`; there is no route that mints one. Once a single staff account exists, `PATCH /api/admin/users/{id}` with `{ "role": "STAFF" }` makes more from the console.

## How it fits together

The browser only talks to this app. Every call is a Start server function (`src/lib/api.ts`) that runs on the console's server and calls the bank from there: the bank needs no CORS headers, and `CITY_BANK_URL` never reaches the browser.

- `src/routes`: `login`, then the `_authed` layout (guard + sidebar) holding `overview`, `customers`, `transactions`.
- `src/server/http.server.ts`: the shared `{ success, data, meta }` envelope, unwrapped so a refusal arrives as `Title: detail`.
- `src/server/bank.server.ts`: the routes the bank actually has.
- `src/server/data.server.ts`: reads the staff routes, falls back to the signed-in account's own rows, and says which route is missing. Nothing on screen is invented.
- `src/lib/queries.ts`: TanStack Query. The overview and ledger refresh every 20 seconds.

## Pages

- **Overview**: transactions today, volume, success rate, customers, a 14 day chart, most active customers, recent activity and the reversals and declines that need a look. The *Live from City Bank* card is your own account, read with your token.
- **Customers**: an exact address lookup (`GET /api/users/lookup`) that opens a customer sheet with their live profile, their transactions, and the actions an operator is here for: reset a PIN, freeze, unfreeze, close, grant or revoke staff. Behind it, the filterable directory.
- **Transactions**: the ledger, with search, status and *Failed only* filters. A row opens the whole path with a *Fetch* button that re-reads it from the bank.
- **Theme**: light or dark from the header, remembered in the browser.

## Live only

The console reads the staff routes when the bank has them and falls back to the signed-in account's own rows when it does not, saying so on the page. Nothing is generated: a route that is missing leaves its panel empty with the reason, and no sample rows exist anywhere in this app.

| Screen | Live route | Without it |
| --- | --- | --- |
| Sign in, session, sign out | `POST /api/auth/login`, `GET /api/users/me`, `POST /api/auth/logout` | — |
| Customer lookup | `GET /api/users/lookup?address=` | — |
| Customer profile | `GET /api/users/{id}` | — |
| Customer directory | `GET /api/admin/users` | empty list, banner naming the missing route |
| Whole-bank ledger | `GET /api/admin/transactions` | your own `GET /api/transactions` rows |
| A customer's history | `GET /api/admin/transactions?customer=` | empty unless it is your own account |
| Reset PIN | `POST /api/admin/users/{id}/pin-reset` | the button reports the missing route |
| Freeze, unfreeze, close | `PATCH /api/admin/users/{id}` `{ status }` | same |
| Grant or revoke staff | `PATCH /api/admin/users/{id}` `{ role }` | same |
| Figures and charts | computed from the rows above | computed from your own rows |
| Directory totals (transactions, failed, volume) | not in the directory route yet — the columns show `—` | `—` |

Nothing is mixed: when the staff routes answer the panel is bank-wide, and when they do not the page says which route is missing rather than filling the gap.

## Still missing, in the order the console would notice

1. `GET /api/admin/stats` — day totals, success rate and the 14 day series aggregated in PostgreSQL, instead of counting the rows the console already fetched.
2. Per-customer aggregates in `GET /api/admin/users` — `transactionCount`, `failedCount`, `settledVolume` — so the directory's three `—` columns come alive, and the table can sort by "most failures".
3. An audit trail for staff writes. A PIN reset or a freeze is anonymous today: the token says who, but nothing records it.
4. Server-side search over every page. The console reads the first 100 of each list; deeper pages, sorting and CSV export all want a counted, filtered query rather than a cursor walk.

## Tests

There are no unit tests yet. `npm run build` type-checks every route, and the console was walked end to end twice: against a stub that serves the staff routes (live directory, bank ledger, freeze, PIN reset, a refused close) and against one that does not (the sample fallbacks and their banners). The staff routes themselves have their own suite in `apps/bank` — `AdminUsersApiTests` and `AdminTransactionsApiTests` — which run in CI against PostgreSQL.
