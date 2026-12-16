# Migration README — baseline snapshot

## What this is

`baseline-migration.sql` (candidate CLI name
`20261215000027_baseline_snapshot.sql`, following the repo convention
`YYYYMMDDHHMMSS_short_description.sql` used by files 00009–00026) is a
**single-file snapshot** assembled by `tools/build_handover.py`:

1. **Segment A** — reconstruction of migrations 00001–00008
   (`profiles`, `businesses`, `business_settings`, `assistant_settings`,
   `memberships`, `business_invitations`, `private.*` helpers, their RLS,
   `product_categories`, `products`, `product_variants`, `product_images`,
   `inventory_movements`). **UNVERIFIED** — the original files were applied
   via the SQL Editor in earlier sessions and were never saved to the repo.
   Column lists come from `database/supabase/seed.sql` INSERTs and
   `database/sample-data/*.json`; the five Phase-1 functions are *not*
   reconstructed (their live bodies arrive verbatim in 00026).
2. **Segment B** — `supabase/migrations/20261215000009…00026` concatenated
   **verbatim, in order**, except one annotated correction: 00015 line 108
   created `knowledge_chunks_delete_admin` on `knowledge_documents`
   (transcription slip in the repo file); the snapshot places it on
   `knowledge_chunks`, matching the live-verified state
   (`database/docs/database-security-review.md` Medium item 1). The repo
   file itself is untouched (applied migrations are never edited).

There is **no invented migration history**: no files claiming to be
00001–00008 are created, and nothing asserts Segment A is the original SQL.

Final-state notes: migration 00025 (grants + composite-FK swaps) and 00026
(`search_path=''` for the five Phase-1 functions) are the last word where
they conflict with earlier files — the concatenation order ensures that.

## How to test the baseline (isolated environment only)

Prerequisites: a **fresh** Supabase project (or empty database with `auth`
+ `storage` schemas — vanilla PostgreSQL will fail at 00018 storage buckets
and at `auth.users` references). Supabase CLI is **not** installed in the
authoring workspace, so this was not CLI-tested.

1. Preferred: save as `supabase/migrations/20261215000027_baseline_snapshot.sql`
   in a scratch CLI project and run `supabase db reset`, **or** paste the
   whole file into the isolated project's SQL Editor and Run.
2. Expect: 33 public tables, RLS enabled on all, then run
   `../testing/verify_seed.sql` after seeding (seed needs the 7 test Auth
   users first — see `../sample-data/README.md` upstream copy logic in the
   main README) and `../testing/test_rls.sql`.
3. **Never** apply to the live project: it would collide with existing
   objects and its Segment A may differ from live in defaults/CHECKs.

## Replacing Segment A with ground truth (do this)

Option 1 (preferred when CLI is available): `supabase db pull` on the live
project → commit the pulled migration → retire Segment A.
Option 2: run `../testing/inspect_database.sql`, diff
`pg_get_constraintdef` / `pg_get_functiondef` output against Segment A,
and patch Segment A (regenerate with `tools/build_handover.py`).

## Known fresh-install risks in Segment A

- `inventory_movements.reason` CHECK lists only the proven minimum
  (`sale`, `restock`, `return`); live 00008 may allow more.
- `memberships.status` CHECK lists `active`/`removed` only (proven by
  function/policy code); live may allow more.
- `businesses.status` has **no** CHECK in the reconstruction (unknown live).
- Helper bodies (`private.*`) and Segment-A RLS policies are inferred from
  call sites + master prompt §10, not fetched live definitions.
- `products`/`product_categories` etc. may have extra unique indexes live
  (e.g. per-business SKU) that the reconstruction omits.
- No triggers are created: saved migrations contain none; if Segment A
  originally had `updated_at` triggers, the baseline will differ (seed data
  always sets `updated_at` explicitly, so sample loading is unaffected).
