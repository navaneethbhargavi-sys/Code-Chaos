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
UNION ALL SELECT 'appointment_status_history', count(*) FROM public.appointment_status_history;

-- Edge-case spot checks
SELECT 'out_of_stock_variants' AS check_name, count(*) FROM public.product_variants WHERE stock_quantity = 0 AND is_available = false;
SELECT 'cancelled_appointments' AS check_name, count(*) FROM public.appointments WHERE status = 'cancelled';
SELECT 'no_show_appointments' AS check_name, count(*) FROM public.appointments WHERE status = 'no_show';
SELECT 'customers_missing_email' AS check_name, count(*) FROM public.customers WHERE email IS NULL;
SELECT 'customers_missing_phone' AS check_name, count(*) FROM public.customers WHERE phone_e164 IS NULL;
SELECT 'multi_currency_businesses' AS check_name, count(DISTINCT default_currency) FROM public.businesses;
SELECT 'multi_timezone_businesses' AS check_name, count(DISTINCT timezone) FROM public.businesses;
