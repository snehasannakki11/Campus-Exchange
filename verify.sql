BEGIN;
SET LOCAL search_path TO campus_exchange;
DO $$
DECLARE
    v_snapshot bigint;
BEGIN
    IF (SELECT count(*) FROM listings) <> 200 OR (SELECT count(DISTINCT state) FROM listings) <> 8 THEN
        RAISE EXCEPTION 'The fixture should cover 200 listings and all eight states';
    END IF;
    IF (SELECT sum(balance) FROM wallet_accounts) <> 40000 THEN
        RAISE EXCEPTION 'Credit conservation check failed';
    END IF;
    IF (SELECT sum(balance) FROM wallet_accounts WHERE kind = 'escrow' AND listing_id <= 10) <> 335 THEN
        RAISE EXCEPTION 'Outstanding escrow does not match the sample tasks';
    END IF;
    IF (SELECT sum(credits) FROM wallet_transfers WHERE reason = 'fee' AND listing_id <= 10) <> 17 THEN
        RAISE EXCEPTION 'Fee sink total does not match settlement fees';
    END IF;
    IF EXISTS (
        SELECT FROM wallet_accounts AS w JOIN listings AS l USING (listing_id)
        WHERE l.state IN ('completed','auto_completed','resolved','cancelled') AND w.balance <> 0
    ) THEN
        RAISE EXCEPTION 'Closed listing still has escrow credits';
    END IF;
    IF NOT EXISTS (
        SELECT FROM listings AS l JOIN disputes AS d USING (listing_id)
        WHERE l.state = 'resolved' AND d.provider_gross = 70 AND d.decided_by = 12
    ) THEN
        RAISE EXCEPTION 'Dispute resolution fixture is missing';
    END IF;

    IF (SELECT count(*) FROM members) <> 52
       OR (SELECT min(posted_at) FROM listings) NOT BETWEEN now() - interval '90 days' AND now() - interval '85 days'
       OR (SELECT max(posted_at) FROM listings) < now() - interval '1 day' THEN
        RAISE EXCEPTION 'The seed must cover the intended 90-day history';
    END IF;
    IF EXISTS (
        SELECT FROM (
            SELECT recorded_at, lag(recorded_at) OVER (
                PARTITION BY listing_id ORDER BY event_id
            ) AS preceding_at
            FROM listing_events
        ) AS timeline WHERE recorded_at <= preceding_at OR recorded_at > now()
    ) OR (SELECT count(DISTINCT recorded_at) FROM listing_events) < 200 THEN
        RAISE EXCEPTION 'Listing history must contain distinct, chronological stages';
    END IF;
    IF EXISTS (
        SELECT FROM listings
        WHERE closed_at <= posted_at OR submitted_at <= posted_at
           OR submitted_at > closed_at OR closed_at > now()
           OR (state = 'auto_completed' AND closed_at < submitted_at + interval '24 hours')
    ) THEN
        RAISE EXCEPTION 'Listing completion timing is inconsistent';
    END IF;
    IF EXISTS (
        SELECT FROM (
            SELECT source_wallet AS wallet_id, -credits AS credits, recorded_at, transfer_id
            FROM wallet_transfers
            UNION ALL
            SELECT destination_wallet, credits, recorded_at, transfer_id
            FROM wallet_transfers
        ) AS movements
        JOIN wallet_accounts AS w USING (wallet_id)
        GROUP BY w.wallet_id, w.kind, w.balance
        HAVING sum(movements.credits) + CASE WHEN w.kind = 'reserve' THEN 40000 ELSE 0 END <> w.balance
    ) THEN
        RAISE EXCEPTION 'Wallet totals do not match ledger movements';
    END IF;

    IF EXISTS (
        WITH movements AS (
            SELECT source_wallet AS wallet_id, recorded_at, transfer_id, -credits AS net
            FROM wallet_transfers
            UNION ALL
            SELECT destination_wallet, recorded_at, transfer_id, credits
            FROM wallet_transfers
        ), timeline AS (
            SELECT wallet_id, sum(net) OVER (
                PARTITION BY wallet_id ORDER BY recorded_at, transfer_id ROWS UNBOUNDED PRECEDING
            ) AS running_balance
            FROM movements
        )
        SELECT FROM timeline JOIN wallet_accounts AS w USING (wallet_id)
        WHERE w.kind IN ('member','escrow') AND timeline.running_balance < 0
    ) THEN
        RAISE EXCEPTION 'Historical wallet movement caused a negative balance';
    END IF;

    SELECT count(*) INTO v_snapshot FROM wallet_transfers;
    BEGIN
        PERFORM post_listing(1, 1, 'Unaffordable test', 'fixed', 10000, now() + INTERVAL '1 day');
        RAISE EXCEPTION USING ERRCODE = 'assert_failure', MESSAGE = 'Unfunded posting succeeded';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM NOT LIKE 'Insufficient credits in wallet %' THEN RAISE; END IF;
    END;
    BEGIN
        PERFORM decide_dispute(9, 11, 10);
        RAISE EXCEPTION USING ERRCODE = 'assert_failure', MESSAGE = 'Observer resolved a dispute';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'An eligible moderator must resolve the dispute' THEN RAISE; END IF;
    END;
    BEGIN
        PERFORM approve_submission(1, 1);
        RAISE EXCEPTION USING ERRCODE = 'assert_failure', MESSAGE = 'Settled listing paid again';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Only the requester can approve submitted work' THEN RAISE; END IF;
    END;
    IF (SELECT count(*) FROM wallet_transfers) <> v_snapshot THEN
        RAISE EXCEPTION 'Rejected operations changed the ledger';
    END IF;
END;
$$;
ROLLBACK;
