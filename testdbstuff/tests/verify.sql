-- verify_testing.sql
-- Read-only verification counts for the testing dataset. Run in Supabase SQL Editor.
-- Expects: every count > 0 except intentionally-empty groups (restaurant/hotel have no delivery regions).

SELECT 'businesses' AS tbl, count(*) FROM public.businesses
UNION ALL SELECT 'business_addresses', count(*) FROM public.business_addresses
UNION ALL SELECT 'business_policies', count(*) FROM public.business_policies
UNION ALL SELECT 'delivery_regions', count(*) FROM public.delivery_regions
UNION ALL SELECT 'services', count(*) FROM public.services
UNION ALL SELECT 'service_variants', count(*) FROM public.service_variants
UNION ALL SELECT 'staff_services', count(*) FROM public.staff_services
UNION ALL SELECT 'availability_rules', count(*) FROM public.availability_rules
UNION ALL SELECT 'availability_exceptions', count(*) FROM public.availability_exceptions
UNION ALL SELECT 'customers', count(*) FROM public.customers
UNION ALL SELECT 'products', count(*) FROM public.products
UNION ALL SELECT 'product_variants', count(*) FROM public.product_variants
UNION ALL SELECT 'appointments', count(*) FROM public.appointments
UNION ALL SELECT 'appointment_status_history', count(*) FROM public.appointment_status_history
UNION ALL SELECT 'customer_channel_identities', count(*) FROM public.customer_channel_identities
UNION ALL SELECT 'conversations', count(*) FROM public.conversations
UNION ALL SELECT 'messages', count(*) FROM public.messages;

-- Edge-case spot checks
SELECT 'out_of_stock_variants' AS check_name, count(*) FROM public.product_variants WHERE stock_quantity = 0 AND is_available = false;
SELECT 'cancelled_appointments' AS check_name, count(*) FROM public.appointments WHERE status = 'cancelled';
SELECT 'no_show_appointments' AS check_name, count(*) FROM public.appointments WHERE status = 'no_show';
SELECT 'customers_missing_email' AS check_name, count(*) FROM public.customers WHERE email IS NULL;
SELECT 'customers_missing_phone' AS check_name, count(*) FROM public.customers WHERE phone_e164 IS NULL;
SELECT 'multi_currency_businesses' AS check_name, count(DISTINCT default_currency) FROM public.businesses;
SELECT 'multi_timezone_businesses' AS check_name, count(DISTINCT timezone) FROM public.businesses;

-- Integrity: availability_exceptions must satisfy closed_xor_hours
-- (is_closed=TRUE => hours NULL; is_closed=FALSE => hours NOT NULL)
SELECT 'exceptions_closed_with_hours' AS check_name, count(*) AS bad
FROM public.availability_exceptions
WHERE is_closed AND (starts_at IS NOT NULL OR ends_at IS NOT NULL);
SELECT 'exceptions_open_without_hours' AS check_name, count(*) AS bad
FROM public.availability_exceptions
WHERE NOT is_closed AND (starts_at IS NULL OR ends_at IS NULL);

-- =====================================================================
-- Cross-tenant RLS isolation tests
-- These verify that a user from one business cannot see another business's data.
-- IMPORTANT: RLS is bypassed for the postgres/superuser role, so this section
-- must run as the `authenticated` role. It does SET ROLE authenticated and
-- resets after each test. If SET ROLE fails, run these tests through a client
-- that sends the JWT (e.g. PostgREST) instead of the SQL Editor.
-- Each block sets auth.uid() via request.jwt.claims, queries the other
-- business's tables (expect 0 rows), then resets auth and role.
-- =====================================================================

SET ROLE authenticated;

-- Test 1: biz_mar_fashion owner should NOT see biz_mar_electron data
DO $$
DECLARE
    fashion_owner uuid;
BEGIN
    SELECT m.user_id INTO fashion_owner
    FROM public.memberships m
    JOIN public.businesses b ON m.business_id = b.id
    WHERE b.name ILIKE '%fashion%' AND m.role = 'owner'
    LIMIT 1;
    PERFORM set_config('request.jwt.claims', json_build_object('sub', fashion_owner)::text, true);
    RAISE NOTICE 'RLS Test 1: auth.uid() = fashion owner %', fashion_owner;
END $$;

SELECT 'rls_fashion_owner_sees_electron_businesses' AS test, count(*) AS count
FROM public.businesses WHERE name ILIKE '%electron%';
SELECT 'rls_fashion_owner_sees_electron_customers' AS test, count(*) AS count
FROM public.customers c JOIN public.businesses b ON c.business_id = b.id
WHERE b.name ILIKE '%electron%';
SELECT 'rls_fashion_owner_sees_electron_products' AS test, count(*) AS count
FROM public.products p JOIN public.businesses b ON p.business_id = b.id
WHERE b.name ILIKE '%electron%';
SELECT 'rls_fashion_owner_sees_electron_appointments' AS test, count(*) AS count
FROM public.appointments a JOIN public.businesses b ON a.business_id = b.id
WHERE b.name ILIKE '%electron%';
SELECT 'rls_fashion_owner_sees_electron_conversations' AS test, count(*) AS count
FROM public.conversations c JOIN public.businesses b ON c.business_id = b.id
WHERE b.name ILIKE '%electron%';
SELECT 'rls_fashion_owner_sees_electron_messages' AS test, count(*) AS count
FROM public.messages m JOIN public.businesses b ON m.business_id = b.id
WHERE b.name ILIKE '%electron%';

SELECT set_config('request.jwt.claims', '{}', true);

-- Test 2: biz_mar_electron owner should NOT see biz_mar_fashion data
DO $$
DECLARE
    electron_owner uuid;
BEGIN
    SELECT m.user_id INTO electron_owner
    FROM public.memberships m
    JOIN public.businesses b ON m.business_id = b.id
    WHERE b.name ILIKE '%electron%' AND m.role = 'owner'
    LIMIT 1;
    PERFORM set_config('request.jwt.claims', json_build_object('sub', electron_owner)::text, true);
    RAISE NOTICE 'RLS Test 2: auth.uid() = electron owner %', electron_owner;
END $$;

SELECT 'rls_electron_owner_sees_fashion_businesses' AS test, count(*) AS count
FROM public.businesses WHERE name ILIKE '%fashion%';
SELECT 'rls_electron_owner_sees_fashion_customers' AS test, count(*) AS count
FROM public.customers c JOIN public.businesses b ON c.business_id = b.id
WHERE b.name ILIKE '%fashion%';
SELECT 'rls_electron_owner_sees_fashion_products' AS test, count(*) AS count
FROM public.products p JOIN public.businesses b ON p.business_id = b.id
WHERE b.name ILIKE '%fashion%';
SELECT 'rls_electron_owner_sees_fashion_appointments' AS test, count(*) AS count
FROM public.appointments a JOIN public.businesses b ON a.business_id = b.id
WHERE b.name ILIKE '%fashion%';
SELECT 'rls_electron_owner_sees_fashion_conversations' AS test, count(*) AS count
FROM public.conversations c JOIN public.businesses b ON c.business_id = b.id
WHERE b.name ILIKE '%fashion%';
SELECT 'rls_electron_owner_sees_fashion_messages' AS test, count(*) AS count
FROM public.messages m JOIN public.businesses b ON m.business_id = b.id
WHERE b.name ILIKE '%fashion%';

SELECT set_config('request.jwt.claims', '{}', true);

-- Done. All RLS isolation tests above should return count = 0.
-- Reset the role so the session isn't left as authenticated.
RESET ROLE;
-- (Run as authenticated role; RLS is bypassed for postgres.)
