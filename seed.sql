BEGIN;
SET LOCAL search_path TO campus_exchange;

INSERT INTO categories (name) VALUES ('Tutoring'), ('Design'), ('Technical support'), ('Campus errands');
INSERT INTO skills (name) VALUES ('Statistics'), ('Illustration'), ('Hardware'), ('Writing'), ('Delivery');
INSERT INTO wallet_accounts (kind, balance) VALUES ('reserve', 40000), ('fee_sink', 0);
INSERT INTO permissions VALUES ('resolve_dispute'), ('review_activity');
INSERT INTO staff_roles (name, stipend_credits) VALUES ('Moderator', 40), ('Observer', 0);
INSERT INTO staff_role_permissions VALUES (1, 'resolve_dispute'), (1, 'review_activity'), (2, 'review_activity');

DO $$
DECLARE
    v_bid integer;
    v_listing integer;
    v_member integer;
BEGIN
    FOR v_member IN 1..52 LOOP
        PERFORM register_member('member-' || lpad(v_member::text, 2, '0'));
    END LOOP;
    INSERT INTO staff_members VALUES (12, 1), (11, 2);

    v_listing := post_listing(1, 1, 'Statistics practice session', 'fixed', 100, now() + INTERVAL '5 days');
    PERFORM assign_listing(v_listing, 2);
    PERFORM submit_work(v_listing, 2, 'sample/statistics-session');
    PERFORM approve_submission(v_listing, 1);
    PERFORM leave_review(v_listing, 1, 5, 'Clear explanations.');
    PERFORM leave_review(v_listing, 2, 4, 'Instructions were clear.');

    v_listing := post_listing(3, 2, 'Design a club event flyer', 'bidding', 100, now() + INTERVAL '4 days');
    v_bid := place_bid(v_listing, 4, 80, now() + INTERVAL '3 days');
    PERFORM place_bid(v_listing, 5, 105, now() + INTERVAL '4 days');
    PERFORM assign_listing(v_listing, 3, v_bid);
    PERFORM submit_work(v_listing, 4, 'sample/event-flyer');
    PERFORM approve_submission(v_listing, 3);
    PERFORM leave_review(v_listing, 3, 5, 'The flyer met the brief.');

    v_listing := post_listing(2, 3, 'Set up a lab monitor', 'fixed', 100, now() + INTERVAL '3 days');
    PERFORM assign_listing(v_listing, 6);
    PERFORM submit_work(v_listing, 6, 'sample/monitor-setup');
    -- Create a historical submission so the scheduled settlement path is demonstrable.
    UPDATE listings SET submitted_at = now() - INTERVAL '25 hours' WHERE listing_id = v_listing;
    PERFORM settle_overdue();

    v_listing := post_listing(4, 2, 'Illustrate a workshop handout', 'bidding', 75, now() + INTERVAL '4 days');
    v_bid := place_bid(v_listing, 8, 120, now() + INTERVAL '3 days');
    PERFORM assign_listing(v_listing, 4, v_bid);
    PERFORM submit_work(v_listing, 8, 'sample/workshop-handout');
    PERFORM open_dispute(v_listing, 4, 'One page was missing.', 'sample/missing-page');
    PERFORM decide_dispute(v_listing, 12, 70);

    v_listing := post_listing(5, 4, 'Move club display boards', 'fixed', 90, now() + INTERVAL '3 days');
    PERFORM assign_listing(v_listing, 7);
    PERFORM cancel_listing(v_listing, 5);
    PERFORM cancel_listing(v_listing, 7);

    v_listing := post_listing(6, 1, 'Proofread a short report', 'bidding', 60, now() + INTERVAL '4 days');
    PERFORM place_bid(v_listing, 2, 60, now() + INTERVAL '2 days');
    PERFORM place_bid(v_listing, 5, 55, now() + INTERVAL '3 days');
    PERFORM withdraw_bid(v_listing, 5);

    v_listing := post_listing(7, 3, 'Organize a projector kit', 'fixed', 70, now() + INTERVAL '3 days');
    PERFORM assign_listing(v_listing, 9);
    PERFORM request_extension(v_listing, 9, now() + INTERVAL '5 days');
    PERFORM decide_extension(v_listing, 7, true);

    v_listing := post_listing(8, 2, 'Crop event photos', 'fixed', 95, now() + INTERVAL '4 days');
    PERFORM assign_listing(v_listing, 10);
    PERFORM submit_work(v_listing, 10, 'sample/event-photos');

    v_listing := post_listing(9, 4, 'Deliver room signage', 'fixed', 110, now() + INTERVAL '3 days');
    PERFORM assign_listing(v_listing, 1);
    PERFORM open_dispute(v_listing, 1, 'The delivery location was unavailable.', 'sample/room-signage');

    v_listing := post_listing(10, 3, 'Label loan equipment', 'fixed', 45, now() + INTERVAL '2 days');
    PERFORM cancel_listing(v_listing, 10);
END;
$$;

INSERT INTO listing_skills VALUES (1,1),(2,2),(3,3),(4,2),(5,5),(6,4),(7,3),(8,2),(9,5),(10,3);
INSERT INTO member_skills VALUES (1,5),(2,1),(2,4),(4,2),(6,3),(7,5),(8,2),(9,3),(10,2);
INSERT INTO comments (listing_id, author_id, body) VALUES
(6, 2, 'How many pages are in the report?'), (6, 6, 'Four pages, including references.');
INSERT INTO comment_votes VALUES (1, 6, 1), (2, 2, 1);

-- Apply historical dates to the synthetic fixtures after exercising the live workflow.
CREATE TEMP TABLE fixture_timeline (
    listing_id integer PRIMARY KEY,
    posted_at timestamptz NOT NULL,
    assigned_at timestamptz,
    submitted_at timestamptz,
    disputed_at timestamptz,
    closed_at timestamptz,
    due_at timestamptz NOT NULL
) ON COMMIT DROP;

INSERT INTO fixture_timeline
SELECT listing_id, now() - posted, now() - assigned, now() - submitted,
       now() - disputed, now() - closed, now() - due
FROM (VALUES
    (1,  interval '6 days', interval '5 days 19 hours', interval '5 days 6 hours', NULL, interval '4 days 22 hours', interval '4 days'),
    (2,  interval '10 days', interval '9 days 7 hours', interval '7 days 10 hours', NULL, interval '7 days', interval '6 days'),
    (3,  interval '8 days', interval '7 days 16 hours', interval '6 days 18 hours', NULL, interval '5 days 16 hours', interval '6 days'),
    (4,  interval '19 days', interval '18 days 3 hours', interval '15 days 19 hours', interval '15 days 11 hours', interval '14 days 6 hours', interval '15 days'),
    (5,  interval '12 days', interval '11 days 20 hours', NULL, NULL, interval '11 days 8 hours', interval '10 days'),
    (6,  interval '2 days', NULL, NULL, NULL, NULL, interval '-2 days'),
    (7,  interval '2 days 16 hours', interval '2 days 10 hours', NULL, NULL, NULL, interval '-3 days'),
    (8,  interval '3 days 5 hours', interval '3 days 2 hours', interval '9 hours', NULL, NULL, interval '-1 day'),
    (9,  interval '3 days 1 hour', interval '2 days 20 hours', NULL, interval '1 day 5 hours', NULL, interval '-1 day'),
    (10, interval '1 day 6 hours', NULL, NULL, NULL, interval '1 day 1 hour', interval '-1 day')
) AS sample(listing_id, posted, assigned, submitted, disputed, closed, due);

DO $$
DECLARE
    anchor CONSTANT timestamptz := now();
    n integer;
    requestor integer;
    provider integer;
    other_bidder integer;
    category integer;
    listing integer;
    mode text;
    budget integer;
    winning_bid integer;
    planned_state text;
    posted timestamptz;
    assigned timestamptz;
    submitted timestamptz;
    disputed timestamptz;
    closed timestamptz;
    due timestamptz;
BEGIN
    FOR n IN 1..190 LOOP
        requestor := 13 + (n * 17 % 40);
        provider := 13 + ((requestor - 13 + 1 + n * 7 % 39) % 40);
        other_bidder := 13 + ((requestor - 13 + 1 + (n * 7 + 1) % 39) % 40);
        category := CASE WHEN n % 20 < 5 THEN 1 WHEN n % 20 < 11 THEN 2
                         WHEN n % 20 < 16 THEN 3 ELSE 4 END;
        mode := CASE WHEN (n * 3 + n / 7) % 5 < 2 THEN 'bidding' ELSE 'fixed' END;
        budget := 30 + n * 17 % 56;
        planned_state := CASE (n * 7 + n / 11) % 23
            WHEN 0 THEN 'open' WHEN 1 THEN 'open' WHEN 2 THEN 'assigned'
            WHEN 3 THEN 'submitted' WHEN 4 THEN 'disputed' WHEN 5 THEN 'resolved'
            WHEN 6 THEN 'cancelled' WHEN 7 THEN 'auto_completed'
            WHEN 8 THEN 'auto_completed' WHEN 9 THEN 'auto_completed'
            ELSE 'completed' END;

        posted := anchor - interval '10 hours' - (n - 1) * interval '11 hours'
                  - (n * 37 % 180) * interval '1 minute';
        assigned := posted + (2 + n * 11 % 19) * interval '1 hour' + (n % 43) * interval '1 minute';
        submitted := assigned
            + (CASE category WHEN 1 THEN 6 + n * 13 % 16 WHEN 2 THEN 42 + n * 13 % 49
                             WHEN 3 THEN 18 + n * 13 % 33 ELSE 4 + n * 13 % 13 END) * interval '1 hour'
            + (n % 37) * interval '1 minute';
        due := submitted + (12 + n % 14) * interval '1 hour';
        disputed := submitted + (3 + n % 12) * interval '1 hour';
        closed := CASE planned_state
            WHEN 'completed' THEN submitted + (2 + n * 3 % 18) * interval '1 hour' + (n % 29) * interval '1 minute'
            WHEN 'auto_completed' THEN submitted + (24 + n % 7) * interval '1 hour'
            WHEN 'resolved' THEN disputed + (8 + n * 7 % 45) * interval '1 hour'
            WHEN 'cancelled' THEN assigned + (2 + n % 12) * interval '1 hour'
        END;

        -- Stop at the last stage reached on the observation date.
        IF assigned > anchor THEN
            planned_state := 'open';
        ELSIF planned_state IN ('submitted','disputed','resolved','completed','auto_completed')
              AND submitted > anchor THEN
            planned_state := 'assigned';
        ELSIF planned_state IN ('disputed','resolved') AND disputed > anchor THEN
            planned_state := 'submitted';
        ELSIF closed > anchor THEN
            planned_state := CASE planned_state WHEN 'resolved' THEN 'disputed'
                WHEN 'cancelled' THEN 'assigned' ELSE 'submitted' END;
        END IF;
        IF planned_state = 'submitted' AND submitted <= anchor - interval '24 hours' THEN
            planned_state := 'auto_completed';
            closed := submitted + interval '24 hours';
        END IF;

        listing := post_listing(requestor, category,
            (ARRAY['Peer tutoring session', 'Club design brief', 'Campus tech request', 'Campus delivery'])[category]
                || ' ' || lpad(n::text, 3, '0'),
            mode, budget, anchor + interval '12 days');
        INSERT INTO listing_skills VALUES (listing, CASE category WHEN 4 THEN 5 ELSE category END);
        IF mode = 'bidding' THEN
            winning_bid := place_bid(listing, provider, budget - 8 + n % 19, anchor + interval '10 days');
            IF n % 5 <> 0 THEN
                PERFORM place_bid(listing, other_bidder, budget - 3 + n % 21, anchor + interval '11 days');
            END IF;
        END IF;

        IF planned_state <> 'open' THEN
            IF mode = 'fixed' THEN
                PERFORM assign_listing(listing, provider);
            ELSE
                PERFORM assign_listing(listing, requestor, winning_bid);
            END IF;
        END IF;

        IF planned_state IN ('submitted','completed','auto_completed','disputed','resolved') THEN
            PERFORM submit_work(listing, provider, 'sample/submissions/' || listing);
        END IF;
        CASE planned_state
            WHEN 'completed' THEN
                PERFORM approve_submission(listing, requestor);
            WHEN 'auto_completed' THEN
                UPDATE listings SET submitted_at = anchor - interval '25 hours' WHERE listing_id = listing;
                PERFORM settle_overdue();
            WHEN 'disputed' THEN
                PERFORM open_dispute(listing, requestor, 'The deliverable needs review.',
                                     'sample/evidence/' || listing);
            WHEN 'resolved' THEN
                PERFORM open_dispute(listing, requestor, 'Part of the agreed work was accepted.',
                                     'sample/evidence/' || listing);
                PERFORM decide_dispute(listing, 12,
                    (SELECT agreed_credits * 2 / 3 FROM listings WHERE listing_id = listing));
            WHEN 'cancelled' THEN
                PERFORM cancel_listing(listing, requestor);
                PERFORM cancel_listing(listing, provider);
            ELSE NULL;
        END CASE;

        IF planned_state IN ('completed','auto_completed') AND n % 11 <> 0 THEN
            PERFORM leave_review(listing, requestor,
                CASE WHEN n % 17 = 0 THEN 2 WHEN n % 7 = 0 THEN 3 WHEN n % 3 = 0 THEN 4 ELSE 5 END,
                'Synthetic feedback');
            IF n % 4 <> 0 THEN
                PERFORM leave_review(listing, provider, 4 + n % 2, 'Synthetic feedback');
            END IF;
        END IF;

        INSERT INTO fixture_timeline VALUES (
            listing, posted,
            CASE WHEN planned_state <> 'open' THEN assigned END,
            CASE WHEN planned_state IN ('submitted','completed','auto_completed','disputed','resolved') THEN submitted END,
            CASE WHEN planned_state IN ('disputed','resolved') THEN disputed END,
            CASE WHEN planned_state IN ('completed','auto_completed','resolved','cancelled') THEN closed END,
            due
        );
    END LOOP;
END;
$$;

INSERT INTO member_skills
SELECT member_id, 1 + member_id % 5 FROM members WHERE member_id >= 13
UNION ALL
SELECT member_id, 1 + (member_id + 2) % 5 FROM members WHERE member_id >= 13 AND member_id % 3 = 0;

UPDATE members SET joined_at = now() - interval '91 days' + member_id * interval '5 minutes';

UPDATE listings AS l SET posted_at = f.posted_at, due_at = f.due_at,
    submitted_at = f.submitted_at, closed_at = f.closed_at
FROM fixture_timeline AS f WHERE f.listing_id = l.listing_id;

UPDATE listing_events AS e SET recorded_at = CASE e.to_state
    WHEN 'open' THEN f.posted_at WHEN 'assigned' THEN f.assigned_at
    WHEN 'submitted' THEN f.submitted_at WHEN 'disputed' THEN f.disputed_at
    ELSE f.closed_at END
FROM fixture_timeline AS f WHERE f.listing_id = e.listing_id;

WITH bid_order AS (
    SELECT bid_id, listing_id, row_number() OVER w AS position, count(*) OVER (PARTITION BY listing_id) AS total
    FROM bids WINDOW w AS (PARTITION BY listing_id ORDER BY bid_id)
)
UPDATE bids AS b SET offered_at = f.posted_at + (least(coalesce(f.assigned_at, now()),
       f.posted_at + interval '36 hours') - f.posted_at) * (o.position::double precision / (o.total + 1)),
    proposed_due_at = f.due_at + CASE WHEN b.status = 'accepted' THEN interval '0'
                                     ELSE o.position * interval '2 hours' END
FROM bid_order AS o JOIN fixture_timeline AS f USING (listing_id) WHERE o.bid_id = b.bid_id;

UPDATE wallet_transfers AS t SET recorded_at = m.joined_at
FROM wallet_accounts AS w JOIN members AS m USING (member_id)
WHERE t.reason = 'starter_credit' AND w.wallet_id = t.destination_wallet;

UPDATE wallet_transfers AS t SET recorded_at = CASE
    WHEN t.reference LIKE 'hold:%' THEN f.posted_at
    WHEN t.reference LIKE 'topup:%' OR t.reference LIKE 'excess:%' THEN f.assigned_at
    ELSE f.closed_at END
FROM fixture_timeline AS f WHERE f.listing_id = t.listing_id;

UPDATE disputes AS d SET opened_at = f.disputed_at,
    decided_at = CASE WHEN d.decided_by IS NOT NULL THEN f.closed_at END
FROM fixture_timeline AS f WHERE f.listing_id = d.listing_id;

UPDATE attachments AS a SET uploaded_at = CASE a.context
    WHEN 'submission' THEN f.submitted_at WHEN 'dispute_evidence' THEN f.disputed_at ELSE f.posted_at END
FROM fixture_timeline AS f WHERE f.listing_id = a.listing_id;

UPDATE reviews AS r SET created_at = f.closed_at
    + (least(now(), f.closed_at + interval '6 hours') - f.closed_at) / 2
FROM fixture_timeline AS f WHERE f.listing_id = r.listing_id;

UPDATE extensions AS e SET requested_at = f.assigned_at + interval '14 hours',
    proposed_due_at = f.due_at FROM fixture_timeline AS f WHERE f.listing_id = e.listing_id;

UPDATE mutual_cancellation AS c SET consented_at = CASE WHEN c.member_id = l.requester_id
    AND f.assigned_at IS NOT NULL THEN f.closed_at - interval '30 minutes' ELSE f.closed_at END
FROM fixture_timeline AS f JOIN listings AS l USING (listing_id) WHERE f.listing_id = c.listing_id;

UPDATE notifications AS n SET created_at = CASE WHEN n.message = 'Work is ready for review.'
    THEN f.submitted_at ELSE f.assigned_at END
FROM fixture_timeline AS f WHERE f.listing_id = n.listing_id;

UPDATE comments AS c SET created_at = f.posted_at + c.comment_id * interval '45 minutes'
FROM fixture_timeline AS f WHERE f.listing_id = c.listing_id;

COMMIT;
