# Campus Exchange Normalization Notes

This document describes the functional dependencies and normal forms of the 22 base tables in [schema.sql](schema.sql). It assumes the marketplace rules implemented in [workflow.sql](workflow.sql). [ER_DIAGRAM.md](ER_DIAGRAM.md) shows the corresponding relationships.

## Functional dependencies and keys

In the table below, an arrow means the values on the left determine the values on the right. “Remaining attributes” means the other columns of that relation. An alternate key is an unconditional unique, non-null identifier. Nullable unique columns and partial unique indexes are listed separately.

| Relation | Primary key | Functional dependencies and alternate keys |
| --- | --- | --- |
| `members` | `member_id` | `member_id → handle, active, joined_at`. The unique, non-null `handle` is an alternate key. |
| `categories` | `category_id` | `category_id → name`. The unique, non-null `name` is an alternate key. |
| `skills` | `skill_id` | `skill_id → name`. The unique, non-null `name` is an alternate key. |
| `member_skills` | `(member_id, skill_id)` | Key-only relation. The pair identifies a member's association with one skill. |
| `listings` | `listing_id` | `listing_id →` remaining attributes, including requester, category, mode, budget, lifecycle state, and assigned terms. |
| `listing_skills` | `(listing_id, skill_id)` | Key-only relation. The pair identifies one skill associated with one listing. |
| `bids` | `bid_id` | Both `bid_id` and the unique, non-null pair `(listing_id, bidder_id)` determine the remaining attributes. |
| `wallet_accounts` | `wallet_id` | `wallet_id → kind, member_id, listing_id, balance`. Ownership and system-wallet uniqueness are conditional. |
| `wallet_transfers` | `transfer_id` | Both `transfer_id` and the unique, non-null `reference` determine the remaining attributes. |
| `staff_roles` | `role_id` | `role_id → name, stipend_credits`. The unique, non-null `name` is an alternate key. |
| `permissions` | `permission_code` | Key-only relation. |
| `staff_role_permissions` | `(role_id, permission_code)` | Key-only relation. The pair identifies one permission granted to one role. |
| `staff_members` | `member_id` | `member_id → role_id`. Role name and stipend are stored in `staff_roles`. |
| `disputes` | `listing_id` | `listing_id → raised_by, explanation, opened_at, decided_by, decided_at, provider_gross`. One dispute record is allowed per listing. |
| `attachments` | `attachment_id` | `attachment_id → listing_id, uploaded_by, context, object_key, uploaded_at`. |
| `extensions` | `extension_id` | `extension_id → listing_id, requested_by, proposed_due_at, status, requested_at`. A listing may have several historical extensions. |
| `mutual_cancellation` | `(listing_id, member_id)` | `(listing_id, member_id) → consented_at`. The timestamp belongs to the specific member's consent on that listing. |
| `reviews` | `(listing_id, reviewer_id)` | `(listing_id, reviewer_id) → reviewee_id, stars, feedback, created_at`. The same listing can have a review in each direction. |
| `listing_events` | `event_id` | `event_id → listing_id, from_state, to_state, recorded_at`. Repeated events for a listing have separate identities. |
| `comments` | `comment_id` | `comment_id → listing_id, author_id, body, created_at`. Multiple members can comment on the same listing. |
| `comment_votes` | `(comment_id, member_id)` | `(comment_id, member_id) → vote`. The value records one member's vote on one comment. |
| `notifications` | `notification_id` | `notification_id → member_id, listing_id, message, created_at, read_at`. A notification may have no listing. |

## First normal form

Each table has a primary key and scalar attributes. Repeating data appears as multiple rows. The design stores skills in `member_skills` and `listing_skills`, permission grants in `staff_role_permissions`, and attachments, bids, votes, and events in their own relations.

## Second normal form

For each candidate key with more than one attribute, the relation either contains only the key or its non-key attributes depend on the full key.

- A bid's quote belongs to a bidder on a specific listing. Neither `listing_id` nor `bidder_id` alone determines the quote.
- A review's rating belongs to the reviewer on a specific listing. One listing can receive two different ratings, and one reviewer can review several different listings.
- A vote and a cancellation timestamp depend on the full comment–member or listing–member pair, respectively.

## Third normal form and BCNF assessment

For the unconditional business dependencies listed above, every determinant is a candidate key or contains one. The modeled dependencies therefore satisfy 3NF and the stricter BCNF condition. This assessment uses the declared constraints and the documented business rules. A sample dataset alone cannot establish all possible dependencies.

The decomposition keeps these transitive dependencies outside operational rows.

- **Staff roles.** A staff member determines a role, and the role determines the stipend. The role table stores the stipend once, so changing it does not require updating every staff member.
- **Listing categories.** A listing determines its category ID, and the category ID determines the name. The listing references the category instead of repeating its name.
- **Reviews and reputation.** Individual reviews store their own ratings. The `member_reputation` view computes the average rating, trust score, completed-task count, XP, and tier across rows.

## Conditional uniqueness

| Constraint | Scope |
| --- | --- |
| Unique `wallet_accounts.member_id` | At most one member wallet per member. Escrow and system wallets have no member ID. |
| Unique `wallet_accounts.listing_id` | At most one escrow wallet per listing. Member and system wallets have no listing ID. |
| `one_system_wallet_per_kind` | At most one reserve and one fee sink. |
| `one_accepted_bid` | At most one bid with status `accepted` per listing. |
| `one_pending_extension` | At most one extension with status `pending` per listing. |

These rules restrict subsets of rows. For example, `listing_id` identifies a pending extension within the pending subset, but it does not identify an arbitrary historical extension.

## Stored state and consistency

Normalization addresses dependencies within relations. The workflow also keeps a few values synchronized across tables.

| Stored state | Consistency rule |
| --- | --- |
| Wallet balance and transfer history | The balance is stored for fast checks and changes in the same transaction as the transfer entry. The opening reserve is seeded separately. `verify.sql` checks credit conservation, fee totals, and outstanding escrow for the fixtures. |
| Listing state and listing events | The listing stores the current state for filtering, and a trigger appends state changes to history. |
| Agreed terms and accepted bids | The listing stores the provider and agreed credits used for settlement. In bidding mode the workflow sets these from the accepted bid; in fixed-price mode it uses the listing budget and the claiming member. |
| Review participants | The review stores both member IDs. The workflow derives the recipient as the listing's other participant. Foreign keys enforce existence, and participant eligibility is checked by the workflow. |

The database prototype relies on its workflow functions for these cross-table rules. A deployed application should restrict direct writes to workflow-managed tables.
