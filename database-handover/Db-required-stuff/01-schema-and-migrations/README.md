# 01 — SQL Schema & Migrations
Show in this order:
1. `schema.sql` — the full database structure (33 tables). Point out: every tenant table has `business_id`, composite foreign keys, RLS enabled.
2. `migrations/baseline-migration.sql` — same snapshot as a fresh-install sequence (candidate name `20261215000027_baseline_snapshot.sql`).
3. `migrations-README.md` — how it was assembled.
4. `inspect_database.sql` — run once in Supabase SQL Editor to verify against the live database (read-only).
Honest caveat to say out loud: saved migrations 00009-00026 are verbatim; migrations 00001-00008 were applied manually earlier and never saved, so that first segment is a labelled reconstruction. The read-only inspection bundle WAS run by the owner on 2026-12-15 and drove the Batch 2 corrections (00025/00026, applied + verified); Segment A is replaced only when a `supabase db pull` / full constraint diff supplies ground truth.
