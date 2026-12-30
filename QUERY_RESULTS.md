# Campus Exchange SQL Query Results

All 27 statements in [queries.sql](queries.sql) were run against a fresh database with the checked-in [synthetic seed data](seed.sql).

- **Engine** · PostgreSQL 19.0 running in PGlite
- **Run time** · 2026-12-30 17:42:52.852+00
- **Seed data** · 10 listings. The checks in [verify.sql](verify.sql) passed before the queries ran.

Queries that use the current time can produce different results on later runs.

## Query 01 · Browse open tasks

```sql
SELECT * FROM public_listings ORDER BY due_at, listing_id;
```

**1 row**

| listing_id | title | category | mode | budget | due_at |
| --- | --- | --- | --- | --- | --- |
| 6 | Proofread a short report | Tutoring | bidding | 60 | 2027-01-03T17:42:52.806Z |

## Query 02 · Search for open tasks tagged Writing

```sql
SELECT p.* FROM public_listings AS p
JOIN listing_skills AS ls USING (listing_id)
JOIN skills AS s USING (skill_id)
WHERE s.name = 'Writing' ORDER BY p.due_at;
```

**1 row**

| listing_id | title | category | mode | budget | due_at |
| --- | --- | --- | --- | --- | --- |
| 6 | Proofread a short report | Tutoring | bidding | 60 | 2027-01-03T17:42:52.806Z |

## Query 03 · Compare the last seven days of agreed prices by category

```sql
SELECT c.name, count(*) AS priced_tasks, round(avg(l.agreed_credits), 2) AS average_credits
FROM listings AS l JOIN categories AS c USING (category_id)
WHERE l.posted_at >= now() - INTERVAL '7 days' AND l.agreed_credits IS NOT NULL
GROUP BY c.name ORDER BY average_credits DESC;
```

**4 rows**

| name | priced_tasks | average_credits |
| --- | --- | --- |
| Tutoring | 1 | 100.00 |
| Campus errands | 2 | 100.00 |
| Design | 3 | 98.33 |
| Technical support | 2 | 85.00 |

## Query 04 · Rank skills by listing demand

```sql
SELECT s.name, count(ls.listing_id) AS tagged_listings
FROM skills AS s LEFT JOIN listing_skills AS ls USING (skill_id)
GROUP BY s.name ORDER BY tagged_listings DESC, s.name;
```

**5 rows**

| name | tagged_listings |
| --- | --- |
| Hardware | 3 |
| Illustration | 3 |
| Delivery | 2 |
| Statistics | 1 |
| Writing | 1 |

## Query 05 · Examine the latest state changes

```sql
SELECT listing_id, from_state, to_state, recorded_at
FROM listing_events ORDER BY event_id DESC LIMIT 15;
```

**15 rows**

| listing_id | from_state | to_state | recorded_at |
| --- | --- | --- | --- |
| 10 | open | cancelled | 2026-12-30T17:42:52.806Z |
| 10 | `NULL` | open | 2026-12-30T17:42:52.806Z |
| 9 | assigned | disputed | 2026-12-30T17:42:52.806Z |
| 9 | open | assigned | 2026-12-30T17:42:52.806Z |
| 9 | `NULL` | open | 2026-12-30T17:42:52.806Z |
| 8 | assigned | submitted | 2026-12-30T17:42:52.806Z |
| 8 | open | assigned | 2026-12-30T17:42:52.806Z |
| 8 | `NULL` | open | 2026-12-30T17:42:52.806Z |
| 7 | open | assigned | 2026-12-30T17:42:52.806Z |
| 7 | `NULL` | open | 2026-12-30T17:42:52.806Z |
| 6 | `NULL` | open | 2026-12-30T17:42:52.806Z |
| 5 | assigned | cancelled | 2026-12-30T17:42:52.806Z |
| 5 | open | assigned | 2026-12-30T17:42:52.806Z |
| 5 | `NULL` | open | 2026-12-30T17:42:52.806Z |
| 4 | disputed | resolved | 2026-12-30T17:42:52.806Z |

## Query 06 · Compare provider rating averages by category

```sql
SELECT c.name, count(*) AS rating_count, round(avg(r.stars), 2) AS average_stars
FROM listings AS l JOIN reviews AS r USING (listing_id)
JOIN categories AS c USING (category_id)
WHERE r.reviewer_id = l.requester_id
GROUP BY c.name ORDER BY average_stars DESC, c.name;
```

**2 rows**

| name | rating_count | average_stars |
| --- | --- | --- |
| Design | 1 | 5.00 |
| Tutoring | 1 | 5.00 |

## Query 07 · Rank active providers who list Illustration as a skill

```sql
SELECT r.handle, r.completed_tasks, r.average_rating, r.xp
FROM member_reputation AS r JOIN member_skills AS ms USING (member_id)
JOIN members AS m USING (member_id) JOIN skills AS s USING (skill_id)
WHERE s.name = 'Illustration' AND m.active
ORDER BY r.xp DESC, r.average_rating DESC NULLS LAST, r.handle;
```

**3 rows**

| handle | completed_tasks | average_rating | xp |
| --- | --- | --- | --- |
| member-04 | 1 | 5.00 | 25 |
| member-08 | 0 | `NULL` | 0 |
| member-10 | 0 | `NULL` | 0 |

## Query 08 · Show signed wallet transfers and the running balance for member-01

```sql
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
           ORDER BY transfer_id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS running_balance
FROM member_ledger
ORDER BY transfer_id;
```

**2 rows**

| transfer_id | recorded_at | listing_id | reason | net_credits | running_balance |
| --- | --- | --- | --- | --- | --- |
| 1 | 2026-12-30T17:42:52.806Z | `NULL` | starter_credit | 500 | 500 |
| 13 | 2026-12-30T17:42:52.806Z | 1 | hold | -100 | 400 |

## Query 09 · View escrow outstanding on member-09's requests

```sql
SELECT l.listing_id, l.title, l.state, w.balance AS held_credits
FROM listings AS l JOIN wallet_accounts AS w USING (listing_id)
JOIN members AS m ON m.member_id = l.requester_id
WHERE m.handle = 'member-09' AND w.balance > 0 ORDER BY l.listing_id;
```

**1 row**

| listing_id | title | state | held_credits |
| --- | --- | --- | --- |
| 9 | Deliver room signage | disputed | 110 |

## Query 10 · View the assigned provider pipeline and time remaining

```sql
SELECT l.listing_id, l.title, l.state, l.due_at, l.due_at - now() AS time_remaining
FROM listings AS l JOIN members AS m ON m.member_id = l.provider_id
WHERE m.handle = 'member-09' AND l.state IN ('assigned','submitted','disputed')
ORDER BY l.due_at;
```

**1 row**

| listing_id | title | state | due_at | time_remaining |
| --- | --- | --- | --- | --- |
| 7 | Organize a projector kit | assigned | 2027-01-04T17:42:52.806Z | 4 days 23:59:59.935 |

## Query 11 · View all tasks the selected requester has posted

```sql
SELECT l.listing_id, l.title, l.state, l.budget, l.agreed_credits
FROM listings AS l JOIN members AS m ON m.member_id = l.requester_id
WHERE m.handle = 'member-01' ORDER BY l.posted_at DESC, l.listing_id;
```

**1 row**

| listing_id | title | state | budget | agreed_credits |
| --- | --- | --- | --- | --- |
| 1 | Statistics practice session | completed | 100 | 100 |

## Query 12 · Recommend open tasks that match a member's skills

```sql
SELECT p.listing_id, p.title, count(*) AS matching_skills
FROM public_listings AS p JOIN listing_skills AS ls USING (listing_id)
JOIN member_skills AS ms USING (skill_id) JOIN members AS m USING (member_id)
JOIN listings AS l USING (listing_id)
WHERE m.handle = 'member-02' AND l.requester_id <> m.member_id
GROUP BY p.listing_id, p.title ORDER BY matching_skills DESC, p.listing_id;
```

**1 row**

| listing_id | title | matching_skills |
| --- | --- | --- |
| 6 | Proofread a short report | 1 |

## Query 13 · Rank the public leaderboard by XP and average rating, with shared ranks for ties

```sql
SELECT handle, completed_tasks, average_rating, xp, tier,
       dense_rank() OVER (ORDER BY xp DESC, average_rating DESC NULLS LAST) AS leaderboard_rank
FROM public_leaderboard
ORDER BY leaderboard_rank, handle;
```

**3 rows**

| handle | completed_tasks | average_rating | xp | tier | leaderboard_rank |
| --- | --- | --- | --- | --- | --- |
| member-02 | 1 | 5.00 | 25 | New | 1 |
| member-04 | 1 | 5.00 | 25 | New | 1 |
| member-06 | 1 | `NULL` | 25 | New | 2 |

## Query 14 · Compare all submitted quotes and the price gap to the previous quote on each listing

```sql
SELECT l.title, m.handle, b.quote, b.proposed_due_at, b.status,
       row_number() OVER quote_order AS quote_position,
       b.quote - lag(b.quote) OVER quote_order AS gap_from_previous_quote
FROM bids AS b
JOIN listings AS l USING (listing_id)
JOIN members AS m ON m.member_id = b.bidder_id
WINDOW quote_order AS (PARTITION BY b.listing_id ORDER BY b.quote, b.bid_id)
ORDER BY l.listing_id, quote_position;
```

**5 rows**

| title | handle | quote | proposed_due_at | status | quote_position | gap_from_previous_quote |
| --- | --- | --- | --- | --- | --- | --- |
| Design a club event flyer | member-04 | 80 | 2027-01-02T17:42:52.806Z | accepted | 1 | `NULL` |
| Design a club event flyer | member-05 | 105 | 2027-01-03T17:42:52.806Z | declined | 2 | 25 |
| Illustrate a workshop handout | member-08 | 120 | 2027-01-02T17:42:52.806Z | accepted | 1 | `NULL` |
| Proofread a short report | member-05 | 55 | 2027-01-02T17:42:52.806Z | withdrawn | 1 | `NULL` |
| Proofread a short report | member-02 | 60 | 2027-01-01T17:42:52.806Z | pending | 2 | 5 |

## Query 15 · Track XP and progress toward the next tier

```sql
SELECT handle, completed_tasks, xp, tier,
       CASE tier WHEN 'New' THEN 5 - completed_tasks
                 WHEN 'Experienced' THEN 20 - completed_tasks ELSE 0 END AS tasks_to_next_tier
FROM member_reputation ORDER BY xp DESC, handle;
```

**12 rows**

| handle | completed_tasks | xp | tier | tasks_to_next_tier |
| --- | --- | --- | --- | --- |
| member-02 | 1 | 25 | New | 4 |
| member-04 | 1 | 25 | New | 4 |
| member-06 | 1 | 25 | New | 4 |
| member-01 | 0 | 0 | New | 5 |
| member-03 | 0 | 0 | New | 5 |
| member-05 | 0 | 0 | New | 5 |
| member-07 | 0 | 0 | New | 5 |
| member-08 | 0 | 0 | New | 5 |
| member-09 | 0 | 0 | New | 5 |
| member-10 | 0 | 0 | New | 5 |
| member-11 | 0 | 0 | New | 5 |
| member-12 | 0 | 0 | New | 5 |

## Query 16 · Read bilateral review history for member-02

```sql
SELECT r.listing_id, author.handle AS reviewer, recipient.handle AS reviewed_member,
       r.stars, r.feedback
FROM reviews AS r JOIN members AS author ON author.member_id = r.reviewer_id
JOIN members AS recipient ON recipient.member_id = r.reviewee_id
WHERE 'member-02' IN (author.handle, recipient.handle)
ORDER BY r.created_at DESC, r.listing_id, r.reviewer_id;
```

**2 rows**

| listing_id | reviewer | reviewed_member | stars | feedback |
| --- | --- | --- | --- | --- |
| 1 | member-01 | member-02 | 5 | Clear explanations. |
| 1 | member-02 | member-01 | 4 | Instructions were clear. |

## Query 17 · Inspect cancelled listings and count recorded consents

```sql
SELECT l.listing_id, l.title, count(mc.member_id) AS consents
FROM listings AS l LEFT JOIN mutual_cancellation AS mc USING (listing_id)
WHERE l.state = 'cancelled' GROUP BY l.listing_id, l.title ORDER BY l.listing_id;
```

**2 rows**

| listing_id | title | consents |
| --- | --- | --- |
| 5 | Move club display boards | 2 |
| 10 | Label loan equipment | 1 |

## Query 18 · Compare starter-credit issuance from the reserve with fee collection

```sql
SELECT coalesce(sum(credits) FILTER (WHERE reason = 'starter_credit'), 0) AS starter_credits,
       coalesce(sum(credits) FILTER (WHERE reason = 'fee'), 0) AS credits_removed_from_play
FROM wallet_transfers;
```

**1 row**

| starter_credits | credits_removed_from_play |
| --- | --- |
| 6000 | 17 |

## Query 19 · Flag repeated paid requester-provider pairings within 30 days for manual review

```sql
SELECT requester_id, provider_id, count(*) AS paired_completions
FROM listings WHERE state IN ('completed','auto_completed')
    AND closed_at >= now() - INTERVAL '30 days'
GROUP BY requester_id, provider_id HAVING count(*) >= 3
ORDER BY paired_completions DESC, requester_id, provider_id;
```

**0 rows**

*The query returned no rows for this dataset.*

## Query 20 · Compare matching rates for fixed-price and bidding listings

```sql
SELECT mode, count(*) AS posted, count(provider_id) AS matched,
       round(100.0 * count(provider_id) / count(*), 2) AS match_pct
FROM listings GROUP BY mode ORDER BY mode;
```

**2 rows**

| mode | posted | matched | match_pct |
| --- | --- | --- | --- |
| bidding | 3 | 2 | 66.67 |
| fixed | 7 | 6 | 85.71 |

## Query 21 · List open work that is overdue and still assigned

```sql
SELECT listing_id, provider_id, due_at, now() - due_at AS overdue_by
FROM listings WHERE state = 'assigned' AND due_at < now() ORDER BY due_at;
```

**0 rows**

*The query returned no rows for this dataset.*

## Query 22 · Prioritize unresolved disputes with evidence counts

```sql
SELECT d.listing_id, d.explanation, d.opened_at, now() - d.opened_at AS age,
       count(a.attachment_id) AS evidence_files
FROM disputes AS d LEFT JOIN attachments AS a
    ON a.listing_id = d.listing_id AND a.context = 'dispute_evidence'
WHERE d.decided_at IS NULL
GROUP BY d.listing_id, d.explanation, d.opened_at ORDER BY d.opened_at;
```

**1 row**

| listing_id | explanation | opened_at | age | evidence_files |
| --- | --- | --- | --- | --- |
| 9 | The delivery location was unavailable. | 2026-12-30T17:42:52.806Z | 00:00:00.072 | 1 |

## Query 23 · Report typical posting-to-closure time for completed listings

```sql
SELECT c.name, count(*) AS completed,
       round((percentile_cont(0.5) WITHIN GROUP (
           ORDER BY extract(epoch FROM l.closed_at - l.posted_at) / 3600
       ))::numeric, 2) AS median_hours
FROM listings AS l JOIN categories AS c USING (category_id)
WHERE l.state IN ('completed','auto_completed')
GROUP BY c.name ORDER BY median_hours DESC;
```

**3 rows**

| name | completed | median_hours |
| --- | --- | --- |
| Technical support | 1 | 48.00 |
| Design | 1 | 0.00 |
| Tutoring | 1 | 0.00 |

## Query 24 · Compare each category's settlement fees with the marketplace total

```sql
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
```

**4 rows**

| name | fees | share_of_total_fees_pct |
| --- | --- | --- |
| Design | 7 | 41.18 |
| Technical support | 5 | 29.41 |
| Tutoring | 5 | 29.41 |
| Campus errands | 0 | 0.00 |

## Query 25 · Report decisions and time to resolution by moderator

```sql
SELECT m.handle, count(d.listing_id) AS disputes_resolved,
       avg(d.decided_at - d.opened_at) AS average_resolution_time
FROM staff_members AS s JOIN members AS m USING (member_id)
LEFT JOIN disputes AS d ON d.decided_by = s.member_id
GROUP BY m.handle ORDER BY disputes_resolved DESC, m.handle;
```

**2 rows**

| handle | disputes_resolved | average_resolution_time |
| --- | --- | --- |
| member-12 | 1 | 00:00:00 |
| member-11 | 0 | `NULL` |

## Query 26 · Show high-value open escrow balances and their task status

```sql
SELECT l.listing_id, l.title, l.state, w.balance AS held_credits
FROM wallet_accounts AS w JOIN listings AS l USING (listing_id)
WHERE w.kind = 'escrow' AND w.balance >= 90 ORDER BY w.balance DESC, l.listing_id;
```

**2 rows**

| listing_id | title | state | held_credits |
| --- | --- | --- | --- |
| 9 | Deliver room signage | disputed | 110 |
| 8 | Crop event photos | submitted | 95 |

## Query 27 · Compare demand on open tasks with the number of active members per skill

```sql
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
```

**5 rows**

| name | open_tasks | active_members |
| --- | --- | --- |
| Writing | 1 | 1 |
| Delivery | 0 | 2 |
| Hardware | 0 | 2 |
| Illustration | 0 | 3 |
| Statistics | 0 | 1 |
