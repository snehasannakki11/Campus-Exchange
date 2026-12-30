BEGIN;
SET LOCAL search_path TO campus_exchange;
DO $$
DECLARE
    v_snapshot bigint;
BEGIN
    IF (SELECT count(*) FROM listings) <> 10 OR (SELECT count(DISTINCT state) FROM listings) <> 8 THEN
        RAISE EXCEPTION 'The fixture should cover ten listings and all eight states';
    END IF;
    IF (SELECT sum(balance) FROM wallet_accounts) <> 10000 THEN
        RAISE EXCEPTION 'Credit conservation check failed';
    END IF;
    IF (SELECT sum(balance) FROM wallet_accounts WHERE kind = 'escrow') <> 335 THEN
        RAISE EXCEPTION 'Outstanding escrow does not match the sample tasks';
    END IF;
    IF (SELECT balance FROM wallet_accounts WHERE kind = 'fee_sink') <> 17 THEN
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
