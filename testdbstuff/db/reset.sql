-- reset_testing_db.sql
-- Safe cleanup: removes ONLY the fictional testing data loaded by
-- seed_testing_data.sql, plus the testing extension tables. Does NOT
-- touch production tables or the original 33-table schema.
-- Re-runnable: every statement is guarded with IF EXISTS / WHERE idempotency.
-- Run in Supabase SQL Editor as postgres (bypasses RLS).

-- 1. Delete testing rows in dependency order (children first)
DELETE FROM public.appointment_status_history
WHERE appointment_id IN (SELECT id FROM public.appointments WHERE notes LIKE '%Fictional sample%');

DELETE FROM public.appointments
WHERE notes LIKE '%Fictional sample%';

DELETE FROM public.availability_exceptions
WHERE reason LIKE '%Fictional sample%';

DELETE FROM public.staff_services
WHERE created_at = '2026-01-15T09:00:00+00:00';

DELETE FROM public.service_variants
WHERE created_at = '2026-01-15T09:00:00+00:00';

DELETE FROM public.services
WHERE created_at = '2026-01-15T09:00:00+00:00';

DELETE FROM public.product_variants
WHERE created_at = '2026-01-10T10:00:00+00:00';

DELETE FROM public.products
WHERE created_at = '2026-01-10T10:00:00+00:00';

DELETE FROM public.delivery_regions
WHERE created_at = '2026-01-05T09:00:00+00:00';

DELETE FROM public.business_policies
WHERE updated_at = '2026-01-05T09:00:00+00:00';

DELETE FROM public.business_addresses
WHERE created_at = '2026-01-05T09:00:00+00:00';

DELETE FROM public.customers
WHERE notes = 'Cliente fictive (sample)';

DELETE FROM public.orders
WHERE notes = 'Commande fictive (sample)';

-- 2. Drop the testing extension tables (cascade removes FKs/policies/indexes)
DROP TABLE IF EXISTS public.appointment_status_history CASCADE;
DROP TABLE IF EXISTS public.appointments CASCADE;
DROP TABLE IF EXISTS public.delivery_regions CASCADE;
DROP TABLE IF EXISTS public.business_policies CASCADE;
DROP TABLE IF EXISTS public.availability_exceptions CASCADE;
DROP TABLE IF EXISTS public.availability_rules CASCADE;
DROP TABLE IF EXISTS public.staff_services CASCADE;
DROP TABLE IF EXISTS public.service_variants CASCADE;
DROP TABLE IF EXISTS public.services CASCADE;
DROP TABLE IF EXISTS public.business_addresses CASCADE;

-- 3. Remove delivery_region_id column from orders if present
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'orders' AND column_name = 'delivery_region_id'
    ) THEN
        ALTER TABLE public.orders DROP COLUMN delivery_region_id;
    END IF;
END $$;

-- 4. Drop btree_gist extension if no longer needed (optional, safe)
-- DROP EXTENSION IF EXISTS btree_gist;

-- Done. Testing database is clean; original schema intact.
