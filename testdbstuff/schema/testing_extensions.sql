-- testdbstuff/schema/testing_extensions.sql
-- Self-contained testing schema: base tables + testing extensions + RLS.
-- Safe to run once on a FRESH Supabase project (no prior schema needed).
-- Conventions: business_id NOT NULL, composite FKs, UNIQUE(business_id,id),
-- RLS in same migration, per-operation policies, bigint centimes, MAD default,
-- Africa/Casablanca timezone.

-- ===== 0. EXTENSIONS =====
CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE EXTENSION IF NOT EXISTS citext;
CREATE EXTENSION IF NOT EXISTS vector;

-- ===== 0. BASE TABLES (minimal, needed by testing tables) =====

CREATE TABLE IF NOT EXISTS public.businesses (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name text NOT NULL,
    description text,
    industry text,
    status text NOT NULL DEFAULT 'active',
    default_currency text NOT NULL DEFAULT 'MAD' CHECK (char_length(default_currency) = 3),
    default_language text NOT NULL DEFAULT 'en' CHECK (char_length(default_language) = 2),
    timezone text NOT NULL DEFAULT 'Africa/Casablanca',
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.customers (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    name text,
    phone_e164 text,
    email citext,
    city text,
    preferred_language text DEFAULT 'en' CHECK (preferred_language IN ('en', 'fr', 'ar', 'darija')),
    marketing_consent boolean NOT NULL DEFAULT false,
    notes text,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT customers_business_id_id_key UNIQUE (business_id, id)
);

CREATE TABLE IF NOT EXISTS public.memberships (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    user_id uuid NOT NULL,
    role text NOT NULL DEFAULT 'staff' CHECK (role IN ('owner', 'admin', 'staff')),
    status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'removed')),
    joined_at timestamptz NOT NULL DEFAULT now(),
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT memberships_business_user_unique UNIQUE (business_id, user_id)
);

-- Add consent_updated_at to customers if a prior run created the table without it
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'customers' AND column_name = 'consent_updated_at'
    ) THEN
        ALTER TABLE public.customers ADD COLUMN consent_updated_at timestamptz;
    END IF;
END $$;

-- Add created_at/updated_at to memberships if a prior run created the table without them
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'memberships' AND column_name = 'created_at'
    ) THEN
        ALTER TABLE public.memberships ADD COLUMN created_at timestamptz NOT NULL DEFAULT now();
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'memberships' AND column_name = 'updated_at'
    ) THEN
        ALTER TABLE public.memberships ADD COLUMN updated_at timestamptz NOT NULL DEFAULT now();
    END IF;
END $$;

-- Add id column to staff_services if a prior run created the table without it
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'staff_services' AND column_name = 'id'
    ) THEN
        ALTER TABLE public.staff_services DROP CONSTRAINT IF EXISTS staff_services_pkey;
        ALTER TABLE public.staff_services ADD COLUMN id uuid PRIMARY KEY DEFAULT gen_random_uuid();
        ALTER TABLE public.staff_services ADD CONSTRAINT staff_services_business_user_service_key UNIQUE (business_id, user_id, service_id);
    END IF;
END $$;

-- Remove any pre-existing FK from memberships.user_id to a users table
-- (testing has no real Auth users; user_id is a placeholder uuid)
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.table_constraints
        WHERE table_schema = 'public' AND table_name = 'memberships'
          AND constraint_name = 'memberships_user_id_fkey'
          AND constraint_type = 'FOREIGN KEY'
    ) THEN
        ALTER TABLE public.memberships DROP CONSTRAINT memberships_user_id_fkey;
    END IF;
END $$;

-- Remove any pre-existing single-column FK staff_services.user_id -> users table
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.table_constraints
        WHERE table_schema = 'public' AND table_name = 'staff_services'
          AND constraint_name = 'staff_services_user_id_fkey'
          AND constraint_type = 'FOREIGN KEY'
    ) THEN
        ALTER TABLE public.staff_services DROP CONSTRAINT staff_services_user_id_fkey;
    END IF;
END $$;

-- Remove any pre-existing FK appointment_status_history.changed_by -> users table
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.table_constraints
        WHERE table_schema = 'public' AND table_name = 'appointment_status_history'
          AND constraint_name = 'appointment_status_history_changed_by_fkey'
          AND constraint_type = 'FOREIGN KEY'
    ) THEN
        ALTER TABLE public.appointment_status_history DROP CONSTRAINT appointment_status_history_changed_by_fkey;
    END IF;
END $$;

CREATE TABLE IF NOT EXISTS public.products (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    name text NOT NULL,
    description text,
    sku text,
    base_price_centimes bigint NOT NULL DEFAULT 0 CHECK (base_price_centimes >= 0),
    currency text NOT NULL DEFAULT 'MAD' CHECK (char_length(currency) = 3),
    is_available boolean NOT NULL DEFAULT true,
    is_archived boolean NOT NULL DEFAULT false,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT products_business_id_id_key UNIQUE (business_id, id)
);

CREATE TABLE IF NOT EXISTS public.product_variants (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    product_id uuid NOT NULL,
    sku text,
    size text,
    color text,
    price_override_centimes bigint CHECK (price_override_centimes IS NULL OR price_override_centimes >= 0),
    stock_quantity int NOT NULL DEFAULT 0 CHECK (stock_quantity >= 0),
    is_available boolean NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT product_variants_business_id_id_key UNIQUE (business_id, id),
    CONSTRAINT product_variants_business_product_id_key UNIQUE (business_id, product_id, id),
    CONSTRAINT product_variants_product_fk FOREIGN KEY (business_id, product_id)
        REFERENCES public.products(business_id, id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.orders (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    customer_id uuid NOT NULL,
    status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','confirmed','processing','shipped','delivered','cancelled','returned')),
    currency text NOT NULL DEFAULT 'MAD' CHECK (char_length(currency) = 3),
    subtotal_centimes bigint NOT NULL DEFAULT 0 CHECK (subtotal_centimes >= 0),
    delivery_fee_centimes bigint NOT NULL DEFAULT 0 CHECK (delivery_fee_centimes >= 0),
    discount_centimes bigint NOT NULL DEFAULT 0 CHECK (discount_centimes >= 0),
    total_centimes bigint NOT NULL DEFAULT 0 CHECK (total_centimes >= 0),
    payment_method text NOT NULL DEFAULT 'cash_on_delivery' CHECK (payment_method IN ('cash_on_delivery','prepaid','online')),
    delivery_address text,
    delivery_city text,
    notes text,
    idempotency_key text,
    created_by uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT orders_business_id_id_key UNIQUE (business_id, id),
    CONSTRAINT orders_customer_fk FOREIGN KEY (business_id, customer_id)
        REFERENCES public.customers(business_id, id) ON DELETE RESTRICT
);

-- RLS on base tables
ALTER TABLE public.businesses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_variants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;

-- ===== 0. PRIVATE SCHEMA + HELPERS =====
CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC;
GRANT USAGE ON SCHEMA private TO authenticated;

CREATE OR REPLACE FUNCTION private.is_business_member(p_business_id uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $func$
    SELECT EXISTS (
        SELECT 1 FROM public.memberships m
        WHERE m.business_id = p_business_id
          AND m.user_id = auth.uid()
          AND m.status = 'active')
$func$;

CREATE OR REPLACE FUNCTION private.current_user_role(p_business_id uuid)
RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $func$
    SELECT m.role FROM public.memberships m
    WHERE m.business_id = p_business_id
      AND m.user_id = auth.uid()
      AND m.status = 'active'
$func$;

REVOKE EXECUTE ON FUNCTION private.is_business_member(uuid),
  private.current_user_role(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION private.is_business_member(uuid),
  private.current_user_role(uuid) TO authenticated;

DROP POLICY IF EXISTS businesses_select_member ON public.businesses;
CREATE POLICY businesses_select_member ON public.businesses FOR SELECT TO authenticated
    USING (private.is_business_member(id));
DROP POLICY IF EXISTS customers_select_member ON public.customers;
CREATE POLICY customers_select_member ON public.customers FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));
DROP POLICY IF EXISTS memberships_select_member ON public.memberships;
CREATE POLICY memberships_select_member ON public.memberships FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));
DROP POLICY IF EXISTS products_select_member ON public.products;
CREATE POLICY products_select_member ON public.products FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));
DROP POLICY IF EXISTS orders_select_member ON public.orders;
CREATE POLICY orders_select_member ON public.orders FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));
DROP POLICY IF EXISTS orders_insert_member ON public.orders;
CREATE POLICY orders_insert_member ON public.orders FOR INSERT TO authenticated
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin','staff'));
DROP POLICY IF EXISTS orders_update_member ON public.orders;
CREATE POLICY orders_update_member ON public.orders FOR UPDATE TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin','staff'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin','staff'));
DROP POLICY IF EXISTS orders_delete_admin ON public.orders;
CREATE POLICY orders_delete_admin ON public.orders FOR DELETE TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin'));

-- Base table WRITE policies (customers)
DROP POLICY IF EXISTS customers_insert_member ON public.customers;
CREATE POLICY customers_insert_member ON public.customers FOR INSERT TO authenticated
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin','staff'));
DROP POLICY IF EXISTS customers_update_member ON public.customers;
CREATE POLICY customers_update_member ON public.customers FOR UPDATE TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin','staff'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin','staff'));
DROP POLICY IF EXISTS customers_delete_admin ON public.customers;
CREATE POLICY customers_delete_admin ON public.customers FOR DELETE TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin'));

-- Base table WRITE policies (products)
DROP POLICY IF EXISTS products_insert_staff ON public.products;
CREATE POLICY products_insert_staff ON public.products FOR INSERT TO authenticated
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin','staff'));
DROP POLICY IF EXISTS products_update_staff ON public.products;
CREATE POLICY products_update_staff ON public.products FOR UPDATE TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin','staff'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin','staff'));
DROP POLICY IF EXISTS products_delete_admin ON public.products;
CREATE POLICY products_delete_admin ON public.products FOR DELETE TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin'));

-- Base table WRITE policies (businesses)
DROP POLICY IF EXISTS businesses_insert_owner ON public.businesses;
CREATE POLICY businesses_insert_owner ON public.businesses FOR INSERT TO authenticated
    WITH CHECK (true);
DROP POLICY IF EXISTS businesses_update_member ON public.businesses;
CREATE POLICY businesses_update_member ON public.businesses FOR UPDATE TO authenticated
    USING (private.current_user_role(id) IN ('owner','admin'))
    WITH CHECK (private.current_user_role(id) IN ('owner','admin'));
DROP POLICY IF EXISTS businesses_delete_admin ON public.businesses;
CREATE POLICY businesses_delete_admin ON public.businesses FOR DELETE TO authenticated
    USING (private.current_user_role(id) IN ('owner','admin'));

-- Base table WRITE policies (memberships)
DROP POLICY IF EXISTS memberships_insert_admin ON public.memberships;
CREATE POLICY memberships_insert_admin ON public.memberships FOR INSERT TO authenticated
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin'));
DROP POLICY IF EXISTS memberships_update_admin ON public.memberships;
CREATE POLICY memberships_update_admin ON public.memberships FOR UPDATE TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin'));
DROP POLICY IF EXISTS memberships_delete_admin ON public.memberships;
CREATE POLICY memberships_delete_admin ON public.memberships FOR DELETE TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin'));

-- search_knowledge_chunks stub for testing (membership-gated, raises on cross-tenant)
CREATE OR REPLACE FUNCTION public.search_knowledge_chunks(
    p_business_id uuid,
    p_query_embedding vector,
    p_match_count int DEFAULT 5,
    p_min_similarity float DEFAULT 0
)
RETURNS TABLE (id uuid, content text, similarity float)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $func$
BEGIN
    IF NOT private.is_business_member(p_business_id) THEN
        RAISE EXCEPTION 'membership required for business %', p_business_id;
    END IF;
    RETURN QUERY SELECT NULL::uuid, NULL::text, NULL::float LIMIT 0;
END
$func$;

REVOKE EXECUTE ON FUNCTION public.search_knowledge_chunks(uuid, vector, int, float) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.search_knowledge_chunks(uuid, vector, int, float) TO authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.businesses, public.customers,
    public.memberships, public.products, public.orders TO authenticated;

-- Done. Next: run testdbstuff/db/seed.sql to load fictional sample data.

-- ===== 2. BUSINESS ADDRESSES =====
CREATE TABLE IF NOT EXISTS public.business_addresses (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    label text NOT NULL DEFAULT 'main',
    street text,
    city text,
    postal_code text,
    country text NOT NULL DEFAULT 'MA',
    region text,
    phone text,
    email citext,
    is_primary boolean NOT NULL DEFAULT false,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT business_addresses_business_id_id_key UNIQUE (business_id, id)
);

-- ===== 3. SERVICES =====
CREATE TABLE IF NOT EXISTS public.services (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    name text NOT NULL,
    description text,
    category text,
    duration_minutes int NOT NULL DEFAULT 30 CHECK (duration_minutes > 0),
    price_centimes bigint NOT NULL DEFAULT 0 CHECK (price_centimes >= 0),
    currency text NOT NULL DEFAULT 'MAD' CHECK (char_length(currency) = 3),
    is_active boolean NOT NULL DEFAULT true,
    image_url text,
    metadata jsonb NOT NULL DEFAULT '{}',
    created_by uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT services_business_id_id_key UNIQUE (business_id, id),
    CONSTRAINT services_business_name_key UNIQUE (business_id, name)
);

-- ===== 4. SERVICE VARIANTS =====
CREATE TABLE IF NOT EXISTS public.service_variants (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    service_id uuid NOT NULL,
    name text NOT NULL,
    duration_minutes int,
    price_centimes bigint,
    currency text NOT NULL DEFAULT 'MAD' CHECK (char_length(currency) = 3),
    is_active boolean NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT service_variants_business_id_id_key UNIQUE (business_id, id),
    CONSTRAINT service_variants_business_service_name_key UNIQUE (business_id, service_id, name),
    CONSTRAINT service_variants_business_service_id_key UNIQUE (business_id, service_id, id),
    CONSTRAINT service_variants_business_service_fk
        FOREIGN KEY (business_id, service_id)
        REFERENCES public.services(business_id, id) ON DELETE CASCADE
);

-- ===== 5. STAFF SERVICES =====
CREATE TABLE IF NOT EXISTS public.staff_services (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL,
    user_id uuid NOT NULL,
    service_id uuid NOT NULL,
    is_primary boolean NOT NULL DEFAULT false,
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT staff_services_business_user_service_key UNIQUE (business_id, user_id, service_id),
    CONSTRAINT staff_services_business_user_fk
        FOREIGN KEY (business_id, user_id)
        REFERENCES public.memberships(business_id, user_id) ON DELETE CASCADE,
    CONSTRAINT staff_services_business_service_fk
        FOREIGN KEY (business_id, service_id)
        REFERENCES public.services(business_id, id) ON DELETE CASCADE
);

-- ===== 6. AVAILABILITY RULES =====
CREATE TABLE IF NOT EXISTS public.availability_rules (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    user_id uuid,
    weekday int NOT NULL CHECK (weekday BETWEEN 0 AND 6),
    starts_at time NOT NULL,
    ends_at time NOT NULL CHECK (ends_at > starts_at),
    is_active boolean NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT availability_rules_business_id_id_key UNIQUE (business_id, id),
    CONSTRAINT availability_rules_business_user_weekday_starts_key
        UNIQUE (business_id, user_id, weekday, starts_at)
);

-- ===== 7. AVAILABILITY EXCEPTIONS =====
CREATE TABLE IF NOT EXISTS public.availability_exceptions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    user_id uuid,
    exception_date date NOT NULL,
    is_closed boolean NOT NULL DEFAULT false,
    starts_at time,
    ends_at time,
    reason text,
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT availability_exceptions_business_id_id_key UNIQUE (business_id, id),
    CONSTRAINT availability_exceptions_business_user_date_key
        UNIQUE (business_id, user_id, exception_date),
    CONSTRAINT availability_exceptions_closed_xor_hours CHECK (
        (is_closed AND starts_at IS NULL AND ends_at IS NULL)
        OR (NOT is_closed AND starts_at IS NOT NULL AND ends_at IS NOT NULL)
    )
);

-- ===== 8. BUSINESS POLICIES =====
CREATE TABLE IF NOT EXISTS public.business_policies (
    business_id uuid PRIMARY KEY REFERENCES public.businesses(id) ON DELETE CASCADE,
    timezone text NOT NULL DEFAULT 'Africa/Casablanca',
    booking_horizon_days int NOT NULL DEFAULT 30 CHECK (booking_horizon_days > 0),
    min_notice_minutes int NOT NULL DEFAULT 60 CHECK (min_notice_minutes >= 0),
    cancellation_window_minutes int NOT NULL DEFAULT 120 CHECK (cancellation_window_minutes >= 0),
    buffer_minutes int NOT NULL DEFAULT 0 CHECK (buffer_minutes >= 0),
    no_show_policy text NOT NULL DEFAULT 'charge_50_percent',
    return_window_days int NOT NULL DEFAULT 7 CHECK (return_window_days >= 0),
    refund_window_days int NOT NULL DEFAULT 14 CHECK (refund_window_days >= 0),
    allow_reschedule boolean NOT NULL DEFAULT true,
    updated_at timestamptz NOT NULL DEFAULT now()
);

-- ===== 9. DELIVERY REGIONS =====
CREATE TABLE IF NOT EXISTS public.delivery_regions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    name text NOT NULL,
    cities text[] NOT NULL DEFAULT '{}',
    countries text[] NOT NULL DEFAULT '{}',
    delivery_fee_centimes bigint NOT NULL DEFAULT 0 CHECK (delivery_fee_centimes >= 0),
    free_shipping_threshold_centimes bigint NOT NULL DEFAULT 0 CHECK (free_shipping_threshold_centimes >= 0),
    eta_min_hours int NOT NULL DEFAULT 2 CHECK (eta_min_hours >= 0),
    eta_max_hours int NOT NULL DEFAULT 48 CHECK (eta_max_hours >= 0),
    is_active boolean NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT delivery_regions_business_id_id_key UNIQUE (business_id, id),
    CONSTRAINT delivery_regions_eta_order CHECK (eta_min_hours <= eta_max_hours)
);

-- delivery_region_id on orders
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'orders' AND column_name = 'delivery_region_id'
    ) THEN
        ALTER TABLE public.orders
            ADD COLUMN delivery_region_id uuid
                REFERENCES public.delivery_regions(id) ON DELETE SET NULL;
    END IF;
END $$;

-- ===== 10. APPOINTMENTS =====
CREATE TABLE IF NOT EXISTS public.appointments (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    customer_id uuid NOT NULL,
    service_id uuid NOT NULL,
    service_variant_id uuid,
    assigned_user_id uuid,
    status text NOT NULL DEFAULT 'scheduled'
        CHECK (status IN ('scheduled','confirmed','in_progress','completed','cancelled','no_show','rescheduled')),
    starts_at timestamptz NOT NULL,
    ends_at timestamptz NOT NULL CHECK (ends_at > starts_at),
    duration_minutes int NOT NULL CHECK (duration_minutes > 0),
    price_centimes bigint NOT NULL DEFAULT 0 CHECK (price_centimes >= 0),
    currency text NOT NULL DEFAULT 'MAD' CHECK (char_length(currency) = 3),
    source text NOT NULL DEFAULT 'manual'
        CHECK (source IN ('manual','whatsapp','instagram','messenger','web','ai_assistant')),
    notes text,
    idempotency_key text,
    created_by uuid,
    cancelled_at timestamptz,
    completed_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT appointments_business_id_id_key UNIQUE (business_id, id),
    CONSTRAINT appointments_customer_fk FOREIGN KEY (business_id, customer_id)
        REFERENCES public.customers(business_id, id) ON DELETE RESTRICT,
    CONSTRAINT appointments_service_fk FOREIGN KEY (business_id, service_id)
        REFERENCES public.services(business_id, id) ON DELETE RESTRICT,
    CONSTRAINT appointments_variant_fk FOREIGN KEY (business_id, service_id, service_variant_id)
        REFERENCES public.service_variants(business_id, service_id, id) ON DELETE CASCADE,
    CONSTRAINT appointments_staff_fk FOREIGN KEY (business_id, assigned_user_id)
        REFERENCES public.memberships(business_id, user_id) ON DELETE CASCADE
);
CREATE UNIQUE INDEX IF NOT EXISTS appointments_idempotency_partial_unique
    ON public.appointments (business_id, idempotency_key) WHERE idempotency_key IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_appointments_no_double_booking
    ON public.appointments
    USING gist (business_id, assigned_user_id, tstzrange(starts_at, ends_at, '[)'))
    WHERE (status IN ('scheduled','confirmed','in_progress') AND assigned_user_id IS NOT NULL);

-- ===== 11. APPOINTMENT STATUS HISTORY =====
CREATE TABLE IF NOT EXISTS public.appointment_status_history (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    appointment_id uuid NOT NULL,
    from_status text,
    to_status text NOT NULL,
    reason text,
    changed_by uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT appointment_status_history_business_id_id_key UNIQUE (business_id, id),
    CONSTRAINT appointment_status_history_appointment_fk FOREIGN KEY (business_id, appointment_id)
        REFERENCES public.appointments(business_id, id) ON DELETE CASCADE
);

-- ===== 12. RLS ON TESTING TABLES =====
ALTER TABLE public.business_addresses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.services ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.service_variants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.staff_services ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.availability_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.availability_exceptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.business_policies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.delivery_regions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.appointments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.appointment_status_history ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.business_addresses,
    public.services, public.service_variants, public.delivery_regions TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.staff_services,
    public.availability_rules, public.availability_exceptions, public.business_policies TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.product_variants TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.appointments TO authenticated;
GRANT SELECT ON public.appointment_status_history TO authenticated;

DROP POLICY IF EXISTS business_addresses_select_member ON public.business_addresses;
CREATE POLICY business_addresses_select_member ON public.business_addresses FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));
DROP POLICY IF EXISTS business_addresses_write_admin ON public.business_addresses;
CREATE POLICY business_addresses_write_admin ON public.business_addresses FOR ALL TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin'));

DROP POLICY IF EXISTS services_select_member ON public.services;
CREATE POLICY services_select_member ON public.services FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));
DROP POLICY IF EXISTS services_write_staff ON public.services;
CREATE POLICY services_write_staff ON public.services FOR ALL TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin','staff'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin','staff'));

DROP POLICY IF EXISTS service_variants_select_member ON public.service_variants;
CREATE POLICY service_variants_select_member ON public.service_variants FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));
DROP POLICY IF EXISTS service_variants_write_staff ON public.service_variants;
CREATE POLICY service_variants_write_staff ON public.service_variants FOR ALL TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin','staff'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin','staff'));

DROP POLICY IF EXISTS product_variants_select_member ON public.product_variants;
CREATE POLICY product_variants_select_member ON public.product_variants FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));
DROP POLICY IF EXISTS product_variants_write_staff ON public.product_variants;
CREATE POLICY product_variants_write_staff ON public.product_variants FOR ALL TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin','staff'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin','staff'));

DROP POLICY IF EXISTS staff_services_select_member ON public.staff_services;
CREATE POLICY staff_services_select_member ON public.staff_services FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));
DROP POLICY IF EXISTS staff_services_write_admin ON public.staff_services;
CREATE POLICY staff_services_write_admin ON public.staff_services FOR ALL TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin'));

DROP POLICY IF EXISTS availability_rules_select_member ON public.availability_rules;
CREATE POLICY availability_rules_select_member ON public.availability_rules FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));
DROP POLICY IF EXISTS availability_rules_write_admin ON public.availability_rules;
CREATE POLICY availability_rules_write_admin ON public.availability_rules FOR ALL TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin'));

DROP POLICY IF EXISTS availability_exceptions_select_member ON public.availability_exceptions;
CREATE POLICY availability_exceptions_select_member ON public.availability_exceptions FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));
DROP POLICY IF EXISTS availability_exceptions_write_admin ON public.availability_exceptions;
CREATE POLICY availability_exceptions_write_admin ON public.availability_exceptions FOR ALL TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin'));

DROP POLICY IF EXISTS business_policies_select_member ON public.business_policies;
CREATE POLICY business_policies_select_member ON public.business_policies FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));
DROP POLICY IF EXISTS business_policies_write_admin ON public.business_policies;
CREATE POLICY business_policies_write_admin ON public.business_policies FOR ALL TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin'));

DROP POLICY IF EXISTS delivery_regions_select_member ON public.delivery_regions;
CREATE POLICY delivery_regions_select_member ON public.delivery_regions FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));
DROP POLICY IF EXISTS delivery_regions_write_staff ON public.delivery_regions;
CREATE POLICY delivery_regions_write_staff ON public.delivery_regions FOR ALL TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin','staff'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin','staff'));

DROP POLICY IF EXISTS appointments_select_member ON public.appointments;
CREATE POLICY appointments_select_member ON public.appointments FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));
DROP POLICY IF EXISTS appointments_insert_member ON public.appointments;
CREATE POLICY appointments_insert_member ON public.appointments FOR INSERT TO authenticated
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin','staff'));
DROP POLICY IF EXISTS appointments_update_member ON public.appointments;
CREATE POLICY appointments_update_member ON public.appointments FOR UPDATE TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin','staff'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner','admin','staff'));
DROP POLICY IF EXISTS appointments_delete_admin ON public.appointments;
CREATE POLICY appointments_delete_admin ON public.appointments FOR DELETE TO authenticated
    USING (private.current_user_role(business_id) IN ('owner','admin'));

DROP POLICY IF EXISTS appointment_status_history_select_member ON public.appointment_status_history;
CREATE POLICY appointment_status_history_select_member ON public.appointment_status_history FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));

-- ===== 13. CUSTOMER CHANNEL IDENTITIES =====
CREATE TABLE IF NOT EXISTS public.customer_channel_identities (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    customer_id uuid NOT NULL,
    channel_type text NOT NULL CHECK (channel_type IN ('whatsapp', 'instagram', 'messenger', 'web')),
    external_customer_id text NOT NULL,
    external_customer_name text,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT customer_channel_identities_business_id_id_key UNIQUE (business_id, id),
    UNIQUE (business_id, channel_type, external_customer_id),
    FOREIGN KEY (business_id, customer_id)
        REFERENCES public.customers (business_id, id) ON DELETE CASCADE
);

ALTER TABLE public.customer_channel_identities ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE ON public.customer_channel_identities TO authenticated;

DROP POLICY IF EXISTS channel_identities_select_member ON public.customer_channel_identities;
CREATE POLICY channel_identities_select_member ON public.customer_channel_identities FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));

DROP POLICY IF EXISTS channel_identities_insert_admin ON public.customer_channel_identities;
CREATE POLICY channel_identities_insert_admin ON public.customer_channel_identities FOR INSERT TO authenticated
    WITH CHECK (private.current_user_role(business_id) IN ('owner', 'admin'));

DROP POLICY IF EXISTS channel_identities_update_admin ON public.customer_channel_identities;
CREATE POLICY channel_identities_update_admin ON public.customer_channel_identities FOR UPDATE TO authenticated
    USING (private.current_user_role(business_id) IN ('owner', 'admin'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner', 'admin'));

-- ===== 14. CONVERSATIONS =====
CREATE TABLE IF NOT EXISTS public.conversations (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    customer_id uuid NOT NULL,
    channel_identity_id uuid,
    channel_type text NOT NULL CHECK (channel_type IN ('whatsapp', 'instagram', 'messenger', 'web')),
    external_conversation_id text,
    status text NOT NULL DEFAULT 'open'
        CHECK (status IN ('open', 'pending', 'resolved', 'closed')),
    assigned_to uuid,
    ai_paused boolean NOT NULL DEFAULT false,
    takeover_by uuid,
    takeover_at timestamptz,
    last_message_at timestamptz,
    metadata jsonb DEFAULT '{}',
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT conversations_business_id_id_key UNIQUE (business_id, id),
    FOREIGN KEY (business_id, customer_id)
        REFERENCES public.customers (business_id, id) ON DELETE RESTRICT,
    FOREIGN KEY (business_id, customer_id, channel_identity_id)
        REFERENCES public.customer_channel_identities (business_id, customer_id, id)
        ON DELETE RESTRICT
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_conversations_external_unique
    ON public.conversations (business_id, channel_type, external_conversation_id)
    WHERE external_conversation_id IS NOT NULL;

ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.conversations TO authenticated;

DROP POLICY IF EXISTS conversations_select_member ON public.conversations;
CREATE POLICY conversations_select_member ON public.conversations
    FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));

DROP POLICY IF EXISTS conversations_insert_member ON public.conversations;
CREATE POLICY conversations_insert_member ON public.conversations
    FOR INSERT TO authenticated
    WITH CHECK (private.current_user_role(business_id) IN ('owner', 'admin', 'staff'));

DROP POLICY IF EXISTS conversations_update_member ON public.conversations;
CREATE POLICY conversations_update_member ON public.conversations
    FOR UPDATE TO authenticated
    USING (private.current_user_role(business_id) IN ('owner', 'admin', 'staff'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner', 'admin', 'staff'));

DROP POLICY IF EXISTS conversations_delete_admin ON public.conversations;
CREATE POLICY conversations_delete_admin ON public.conversations
    FOR DELETE TO authenticated
    USING (private.current_user_role(business_id) IN ('owner', 'admin'));

-- ===== 15. MESSAGES =====
CREATE TABLE IF NOT EXISTS public.messages (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id uuid NOT NULL REFERENCES public.businesses(id) ON DELETE CASCADE,
    conversation_id uuid NOT NULL,
    channel_type text NOT NULL CHECK (channel_type IN ('whatsapp', 'instagram', 'messenger', 'web')),
    direction text NOT NULL CHECK (direction IN ('inbound', 'outbound')),
    sender_type text NOT NULL CHECK (sender_type IN ('customer', 'staff', 'ai', 'system')),
    body text,
    message_type text NOT NULL DEFAULT 'text'
        CHECK (message_type IN ('text', 'image', 'audio', 'video', 'document', 'other')),
    media_url text,
    external_message_id text,
    status text NOT NULL DEFAULT 'received'
        CHECK (status IN ('received', 'sent', 'delivered', 'read', 'failed')),
    read_at timestamptz,
    sent_by uuid,
    metadata jsonb DEFAULT '{}',
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT messages_business_id_id_key UNIQUE (business_id, id),
    CHECK (
        (direction = 'inbound' AND sender_type = 'customer')
        OR (direction = 'outbound' AND sender_type IN ('staff', 'ai', 'system'))
    ),
    FOREIGN KEY (business_id, conversation_id)
        REFERENCES public.conversations (business_id, id) ON DELETE CASCADE
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_messages_external_unique
    ON public.messages (business_id, channel_type, external_message_id)
    WHERE external_message_id IS NOT NULL;

ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE ON public.messages TO authenticated;

DROP POLICY IF EXISTS messages_select_member ON public.messages;
CREATE POLICY messages_select_member ON public.messages
    FOR SELECT TO authenticated
    USING (private.is_business_member(business_id));

DROP POLICY IF EXISTS messages_insert_member ON public.messages;
CREATE POLICY messages_insert_member ON public.messages
    FOR INSERT TO authenticated
    WITH CHECK (private.current_user_role(business_id) IN ('owner', 'admin', 'staff'));

DROP POLICY IF EXISTS messages_update_member ON public.messages;
CREATE POLICY messages_update_member ON public.messages
    FOR UPDATE TO authenticated
    USING (private.current_user_role(business_id) IN ('owner', 'admin', 'staff'))
    WITH CHECK (private.current_user_role(business_id) IN ('owner', 'admin', 'staff'));

-- No DELETE policy/grant: messages are append-only history.

-- ===== 16. INDEXES =====
CREATE INDEX IF NOT EXISTS idx_business_addresses_business_id ON public.business_addresses(business_id);
CREATE INDEX IF NOT EXISTS idx_services_business_id ON public.services(business_id);
CREATE INDEX IF NOT EXISTS idx_service_variants_business_service ON public.service_variants(business_id, service_id);
CREATE INDEX IF NOT EXISTS idx_staff_services_user ON public.staff_services(business_id, user_id);
CREATE INDEX IF NOT EXISTS idx_staff_services_service ON public.staff_services(business_id, service_id);
CREATE INDEX IF NOT EXISTS idx_availability_rules_business ON public.availability_rules(business_id);
CREATE INDEX IF NOT EXISTS idx_availability_exceptions_business ON public.availability_exceptions(business_id);
CREATE INDEX IF NOT EXISTS idx_delivery_regions_business ON public.delivery_regions(business_id);
CREATE INDEX IF NOT EXISTS idx_appointments_business_status ON public.appointments(business_id, status);
CREATE INDEX IF NOT EXISTS idx_appointments_customer ON public.appointments(business_id, customer_id);
CREATE INDEX IF NOT EXISTS idx_appointments_staff_time ON public.appointments(business_id, assigned_user_id, starts_at);
CREATE INDEX IF NOT EXISTS idx_appointment_status_history_appt ON public.appointment_status_history(business_id, appointment_id);
CREATE INDEX IF NOT EXISTS idx_channel_identities_business_id ON public.customer_channel_identities(business_id);
CREATE INDEX IF NOT EXISTS idx_channel_identities_customer_id ON public.customer_channel_identities(customer_id);
CREATE INDEX IF NOT EXISTS idx_channel_identities_external ON public.customer_channel_identities(channel_type, external_customer_id);
CREATE INDEX IF NOT EXISTS idx_conversations_business_id ON public.conversations(business_id);
CREATE INDEX IF NOT EXISTS idx_conversations_customer_id ON public.conversations(business_id, customer_id);
CREATE INDEX IF NOT EXISTS idx_conversations_status ON public.conversations(business_id, status);
CREATE INDEX IF NOT EXISTS idx_conversations_last_message ON public.conversations(business_id, last_message_at DESC);
CREATE INDEX IF NOT EXISTS idx_conversations_assigned_to ON public.conversations(business_id, assigned_to) WHERE assigned_to IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_messages_business_id ON public.messages(business_id);
CREATE INDEX IF NOT EXISTS idx_messages_conversation_created ON public.messages(business_id, conversation_id, created_at);

-- Done. Next: run testdbstuff/db/seed.sql to load fictional sample data.
