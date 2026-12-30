SET search_path TO campus_exchange;

-- 01. Browse open tasks.
SELECT * FROM public_listings ORDER BY due_at, listing_id;

-- 02. Search for open tasks tagged Writing.
SELECT p.* FROM public_listings AS p
JOIN listing_skills AS ls USING (listing_id)
JOIN skills AS s USING (skill_id)
WHERE s.name = 'Writing' ORDER BY p.due_at;

-- 03. Compare the last seven days of agreed prices by category.
SELECT c.name, count(*) AS priced_tasks, round(avg(l.agreed_credits), 2) AS average_credits
FROM listings AS l JOIN categories AS c USING (category_id)
WHERE l.posted_at >= now() - INTERVAL '7 days' AND l.agreed_credits IS NOT NULL
GROUP BY c.name ORDER BY average_credits DESC;

-- 04. Rank skills by listing demand.
SELECT s.name, count(ls.listing_id) AS tagged_listings
FROM skills AS s LEFT JOIN listing_skills AS ls USING (skill_id)
GROUP BY s.name ORDER BY tagged_listings DESC, s.name;

-- 05. Examine the latest state changes.
SELECT listing_id, from_state, to_state, recorded_at
FROM listing_events ORDER BY recorded_at DESC, event_id DESC LIMIT 15;

-- 06. Compare provider rating averages by category.
SELECT c.name, count(*) AS rating_count, round(avg(r.stars), 2) AS average_stars
FROM listings AS l JOIN reviews AS r USING (listing_id)
JOIN categories AS c USING (category_id)
WHERE r.reviewer_id = l.requester_id
GROUP BY c.name ORDER BY average_stars DESC, c.name;

-- 07. Rank active providers who list Illustration as a skill.
SELECT r.handle, r.completed_tasks, r.average_rating, r.xp
FROM member_reputation AS r JOIN member_skills AS ms USING (member_id)
JOIN members AS m USING (member_id) JOIN skills AS s USING (skill_id)
WHERE s.name = 'Illustration' AND m.active
ORDER BY r.xp DESC, r.average_rating DESC NULLS LAST, r.handle;

-- 08. Show signed wallet transfers and the running balance for member-01.
WITH member_ledger AS (
    SELECT t.transfer_id, t.recorded_at, t.listing_id, t.reason,
           CASE WHEN w.wallet_id = t.destination_wallet
                THEN t.credits ELSE -t.credits END AS net_credits
    FROM wallet_transfers AS t
    JOIN wallet_accounts AS w ON w.wallet_id IN (t.source_wallet, t.destination_wallet)
    JOIN members AS m USING (member_id)
    WHERE m.handle = 'member-01'
)
SELECT transfer_id, recorded_at, listing_id, reason, net_credits,
       sum(net_credits) OVER (
           ORDER BY recorded_at, transfer_id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS running_balance
FROM member_ledger
ORDER BY recorded_at, transfer_id;

-- 09. View escrow outstanding on member-09's requests.
SELECT l.listing_id, l.title, l.state, w.balance AS held_credits
FROM listings AS l JOIN wallet_accounts AS w USING (listing_id)
JOIN members AS m ON m.member_id = l.requester_id
WHERE m.handle = 'member-09' AND w.balance > 0 ORDER BY l.listing_id;

-- 10. View the assigned provider pipeline and time remaining.
SELECT l.listing_id, l.title, l.state, l.due_at, l.due_at - now() AS time_remaining
FROM listings AS l JOIN members AS m ON m.member_id = l.provider_id
WHERE m.handle = 'member-09' AND l.state IN ('assigned','submitted','disputed')
ORDER BY l.due_at;

-- 11. View all tasks the selected requester has posted.
SELECT l.listing_id, l.title, l.state, l.budget, l.agreed_credits
FROM listings AS l JOIN members AS m ON m.member_id = l.requester_id
WHERE m.handle = 'member-01' ORDER BY l.posted_at DESC, l.listing_id;

-- 12. Recommend open tasks that match a member's skills.
SELECT p.listing_id, p.title, count(*) AS matching_skills
FROM public_listings AS p JOIN listing_skills AS ls USING (listing_id)
JOIN member_skills AS ms USING (skill_id) JOIN members AS m USING (member_id)
JOIN listings AS l USING (listing_id)
WHERE m.handle = 'member-02' AND l.requester_id <> m.member_id
GROUP BY p.listing_id, p.title ORDER BY matching_skills DESC, p.listing_id;

-- 13. Rank the public leaderboard by XP and average rating, with shared ranks for ties.
SELECT handle, completed_tasks, average_rating, xp, tier,
       dense_rank() OVER (ORDER BY xp DESC, average_rating DESC NULLS LAST) AS leaderboard_rank
FROM public_leaderboard
ORDER BY leaderboard_rank, handle;

-- 14. Compare all submitted quotes and the price gap to the previous quote on each listing.
SELECT l.title, m.handle, b.quote, b.proposed_due_at, b.status,
       row_number() OVER quote_order AS quote_position,
       b.quote - lag(b.quote) OVER quote_order AS gap_from_previous_quote
FROM bids AS b
JOIN listings AS l USING (listing_id)
JOIN members AS m ON m.member_id = b.bidder_id
WINDOW quote_order AS (PARTITION BY b.listing_id ORDER BY b.quote, b.bid_id)
ORDER BY l.listing_id, quote_position;

-- 15. Track XP and progress toward the next tier.
SELECT handle, completed_tasks, xp, tier,
       CASE tier WHEN 'New' THEN 5 - completed_tasks
                 WHEN 'Experienced' THEN 20 - completed_tasks ELSE 0 END AS tasks_to_next_tier
FROM member_reputation ORDER BY xp DESC, handle;

-- 16. Read bilateral review history for member-02.
SELECT r.listing_id, author.handle AS reviewer, recipient.handle AS reviewed_member,
       r.stars, r.feedback
FROM reviews AS r JOIN members AS author ON author.member_id = r.reviewer_id
JOIN members AS recipient ON recipient.member_id = r.reviewee_id
WHERE 'member-02' IN (author.handle, recipient.handle)
ORDER BY r.created_at DESC, r.listing_id, r.reviewer_id;

-- 17. Inspect cancelled listings and count recorded consents.
SELECT l.listing_id, l.title, count(mc.member_id) AS consents
FROM listings AS l LEFT JOIN mutual_cancellation AS mc USING (listing_id)
WHERE l.state = 'cancelled' GROUP BY l.listing_id, l.title ORDER BY l.listing_id;

-- 18. Compare starter-credit issuance from the reserve with fee collection.
SELECT coalesce(sum(credits) FILTER (WHERE reason = 'starter_credit'), 0) AS starter_credits,
       coalesce(sum(credits) FILTER (WHERE reason = 'fee'), 0) AS credits_removed_from_play
FROM wallet_transfers;

-- 19. Flag repeated paid requester-provider pairings within 30 days for manual review.
SELECT requester_id, provider_id, count(*) AS paired_completions
FROM listings WHERE state IN ('completed','auto_completed')
    AND closed_at >= now() - INTERVAL '30 days'
GROUP BY requester_id, provider_id HAVING count(*) >= 3
ORDER BY paired_completions DESC, requester_id, provider_id;

-- 20. Compare matching rates for fixed-price and bidding listings.
SELECT mode, count(*) AS posted, count(provider_id) AS matched,
       round(100.0 * count(provider_id) / count(*), 2) AS match_pct
FROM listings GROUP BY mode ORDER BY mode;

-- 21. List open work that is overdue and still assigned.
SELECT listing_id, provider_id, due_at, now() - due_at AS overdue_by
FROM listings WHERE state = 'assigned' AND due_at < now() ORDER BY due_at;

-- 22. Prioritize unresolved disputes with evidence counts.
SELECT d.listing_id, d.explanation, d.opened_at, now() - d.opened_at AS age,
       count(a.attachment_id) AS evidence_files
FROM disputes AS d LEFT JOIN attachments AS a
    ON a.listing_id = d.listing_id AND a.context = 'dispute_evidence'
WHERE d.decided_at IS NULL
GROUP BY d.listing_id, d.explanation, d.opened_at ORDER BY d.opened_at;

-- 23. Report typical posting-to-closure time for completed listings.
SELECT c.name, count(*) AS completed,
       round((percentile_cont(0.5) WITHIN GROUP (
           ORDER BY extract(epoch FROM l.closed_at - l.posted_at) / 3600
       ))::numeric, 2) AS median_hours
FROM listings AS l JOIN categories AS c USING (category_id)
WHERE l.state IN ('completed','auto_completed')
GROUP BY c.name ORDER BY median_hours DESC;

-- 24. Compare each category's settlement fees with the marketplace total.
WITH fees_by_category AS (
    SELECT c.name, coalesce(sum(t.credits), 0) AS fees
    FROM categories AS c
    LEFT JOIN listings AS l USING (category_id)
    LEFT JOIN wallet_transfers AS t ON t.listing_id = l.listing_id AND t.reason = 'fee'
    GROUP BY c.name
)
SELECT name, fees,
       round(100.0 * fees / nullif(sum(fees) OVER (), 0), 2) AS share_of_total_fees_pct
FROM fees_by_category
ORDER BY fees DESC, name;

-- 25. Report decisions and time to resolution by moderator.
SELECT m.handle, count(d.listing_id) AS disputes_resolved,
       avg(d.decided_at - d.opened_at) AS average_resolution_time
FROM staff_members AS s JOIN members AS m USING (member_id)
LEFT JOIN disputes AS d ON d.decided_by = s.member_id
GROUP BY m.handle ORDER BY disputes_resolved DESC, m.handle;

-- 26. Show high-value open escrow balances and their task status.
SELECT l.listing_id, l.title, l.state, w.balance AS held_credits
FROM wallet_accounts AS w JOIN listings AS l USING (listing_id)
WHERE w.kind = 'escrow' AND w.balance >= 90 ORDER BY w.balance DESC, l.listing_id;

-- 27. Compare demand on open tasks with the number of active members per skill.
WITH demand AS (
    SELECT ls.skill_id, count(*) AS open_tasks
    FROM listing_skills AS ls JOIN listings AS l USING (listing_id)
    WHERE l.state = 'open' GROUP BY ls.skill_id
), supply AS (
    SELECT ms.skill_id, count(*) AS active_members
    FROM member_skills AS ms JOIN members AS m USING (member_id)
    WHERE m.active GROUP BY ms.skill_id
)
SELECT s.name, coalesce(d.open_tasks, 0) AS open_tasks, coalesce(p.active_members, 0) AS active_members
FROM skills AS s LEFT JOIN demand AS d USING (skill_id) LEFT JOIN supply AS p USING (skill_id)
ORDER BY open_tasks DESC, s.name;
