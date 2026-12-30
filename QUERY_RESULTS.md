# Campus Exchange SQL Query Results

All 27 statements in [queries.sql](queries.sql) were run against a fresh database with the checked-in [synthetic seed data](seed.sql).

- **Engine** · PostgreSQL 19.0 running in PGlite
- **Run time** · 2026-12-30 17:48:55.564+00
- **Seed data** · 200 listings. The checks in [verify.sql](verify.sql) passed before the queries ran.

Queries that use the current time can produce different results on later runs.

## Query 01 · Browse open tasks

```sql
SELECT * FROM public_listings ORDER BY due_at, listing_id;
```

**18 rows**

| listing_id | title | category | mode | budget | due_at |
| --- | --- | --- | --- | --- | --- |
| 195 | Club design brief 185 | Design | bidding | 39 | 2026-10-09T16:56:55.305Z |
| 182 | Campus tech request 172 | Technical support | bidding | 42 | 2026-10-15T22:08:55.305Z |
| 169 | Campus delivery 159 | Campus errands | fixed | 45 | 2026-10-19T20:26:55.305Z |
| 156 | Club design brief 146 | Design | fixed | 48 | 2026-10-29T09:38:55.305Z |
| 143 | Campus tech request 133 | Technical support | fixed | 51 | 2026-11-01T23:13:55.305Z |
| 140 | Club design brief 130 | Design | fixed | 56 | 2026-11-04T19:58:55.305Z |
| 127 | Campus delivery 117 | Campus errands | fixed | 59 | 2026-11-08T17:16:55.305Z |
| 114 | Peer tutoring session 104 | Tutoring | bidding | 62 | 2026-11-14T16:28:55.305Z |
| 101 | Campus tech request 091 | Technical support | bidding | 65 | 2026-11-22T08:03:55.305Z |
| 88 | Campus delivery 078 | Campus errands | bidding | 68 | 2026-11-26T06:21:55.305Z |
| 75 | Club design brief 065 | Design | fixed | 71 | 2026-12-04T16:33:55.305Z |
| 62 | Campus tech request 052 | Technical support | fixed | 74 | 2026-12-09T09:08:55.305Z |
| 49 | Campus delivery 039 | Campus errands | fixed | 77 | 2026-12-14T14:26:55.305Z |
| 36 | Club design brief 026 | Design | bidding | 80 | 2026-12-23T13:38:55.305Z |
| 23 | Campus tech request 013 | Technical support | bidding | 83 | 2026-12-27T05:13:55.305Z |
| 20 | Club design brief 010 | Design | bidding | 32 | 2026-12-30T21:58:55.305Z |
| 11 | Peer tutoring session 001 | Tutoring | fixed | 47 | 2027-01-01T04:13:55.305Z |
| 6 | Proofread a short report | Tutoring | bidding | 60 | 2027-01-01T17:48:55.305Z |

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
| 6 | Proofread a short report | Tutoring | bidding | 60 | 2027-01-01T17:48:55.305Z |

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
| Campus errands | 1 | 110.00 |
| Tutoring | 4 | 70.25 |
| Design | 6 | 64.83 |
| Technical support | 5 | 58.00 |

## Query 04 · Rank skills by listing demand

```sql
SELECT s.name, count(ls.listing_id) AS tagged_listings
FROM skills AS s LEFT JOIN listing_skills AS ls USING (skill_id)
GROUP BY s.name ORDER BY tagged_listings DESC, s.name;
```

**5 rows**

| name | tagged_listings |
| --- | --- |
| Illustration | 63 |
| Statistics | 50 |
| Hardware | 48 |
| Delivery | 38 |
| Writing | 1 |

## Query 05 · Examine the latest state changes

```sql
SELECT listing_id, from_state, to_state, recorded_at
FROM listing_events ORDER BY recorded_at DESC, event_id DESC LIMIT 15;
```

**15 rows**

| listing_id | from_state | to_state | recorded_at |
| --- | --- | --- | --- |
| 12 | assigned | submitted | 2026-12-30T16:38:55.305Z |
| 13 | assigned | submitted | 2026-12-30T13:03:55.305Z |
| 8 | assigned | submitted | 2026-12-30T08:48:55.305Z |
| 11 | `NULL` | open | 2026-12-30T07:11:55.305Z |
| 12 | open | assigned | 2026-12-30T00:36:55.305Z |
| 13 | open | assigned | 2026-12-30T00:00:55.305Z |
| 18 | submitted | completed | 2026-12-29T23:16:55.305Z |
| 14 | submitted | disputed | 2026-12-29T21:28:55.305Z |
| 19 | submitted | completed | 2026-12-29T19:42:55.305Z |
| 12 | `NULL` | open | 2026-12-29T19:34:55.305Z |
| 10 | open | cancelled | 2026-12-29T16:48:55.305Z |
| 18 | assigned | submitted | 2026-12-29T15:08:55.305Z |
| 14 | assigned | submitted | 2026-12-29T14:28:55.305Z |
| 9 | assigned | disputed | 2026-12-29T12:48:55.305Z |
| 10 | `NULL` | open | 2026-12-29T11:48:55.305Z |

## Query 06 · Compare provider rating averages by category

```sql
SELECT c.name, count(*) AS rating_count, round(avg(r.stars), 2) AS average_stars
FROM listings AS l JOIN reviews AS r USING (listing_id)
JOIN categories AS c USING (category_id)
WHERE r.reviewer_id = l.requester_id
GROUP BY c.name ORDER BY average_stars DESC, c.name;
```

**4 rows**

| name | rating_count | average_stars |
| --- | --- | --- |
| Campus errands | 21 | 4.48 |
| Design | 37 | 4.30 |
| Tutoring | 34 | 4.26 |
| Technical support | 31 | 4.19 |

## Query 07 · Rank active providers who list Illustration as a skill

```sql
SELECT r.handle, r.completed_tasks, r.average_rating, r.xp
FROM member_reputation AS r JOIN member_skills AS ms USING (member_id)
JOIN members AS m USING (member_id) JOIN skills AS s USING (skill_id)
WHERE s.name = 'Illustration' AND m.active
ORDER BY r.xp DESC, r.average_rating DESC NULLS LAST, r.handle;
```

**13 rows**

| handle | completed_tasks | average_rating | xp |
| --- | --- | --- | --- |
| member-39 | 5 | 4.13 | 125 |
| member-51 | 5 | 3.90 | 125 |
| member-16 | 4 | 4.83 | 100 |
| member-21 | 4 | 4.67 | 100 |
| member-41 | 4 | 4.50 | 100 |
| member-26 | 4 | 4.29 | 100 |
| member-24 | 3 | 4.60 | 75 |
| member-31 | 3 | 4.17 | 75 |
| member-36 | 3 | 4.00 | 75 |
| member-46 | 2 | 4.80 | 50 |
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
           ORDER BY recorded_at, transfer_id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS running_balance
FROM member_ledger
ORDER BY recorded_at, transfer_id;
```

**2 rows**

| transfer_id | recorded_at | listing_id | reason | net_credits | running_balance |
| --- | --- | --- | --- | --- | --- |
| 1 | 2026-09-30T17:53:55.305Z | `NULL` | starter_credit | 500 | 500 |
| 53 | 2026-12-24T17:48:55.305Z | 1 | hold | -100 | 400 |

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
| 7 | Organize a projector kit | assigned | 2027-01-02T17:48:55.305Z | 2 days 23:59:59.728 |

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

**3 rows**

| listing_id | title | matching_skills |
| --- | --- | --- |
| 6 | Proofread a short report | 1 |
| 11 | Peer tutoring session 001 | 1 |
| 114 | Peer tutoring session 104 | 1 |

## Query 13 · Rank the public leaderboard by XP and average rating, with shared ranks for ties

```sql
SELECT handle, completed_tasks, average_rating, xp, tier,
       dense_rank() OVER (ORDER BY xp DESC, average_rating DESC NULLS LAST) AS leaderboard_rank
FROM public_leaderboard
ORDER BY leaderboard_rank, handle;
```

**43 rows**

| handle | completed_tasks | average_rating | xp | tier | leaderboard_rank |
| --- | --- | --- | --- | --- | --- |
| member-28 | 5 | 4.75 | 125 | Experienced | 1 |
| member-39 | 5 | 4.13 | 125 | Experienced | 2 |
| member-45 | 5 | 4.00 | 125 | Experienced | 3 |
| member-51 | 5 | 3.90 | 125 | Experienced | 4 |
| member-34 | 4 | 4.86 | 100 | New | 5 |
| member-16 | 4 | 4.83 | 100 | New | 6 |
| member-30 | 4 | 4.71 | 100 | New | 7 |
| member-21 | 4 | 4.67 | 100 | New | 8 |
| member-37 | 4 | 4.67 | 100 | New | 8 |
| member-49 | 4 | 4.67 | 100 | New | 8 |
| member-43 | 4 | 4.60 | 100 | New | 9 |
| member-41 | 4 | 4.50 | 100 | New | 10 |
| member-32 | 4 | 4.38 | 100 | New | 11 |
| member-17 | 4 | 4.33 | 100 | New | 12 |
| member-22 | 4 | 4.29 | 100 | New | 13 |
| member-26 | 4 | 4.29 | 100 | New | 13 |
| member-15 | 4 | 4.20 | 100 | New | 14 |
| member-47 | 4 | 4.00 | 100 | New | 15 |
| member-50 | 3 | 4.88 | 75 | New | 16 |
| member-14 | 3 | 4.83 | 75 | New | 17 |
| member-38 | 3 | 4.67 | 75 | New | 18 |
| member-48 | 3 | 4.67 | 75 | New | 18 |
| member-24 | 3 | 4.60 | 75 | New | 19 |
| member-40 | 3 | 4.50 | 75 | New | 20 |
| member-44 | 3 | 4.50 | 75 | New | 20 |
| member-18 | 3 | 4.40 | 75 | New | 21 |
| member-19 | 3 | 4.40 | 75 | New | 21 |
| member-13 | 3 | 4.33 | 75 | New | 22 |
| member-20 | 3 | 4.33 | 75 | New | 22 |
| member-35 | 3 | 4.25 | 75 | New | 23 |
| member-23 | 3 | 4.20 | 75 | New | 24 |
| member-31 | 3 | 4.17 | 75 | New | 25 |
| member-36 | 3 | 4.00 | 75 | New | 26 |
| member-33 | 3 | 3.50 | 75 | New | 27 |
| member-25 | 2 | 5.00 | 50 | New | 28 |
| member-52 | 2 | 4.83 | 50 | New | 29 |
| member-46 | 2 | 4.80 | 50 | New | 30 |
| member-27 | 2 | 4.50 | 50 | New | 31 |
| member-42 | 2 | 4.50 | 50 | New | 31 |
| member-02 | 1 | 5.00 | 25 | New | 32 |
| member-04 | 1 | 5.00 | 25 | New | 32 |
| member-29 | 1 | 3.00 | 25 | New | 33 |
| member-06 | 1 | `NULL` | 25 | New | 34 |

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

**138 rows**

| title | handle | quote | proposed_due_at | status | quote_position | gap_from_previous_quote |
| --- | --- | --- | --- | --- | --- | --- |
| Design a club event flyer | member-04 | 80 | 2026-12-24T17:48:55.305Z | accepted | 1 | `NULL` |
| Design a club event flyer | member-05 | 105 | 2026-12-24T21:48:55.305Z | declined | 2 | 25 |
| Illustrate a workshop handout | member-08 | 120 | 2026-12-15T17:48:55.305Z | accepted | 1 | `NULL` |
| Proofread a short report | member-05 | 55 | 2027-01-01T21:48:55.305Z | withdrawn | 1 | `NULL` |
| Proofread a short report | member-02 | 60 | 2027-01-01T19:48:55.305Z | pending | 2 | 5 |
| Peer tutoring session 002 | member-22 | 58 | 2026-12-31T06:38:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 002 | member-23 | 63 | 2026-12-31T10:38:55.305Z | declined | 2 | 5 |
| Club design brief 005 | member-14 | 56 | 2027-01-01T09:53:55.305Z | accepted | 1 | `NULL` |
| Club design brief 008 | member-47 | 54 | 2026-12-30T11:08:55.305Z | accepted | 1 | `NULL` |
| Club design brief 008 | member-48 | 59 | 2026-12-30T15:08:55.305Z | declined | 2 | 5 |
| Club design brief 010 | member-15 | 34 | 2026-12-30T23:58:55.305Z | pending | 1 | `NULL` |
| Campus tech request 013 | member-48 | 88 | 2026-12-27T07:13:55.305Z | pending | 1 | `NULL` |
| Campus tech request 013 | member-49 | 93 | 2026-12-27T09:13:55.305Z | pending | 2 | 5 |
| Campus delivery 016 | member-40 | 86 | 2026-12-24T11:28:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 016 | member-41 | 91 | 2026-12-24T15:28:55.305Z | declined | 2 | 5 |
| Campus delivery 018 | member-49 | 66 | 2026-12-23T17:18:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 018 | member-50 | 71 | 2026-12-23T21:18:55.305Z | declined | 2 | 5 |
| Peer tutoring session 021 | member-41 | 45 | 2026-12-22T10:33:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 021 | member-42 | 48 | 2026-12-22T14:33:55.305Z | declined | 2 | 3 |
| Peer tutoring session 024 | member-34 | 43 | 2026-12-21T23:48:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 024 | member-35 | 46 | 2026-12-22T03:48:55.305Z | declined | 2 | 3 |
| Club design brief 026 | member-42 | 79 | 2026-12-23T15:38:55.305Z | pending | 1 | `NULL` |
| Club design brief 026 | member-43 | 82 | 2026-12-23T17:38:55.305Z | pending | 2 | 3 |
| Club design brief 029 | member-35 | 77 | 2026-12-21T19:53:55.305Z | accepted | 1 | `NULL` |
| Club design brief 029 | member-36 | 80 | 2026-12-21T23:53:55.305Z | declined | 2 | 3 |
| Campus tech request 032 | member-27 | 75 | 2026-12-18T20:08:55.305Z | accepted | 1 | `NULL` |
| Campus tech request 032 | member-28 | 78 | 2026-12-19T00:08:55.305Z | declined | 2 | 3 |
| Campus tech request 034 | member-36 | 55 | 2026-12-17T18:58:55.305Z | accepted | 1 | `NULL` |
| Campus tech request 034 | member-37 | 58 | 2026-12-17T22:58:55.305Z | declined | 2 | 3 |
| Campus tech request 035 | member-20 | 73 | 2026-12-17T16:23:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 037 | member-28 | 53 | 2026-12-15T05:36:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 037 | member-29 | 56 | 2026-12-15T09:36:55.305Z | declined | 2 | 3 |
| Peer tutoring session 040 | member-21 | 32 | 2026-12-14T05:51:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 043 | member-13 | 30 | 2026-12-13T04:23:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 043 | member-14 | 31 | 2026-12-13T08:23:55.305Z | declined | 2 | 1 |
| Club design brief 045 | member-22 | 66 | 2026-12-14T13:13:55.305Z | accepted | 1 | `NULL` |
| Club design brief 048 | member-14 | 64 | 2026-12-13T09:28:55.305Z | accepted | 1 | `NULL` |
| Club design brief 048 | member-15 | 65 | 2026-12-13T13:28:55.305Z | declined | 2 | 1 |
| Campus tech request 051 | member-47 | 62 | 2026-12-09T14:43:55.305Z | accepted | 1 | `NULL` |
| Campus tech request 051 | member-48 | 63 | 2026-12-09T18:43:55.305Z | declined | 2 | 1 |
| Campus tech request 053 | member-15 | 42 | 2026-12-09T22:33:55.305Z | accepted | 1 | `NULL` |
| Campus tech request 053 | member-16 | 43 | 2026-12-10T02:33:55.305Z | declined | 2 | 1 |
| Campus delivery 056 | member-48 | 40 | 2026-12-06T03:48:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 056 | member-49 | 41 | 2026-12-06T07:48:55.305Z | declined | 2 | 1 |
| Campus delivery 059 | member-40 | 75 | 2026-12-04T18:03:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 059 | member-41 | 95 | 2026-12-04T22:03:55.305Z | declined | 2 | 20 |
| Peer tutoring session 061 | member-48 | 55 | 2026-12-04T10:53:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 061 | member-49 | 75 | 2026-12-04T14:53:55.305Z | declined | 2 | 20 |
| Peer tutoring session 064 | member-42 | 52 | 2026-12-02T20:08:55.305Z | declined | 1 | `NULL` |
| Peer tutoring session 064 | member-41 | 53 | 2026-12-02T16:08:55.305Z | accepted | 2 | 1 |
| Club design brief 067 | member-35 | 50 | 2026-12-05T04:23:55.305Z | declined | 1 | `NULL` |
| Club design brief 067 | member-34 | 51 | 2026-12-05T00:23:55.305Z | accepted | 2 | 1 |
| Club design brief 069 | member-43 | 86 | 2026-12-03T14:13:55.305Z | declined | 1 | `NULL` |
| Club design brief 069 | member-42 | 87 | 2026-12-03T10:13:55.305Z | accepted | 2 | 1 |
| Club design brief 070 | member-26 | 49 | 2026-12-02T14:38:55.305Z | accepted | 1 | `NULL` |
| Campus tech request 072 | member-35 | 84 | 2026-11-30T08:28:55.305Z | declined | 1 | `NULL` |
| Campus tech request 072 | member-34 | 85 | 2026-11-30T04:28:55.305Z | accepted | 2 | 1 |
| Campus tech request 075 | member-27 | 83 | 2026-11-29T00:06:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 078 | member-20 | 62 | 2026-11-26T08:21:55.305Z | pending | 1 | `NULL` |
| Campus delivery 078 | member-21 | 80 | 2026-11-26T10:21:55.305Z | pending | 2 | 18 |
| Peer tutoring session 080 | member-28 | 42 | 2026-11-25T14:11:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 083 | member-20 | 40 | 2026-11-24T11:26:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 083 | member-21 | 58 | 2026-11-24T15:26:55.305Z | declined | 2 | 18 |
| Club design brief 086 | member-14 | 35 | 2026-11-26T03:58:55.305Z | declined | 1 | `NULL` |
| Club design brief 086 | member-13 | 38 | 2026-11-25T23:58:55.305Z | accepted | 2 | 3 |
| Club design brief 088 | member-22 | 71 | 2026-11-24T13:48:55.305Z | declined | 1 | `NULL` |
| Club design brief 088 | member-21 | 74 | 2026-11-24T09:48:55.305Z | accepted | 2 | 3 |
| Campus tech request 091 | member-15 | 69 | 2026-11-22T12:03:55.305Z | pending | 1 | `NULL` |
| Campus tech request 091 | member-14 | 72 | 2026-11-22T10:03:55.305Z | pending | 2 | 3 |
| Campus tech request 094 | member-47 | 67 | 2026-11-19T23:18:55.305Z | declined | 1 | `NULL` |
| Campus tech request 094 | member-46 | 70 | 2026-11-19T19:18:55.305Z | accepted | 2 | 3 |
| Campus delivery 096 | member-15 | 31 | 2026-11-18T10:08:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 096 | member-16 | 47 | 2026-11-18T14:08:55.305Z | declined | 2 | 16 |
| Campus delivery 099 | member-47 | 29 | 2026-11-16T10:23:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 099 | member-48 | 45 | 2026-11-16T14:23:55.305Z | declined | 2 | 16 |
| Peer tutoring session 102 | member-40 | 83 | 2026-11-15T13:38:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 102 | member-41 | 99 | 2026-11-15T17:38:55.305Z | declined | 2 | 16 |
| Peer tutoring session 104 | member-48 | 63 | 2026-11-14T18:28:55.305Z | pending | 1 | `NULL` |
| Peer tutoring session 104 | member-49 | 79 | 2026-11-14T20:28:55.305Z | pending | 2 | 16 |
| Club design brief 105 | member-32 | 81 | 2026-11-17T14:53:55.305Z | accepted | 1 | `NULL` |
| Club design brief 107 | member-42 | 56 | 2026-11-16T01:43:55.305Z | declined | 1 | `NULL` |
| Club design brief 107 | member-41 | 61 | 2026-11-15T21:43:55.305Z | accepted | 2 | 5 |
| Club design brief 110 | member-33 | 59 | 2026-11-14T01:58:55.305Z | accepted | 1 | `NULL` |
| Campus tech request 113 | member-27 | 52 | 2026-11-11T13:36:55.305Z | declined | 1 | `NULL` |
| Campus tech request 113 | member-26 | 57 | 2026-11-11T09:36:55.305Z | accepted | 2 | 5 |
| Campus tech request 115 | member-34 | 74 | 2026-11-10T08:26:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 118 | member-27 | 72 | 2026-11-07T22:41:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 118 | member-28 | 86 | 2026-11-08T02:41:55.305Z | declined | 2 | 14 |
| Peer tutoring session 121 | member-19 | 70 | 2026-11-06T16:56:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 121 | member-20 | 84 | 2026-11-06T20:56:55.305Z | declined | 2 | 14 |
| Peer tutoring session 123 | member-28 | 50 | 2026-11-06T11:46:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 123 | member-29 | 64 | 2026-11-06T15:46:55.305Z | declined | 2 | 14 |
| Club design brief 126 | member-21 | 41 | 2026-11-07T02:01:55.305Z | declined | 1 | `NULL` |
| Club design brief 126 | member-20 | 48 | 2026-11-06T22:01:55.305Z | accepted | 2 | 7 |
| Club design brief 129 | member-14 | 39 | 2026-11-05T05:33:55.305Z | declined | 1 | `NULL` |
| Club design brief 129 | member-13 | 46 | 2026-11-05T01:33:55.305Z | accepted | 2 | 7 |
| Campus tech request 131 | member-22 | 75 | 2026-11-03T20:23:55.305Z | declined | 1 | `NULL` |
| Campus tech request 131 | member-21 | 82 | 2026-11-03T16:23:55.305Z | accepted | 2 | 7 |
| Campus tech request 134 | member-14 | 61 | 2026-11-02T12:38:55.305Z | accepted | 1 | `NULL` |
| Campus tech request 134 | member-15 | 73 | 2026-11-02T16:38:55.305Z | declined | 2 | 12 |
| Campus delivery 137 | member-46 | 59 | 2026-10-30T10:53:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 137 | member-47 | 71 | 2026-10-30T14:53:55.305Z | declined | 2 | 12 |
| Campus delivery 139 | member-14 | 39 | 2026-10-29T16:43:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 139 | member-15 | 51 | 2026-10-29T20:43:55.305Z | declined | 2 | 12 |
| Peer tutoring session 140 | member-39 | 57 | 2026-10-28T22:08:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 142 | member-47 | 37 | 2026-10-28T00:58:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 142 | member-48 | 49 | 2026-10-28T04:58:55.305Z | declined | 2 | 12 |
| Club design brief 145 | member-40 | 35 | 2026-10-29T12:13:55.305Z | accepted | 1 | `NULL` |
| Club design brief 148 | member-33 | 80 | 2026-10-27T19:51:55.305Z | declined | 1 | `NULL` |
| Club design brief 148 | member-32 | 89 | 2026-10-27T15:51:55.305Z | accepted | 2 | 9 |
| Club design brief 150 | member-40 | 69 | 2026-10-27T23:41:55.305Z | accepted | 1 | `NULL` |
| Campus tech request 153 | member-33 | 48 | 2026-10-24T07:56:55.305Z | accepted | 1 | `NULL` |
| Campus tech request 153 | member-34 | 58 | 2026-10-24T11:56:55.305Z | declined | 2 | 10 |
| Campus delivery 156 | member-26 | 46 | 2026-10-21T09:11:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 156 | member-27 | 56 | 2026-10-21T13:11:55.305Z | declined | 2 | 10 |
| Campus delivery 158 | member-34 | 82 | 2026-10-20T15:01:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 158 | member-35 | 92 | 2026-10-20T19:01:55.305Z | declined | 2 | 10 |
| Peer tutoring session 161 | member-26 | 80 | 2026-10-19T20:16:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 161 | member-27 | 90 | 2026-10-20T00:16:55.305Z | declined | 2 | 10 |
| Peer tutoring session 164 | member-19 | 78 | 2026-10-18T17:31:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 164 | member-20 | 88 | 2026-10-18T21:31:55.305Z | declined | 2 | 10 |
| Club design brief 166 | member-27 | 58 | 2026-10-18T17:21:55.305Z | accepted | 1 | `NULL` |
| Club design brief 166 | member-28 | 68 | 2026-10-18T21:21:55.305Z | declined | 2 | 10 |
| Club design brief 169 | member-21 | 45 | 2026-10-19T04:36:55.305Z | declined | 1 | `NULL` |
| Club design brief 169 | member-20 | 56 | 2026-10-19T00:36:55.305Z | accepted | 2 | 11 |
| Campus tech request 172 | member-52 | 35 | 2026-10-16T00:08:55.305Z | pending | 1 | `NULL` |
| Campus tech request 172 | member-13 | 43 | 2026-10-16T02:08:55.305Z | pending | 2 | 8 |
| Campus tech request 174 | member-21 | 71 | 2026-10-14T20:58:55.305Z | accepted | 1 | `NULL` |
| Campus tech request 174 | member-22 | 79 | 2026-10-15T00:58:55.305Z | declined | 2 | 8 |
| Campus tech request 175 | member-45 | 33 | 2026-10-14T15:23:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 177 | member-13 | 69 | 2026-10-12T03:13:55.305Z | accepted | 1 | `NULL` |
| Campus delivery 177 | member-14 | 77 | 2026-10-12T07:13:55.305Z | declined | 2 | 8 |
| Peer tutoring session 180 | member-46 | 67 | 2026-10-10T23:28:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 183 | member-38 | 65 | 2026-10-09T22:43:55.305Z | accepted | 1 | `NULL` |
| Peer tutoring session 183 | member-39 | 73 | 2026-10-10T02:43:55.305Z | declined | 2 | 8 |
| Club design brief 185 | member-47 | 45 | 2026-10-09T18:56:55.305Z | pending | 1 | `NULL` |
| Club design brief 188 | member-39 | 43 | 2026-10-10T14:11:55.305Z | accepted | 1 | `NULL` |
| Club design brief 188 | member-40 | 51 | 2026-10-10T18:11:55.305Z | declined | 2 | 8 |

## Query 15 · Track XP and progress toward the next tier

```sql
SELECT handle, completed_tasks, xp, tier,
       CASE tier WHEN 'New' THEN 5 - completed_tasks
                 WHEN 'Experienced' THEN 20 - completed_tasks ELSE 0 END AS tasks_to_next_tier
FROM member_reputation ORDER BY xp DESC, handle;
```

**52 rows**

| handle | completed_tasks | xp | tier | tasks_to_next_tier |
| --- | --- | --- | --- | --- |
| member-28 | 5 | 125 | Experienced | 15 |
| member-39 | 5 | 125 | Experienced | 15 |
| member-45 | 5 | 125 | Experienced | 15 |
| member-51 | 5 | 125 | Experienced | 15 |
| member-15 | 4 | 100 | New | 1 |
| member-16 | 4 | 100 | New | 1 |
| member-17 | 4 | 100 | New | 1 |
| member-21 | 4 | 100 | New | 1 |
| member-22 | 4 | 100 | New | 1 |
| member-26 | 4 | 100 | New | 1 |
| member-30 | 4 | 100 | New | 1 |
| member-32 | 4 | 100 | New | 1 |
| member-34 | 4 | 100 | New | 1 |
| member-37 | 4 | 100 | New | 1 |
| member-41 | 4 | 100 | New | 1 |
| member-43 | 4 | 100 | New | 1 |
| member-47 | 4 | 100 | New | 1 |
| member-49 | 4 | 100 | New | 1 |
| member-13 | 3 | 75 | New | 2 |
| member-14 | 3 | 75 | New | 2 |
| member-18 | 3 | 75 | New | 2 |
| member-19 | 3 | 75 | New | 2 |
| member-20 | 3 | 75 | New | 2 |
| member-23 | 3 | 75 | New | 2 |
| member-24 | 3 | 75 | New | 2 |
| member-31 | 3 | 75 | New | 2 |
| member-33 | 3 | 75 | New | 2 |
| member-35 | 3 | 75 | New | 2 |
| member-36 | 3 | 75 | New | 2 |
| member-38 | 3 | 75 | New | 2 |
| member-40 | 3 | 75 | New | 2 |
| member-44 | 3 | 75 | New | 2 |
| member-48 | 3 | 75 | New | 2 |
| member-50 | 3 | 75 | New | 2 |
| member-25 | 2 | 50 | New | 3 |
| member-27 | 2 | 50 | New | 3 |
| member-42 | 2 | 50 | New | 3 |
| member-46 | 2 | 50 | New | 3 |
| member-52 | 2 | 50 | New | 3 |
| member-02 | 1 | 25 | New | 4 |
| member-04 | 1 | 25 | New | 4 |
| member-06 | 1 | 25 | New | 4 |
| member-29 | 1 | 25 | New | 4 |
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

**9 rows**

| listing_id | title | consents |
| --- | --- | --- |
| 5 | Move club display boards | 2 |
| 10 | Label loan equipment | 1 |
| 66 | Campus delivery 056 | 2 |
| 79 | Club design brief 069 | 2 |
| 92 | Peer tutoring session 082 | 2 |
| 105 | Campus tech request 095 | 2 |
| 118 | Club design brief 108 | 2 |
| 186 | Campus delivery 176 | 2 |
| 199 | Club design brief 189 | 2 |

## Query 18 · Compare starter-credit issuance from the reserve with fee collection

```sql
SELECT coalesce(sum(credits) FILTER (WHERE reason = 'starter_credit'), 0) AS starter_credits,
       coalesce(sum(credits) FILTER (WHERE reason = 'fee'), 0) AS credits_removed_from_play
FROM wallet_transfers;
```

**1 row**

| starter_credits | credits_removed_from_play |
| --- | --- |
| 26000 | 350 |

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
| bidding | 78 | 69 | 88.46 |
| fixed | 122 | 112 | 91.80 |

## Query 21 · List open work that is overdue and still assigned

```sql
SELECT listing_id, provider_id, due_at, now() - due_at AS overdue_by
FROM listings WHERE state = 'assigned' AND due_at < now() ORDER BY due_at;
```

**9 rows**

| listing_id | provider_id | due_at | overdue_by |
| --- | --- | --- | --- |
| 192 | 14 | 2026-10-10T01:18:55.305Z | 81 days 16:30:00.281 |
| 179 | 20 | 2026-10-19T00:36:55.305Z | 72 days 17:12:00.281 |
| 166 | 26 | 2026-10-21T09:11:55.305Z | 70 days 08:37:00.281 |
| 153 | 31 | 2026-10-27T22:23:55.305Z | 63 days 19:25:00.281 |
| 85 | 27 | 2026-11-29T00:06:55.305Z | 31 days 17:42:00.281 |
| 72 | 33 | 2026-12-04T08:18:55.305Z | 26 days 09:30:00.281 |
| 59 | 38 | 2026-12-11T05:53:55.305Z | 19 days 11:55:00.281 |
| 46 | 44 | 2026-12-16T00:48:55.305Z | 14 days 17:00:00.281 |
| 33 | 50 | 2026-12-22T02:23:55.305Z | 8 days 15:25:00.281 |

## Query 22 · Prioritize unresolved disputes with evidence counts

```sql
SELECT d.listing_id, d.explanation, d.opened_at, now() - d.opened_at AS age,
       count(a.attachment_id) AS evidence_files
FROM disputes AS d LEFT JOIN attachments AS a
    ON a.listing_id = d.listing_id AND a.context = 'dispute_evidence'
WHERE d.decided_at IS NULL
GROUP BY d.listing_id, d.explanation, d.opened_at ORDER BY d.opened_at;
```

**10 rows**

| listing_id | explanation | opened_at | age | evidence_files |
| --- | --- | --- | --- | --- |
| 189 | The deliverable needs review. | 2026-10-11T00:03:55.305Z | 80 days 17:45:00.281 | 1 |
| 176 | The deliverable needs review. | 2026-10-18T06:21:55.305Z | 73 days 11:27:00.281 | 1 |
| 108 | The deliverable needs review. | 2026-11-16T21:58:55.305Z | 43 days 19:50:00.281 | 1 |
| 95 | The deliverable needs review. | 2026-11-25T02:16:55.305Z | 35 days 15:32:00.281 | 1 |
| 82 | The deliverable needs review. | 2026-11-29T17:28:55.305Z | 31 days 00:20:00.281 | 1 |
| 69 | The deliverable needs review. | 2026-12-04T17:03:55.305Z | 26 days 00:45:00.281 | 1 |
| 56 | The deliverable needs review. | 2026-12-12T22:38:55.305Z | 17 days 19:10:00.281 | 1 |
| 43 | The deliverable needs review. | 2026-12-17T00:33:55.305Z | 13 days 17:15:00.281 | 1 |
| 9 | The delivery location was unavailable. | 2026-12-29T12:48:55.305Z | 1 day 05:00:00.281 | 1 |
| 14 | The deliverable needs review. | 2026-12-29T21:28:55.305Z | 20:20:00.281 | 1 |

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

**4 rows**

| name | completed | median_hours |
| --- | --- | --- |
| Design | 42 | 91.11 |
| Technical support | 36 | 58.76 |
| Tutoring | 37 | 38.93 |
| Campus errands | 23 | 25.80 |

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
| Design | 106 | 30.29 |
| Tutoring | 94 | 26.86 |
| Technical support | 93 | 26.57 |
| Campus errands | 57 | 16.29 |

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
| member-12 | 9 | 28:06:40 |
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
| Illustration | 6 | 13 |
| Hardware | 5 | 13 |
| Delivery | 4 | 12 |
| Statistics | 2 | 12 |
| Writing | 1 | 12 |
