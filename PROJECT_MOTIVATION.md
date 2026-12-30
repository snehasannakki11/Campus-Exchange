# 🎯 Why Campus Exchange Exists

## The problem with arranging small campus jobs

A student club may need a flyer by Friday. Another student may have the design skills and want help setting up lab equipment next week. A group chat can introduce them, but once the messages pile up it becomes hard to find open requests, compare offers, or check what both sides agreed to.

Small jobs also need a clear way to handle payment and disagreements. A requester wants to know when credits will be released. A provider wants to know the credits are available before starting. If the work is disputed, a moderator needs the original terms, the submission, and a record of what happened.

## A campus marketplace with virtual credits

Campus Exchange gives each member a wallet with 500 starter credits. The same member can spend credits on a task and earn credits by completing one. Requesters can offer a fixed price for well-defined tasks or invite bids when the work could be priced several ways.

Posting a task moves its budget into escrow. Accepting a bid adjusts the held amount to match the quote. A completed task releases the payout, while a cancellation or dispute decision can return some or all of the credits to the requester. The transfer ledger records what moved, where it went, and why.

## Why skills and reputation matter

Skill tags help members find work they can do. Bilateral reviews give future participants more context about past work, and completed tasks contribute to XP and progression tiers. If a review cannot resolve a disagreement about payment, the dispute workflow lets a moderator review evidence and record a settlement.

## Why PostgreSQL

A single task can affect the listing, two member wallets, the escrow wallet, and the transfer ledger. Those updates need to succeed together. Campus Exchange uses PostgreSQL transactions and row locks for the workflow, with primary keys, foreign keys, and uniqueness constraints to enforce relationships such as one accepted bid and one dispute record per listing.

The same schema supports practical questions. Which skills are in demand? How long do listings wait for an offer? How many credits are still in escrow? The repository includes 27 SQL queries and their output from a PostgreSQL run on synthetic data.

## Explore the design

- [ER diagram](ER_DIAGRAM.md) shows how members, listings, bids, wallets, and disputes fit together.
- [Normalization notes](NORMALIZATION.md) explain the keys, dependencies, and stored values.
- [Query results](QUERY_RESULTS.md) show what the synthetic listings reveal about marketplace activity.
