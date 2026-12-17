# Testing Database — Supabase

Fictional multi-country, multi-industry testing dataset for a fresh Supabase project.
Everything here is **sample data only** — no real customers, no credentials, no production data.

## What's in it

- 8 fictional businesses across Morocco, France, UAE, USA, Egypt
- Industries: fashion e-commerce, electronics retail, beauty salon, restaurant, hotel, consumer electronics, cleaning service, pharmacy
- Multiple currencies (MAD, EUR, AED, USD, EGP), languages (fr, ar, darija, en), timezones
- Business addresses, contact info, opening hours, delivery regions + fees + ETAs
- Products + variants (with inventory; some out of stock, some archived, similar names)
- Services + variants (durations, prices, staff assignments, weekly availability, dated closures)
- Appointments (scheduled/confirmed/completed/cancelled/no_show + a conflicting booking edge case)
- Orders (delivered/confirmed/cancelled), customers (some missing email/phone), appointment status history
- Business policies (booking horizon, min notice, cancellation window, return/refund windows, allow reschedule)
- RLS on every table: strict multi-tenant isolation, composite foreign keys, least-privilege grants

## Files

| File | Purpose |
|------|---------|
| `schema/testing_extensions.sql` | Adds testing tables + RLS + policies + indexes |
| `db/seed.sql` | Loads fictional sample data |
| `db/reset.sql` | Removes testing data + tables (safe, re-runnable) |
| `tests/verify.sql` | Read-only counts + edge-case spot checks |
| `scripts/generate_seed.py` | Regenerates `db/seed.sql` |

## Big steps (4 total)

### Step 1 — Create the Supabase project
Create a new Supabase project in the dashboard. This is your **testing** database — never point it at production data.

### Step 2 — Apply the schema migration
Open the SQL Editor in your Supabase dashboard and run:
```
testdbstuff/schema/testing_extensions.sql
```
This creates services, appointments, delivery regions, business policies, addresses, availability, staff services, with RLS and composite FKs. One paste, one run.

### Step 3 — Seed the data
Run:
```
testdbstuff/db/seed.sql
```
Loads all fictional businesses, customers, products, services, appointments, orders, delivery regions. Re-runnable (uses `ON CONFLICT DO NOTHING`).

### Step 4 — Verify
Run:
```
testdbstuff/tests/verify.sql
```
Confirms every table has rows and edge cases are present (out-of-stock variants, cancelled/no-show appointments, missing customer info, multiple currencies/timezones).

## Reset (start over)
Run `testdbstuff/db/reset.sql` — removes all testing rows and drops the testing tables, leaving the original schema intact. Then re-run Step 2 and Step 3.

## Rules followed
- Every tenant table has non-null `business_id` + RLS + per-operation policies
- Composite FKs `(business_id, …) → (business_id, id)` block cross-tenant references
- Money is bigint centimes; default currency per business; default timezone `Africa/Casablanca`
- All data is fictional; no secrets, no credentials, no real PII
- Testing data is isolated from production — separate tables, separate seed
