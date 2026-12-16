-- =====================================================================
-- CONSOLIDATED HANDOVER INSPECTION v2 — ONE paste, read-only
-- File: database-handover/testing/inspect_database.sql
-- Run: Supabase SQL Editor, once. Returns metadata + counts + the public
-- plans catalog ONLY. Never selects secrets, auth user rows, or tenant
-- business data. Share ONLY the final `inspection_bundle_v2` JSON row.
-- Purpose: replace every UNVERIFIED item in database-handover/ with live
-- truth: actual constraint definitions (incl. missing 00001-00008 tables),
-- live function bodies, storage policies, plans rows, embedding type.
-- Re-run safe: yes (SELECT + one session TEMP table for counts).
-- This supersedes database/supabase/inspect_database.sql (v1, Batch 1).
-- =====================================================================

-- 0. Expected 33 tables: present vs MISSING ------------------------------
WITH expected(t) AS (VALUES
  ('profiles'),('businesses'),('business_settings'),('assistant_settings'),
  ('memberships'),('business_invitations'),
  ('product_categories'),('products'),('product_variants'),('product_images'),
  ('inventory_movements'),('customers'),('customer_channel_identities'),('customer_consent_records'),
  ('orders'),('order_items'),('conversations'),('messages'),('leads'),('follow_ups'),
  ('knowledge_documents'),('knowledge_chunks'),('ai_execution_logs'),('ai_model_usage'),
  ('integrations'),('webhook_events'),('audit_logs'),('plans'),('subscriptions'),
  ('usage_records'),('automations'),('automation_runs'),('notifications'))
SELECT e.t AS expected_table,
       CASE WHEN c.relname IS NULL THEN 'MISSING' ELSE 'present' END AS status
FROM expected e
LEFT JOIN pg_class c ON c.relname = e.t
  AND c.relnamespace = 'public'::regnamespace AND c.relkind = 'r'
ORDER BY e.t;

-- 1. Schemas, extensions, custom types ----------------------------------
SELECT nspname AS schema FROM pg_namespace ORDER BY 1;
SELECT extname, extversion FROM pg_extension ORDER BY 1;
SELECT t.typname, t.typtype, ns.nspname AS schema
FROM pg_type t JOIN pg_namespace ns ON ns.oid = t.typnamespace
WHERE t.typtype IN ('e','c','d') AND ns.nspname NOT IN ('pg_catalog','information_schema')
ORDER BY 2,1;

-- 2. Tables + columns with ACTUAL types (authoritative for 00001-00008) --
SELECT c.table_schema, c.table_name, c.ordinal_position, c.column_name,
       format_type(a.atttypid, a.atttypmod) AS actual_type,
       c.data_type, c.udt_name, c.is_nullable, c.column_default,
       c.character_maximum_length, c.numeric_precision, c.numeric_scale
FROM information_schema.columns c
JOIN pg_class cl ON cl.relname = c.table_name
JOIN pg_namespace n ON n.oid = cl.relnamespace AND n.nspname = c.table_schema
JOIN pg_attribute a ON a.attrelid = cl.oid AND a.attname = c.column_name
WHERE c.table_schema = 'public'
ORDER BY c.table_name, c.ordinal_position;

-- 3. Primary keys ---------------------------------------------------------
SELECT tc.table_name, tc.constraint_name,
       string_agg(kcu.column_name, ', ' ORDER BY kcu.ordinal_position) AS pk_columns
FROM information_schema.table_constraints tc
JOIN information_schema.key_column_usage kcu
  ON kcu.constraint_schema = tc.constraint_schema AND kcu.constraint_name = tc.constraint_name
WHERE tc.table_schema='public' AND tc.constraint_type='PRIMARY KEY'
GROUP BY 1,2 ORDER BY 1;

-- 4. Foreign keys incl. COMPOSITE (catalog-aligned by ordinality) -------
SELECT child.relname AS child_table, con.conname AS constraint_name,
       string_agg(ca.attname, ', ' ORDER BY ko.ord) AS child_columns,
       parent.relname AS parent_table,
       string_agg(pa.attname, ', ' ORDER BY ko.ord) AS parent_columns,
       CASE con.confupdtype WHEN 'c' THEN 'CASCADE' WHEN 'r' THEN 'RESTRICT'
         WHEN 'n' THEN 'SET NULL' WHEN 'd' THEN 'SET DEFAULT' ELSE 'NO ACTION' END AS update_rule,
       CASE con.confdeltype WHEN 'c' THEN 'CASCADE' WHEN 'r' THEN 'RESTRICT'
         WHEN 'n' THEN 'SET NULL' WHEN 'd' THEN 'SET DEFAULT' ELSE 'NO ACTION' END AS delete_rule
FROM pg_constraint con
JOIN pg_class child   ON child.oid = con.conrelid
JOIN pg_class parent  ON parent.oid = con.confrelid
JOIN pg_namespace ns  ON ns.oid = con.connamespace AND ns.nspname = 'public'
JOIN LATERAL unnest(con.conkey)  WITH ORDINALITY AS ko(attnum, ord) ON true
JOIN LATERAL unnest(con.confkey) WITH ORDINALITY AS po(attnum, ord) ON po.ord = ko.ord
JOIN pg_attribute ca ON ca.attrelid = child.oid  AND ca.attnum = ko.attnum
JOIN pg_attribute pa ON pa.attrelid = parent.oid AND pa.attnum = po.attnum
WHERE con.contype = 'f'
GROUP BY 1,2,4,6,7 ORDER BY 1,2;

-- 4b. Raw constraint definitions (CHECK / UNIQUE / FK exact SQL) --------
SELECT conrelid::regclass::text AS table_name, conname, contype,
       pg_get_constraintdef(oid) AS definition
FROM pg_constraint
WHERE connamespace = 'public'::regnamespace
ORDER BY 1,3,2;

-- 5. Indexes (incl. partial/unique/expression + vector) -----------------
SELECT tablename, indexname, indexdef FROM pg_indexes
WHERE schemaname = 'public' ORDER BY 1,2;

-- 6. RLS status + policies (public AND storage) -------------------------
SELECT c.relname AS table_name, c.relrowsecurity AS rls_enabled, c.relforcerowsecurity AS rls_forced
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='public' AND c.relkind='r' ORDER BY 1;
SELECT schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
FROM pg_policies WHERE schemaname IN ('public','storage') ORDER BY schemaname, tablename, policyname;

-- 7. Functions + FULL definitions + triggers -----------------------------
SELECT n.nspname AS schema, p.proname,
       pg_get_function_identity_arguments(p.oid) AS args,
       p.prosecdef AS security_definer,
       coalesce(array_to_string(p.proconfig, '; '), '') AS config,
       pg_get_function_result(p.oid) AS returns,
       (p.proacl IS NULL OR EXISTS (
           SELECT 1 FROM aclexplode(p.proacl) x
           WHERE x.grantee = 0 AND x.privilege_type = 'EXECUTE')) AS public_execute,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_execute,
       pg_get_functiondef(p.oid) AS definition
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname IN ('public','private') ORDER BY 1,2;
SELECT event_object_schema, event_object_table, trigger_name, action_statement, event_manipulation
FROM information_schema.triggers ORDER BY 1,2,3;

-- 8. Grants (effective table privileges) --------------------------------
SELECT table_name, grantee, privilege_type FROM information_schema.role_table_grants
WHERE table_schema='public' AND grantee IN ('anon','authenticated','service_role','public')
ORDER BY 1,2,3;
-- Function execute ACLs (grantee 0 = PUBLIC):
SELECT n.nspname AS schema, p.proname, x.grantee::regrole AS grantee, x.privilege_type
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
JOIN LATERAL aclexplode(p.proacl) x ON x.privilege_type='EXECUTE'
WHERE n.nspname IN ('public','private') ORDER BY 1,2,3;

-- 9. Storage buckets (names/visibility only) ------------------------------
SELECT id, name, public FROM storage.buckets ORDER BY 1;

-- 10. Record counts per public table (dynamic; missing skipped) ---------
DO $$
DECLARE r record; v_count bigint;
BEGIN
    DROP TABLE IF EXISTS pg_temp.inspection_counts;
    CREATE TEMP TABLE inspection_counts (table_name text, record_count bigint);
    FOR r IN SELECT c.relname AS t FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
             WHERE n.nspname='public' AND c.relkind='r' ORDER BY 1 LOOP
        EXECUTE format('SELECT count(*) FROM public.%I', r.t) INTO v_count;
        INSERT INTO inspection_counts VALUES (r.t, v_count);
    END LOOP;
END $$;
SELECT * FROM inspection_counts ORDER BY table_name;

-- 11. Embedding column ground truth ---------------------------------------
SELECT c.relname AS table_name, a.attname AS column_name,
       format_type(a.atttypid, a.atttypmod) AS actual_type
FROM pg_attribute a
JOIN pg_class c ON c.oid = a.attrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname='public' AND c.relname='knowledge_chunks' AND a.attname='embedding';

-- 12. Plans catalog — ACTUAL live rows (public pricing catalog, no PII) --
SELECT id, code, name, monthly_price_centimes, currency,
       max_team_members, max_products, max_customers, max_ai_messages_per_month,
       max_knowledge_documents, max_channels, is_active, sort_order
FROM public.plans ORDER BY sort_order, code;

-- 13. One JSON bundle v2 (share ONLY this row) -----------------------------
SELECT jsonb_build_object(
  'generated_at', now(),
  'bundle_version', 2,
  'extensions', (SELECT jsonb_agg(x ORDER BY x.extname) FROM (SELECT extname, extversion FROM pg_extension) x),
  'custom_types', (SELECT jsonb_agg(x ORDER BY x.typname) FROM (
      SELECT t.typname, t.typtype, ns.nspname AS schema FROM pg_type t
      JOIN pg_namespace ns ON ns.oid=t.typnamespace
      WHERE t.typtype IN ('e','c','d') AND ns.nspname NOT IN ('pg_catalog','information_schema')) x),
  'tables', (SELECT jsonb_agg(t ORDER BY t.table_name) FROM (
      SELECT c.table_name, c.column_name, format_type(a.atttypid,a.atttypmod) AS type,
             c.is_nullable, c.column_default
      FROM information_schema.columns c
      JOIN pg_class cl ON cl.relname=c.table_name
      JOIN pg_namespace n ON n.oid=cl.relnamespace AND n.nspname=c.table_schema
      JOIN pg_attribute a ON a.attrelid=cl.oid AND a.attname=c.column_name
      WHERE c.table_schema='public') t),
  'constraints', (SELECT jsonb_agg(x ORDER BY x.table_name, x.contype, x.conname) FROM (
      SELECT conrelid::regclass::text AS table_name, conname, contype,
             pg_get_constraintdef(oid) AS definition
      FROM pg_constraint WHERE connamespace='public'::regnamespace) x),
  'indexes', (SELECT jsonb_agg(x ORDER BY x.tablename, x.indexname) FROM (
      SELECT tablename, indexname, indexdef FROM pg_indexes WHERE schemaname='public') x),
  'rls', (SELECT jsonb_agg(x ORDER BY x.table_name) FROM (
      SELECT c.relname AS table_name, c.relrowsecurity AS enabled, c.relforcerowsecurity AS forced
      FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
      WHERE n.nspname='public' AND c.relkind='r') x),
  'policies', (SELECT jsonb_agg(p ORDER BY p.schemaname, p.tablename, p.policyname)
               FROM pg_policies p WHERE schemaname IN ('public','storage')),
  'functions', (SELECT jsonb_agg(f ORDER BY f.schema, f.proname) FROM (
      SELECT n.nspname AS schema, p.proname,
             pg_get_function_identity_arguments(p.oid) AS args,
             p.prosecdef AS security_definer,
             coalesce(array_to_string(p.proconfig,'; '),'') AS config,
             pg_get_function_result(p.oid) AS returns,
             (p.proacl IS NULL OR EXISTS (
                 SELECT 1 FROM aclexplode(p.proacl) x
                 WHERE x.grantee = 0 AND x.privilege_type = 'EXECUTE')) AS public_execute,
             has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_execute,
             pg_get_functiondef(p.oid) AS definition
      FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
      WHERE n.nspname IN ('public','private')) f),
  'triggers', (SELECT jsonb_agg(x ORDER BY x.event_object_table, x.trigger_name) FROM (
      SELECT event_object_schema, event_object_table, trigger_name, action_statement, event_manipulation
      FROM information_schema.triggers) x),
  'grants', (SELECT jsonb_agg(x ORDER BY x.table_name, x.grantee, x.privilege_type) FROM (
      SELECT table_name, grantee, privilege_type FROM information_schema.role_table_grants
      WHERE table_schema='public' AND grantee IN ('anon','authenticated','service_role','public')) x),
  'function_grants', (SELECT jsonb_agg(x ORDER BY x.schema, x.proname, x.grantee) FROM (
      SELECT n.nspname AS schema, p.proname, x.grantee::text AS grantee, x.privilege_type
      FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
      JOIN LATERAL aclexplode(p.proacl) x ON x.privilege_type='EXECUTE'
      WHERE n.nspname IN ('public','private')) x),
  'counts', (SELECT jsonb_agg(x ORDER BY x.table_name) FROM inspection_counts x),
  'buckets', (SELECT jsonb_agg(b ORDER BY b.id) FROM (SELECT id,name,public FROM storage.buckets) b),
  'embedding_column', (SELECT jsonb_agg(x) FROM (
      SELECT c.relname AS table_name, a.attname AS column_name,
             format_type(a.atttypid, a.atttypmod) AS actual_type
      FROM pg_attribute a JOIN pg_class c ON c.oid=a.attrelid
      JOIN pg_namespace n ON n.oid=c.relnamespace
      WHERE n.nspname='public' AND c.relname='knowledge_chunks' AND a.attname='embedding') x),
  'plans_live', (SELECT jsonb_agg(x ORDER BY x.sort_order, x.code) FROM (
      SELECT id, code, name, monthly_price_centimes, currency,
             max_team_members, max_products, max_customers, max_ai_messages_per_month,
             max_knowledge_documents, max_channels, is_active, sort_order
      FROM public.plans) x)
) AS inspection_bundle_v2;
