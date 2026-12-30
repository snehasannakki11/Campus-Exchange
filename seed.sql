BEGIN;
SET LOCAL search_path TO campus_exchange;

INSERT INTO categories (name) VALUES ('Tutoring'), ('Design'), ('Technical support'), ('Campus errands');
INSERT INTO skills (name) VALUES ('Statistics'), ('Illustration'), ('Hardware'), ('Writing'), ('Delivery');
INSERT INTO wallet_accounts (kind, balance) VALUES ('reserve', 10000), ('fee_sink', 0);
INSERT INTO permissions VALUES ('resolve_dispute'), ('review_activity');
INSERT INTO staff_roles (name, stipend_credits) VALUES ('Moderator', 40), ('Observer', 0);
INSERT INTO staff_role_permissions VALUES (1, 'resolve_dispute'), (1, 'review_activity'), (2, 'review_activity');

DO $$
DECLARE
    v_bid integer;
    v_listing integer;
    v_member integer;
BEGIN
    FOR v_member IN 1..12 LOOP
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
    UPDATE listings SET submitted_at = now() - INTERVAL '25 hours',
        posted_at = now() - INTERVAL '2 days' WHERE listing_id = v_listing;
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
COMMIT;
