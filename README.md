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

`bin/setup` also loads demo data from `db/seeds.rb` (safe to run again with
`bin/rails db:seed`):

| Record | Details |
| ------ | ------- |
| Users  | `admin@example.com` (admin), `alice@example.com`, `bob@example.com` |
| Team   | Engineering: Alice is a manager, Bob a member |
| Stocks | TCS, INFY, RELIANCE |

Every user, team and stock gets its own wallet automatically, plus one
`external` system wallet that later phases use as the other side of
deposits and withdrawals.

Start the server:

```bash
bin/rails server
```

`GET /up` returns 200 when the app is running.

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

| HTTP | `code`              | When |
| ---- | ------------------- | ---- |
| 400  | `bad_request`       | A required parameter is missing |
| 404  | `not_found`         | Unknown record or route |
| 422  | `validation_failed` | A model rule fails; `details` lists errors per field |
| 500  | `internal_error`    | Anything unexpected (production only) |

More codes are added by later phases.
