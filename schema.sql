BEGIN;
CREATE SCHEMA campus_exchange;
SET LOCAL search_path TO campus_exchange;

CREATE TABLE members (
    member_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    handle text NOT NULL UNIQUE,
    active boolean NOT NULL DEFAULT true,
    joined_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE categories (
    category_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL UNIQUE
);
CREATE TABLE skills (
    skill_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL UNIQUE
);
CREATE TABLE member_skills (
    member_id integer REFERENCES members,
    skill_id integer REFERENCES skills,
    PRIMARY KEY (member_id, skill_id)
);
CREATE TABLE listings (
    listing_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    requester_id integer NOT NULL REFERENCES members,
    category_id integer NOT NULL REFERENCES categories,
    title text NOT NULL,
    mode text NOT NULL CHECK (mode IN ('fixed', 'bidding')),
    budget integer NOT NULL CHECK (budget > 0),
    state text NOT NULL DEFAULT 'open' CHECK (state IN
        ('open','assigned','submitted','completed','auto_completed','disputed','resolved','cancelled')),
    provider_id integer REFERENCES members,
    agreed_credits integer CHECK (agreed_credits > 0),
    posted_at timestamptz NOT NULL DEFAULT now(),
    due_at timestamptz NOT NULL,
    submitted_at timestamptz,
    closed_at timestamptz,
    CHECK (due_at > posted_at),
    CHECK (provider_id IS DISTINCT FROM requester_id),
    CHECK ((provider_id IS NULL) = (agreed_credits IS NULL)),
    CHECK (state NOT IN ('assigned','submitted','completed','auto_completed','disputed','resolved')
           OR provider_id IS NOT NULL),
    CHECK (state <> 'open' OR provider_id IS NULL),
    CHECK ((closed_at IS NOT NULL) = (state IN ('completed','auto_completed','resolved','cancelled')))
);
CREATE TABLE listing_skills (
    listing_id integer REFERENCES listings,
    skill_id integer REFERENCES skills,
    PRIMARY KEY (listing_id, skill_id)
);
CREATE TABLE bids (
    bid_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    listing_id integer NOT NULL REFERENCES listings,
    bidder_id integer NOT NULL REFERENCES members,
    quote integer NOT NULL CHECK (quote > 0),
    proposed_due_at timestamptz NOT NULL,
    status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','accepted','declined','withdrawn')),
    offered_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (listing_id, bidder_id)
);
CREATE UNIQUE INDEX one_accepted_bid ON bids (listing_id) WHERE status = 'accepted';
CREATE TABLE wallet_accounts (
    wallet_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    kind text NOT NULL CHECK (kind IN ('member','escrow','reserve','fee_sink')),
    member_id integer UNIQUE REFERENCES members,
    listing_id integer UNIQUE REFERENCES listings,
    balance bigint NOT NULL DEFAULT 0 CHECK (balance >= 0),
    CHECK ((member_id IS NOT NULL) = (kind = 'member')),
    CHECK ((listing_id IS NOT NULL) = (kind = 'escrow'))
);
CREATE UNIQUE INDEX one_system_wallet_per_kind ON wallet_accounts (kind)
WHERE kind IN ('reserve','fee_sink');
CREATE TABLE wallet_transfers (
    transfer_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    reference text NOT NULL UNIQUE,
    listing_id integer REFERENCES listings,
    source_wallet integer NOT NULL REFERENCES wallet_accounts,
    destination_wallet integer NOT NULL REFERENCES wallet_accounts,
    credits bigint NOT NULL CHECK (credits > 0),
    reason text NOT NULL CHECK (reason IN ('starter_credit','hold','payout','refund','fee')),
    recorded_at timestamptz NOT NULL DEFAULT now(),
    CHECK (source_wallet <> destination_wallet),
    CHECK ((listing_id IS NULL) = (reason = 'starter_credit'))
);
CREATE TABLE staff_roles (
    role_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL UNIQUE,
    stipend_credits integer NOT NULL DEFAULT 0 CHECK (stipend_credits >= 0)
);
CREATE TABLE permissions (
    permission_code text PRIMARY KEY
);
CREATE TABLE staff_role_permissions (
    role_id integer REFERENCES staff_roles,
    permission_code text REFERENCES permissions,
    PRIMARY KEY (role_id, permission_code)
);
CREATE TABLE staff_members (
    member_id integer PRIMARY KEY REFERENCES members,
    role_id integer NOT NULL REFERENCES staff_roles
);
CREATE TABLE disputes (
    listing_id integer PRIMARY KEY REFERENCES listings,
    raised_by integer NOT NULL REFERENCES members,
    explanation text NOT NULL CHECK (btrim(explanation) <> ''),
    opened_at timestamptz NOT NULL DEFAULT now(),
    decided_by integer REFERENCES staff_members,
    decided_at timestamptz,
    provider_gross integer CHECK (provider_gross >= 0),
    CHECK ((decided_by IS NULL) = (decided_at IS NULL)),
    CHECK ((provider_gross IS NULL) = (decided_at IS NULL))
);
CREATE TABLE attachments (
    attachment_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    listing_id integer NOT NULL REFERENCES listings,
    uploaded_by integer NOT NULL REFERENCES members,
    context text NOT NULL CHECK (context IN ('brief','submission','dispute_evidence')),
    object_key text NOT NULL CHECK (btrim(object_key) <> ''),
    uploaded_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE extensions (
    extension_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    listing_id integer NOT NULL REFERENCES listings,
    requested_by integer NOT NULL REFERENCES members,
    proposed_due_at timestamptz NOT NULL,
    status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','approved','rejected')),
    requested_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX one_pending_extension ON extensions (listing_id) WHERE status = 'pending';
CREATE TABLE mutual_cancellation (
    listing_id integer REFERENCES listings,
    member_id integer REFERENCES members,
    consented_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (listing_id, member_id)
);
CREATE TABLE reviews (
    listing_id integer REFERENCES listings,
    reviewer_id integer REFERENCES members,
    reviewee_id integer NOT NULL REFERENCES members,
    stars integer NOT NULL CHECK (stars BETWEEN 1 AND 5),
    feedback text,
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (listing_id, reviewer_id),
    CHECK (reviewer_id <> reviewee_id)
);
CREATE TABLE listing_events (
    event_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    listing_id integer NOT NULL REFERENCES listings,
    from_state text,
    to_state text NOT NULL,
    recorded_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE comments (
    comment_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    listing_id integer NOT NULL REFERENCES listings,
    author_id integer NOT NULL REFERENCES members,
    body text NOT NULL CHECK (btrim(body) <> ''),
    created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE comment_votes (
    comment_id bigint REFERENCES comments,
    member_id integer REFERENCES members,
    vote smallint NOT NULL CHECK (vote IN (-1,1)),
    PRIMARY KEY (comment_id, member_id)
);
CREATE TABLE notifications (
    notification_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    member_id integer NOT NULL REFERENCES members,
    listing_id integer REFERENCES listings,
    message text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    read_at timestamptz
);
CREATE INDEX listings_category_state_idx ON listings (category_id, state);
CREATE INDEX listings_settlement_idx ON listings (submitted_at) WHERE state = 'submitted';
CREATE INDEX transfers_listing_idx ON wallet_transfers (listing_id);
CREATE INDEX transfers_source_idx ON wallet_transfers (source_wallet, recorded_at);
CREATE INDEX transfers_destination_idx ON wallet_transfers (destination_wallet, recorded_at);
CREATE INDEX events_listing_idx ON listing_events (listing_id, event_id);
CREATE INDEX reviews_reviewee_idx ON reviews (reviewee_id);
COMMIT;
