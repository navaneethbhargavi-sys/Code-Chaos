# 03 — Sample Development Data
Show in this order:
1. This folder's JSON files — one per table, 701 fictional rows, 3 sample businesses (fashion / electronics / salon). Canonical dataset lives in `../../sample-data/`; manifest there lists counts and the 3 businesses.
2. `seed.sql` — loads everything into a dev database (needs the 7 test Auth users created in the dashboard first; emails listed in `../../sample-data/README.md`). On the live project a no-auth variant (`seed_noauth.sql`, upstream in `database/supabase/`) was applied 2026-12-16 instead: 673 of 701 rows, skipping profiles/memberships/invitations/notifications until the Auth users exist; full `seed.sql` remains for later.
3. `verify_seed.sql` — run after seeding; proves counts and money totals. Already run by the owner against the no-auth seed on 2026-12-16 (no failures reported); expected: OK on every check.
4. `cleanup_seed.sql` — removes only this fictional dataset when done.
Notes: user UUIDs in JSON are placeholders resolved by email at seed time; knowledge embeddings are intentionally NULL (no fake vectors); plan prices here are placeholders, not live pricing.
