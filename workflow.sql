BEGIN;
SET LOCAL search_path TO campus_exchange;

CREATE FUNCTION track_listing_state() RETURNS trigger
LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO listing_events (listing_id, to_state) VALUES (NEW.listing_id, NEW.state);
    ELSIF NEW.state <> OLD.state THEN
        INSERT INTO listing_events (listing_id, from_state, to_state)
        VALUES (NEW.listing_id, OLD.state, NEW.state);
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER listing_state_history AFTER INSERT OR UPDATE OF state ON listings
FOR EACH ROW EXECUTE FUNCTION track_listing_state();

CREATE FUNCTION move_credits(p_from integer, p_to integer, p_credits bigint,
                             p_reference text, p_reason text, p_listing integer)
RETURNS void LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
BEGIN
    IF p_credits IS NULL OR p_credits < 0 THEN
        RAISE EXCEPTION 'Invalid transfer amount';
    ELSIF p_credits = 0 THEN
        RETURN;
    END IF;

    IF p_from IS NULL OR p_to IS NULL OR p_from = p_to THEN
        RAISE EXCEPTION 'Invalid transfer accounts';
    END IF;
    PERFORM 1 FROM wallet_accounts WHERE wallet_id IN (p_from, p_to)
    ORDER BY wallet_id FOR UPDATE;

    UPDATE wallet_accounts SET balance = balance - p_credits
    WHERE wallet_id = p_from AND balance >= p_credits;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Insufficient credits in wallet %', p_from;
    END IF;
    UPDATE wallet_accounts SET balance = balance + p_credits WHERE wallet_id = p_to;
    INSERT INTO wallet_transfers (reference, listing_id, source_wallet, destination_wallet, credits, reason)
    VALUES (p_reference, p_listing, p_from, p_to, p_credits, p_reason);
END;
$$;

CREATE FUNCTION register_member(p_handle text) RETURNS integer
LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
DECLARE
    v_member integer;
    v_wallet integer;
BEGIN
    INSERT INTO members (handle) VALUES (p_handle) RETURNING member_id INTO v_member;
    INSERT INTO wallet_accounts (kind, member_id) VALUES ('member', v_member)
    RETURNING wallet_id INTO v_wallet;
    PERFORM move_credits((SELECT wallet_id FROM wallet_accounts WHERE kind = 'reserve'),
        v_wallet, 500, 'starter:' || v_member, 'starter_credit', NULL);
    RETURN v_member;
END;
$$;

CREATE FUNCTION post_listing(p_requester integer, p_category integer, p_title text,
                             p_mode text, p_budget integer, p_due_at timestamptz)
RETURNS integer LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
DECLARE
    v_listing integer;
    v_escrow integer;
BEGIN
    IF NOT EXISTS (SELECT FROM members WHERE member_id = p_requester AND active) THEN
        RAISE EXCEPTION 'Requester must be an active member';
    END IF;
    INSERT INTO listings (requester_id, category_id, title, mode, budget, due_at)
    VALUES (p_requester, p_category, p_title, p_mode, p_budget, p_due_at)
    RETURNING listing_id INTO v_listing;
    INSERT INTO wallet_accounts (kind, listing_id) VALUES ('escrow', v_listing)
    RETURNING wallet_id INTO v_escrow;
    PERFORM move_credits((SELECT wallet_id FROM wallet_accounts WHERE member_id = p_requester),
        v_escrow, p_budget, 'hold:' || v_listing, 'hold', v_listing);
    RETURN v_listing;
END;
$$;

CREATE FUNCTION place_bid(p_listing integer, p_bidder integer, p_quote integer, p_due_at timestamptz)
RETURNS integer LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
DECLARE
    v_listing listings%ROWTYPE;
    v_bid integer;
BEGIN
    SELECT * INTO STRICT v_listing FROM listings WHERE listing_id = p_listing FOR UPDATE;
    IF v_listing.mode <> 'bidding' OR v_listing.state <> 'open'
       OR p_bidder IS NOT DISTINCT FROM v_listing.requester_id
       OR p_due_at IS NULL OR p_due_at <= now()
       OR NOT EXISTS (SELECT FROM members WHERE member_id = p_bidder AND active) THEN
        RAISE EXCEPTION 'Listing or bidder is ineligible';
    END IF;
    INSERT INTO bids (listing_id, bidder_id, quote, proposed_due_at)
    VALUES (p_listing, p_bidder, p_quote, p_due_at) RETURNING bid_id INTO v_bid;
    RETURN v_bid;
END;
$$;

CREATE FUNCTION withdraw_bid(p_listing integer, p_bidder integer) RETURNS void
LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
DECLARE
    v_state text;
BEGIN
    SELECT state INTO STRICT v_state FROM listings WHERE listing_id = p_listing FOR UPDATE;
    IF v_state <> 'open' THEN RAISE EXCEPTION 'Listing is no longer open'; END IF;
    UPDATE bids SET status = 'withdrawn'
    WHERE listing_id = p_listing AND bidder_id = p_bidder AND status = 'pending';
    IF NOT FOUND THEN RAISE EXCEPTION 'No pending bid to withdraw'; END IF;
END;
$$;

CREATE FUNCTION assign_listing(p_listing integer, p_actor integer, p_bid integer DEFAULT NULL)
RETURNS void LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
DECLARE
    v_listing listings%ROWTYPE;
    v_provider integer;
    v_amount integer;
    v_due timestamptz;
    v_wallet integer;
    v_escrow integer;
BEGIN
    SELECT * INTO STRICT v_listing FROM listings WHERE listing_id = p_listing FOR UPDATE;
    IF v_listing.state <> 'open' THEN RAISE EXCEPTION 'Listing must be open'; END IF;
    IF v_listing.mode = 'fixed' THEN
        IF p_bid IS NOT NULL OR p_actor IS NOT DISTINCT FROM v_listing.requester_id
           OR v_listing.due_at <= now() THEN
            RAISE EXCEPTION 'Invalid fixed-price claim';
        END IF;
        v_provider := p_actor;
        v_amount := v_listing.budget;
        v_due := v_listing.due_at;
    ELSE
        IF p_actor IS DISTINCT FROM v_listing.requester_id THEN
            RAISE EXCEPTION 'Only the requester can accept a bid';
        END IF;
        SELECT bidder_id, quote, proposed_due_at INTO STRICT v_provider, v_amount, v_due
        FROM bids WHERE listing_id = p_listing AND bid_id = p_bid AND status = 'pending';
        IF v_due <= now() THEN RAISE EXCEPTION 'The bid deadline has passed'; END IF;
        UPDATE bids SET status = CASE WHEN bid_id = p_bid THEN 'accepted' ELSE 'declined' END
        WHERE listing_id = p_listing AND status = 'pending';
    END IF;
    IF NOT EXISTS (SELECT FROM members WHERE member_id = v_provider AND active) THEN
        RAISE EXCEPTION 'Provider must be an active member';
    END IF;

    SELECT wallet_id INTO STRICT v_wallet FROM wallet_accounts WHERE member_id = v_listing.requester_id;
    SELECT wallet_id INTO STRICT v_escrow FROM wallet_accounts WHERE listing_id = p_listing;
    IF v_amount > v_listing.budget THEN
        PERFORM move_credits(v_wallet, v_escrow, v_amount - v_listing.budget,
                             'topup:' || p_listing, 'hold', p_listing);
    ELSIF v_amount < v_listing.budget THEN
        PERFORM move_credits(v_escrow, v_wallet, v_listing.budget - v_amount,
                             'excess:' || p_listing, 'refund', p_listing);
    END IF;
    UPDATE listings SET provider_id = v_provider, agreed_credits = v_amount, due_at = v_due,
                        state = 'assigned' WHERE listing_id = p_listing;
    INSERT INTO notifications (member_id, listing_id, message)
    VALUES (v_provider, p_listing, 'You have been assigned a task.');
END;
$$;

CREATE FUNCTION submit_work(p_listing integer, p_provider integer, p_object_key text)
RETURNS void LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
DECLARE
    v_listing listings%ROWTYPE;
BEGIN
    SELECT * INTO STRICT v_listing FROM listings WHERE listing_id = p_listing FOR UPDATE;
    IF v_listing.state <> 'assigned' OR p_provider IS DISTINCT FROM v_listing.provider_id THEN
        RAISE EXCEPTION 'Only an assigned provider can submit work';
    END IF;
    INSERT INTO attachments (listing_id, uploaded_by, context, object_key)
    VALUES (p_listing, p_provider, 'submission', p_object_key);
    UPDATE extensions SET status = 'rejected'
    WHERE listing_id = p_listing AND status = 'pending';
    UPDATE listings SET state = 'submitted', submitted_at = now() WHERE listing_id = p_listing;
    INSERT INTO notifications (member_id, listing_id, message)
    VALUES (v_listing.requester_id, p_listing, 'Work is ready for review.');
END;
$$;

CREATE FUNCTION release_escrow(p_listing integer, p_gross integer, p_final_state text)
RETURNS void LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
DECLARE
    v_listing listings%ROWTYPE;
    v_escrow integer;
    v_available bigint;
    v_fee integer;
BEGIN
    SELECT * INTO STRICT v_listing FROM listings WHERE listing_id = p_listing FOR UPDATE;
    IF NOT ((v_listing.state = 'submitted' AND p_final_state IN ('completed','auto_completed'))
        OR (v_listing.state = 'disputed' AND p_final_state = 'resolved')
        OR (v_listing.state IN ('open','assigned','submitted') AND p_final_state = 'cancelled')) THEN
        RAISE EXCEPTION 'Invalid settlement transition';
    END IF;
    SELECT wallet_id, balance INTO STRICT v_escrow, v_available
    FROM wallet_accounts WHERE listing_id = p_listing;
    IF p_gross IS NULL OR p_gross < 0 OR p_gross > v_available
       OR (p_gross > 0 AND v_listing.provider_id IS NULL) THEN
        RAISE EXCEPTION 'Payout outside escrow balance';
    END IF;
    v_fee := (p_gross::bigint * 5 / 100)::integer;

    PERFORM 1 FROM wallet_accounts
    WHERE wallet_id = v_escrow OR member_id IN (v_listing.requester_id, v_listing.provider_id)
       OR kind = 'fee_sink'
    ORDER BY wallet_id FOR UPDATE;
    PERFORM move_credits(v_escrow,
        (SELECT wallet_id FROM wallet_accounts WHERE member_id = v_listing.provider_id),
        p_gross - v_fee, 'payout:' || p_listing, 'payout', p_listing);
    PERFORM move_credits(v_escrow,
        (SELECT wallet_id FROM wallet_accounts WHERE kind = 'fee_sink'),
        v_fee, 'fee:' || p_listing, 'fee', p_listing);
    PERFORM move_credits(v_escrow,
        (SELECT wallet_id FROM wallet_accounts WHERE member_id = v_listing.requester_id),
        v_available - p_gross, 'refund:' || p_listing, 'refund', p_listing);
    IF p_final_state = 'cancelled' THEN
        UPDATE bids SET status = 'declined' WHERE listing_id = p_listing AND status = 'pending';
    END IF;
    UPDATE extensions SET status = 'rejected'
    WHERE listing_id = p_listing AND status = 'pending';
    UPDATE listings SET state = p_final_state, closed_at = now() WHERE listing_id = p_listing;
END;
$$;

CREATE FUNCTION approve_submission(p_listing integer, p_requester integer)
RETURNS void LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
DECLARE
    v_listing listings%ROWTYPE;
BEGIN
    SELECT * INTO STRICT v_listing FROM listings WHERE listing_id = p_listing FOR UPDATE;
    IF v_listing.state <> 'submitted' OR p_requester IS DISTINCT FROM v_listing.requester_id THEN
        RAISE EXCEPTION 'Only the requester can approve submitted work';
    END IF;
    PERFORM release_escrow(p_listing, v_listing.agreed_credits, 'completed');
END;
$$;

CREATE FUNCTION settle_overdue(p_limit integer DEFAULT 100)
RETURNS integer LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
DECLARE
    v_listing listings%ROWTYPE;
    v_count integer := 0;
BEGIN
    IF p_limit IS NULL OR p_limit < 1 THEN RAISE EXCEPTION 'A positive limit is required'; END IF;
    FOR v_listing IN SELECT * FROM listings
        WHERE state = 'submitted' AND submitted_at <= now() - INTERVAL '24 hours'
        ORDER BY submitted_at, listing_id LIMIT p_limit FOR UPDATE SKIP LOCKED
    LOOP
        PERFORM release_escrow(v_listing.listing_id, v_listing.agreed_credits, 'auto_completed');
        v_count := v_count + 1;
    END LOOP;
    RETURN v_count;
END;
$$;

CREATE FUNCTION cancel_listing(p_listing integer, p_member integer)
RETURNS boolean LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
DECLARE
    v_listing listings%ROWTYPE;
BEGIN
    SELECT * INTO STRICT v_listing FROM listings WHERE listing_id = p_listing FOR UPDATE;
    IF p_member IS NULL OR (p_member <> v_listing.requester_id
       AND p_member IS DISTINCT FROM v_listing.provider_id)
       OR v_listing.state NOT IN ('open','assigned','submitted') THEN
        RAISE EXCEPTION 'Invalid cancellation request';
    END IF;
    INSERT INTO mutual_cancellation (listing_id, member_id) VALUES (p_listing, p_member)
    ON CONFLICT DO NOTHING;
    IF v_listing.provider_id IS NULL OR
       (SELECT count(*) FROM mutual_cancellation WHERE listing_id = p_listing) = 2 THEN
        PERFORM release_escrow(p_listing, 0, 'cancelled');
        RETURN true;
    END IF;
    RETURN false;
END;
$$;

CREATE FUNCTION open_dispute(p_listing integer, p_member integer, p_explanation text,
                             p_evidence_key text DEFAULT NULL)
RETURNS void LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
DECLARE
    v_listing listings%ROWTYPE;
BEGIN
    SELECT * INTO STRICT v_listing FROM listings WHERE listing_id = p_listing FOR UPDATE;
    IF p_member IS NULL OR p_member NOT IN (v_listing.requester_id, v_listing.provider_id)
       OR v_listing.state NOT IN ('assigned','submitted') THEN
        RAISE EXCEPTION 'Only a participant can dispute assigned or submitted work';
    END IF;
    INSERT INTO disputes (listing_id, raised_by, explanation)
    VALUES (p_listing, p_member, p_explanation);
    IF p_evidence_key IS NOT NULL THEN
        INSERT INTO attachments (listing_id, uploaded_by, context, object_key)
        VALUES (p_listing, p_member, 'dispute_evidence', p_evidence_key);
    END IF;
    UPDATE extensions SET status = 'rejected'
    WHERE listing_id = p_listing AND status = 'pending';
    UPDATE listings SET state = 'disputed' WHERE listing_id = p_listing;
END;
$$;

CREATE FUNCTION decide_dispute(p_listing integer, p_staff integer, p_provider_gross integer)
RETURNS void LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
DECLARE
    v_listing listings%ROWTYPE;
BEGIN
    SELECT * INTO STRICT v_listing FROM listings WHERE listing_id = p_listing FOR UPDATE;
    IF v_listing.state <> 'disputed' OR p_staff IN (v_listing.requester_id, v_listing.provider_id)
       OR NOT EXISTS (
         SELECT FROM staff_members AS s
         JOIN staff_role_permissions AS a USING (role_id)
         JOIN members AS m ON m.member_id = s.member_id
         WHERE s.member_id = p_staff AND m.active AND permission_code = 'resolve_dispute'
    ) THEN
        RAISE EXCEPTION 'An eligible moderator must resolve the dispute';
    END IF;
    PERFORM release_escrow(p_listing, p_provider_gross, 'resolved');
    UPDATE disputes SET decided_by = p_staff, decided_at = now(), provider_gross = p_provider_gross
    WHERE listing_id = p_listing;
END;
$$;

CREATE FUNCTION request_extension(p_listing integer, p_member integer, p_due_at timestamptz)
RETURNS bigint LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
DECLARE
    v_listing listings%ROWTYPE;
    v_extension bigint;
BEGIN
    SELECT * INTO STRICT v_listing FROM listings WHERE listing_id = p_listing FOR UPDATE;
    IF p_member IS NULL OR p_member NOT IN (v_listing.requester_id, v_listing.provider_id)
       OR v_listing.state <> 'assigned' OR p_due_at IS NULL
       OR p_due_at <= greatest(v_listing.due_at, now()) THEN
        RAISE EXCEPTION 'Invalid extension request';
    END IF;
    INSERT INTO extensions (listing_id, requested_by, proposed_due_at)
    VALUES (p_listing, p_member, p_due_at) RETURNING extension_id INTO v_extension;
    RETURN v_extension;
END;
$$;

CREATE FUNCTION decide_extension(p_listing integer, p_member integer, p_approve boolean)
RETURNS void LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
DECLARE
    v_listing listings%ROWTYPE;
    v_extension extensions%ROWTYPE;
BEGIN
    SELECT * INTO STRICT v_listing FROM listings WHERE listing_id = p_listing FOR UPDATE;
    SELECT * INTO STRICT v_extension FROM extensions
    WHERE listing_id = p_listing AND status = 'pending';
    IF p_member IS NULL OR p_member NOT IN (v_listing.requester_id, v_listing.provider_id)
       OR p_member = v_extension.requested_by OR v_listing.state <> 'assigned'
       OR p_approve IS NULL THEN
        RAISE EXCEPTION 'The other participant must decide the extension';
    END IF;
    UPDATE extensions SET status = CASE WHEN p_approve THEN 'approved' ELSE 'rejected' END
    WHERE extension_id = v_extension.extension_id;
    IF p_approve THEN
        UPDATE listings SET due_at = v_extension.proposed_due_at WHERE listing_id = p_listing;
    END IF;
END;
$$;

CREATE FUNCTION leave_review(p_listing integer, p_reviewer integer, p_stars integer, p_feedback text)
RETURNS void LANGUAGE plpgsql SET search_path TO campus_exchange, pg_temp AS $$
DECLARE
    v_listing listings%ROWTYPE;
BEGIN
    SELECT * INTO STRICT v_listing FROM listings WHERE listing_id = p_listing FOR UPDATE;
    IF p_reviewer IS NULL OR p_reviewer NOT IN (v_listing.requester_id, v_listing.provider_id)
       OR v_listing.state NOT IN ('completed','auto_completed','resolved') THEN
        RAISE EXCEPTION 'Only participants in settled tasks can leave reviews';
    END IF;
    INSERT INTO reviews (listing_id, reviewer_id, reviewee_id, stars, feedback)
    VALUES (p_listing, p_reviewer,
            CASE WHEN p_reviewer = v_listing.requester_id THEN v_listing.provider_id
                 ELSE v_listing.requester_id END, p_stars, p_feedback);
END;
$$;

CREATE VIEW member_reputation AS
WITH ratings AS (
    SELECT reviewee_id, count(*) AS review_count, round(avg(stars), 2) AS average_rating
    FROM reviews GROUP BY reviewee_id
), completed_work AS (
    SELECT provider_id, count(*) AS completed_tasks
    FROM listings WHERE state IN ('completed','auto_completed') GROUP BY provider_id
)
SELECT m.member_id, m.handle, coalesce(r.review_count, 0) AS review_count,
       r.average_rating, coalesce(round(r.average_rating * 20), 80) AS trust_score,
       coalesce(c.completed_tasks, 0) AS completed_tasks,
       25 * coalesce(c.completed_tasks, 0) AS xp,
       CASE WHEN c.completed_tasks >= 20 THEN 'Expert'
            WHEN c.completed_tasks >= 5 THEN 'Experienced'
            ELSE 'New' END AS tier
FROM members AS m
LEFT JOIN ratings AS r ON r.reviewee_id = m.member_id
LEFT JOIN completed_work AS c ON c.provider_id = m.member_id;
CREATE VIEW public_listings AS
SELECT l.listing_id, l.title, c.name AS category, l.mode, l.budget, l.due_at
FROM listings AS l JOIN categories AS c USING (category_id)
WHERE l.state = 'open';

CREATE VIEW public_leaderboard AS
SELECT r.handle, r.completed_tasks, r.average_rating, r.xp, r.tier
FROM member_reputation AS r JOIN members AS m USING (member_id)
WHERE m.active AND r.completed_tasks > 0;
COMMIT;
