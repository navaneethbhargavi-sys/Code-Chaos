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
- Conversations + messages (customer-support MVP: 25 conversations, 150 messages across WhatsApp/Instagram/Messenger/web)
- Customer channel identities (25 rows linking customers to their messaging channels)
- Business policies (booking horizon, min notice, cancellation window, return/refund windows, allow reschedule)
- RLS on every table: strict multi-tenant isolation, composite foreign keys, least-privilege grants

## Scope — what this database is (and is not)

`testdbstuff` is a **simplified, self-contained testing database for commerce +
appointments + basic customer support**. It is intentionally NOT the full
33-table production schema from `database-handover/`.

- It contains **19 tables**: the core commerce/appointments domain (businesses,
  customers, memberships, products + variants, services + variants, orders,
  appointments + status history, staff services, availability rules +
  exceptions, business policies, delivery regions, business addresses) plus the
  customer-support tables (`conversations`, `messages`,
  `customer_channel_identities`).
- It does **not** include every table in the full 33-table schema (e.g. analytics,
  notifications, audit/log tables, and any other domain tables that live in the
  production schema). If you need the complete 33-table schema for integration
  testing, use `database-handover/` instead — `testdbstuff` is a lean,
  fast-to-reset subset that covers the commerce/appointments/customer-support
  paths your FastAPI backend exercises.
- The customer-support tables (`conversations`, `messages`,
  `customer_channel_identities`) were added so the MVP chat/inbox flow is
  covered. If your MVP needs more support tables, extend `testing_extensions.sql`
  and regenerate the seed via `scripts/generate_seed.py`.

**Scope question answered:** `testdbstuff` is a simplified testing database for
commerce/appointments (now including the customer-support MVP tables), not the
full 33-table integration schema. Use `database-handover/` for the complete
schema.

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
Run `testdbstuff/db/reset.sql` — it drops ALL 19 testing tables (CASCADE), removing every testing row and table and leaving the database back to its post-migration state. **Safety: this is only safe on the dedicated testdbstuff project — it will drop these 19 tables, so never run it against production or a shared database.** Then re-run Step 2 and Step 3.

## Rules followed
- Every tenant table has non-null `business_id` + RLS + per-operation policies
- Composite FKs `(business_id, …) → (business_id, id)` block cross-tenant references
- Money is bigint centimes; default currency per business; default timezone `Africa/Casablanca`
- All data is fictional; no secrets, no credentials, no real PII
- Testing data is isolated from production — separate tables, separate seed
