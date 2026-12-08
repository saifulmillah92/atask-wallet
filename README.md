# Atask Wallet API

An internal wallet transactional system built as a Rails JSON API. Every User,
Team and Stock owns a wallet, and money moves between wallets as database
records; balances are always calculated by summing those records.

The work is delivered phase by phase, one pull request per phase.

## Requirements

| Tool       | Version |
| ---------- | ------- |
| Ruby       | 3.3.14 (see `.ruby-version`) |
| PostgreSQL | 14 or newer |
| Bundler    | 2.6+ |

## Setup

```bash
bin/setup --skip-server
```

This installs the gems and creates the development and test databases. It
connects to PostgreSQL through the local socket as your OS user by default.
To point it somewhere else, set `DATABASE_URL`, for example:

```bash
DATABASE_URL=postgres://user:password@localhost:5432/atask_wallet_development bin/setup --skip-server
```

The stock price endpoints call a RapidAPI service, so they need your own
key in `RAPIDAPI_KEY` (see [Stock prices](#stock-prices)). Everything else,
including the full test suite, works without it.

```bash
export RAPIDAPI_KEY=your-key  # e.g. in ~/.zshrc
```

`bin/setup` also loads demo data from `db/seeds.rb` (safe to run again with
`bin/rails db:seed`):

| Record | Details |
| ------ | ------- |
| Users  | `admin@example.com` (admin), `alice@example.com`, `bob@example.com`, all with the password `password` |
| Team   | Engineering: Alice is a manager, Bob a member |
| Stocks | TCS, INFY, RELIANCE |
| Money  | Deposits to Alice (1,000,000) and Bob (500,000), Alice → Engineering 250,000, Bob withdraws 50,000 |

Every user, team and stock gets its own wallet automatically, plus one
`external` system wallet that stands for money outside the system.

Start the server:

```bash
bin/rails server
```

`GET /up` returns 200 when the app is running.

## How money is recorded

Money only moves through three kinds of `WalletTransaction` (single-table
inheritance on the `type` column):

| Type       | `source_wallet` | `target_wallet` | Meaning |
| ---------- | --------------- | --------------- | ------- |
| `Credit`   | nil             | required        | Money comes into the system (deposit) |
| `Debit`    | required        | nil             | Money leaves the system (withdrawal) |
| `Transfer` | required        | required, different | Money moves between two wallets |

Each transaction is posted as two `LedgerEntry` legs (one debit, one credit,
same amount) inside the same database transaction. Credits and debits use the
`external` wallet as their other leg, so the ledger always balances: total
debits equal total credits.

A wallet's balance is never stored. It is the sum of its legs
(credits minus debits), so it can always be recalculated from history.

The history can't be changed:

- Records are read-only in Rails once saved.
- PostgreSQL triggers reject every `UPDATE` and `DELETE` on
  `wallet_transactions` and `ledger_entries`, even from raw SQL.
- `CHECK` constraints repeat the wallet rules above, positive amounts and
  valid directions, so bad rows can't be inserted by bypassing the models.

`db/schema.rb` can't record database triggers, so they live in
`db/seeders/ledger_immutability.rb` instead of a migration. It is safe to run
any number of times: `bin/rails db:seed` installs them in development and
production, and the spec suite installs them before it runs. After loading
the schema into a new database, run `bin/rails db:seed` to get them back.

## Moving money

Nothing creates a `Credit`, `Debit` or `Transfer` directly. Every movement
goes through one service:

```ruby
MoneyMovement.call(type: :transfer, source: alice.wallet, target: bob.wallet,
                   amount: "30.00", idempotency_key: "req-123", actor: alice)
```

It runs these steps in order:

1. **Permission** (`WalletPolicy`): may the actor take money out of the
   source wallet, or deposit into the target?
2. **Idempotency:** if the key was used before with the same parameters, it
   returns that original movement instead of moving money again. The same key
   with different parameters raises `ApiError::IdempotencyConflict`.
3. **One database transaction:**
   - lock the source wallet (`SELECT … FOR NO KEY UPDATE`);
   - validate, including the balance check, now that no one else can take
     money out of that wallet;
   - save the movement and its two ledger legs.

| Wallet owner   | Deposit into it    | Withdraw or transfer out of it |
| -------------- | ------------------ | ------------------------------ |
| The user       | yes                | yes                            |
| A team         | any team member    | team managers only             |
| A stock        | admins only        | admins only                    |
| Any other user | no (transfers only) | no                            |

Admins may act on every wallet. Anyone may receive a transfer.

Only the source wallet is locked, because only its balance is checked.
Deposits lock nothing, so they never queue behind each other. The lock is
`FOR NO KEY UPDATE` rather than `FOR UPDATE`: inserting a ledger entry checks
its foreign key with a `KEY SHARE` lock on the wallet, which `FOR UPDATE`
would block, and A → B and B → A transfers would then deadlock.

## Design decisions

- **Double-entry ledger.** Each movement writes two `ledger_entries`, one
  debit and one credit. Single-entry rows would hold the same information;
  double-entry also makes it checkable (total debits equal total credits,
  and `external` equals the sum of all owned wallets), gives every wallet
  the same balance rule, and gives each wallet an ordered statement.
- **Balances are summed, never stored**, as the brief asks. An index on
  `[wallet_id, direction]` that includes `amount` keeps the sum cheap.
- **An `external` system wallet** stands in for the brief's nil source or
  target, so deposits and withdrawals balance like transfers.
- **History is append-only.** Read-only models, database triggers and
  `CHECK` constraints together stop edits, even from raw SQL. A mistake is
  fixed with a new, opposite movement, as a bank would.
- **ACID under concurrency.** One service, `MoneyMovement`, moves all money
  inside one database transaction, locking only the source wallet with
  `FOR NO KEY UPDATE` (see [Moving money](#moving-money)). Specs run real
  parallel requests: concurrent withdrawals never overdraw, and opposite
  transfers never deadlock.
- **Idempotency keys** are required on every money request, so a retried
  request never moves money twice.
- **Money is `decimal(20,2)` in one currency (IDR)**, and the API returns
  amounts as strings, so nothing is rounded through a float.
- **Sign-in without gems:** PBKDF2 passwords from OpenSSL and a `sessions`
  table of hashed bearer tokens. Unlike a JWT, a session can be revoked
  the moment the user signs out.
- **Thin layers:** controllers read the request and render; services hold
  the logic and permission checks; output classes only shape JSON and run
  no queries. List queries are `strict_loading`, so an N+1 raises.
- **Kept out on purpose:** sign-up (users are seeded), balance snapshots,
  and a checksum chain over the ledger. The triggers already prevent edits,
  so a chain would only detect what can't happen.

## Running the checks

```bash
bundle exec rspec        # specs, with a coverage report in coverage/
bin/rubocop              # style
bin/brakeman --no-pager  # security static analysis
bin/bundler-audit        # known vulnerabilities in gems
```

CI runs all four on every pull request (`.github/workflows/ci.yml`).

## API conventions

- Every endpoint lives under `/api/v1` and speaks JSON.
- Every error, including unknown routes, uses one envelope:

```json
{ "error": { "code": "not_found", "message": "Wallet not found", "details": {} } }
```

`code` is stable and meant for clients to branch on; `message` is for humans.

| HTTP | `code`                 | When |
| ---- | ---------------------- | ---- |
| 400  | `bad_request`          | A required parameter or the `Idempotency-Key` header is missing |
| 401  | `unauthenticated`      | Missing, expired or revoked token; wrong email or password |
| 403  | `forbidden`            | You may not see or move money in that wallet |
| 404  | `not_found`            | Unknown record or route |
| 409  | `idempotency_conflict` | The `Idempotency-Key` was already used for a different request |
| 422  | `insufficient_funds`   | The source wallet balance is too low |
| 422  | `validation_failed`    | A model rule fails; `details` lists errors per field |
| 429  | `rate_limited`         | More than 10 sign-in attempts in 3 minutes from one IP |
| 500  | `internal_error`       | Anything unexpected (production only) |
| 502  | `upstream_error`       | The stock price API failed, timed out or its quota is used up |

## Signing in

There is no sign-up; sign in as a seeded user. Passwords are hashed with
PBKDF2-HMAC-SHA256 from Ruby's OpenSSL (no bcrypt or auth gem). A sign-in
returns a random bearer token once; the database keeps only its SHA-256
digest. Tokens last 12 hours.

```bash
curl -X POST localhost:3000/api/v1/auth -H 'Content-Type: application/json' \
  -d '{"email":"alice@example.com","password":"password"}'
# => {"token":"…","expires_at":"…","user":{…},"wallet":{…},"teams":[…]}
```

Send the token on every other request as `Authorization: Bearer <token>`.

## Endpoints

All under `/api/v1`. Amounts are strings with two decimals (`"100.50"`).

| Method | Path | Does |
| ------ | ---- | ---- |
| POST   | `/auth` | Sign in (`email`, `password`) |
| GET    | `/auth` | Check the token: the user, their wallet, teams and `expires_at`, or 401 |
| DELETE | `/auth` | Sign out (revokes this token) |
| GET    | `/wallets/:id` | Owner, currency and live balance |
| GET    | `/wallets/:id/transactions` | History, newest first, with each entry's running balance (`page`, `per_page` up to 100) |
| POST   | `/wallets/:id/deposits` | Deposit (`amount`, optional `description`) |
| POST   | `/wallets/:id/withdrawals` | Withdraw (`amount`, optional `description`) |
| POST   | `/transfers` | Transfer (`source_wallet_id`, `target_wallet_id`, `amount`) |
| GET    | `/transactions/:id` | One movement with its two ledger entries |
| GET    | `/stocks/:symbol/price` | A stock's latest price |
| GET    | `/stocks/prices` | With `?symbols=TCS,INFY`: those stocks' prices; without: every stock in the system |

Deposits, withdrawals and transfers need an `Idempotency-Key` header. Sending
the same request again with the same key returns the original movement
instead of moving money twice.

You can see a wallet, its history and its movements if you may deposit into
it: your own wallet, your teams' wallets, and every wallet for admins.

```bash
TOKEN=…  # from POST /auth
curl localhost:3000/api/v1/auth -H "Authorization: Bearer $TOKEN"

curl -X POST localhost:3000/api/v1/transfers \
  -H "Authorization: Bearer $TOKEN" -H "Idempotency-Key: $(uuidgen)" \
  -H 'Content-Type: application/json' \
  -d '{"source_wallet_id":3,"target_wallet_id":4,"amount":"25.00"}'
```

## Stock prices

`lib/latest_stock_price` is a small client library, built as a real gem
(`lib/latest_stock_price.gemspec`) on Ruby's standard library only
(`net/http`, `json`). The app loads it through Bundler like any other gem
(`gem "latest_stock_price", path: "lib"`), and `gem build` in `lib/`
packages it for publishing as is.

```ruby
client = LatestStockPrice.client
client.price("TCS")                      # => #<data Quote symbol="TCS", price=2673.0, as_of=...>
client.prices(%w[TCS INFY])              # one Quote per symbol
client.price_all(%w[TCS INFY RELIANCE])  # every stock the caller holds
```

It uses the [Live Share Price for Stocks](https://rapidapi.com/vijaysairamv/api/live-share-price-for-stocks)
API on RapidAPI (NSE and BSE stocks, prices in INR). The API named in the
brief, `suneetk92/latest-stock-price`, no longer exists: RapidAPI answers
"API not found" for it.

Live Share Price for Stocks has no endpoint that returns every stock (its
stock search needs at least three letters and returns no prices), so
`price_all` prices the symbols you pass, and the app passes every stock in
its `stocks` table. Failures raise typed errors:
`AuthError`, `RateLimitError`, `NotFoundError`, `TimeoutError`, all
subclasses of `LatestStockPrice::Error`.

To call the real API, subscribe to it on RapidAPI (the free plan is enough),
copy your key from its page, and start the server with it:

```bash
RAPIDAPI_KEY=your-key bin/rails server
```

Without a key, the stock endpoints return `502 upstream_error`.

```bash
curl localhost:3000/api/v1/stocks/TCS/price -H "Authorization: Bearer $TOKEN"
# => {"symbol":"TCS","price":"2673.00","as_of":"2026-12-08T09:59:00.000Z"}
```

The free plan allows only 10 live prices per day, so the app caches each
result for 60 seconds. The specs never call the API: they use WebMock with
recorded responses in `spec/fixtures/files/latest_stock_price`.

