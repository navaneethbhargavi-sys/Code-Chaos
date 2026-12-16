# Subscription Plans and Limits

Machine-readable: `subscription-plans.json` — `actual_live_plans` (rows
currently in the live table) and `seeded_sample_plans` (the same 3 sample
placeholder rows they were seeded from).

## Actual live plans: 3 seeded sample placeholders — no production pricing

Migration 00022 (`plans` + `subscriptions`) itself seeds **zero** plan
rows: tier codes, names, prices and limits are a founder decision
(automated billing was deferred until validation). Since then, the Batch 3
sample seed applied on 2026-12-16 (673-row no-auth variant) inserted the
3 fictional plans (starter/growth/scale, `metadata.sample = true`) into the
live table. They are **placeholders only — never quote them as production
pricing or limits**.

> Status: live presence owner-confirmed 2026-12-16 (no-auth seed applied,
> `verify_seed.sql` run). Re-confirm with `testing/inspect_database.sql`
> section 12 / bundle key `plans_live` before quoting any commercial limit.
> Founder production pricing remains pending (open decision 2 in the
> handover README).

## Plans table shape (00022, verified)

Platform catalog (no `business_id`); authenticated SELECT of `is_active`
rows only; no authenticated writes. Columns: `id`, `code` (unique),
`name`, `description`, `monthly_price_centimes` (bigint ≥0, default 0),
`currency` (3-char, default `MAD`), nullable limit columns
`max_team_members`, `max_products`, `max_customers`,
`max_ai_messages_per_month`, `max_knowledge_documents`, `max_channels`
(each `>=0` or **NULL = unlimited**), `is_active` (default true),
`sort_order`, `metadata jsonb`, timestamps.

`subscriptions`: one *current* row per business (partial unique on
`trialing/active/past_due`), owner writes / owner+admin reads, no delete.
`usage_records` (00023) is the enforcement feed: backend rollups keyed by
`(business_id, metric, period_start, period_end)` using metrics
`ai_messages, input_tokens, output_tokens, total_tokens,
knowledge_documents, team_members, products, customers, channels,
storage_bytes, automation_runs`. **No DB trigger/function enforces plan
limits today** — limit checks are application/backend responsibility
reading `plans` + `usage_records`/live counts. Nothing in the schema
auto-downgrades or blocks on limit breach.

## Sample plans (fictional placeholders — NOT live, NOT commercial)

Seeded only by `seed.sql` (`metadata.sample=true`):

| code | name | MAD/month | team | products | customers | AI msgs/mo | knowledge docs | channels |
|---|---|---|---|---|---|---|---|---|
| starter | Starter | 990.00 | 2 | 50 | 200 | 1,000 | 10 | 1 |
| growth | Growth | 299.00 | 5 | 500 | 2,000 | 5,000 | 50 | 2 |
| scale | Scale | 799.00 | NULL (unlimited) | NULL | NULL | NULL | NULL | 5 |

(prices shown converted from centimes: 9900/29900/79900.) These exist so
integrators can exercise subscription/usage flows end-to-end. The AI
developer must not hard-code them as product pricing.
