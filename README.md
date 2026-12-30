# Campus Exchange

Campus Exchange is a standalone PostgreSQL project for a campus task marketplace. A member can post work, take a fixed-price task, or bid on a task. The database holds credits in escrow, records each transfer, and supports settlement, refunds, and moderated disputes.

## Run the project

Use a running PostgreSQL server with the `createdb` and `psql` clients. Run these commands from the project directory. Setup expects a fresh database.

```sh
createdb campus_exchange_demo
psql -X -d campus_exchange_demo -f setup.sql
psql -X -v ON_ERROR_STOP=1 -d campus_exchange_demo -f queries.sql
```

Setup creates the schema and workflow, loads an isolated demonstration dataset, and runs the assertions in `verify.sql`. Run the query file to explore the resulting data.

## Workflows

| Area | Behavior |
| --- | --- |
| Membership | A new member gets a wallet and 500 starter credits transferred from the reserve. Members can list skills and act as buyers and providers. |
| Posting and bids | Posting holds the budget in a listing-specific escrow wallet. On a fixed-price task, the first eligible claim wins. On a bidding task, the requester chooses a pending quote and escrow adjusts up or down to match it. |
| Submission and settlement | The provider submits an attachment reference. The requester can approve, or a scheduled caller can run `campus_exchange.settle_overdue()` to settle undisputed submissions after 24 hours. |
| Fees and refunds | Settlement sends the provider the agreed payout minus a 5% fee, rounded down to a whole credit. Fee credits move to a separate sink. Cancellation refunds the remaining escrow to the requester. |
| Disputes | Either participant can open a dispute on assigned or submitted work and attach evidence. An authorized moderator outside the task can award the provider some or all of the escrow, with the remainder refunded to the requester. |
| Deadlines and cancellation | One participant can propose a later deadline for the other to approve. The requester can cancel an open posting. Assigned or submitted work requires both participants to consent. |
| Reputation and activity | Bilateral reviews feed rating and trust metrics. Completed tasks earn XP and progression tiers. Comments, votes, state events, and notifications record activity. |
| Analytics | 27 queries cover skills, pricing, wallet history, escrow, bid status, recommendations, reputation, matching rates, moderation, fees, and demand versus supply. |

## Data model

```mermaid
erDiagram
    MEMBERS ||--o{ LISTINGS : posts
    CATEGORIES ||--o{ LISTINGS : classifies
    LISTINGS ||--o{ BIDS : receives
    MEMBERS ||--o{ BIDS : submits
    LISTINGS ||--o| WALLET_ACCOUNTS : holds_escrow
    MEMBERS ||--o| WALLET_ACCOUNTS : has_wallet
    WALLET_ACCOUNTS ||--o{ WALLET_TRANSFERS : sends
    WALLET_ACCOUNTS ||--o{ WALLET_TRANSFERS : receives
    LISTINGS ||--o| DISPUTES : can_raise
    LISTINGS ||--o{ REVIEWS : receives
    LISTINGS ||--o{ LISTING_EVENTS : tracks
    STAFF_ROLES ||--o{ STAFF_MEMBERS : assigns
    STAFF_MEMBERS ||--o{ DISPUTES : decides
```

The model separates classifications, skill links, work states, account balances, and transfer history. Bid decisions and state transitions use row locks. Wallet mutation and the audit entry occur in the same transaction.

## Sample scenarios to explain

- **Fixed-price approval.** Listing 1 holds 100 credits, pays 95 to the provider, and transfers 5 to the fee sink.
- **Bid accepted below budget.** Listing 2 holds 100 credits, accepts an 80-credit bid, refunds 20, and settles the remaining 80.
- **Disputed bid accepted above budget.** Listing 4 increases escrow from 75 to 120. The moderator awards 70 gross to the provider, of which 3 goes to fees, and refunds 50 to the requester.
- **Mutual cancellation.** Listing 5 stays assigned after the first consent. The second consent closes the task and refunds its 90 credits.

## Files

- [setup.sql](setup.sql) runs schema, workflow, seed data, and checks with `psql`.
- [schema.sql](schema.sql) defines the relational model, constraints, and indexes.
- [workflow.sql](workflow.sql) implements state transitions, escrow operations, and read views.
- [seed.sql](seed.sql) supplies 12 synthetic members and 10 tasks covering all eight states.
- [verify.sql](verify.sql) checks credit conservation, outstanding escrow, settlement fees, and rejected operations.
- [queries.sql](queries.sql) provides 27 read-only SQL examples.

## Scope

This is a database prototype. Its workflow functions take actor IDs from a trusted application or operator. An application deployment would authenticate users, limit table and internal function grants, and schedule the automatic settlement job. Attachments are stored as references and credits have no cash value. Public listing and leaderboard views are query surfaces that a host can expose with appropriate grants.

## Design decisions

- Skill membership and listing requirements are many-to-many relationships. Separate link tables avoid lists stored inside text columns.
- Staff stipends belong to a role. Permissions use a role-to-permission link, so adding a permission does not require duplicating staff records.
- Wallet balances are stored for fast balance checks and updated only alongside ledger writes in the workflow. The fee sink stays in the total-credit reconciliation while its balance is unavailable for spending.
- The listing stores the current provider and agreed amount as the task's settlement terms. The accepted bid remains available for comparison with competing quotes.
- Trust, rating averages, XP, and tiers are computed from reviews and completed work. The read view avoids having to rewrite member records whenever a review is added.
