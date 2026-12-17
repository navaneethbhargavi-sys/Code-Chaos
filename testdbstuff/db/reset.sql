-- reset_testing_db.sql
-- Complete reset of the testdbstuff testing database.
--
-- !! SAFETY READ FIRST !!
-- This script drops ALL 19 tables that schema/testing_extensions.sql creates.
-- It is ONLY safe to run against the dedicated testdbstuff Supabase project
-- (a fresh, empty project created for testing). DO NOT run it against
-- production or any shared database that contains real data in these tables.
-- CASCADE removes dependent FKs, policies, indexes, and constraints on these
-- tables. Anything referencing these tables from OUTSIDE this schema will
-- also be affected, so confirm you are on the testing project first.
--
-- What it does:
--   1. Drops all 19 testing tables (CASCADE): businesses, customers,
--      memberships, products, product_variants, orders, business_addresses,
--      services, service_variants, staff_services, availability_rules,
--      availability_exceptions, business_policies, delivery_regions,
--      appointments, appointment_status_history, customer_channel_identities,
--      conversations, messages
--   2. Optionally drops the btree_gist extension (commented out by default)
--
-- What it does NOT do:
--   - Does not touch any other schema/database
--   - Does not drop citext or vector extensions (only btree_gist, and only if uncommented)
--
-- Re-runnable: every DROP uses IF EXISTS.
-- After reset, re-run in order:
--   1. schema/testing_extensions.sql
--   2. db/seed.sql
--   3. tests/verify.sql
--
-- To reset ONLY the data but keep tables (rarely needed): truncate each table
-- or re-run seed.sql (it uses ON CONFLICT DO NOTHING and is idempotent).

-- 1. Drop all testing tables (cascade removes FKs/policies/indexes/constraints)
DROP TABLE IF EXISTS public.appointment_status_history CASCADE;
DROP TABLE IF EXISTS public.appointments CASCADE;
DROP TABLE IF EXISTS public.messages CASCADE;
DROP TABLE IF EXISTS public.conversations CASCADE;
DROP TABLE IF EXISTS public.customer_channel_identities CASCADE;
DROP TABLE IF EXISTS public.delivery_regions CASCADE;
DROP TABLE IF EXISTS public.business_policies CASCADE;
DROP TABLE IF EXISTS public.availability_exceptions CASCADE;
DROP TABLE IF EXISTS public.availability_rules CASCADE;
DROP TABLE IF EXISTS public.staff_services CASCADE;
DROP TABLE IF EXISTS public.service_variants CASCADE;
DROP TABLE IF EXISTS public.services CASCADE;
DROP TABLE IF EXISTS public.product_variants CASCADE;
DROP TABLE IF EXISTS public.products CASCADE;
DROP TABLE IF EXISTS public.business_addresses CASCADE;
DROP TABLE IF EXISTS public.memberships CASCADE;
DROP TABLE IF EXISTS public.customers CASCADE;
DROP TABLE IF EXISTS public.orders CASCADE;
DROP TABLE IF EXISTS public.businesses CASCADE;

-- 2. Drop btree_gist extension if no longer needed (optional, safe)
-- DROP EXTENSION IF EXISTS btree_gist;

-- Done. The testing database is empty and back to its post-migration state.
-- Re-run testing_extensions.sql -> seed.sql -> verify.sql to start over.
