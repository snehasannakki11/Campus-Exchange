<h1 align="center">🎓 Campus Exchange</h1>
<h4 align="center">PostgreSQL database for a campus task marketplace with bidding, escrow, and dispute resolution</h4>

<p align="center">
  <img src="https://img.shields.io/badge/PostgreSQL-316192?style=for-the-badge&logo=postgresql&logoColor=white" alt="PostgreSQL">
  <img src="https://img.shields.io/badge/Workflow-PL%2FpgSQL-167D68?style=for-the-badge" alt="PL/pgSQL workflow">
  <img src="https://img.shields.io/badge/SQL-27%20Queries-B87414?style=for-the-badge" alt="27 SQL queries">
</p>

---

## 🚀 Overview

**Campus Exchange** models a marketplace where campus members post tasks and exchange virtual credits for work. Members can act as requesters or providers. PostgreSQL manages the task lifecycle, records credit transfers, and supplies reporting views.

**Project at a glance** · 22 tables · 52 synthetic members · 200 tasks over 90 days · 27 SQL queries

## 📚 Project Documentation

| Document | What it covers |
| --- | --- |
| [Project motivation](PROJECT_MOTIVATION.md) | The campus problem, virtual credits, and why the workflow fits PostgreSQL |
| [Full ER diagram](ER_DIAGRAM.md) | All 22 tables and 37 foreign-key relationships across three diagrams |
| [Normalization notes](NORMALIZATION.md) | Candidate keys, functional dependencies, normal forms, and how stored balances and task state stay consistent |
| [PostgreSQL query results](QUERY_RESULTS.md) | Actual output for all 27 queries, including row counts and empty results |

## ✨ Core Database Architecture

### 1. Campus Members

- **Wallets and skills.** New members receive 500 credits from the reserve. Skill tags connect providers to open tasks.
- **Fixed-price and bidding modes.** The first eligible provider can claim a fixed-price task. On a bidding task, the requester selects a quote and escrow adjusts to the agreed price.
- **Escrow and settlement.** Posting a task holds its budget in a dedicated escrow wallet. Approval releases the payout and moves a 5% fee, rounded down to a whole credit, into a fee sink. A scheduled call to `settle_overdue()` can settle undisputed submissions after 24 hours.
- **Extensions and cancellation.** One participant can propose a new deadline for the other to approve. Once a provider is assigned, cancellation requires both participants' consent and returns the held credits.
- **Reviews and activity.** Bilateral reviews inform trust and rating metrics. Completed tasks earn XP. Comments, votes, notifications, and state events record marketplace activity.

| Path | Task states |
| --- | --- |
| Approval | `open` → `assigned` → `submitted` → `completed` |
| Automatic settlement | `submitted` → `auto_completed` |
| Dispute | `assigned` or `submitted` → `disputed` → `resolved` |
| Cancellation | `open`, `assigned`, or `submitted` → `cancelled` |

### 2. Moderators

- **Role-based permissions.** Staff roles control who can resolve disputes. An eligible moderator must be outside the task being reviewed.
- **Dispute evidence and payouts.** Participants can attach evidence. The moderator can refund the requester, pay the provider, or split the escrow between them. Each movement is recorded in the ledger.

### 3. Marketplace Analytics

- **Read views.** Browse open listings and the provider leaderboard.
- **27 SQL queries.** Explore category pricing, skill demand and supply, bidder activity, wallet transfers, escrow exposure, turnaround time, and dispute decisions.

## 🪟 Window Function Examples

| Query | Window function | Analysis |
| --- | --- | --- |
| 08 | `SUM() OVER (ORDER BY … ROWS …)` | Track a member's running balance in transfer order. |
| 13 | `DENSE_RANK()` | Rank providers by XP and rating, sharing ranks for ties without leaving gaps. |
| 14 | `ROW_NUMBER()` and `LAG()` | Order quotes within each listing and compare each quote with the previous one. |
| 24 | `SUM() OVER ()` | Calculate each category's share of marketplace fees without collapsing the category rows. |

## 🧩 Data Model

This overview shows the central relationships. The [full ER diagram](ER_DIAGRAM.md) also covers skills, permissions, attachments, reviews, and activity.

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

The schema separates wallet accounts from transfer history and stores skills and permissions in link tables. Workflow functions use row locks for competing transitions and write balance changes and ledger entries in the same transaction.

## 🗂️ Repository Structure

| File | Purpose |
| --- | --- |
| [schema.sql](schema.sql) | 22 PostgreSQL tables, constraints, and indexes |
| [workflow.sql](workflow.sql) | PL/pgSQL functions, state history trigger, and read views |
| [seed.sql](seed.sql) | 52 synthetic members and 200 tasks covering all eight states, with a 90-day event history |
| [queries.sql](queries.sql) | 27 read-only examples for marketplace analysis |
| [verify.sql](verify.sql) | Assertions for event chronology, wallet balances, escrow, fees, and rejected operations |
| [setup.sql](setup.sql) | Loads the schema, workflows, and fixtures and runs the assertions |

## ▶️ Run Locally

With PostgreSQL running, use a fresh database and run these commands from the repository directory.

```sh
createdb campus_exchange_demo
psql -X -d campus_exchange_demo -f setup.sql
psql -X -v ON_ERROR_STOP=1 -d campus_exchange_demo -f queries.sql
```

`setup.sql` loads the schema, workflow functions, and synthetic data, then runs the validation checks. The checks passed and all 27 queries ran on PostgreSQL via PGlite. See the [results log](QUERY_RESULTS.md) for the recorded output.

## 📊 Findings from the 90-Day Sample

- **Design took the longest to complete.** Across 42 completed design tasks, the median time from posting to closure was **91.11 hours**. Campus errands were the fastest category at **25.80 hours** across 23 completions. See query 23.
- **Fixed-price listings matched slightly more often.** A provider was assigned on **112 of 122 fixed-price listings (91.80%)**, compared with **69 of 78 bidding listings (88.46%)**. See query 20.
- **Illustration had the most open demand.** Six open listings requested Illustration, and 13 active members listed it as a skill. Hardware followed with five open listings and 13 tagged members. See query 27.

These findings describe the synthetic seed scenario. The [query results](QUERY_RESULTS.md) include the counts behind each comparison.

## 🧪 Sample Scenarios

| Scenario | Expected ledger movements |
| --- | --- |
| Fixed-price task approved | Hold 100 credits, pay 95 to the provider, and transfer 5 to the fee sink. |
| Bid accepted below budget | Hold 100 credits, refund 20 when the 80-credit quote is accepted, then settle the remaining 80. |
| Dispute with a split | Hold 120 credits after a bid adjustment, award 70 gross to the provider, transfer 3 of that award to the fee sink, and refund 50 to the requester. |
| Mutual cancellation | The first consent leaves the task assigned. The second closes it and refunds all 90 held credits. |

This database prototype uses synthetic data and virtual credits. A deployment would supply authentication, database grants, file storage, and scheduling for automatic settlement.
