# Campus Exchange ER Diagram

This is the logical ER diagram for the 22 tables in the `campus_exchange` PostgreSQL schema. The three views group tables by responsibilities. An entity shown in more than one diagram refers to the same table.

The diagrams show keys and selected attributes. A circle marks an optional relationship, a bar marks one, and a crow's foot marks many. A solid line indicates that the parent foreign key is part of the child's primary key. See [schema.sql](schema.sql) for the full column definitions.

## 1. Members, tasks, and bids

```mermaid
erDiagram
    MEMBERS {
        integer member_id PK
        text handle UK
        boolean active
    }
    CATEGORIES {
        integer category_id PK
        text name UK
    }
    SKILLS {
        integer skill_id PK
        text name UK
    }
    MEMBER_SKILLS {
        integer member_id PK, FK
        integer skill_id PK, FK
    }
    LISTINGS {
        integer listing_id PK
        integer requester_id FK
        integer provider_id FK
        integer category_id FK
        text mode
        text state
        integer budget
        integer agreed_credits
    }
    LISTING_SKILLS {
        integer listing_id PK, FK
        integer skill_id PK, FK
    }
    BIDS {
        integer bid_id PK
        integer listing_id FK
        integer bidder_id FK
        integer quote
        text status
    }

    MEMBERS ||--o{ MEMBER_SKILLS : has
    SKILLS ||--o{ MEMBER_SKILLS : describes
    MEMBERS ||..o{ LISTINGS : requests
    MEMBERS |o..o{ LISTINGS : provides
    CATEGORIES ||..o{ LISTINGS : classifies
    LISTINGS ||--o{ LISTING_SKILLS : requires
    SKILLS ||--o{ LISTING_SKILLS : describes
    LISTINGS ||..o{ BIDS : receives
    MEMBERS ||..o{ BIDS : places
```

Every listing has one requester and one category. The provider is optional until assignment. A bidder can have one bid per listing, and the partial unique index permits at most one accepted bid per listing.

## 2. Wallets, escrow, and moderation

```mermaid
erDiagram
    MEMBERS {
        integer member_id PK
    }
    LISTINGS {
        integer listing_id PK
    }
    WALLET_ACCOUNTS {
        integer wallet_id PK
        integer member_id FK, UK
        integer listing_id FK, UK
        text kind
        bigint balance
    }
    WALLET_TRANSFERS {
        bigint transfer_id PK
        text reference UK
        integer source_wallet FK
        integer destination_wallet FK
        integer listing_id FK
        bigint credits
        text reason
    }
    STAFF_ROLES {
        integer role_id PK
        text name UK
        integer stipend_credits
    }
    PERMISSIONS {
        text permission_code PK
    }
    STAFF_ROLE_PERMISSIONS {
        integer role_id PK, FK
        text permission_code PK, FK
    }
    STAFF_MEMBERS {
        integer member_id PK, FK
        integer role_id FK
    }
    DISPUTES {
        integer listing_id PK, FK
        integer raised_by FK
        integer decided_by FK
        integer provider_gross
    }

    MEMBERS |o..o| WALLET_ACCOUNTS : owns_member_wallet
    LISTINGS |o..o| WALLET_ACCOUNTS : has_escrow
    WALLET_ACCOUNTS ||..o{ WALLET_TRANSFERS : sends
    WALLET_ACCOUNTS ||..o{ WALLET_TRANSFERS : receives
    LISTINGS |o..o{ WALLET_TRANSFERS : accounts_for
    MEMBERS ||--o| STAFF_MEMBERS : may_be
    STAFF_ROLES ||..o{ STAFF_MEMBERS : assigns
    STAFF_ROLES ||--o{ STAFF_ROLE_PERMISSIONS : grants
    PERMISSIONS ||--o{ STAFF_ROLE_PERMISSIONS : identifies
    LISTINGS ||--o| DISPUTES : may_have
    MEMBERS ||..o{ DISPUTES : raises
    STAFF_MEMBERS |o..o{ DISPUTES : decides
```

The two wallet ownership links are conditional. A member wallet references one member, an escrow wallet references one listing, and the reserve and fee sink reference neither. A transfer always has separate source and destination wallets. Starter credits have no listing. A dispute uses its listing ID as its primary key, and its moderator is optional until a decision is recorded.

## 3. Reviews, deadlines, and activity

```mermaid
erDiagram
    MEMBERS {
        integer member_id PK
    }
    LISTINGS {
        integer listing_id PK
    }
    ATTACHMENTS {
        bigint attachment_id PK
        integer listing_id FK
        integer uploaded_by FK
        text context
        text object_key
    }
    EXTENSIONS {
        bigint extension_id PK
        integer listing_id FK
        integer requested_by FK
        timestamptz proposed_due_at
        text status
    }
    MUTUAL_CANCELLATION {
        integer listing_id PK, FK
        integer member_id PK, FK
        timestamptz consented_at
    }
    REVIEWS {
        integer listing_id PK, FK
        integer reviewer_id PK, FK
        integer reviewee_id FK
        integer stars
    }
    LISTING_EVENTS {
        bigint event_id PK
        integer listing_id FK
        text from_state
        text to_state
    }
    COMMENTS {
        bigint comment_id PK
        integer listing_id FK
        integer author_id FK
    }
    COMMENT_VOTES {
        bigint comment_id PK, FK
        integer member_id PK, FK
        smallint vote
    }
    NOTIFICATIONS {
        bigint notification_id PK
        integer member_id FK
        integer listing_id FK
        timestamptz read_at
    }

    LISTINGS ||..o{ ATTACHMENTS : references
    MEMBERS ||..o{ ATTACHMENTS : uploads
    LISTINGS ||..o{ EXTENSIONS : receives
    MEMBERS ||..o{ EXTENSIONS : requests
    LISTINGS ||--o{ MUTUAL_CANCELLATION : receives
    MEMBERS ||--o{ MUTUAL_CANCELLATION : consents
    LISTINGS ||--o{ REVIEWS : receives
    MEMBERS ||--o{ REVIEWS : writes
    MEMBERS ||..o{ REVIEWS : is_reviewed_in
    LISTINGS ||..o{ LISTING_EVENTS : records
    LISTINGS ||..o{ COMMENTS : hosts
    MEMBERS ||..o{ COMMENTS : writes
    COMMENTS ||--o{ COMMENT_VOTES : receives
    MEMBERS ||--o{ COMMENT_VOTES : casts
    MEMBERS ||..o{ NOTIFICATIONS : receives
    LISTINGS |o..o{ NOTIFICATIONS : concerns
```

The unique index allows only one pending extension per listing. The review key permits one review per reviewer on a listing. Workflow functions identify the other participant as the review recipient and limit cancellation and extension actions to participants.

For candidate keys, functional dependencies, and stored values that the workflow keeps in sync, see [NORMALIZATION.md](NORMALIZATION.md).
