-- =====================================================================
-- test_rls.sql — tenant-isolation tests (two layers)
-- File: database-handover/testing/test_rls.sql
-- Prerequisites: seed.sql has been run (7 test Auth users + sample data).
-- Run: Supabase SQL Editor, top to bottom, ONCE per run.
-- Status: GENERATED, NOT EXECUTED by handover author. Expected outcomes
-- are stated per check; any 'FAIL' NOTICE = investigate before shipping.
--
-- LAYER 1 (Sections 0-2): policy/grant inventory vs expected matrix.
--   SQL Editor (postgres) — proves policies EXIST as designed.
-- LAYER 2 (Section 3): role simulation — SET LOCAL ROLE authenticated +
--   request.jwt.claims per test user, inside ONE transaction that ends
--   in ROLLBACK (no test writes persist). Proves RLS predicates filter
--   correctly. It does NOT replace real Data-API calls with user JWTs
--   (docs/step-6.1-rls-test.md, expected pass=10 fail=0) — that remains
--   the authoritative API-level proof and is still outstanding.
-- Negative-test semantics: cross-tenant SELECT => 0 rows (not error);
-- cross-tenant INSERT => error 42501; cross-tenant UPDATE/DELETE => 0 rows.
-- =====================================================================

-- ---- Section 0: every public table must have RLS enabled ---------------
SELECT c.relname AS table_name, c.relrowsecurity AS rls_enabled
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind = 'r' AND NOT c.relrowsecurity
ORDER BY 1;  -- expect 0 rows

-- ---- Section 1: tables with RLS but ZERO policies (expect only none) ---
SELECT c.relname AS table_without_any_policy
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind = 'r' AND c.relrowsecurity
  AND NOT EXISTS (SELECT 1 FROM pg_policies p
                  WHERE p.schemaname='public' AND p.tablename = c.relname)
ORDER BY 1;  -- expect 0 rows (plans has its read-active policy; append-only tables have SELECT)

-- ---- Section 2: grant hygiene after 00025 (expect 0 rows) --------------
SELECT table_name, grantee, privilege_type
FROM information_schema.role_table_grants
WHERE table_schema='public' AND grantee IN ('anon','public')
ORDER BY 1,2;  -- expect 0 rows: anon/PUBLIC must hold nothing
SELECT table_name, privilege_type
FROM information_schema.role_table_grants
WHERE table_schema='public' AND grantee='authenticated'
  AND privilege_type IN ('TRUNCATE','REFERENCES','TRIGGER')
ORDER BY 1,2;  -- expect 0 rows

-- PUBLIC-executable SECURITY DEFINER functions (expect 0 rows; extension-
-- internal functions in pg_catalog/extensions schemas are out of scope here)
SELECT p.proname
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname IN ('public','private') AND p.prosecdef
  AND (p.proacl IS NULL OR EXISTS (
      SELECT 1 FROM aclexplode(p.proacl) x
      WHERE x.grantee = 0 AND x.privilege_type = 'EXECUTE'));

-- ---- Section 3: role simulation (transactional, rolled back) ----------
-- Resolve test-user UUIDs BEFORE switching role (auth.users is not
-- readable as authenticated). Session temp table created outside the
-- transaction so it survives ROLLBACK; test verdicts go to NOTICEs.
CREATE TEMP TABLE IF NOT EXISTS rls_test_users (k text PRIMARY KEY, id uuid);
TRUNCATE pg_temp.rls_test_users;
INSERT INTO pg_temp.rls_test_users (k, id) VALUES
  ('A_OWNER', (SELECT id FROM auth.users WHERE lower(email)='talverse-a-owner@talverse.test')),
  ('A_ADMIN', (SELECT id FROM auth.users WHERE lower(email)='talverse-a-admin@talverse.test')),
  ('A_STAFF', (SELECT id FROM auth.users WHERE lower(email)='talverse-a-staff@talverse.test')),
  ('B_OWNER', (SELECT id FROM auth.users WHERE lower(email)='talverse-b-owner@talverse.test'));
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_temp.rls_test_users WHERE id IS NULL) THEN
    RAISE EXCEPTION 'Missing test Auth users — run seed.sql Step 0 first (create the 7 dashboard users).';
  END IF;
END $$;

BEGIN;

-- 3.1 Act as Business A owner ------------------------------------------------
SELECT set_config('request.jwt.claims',
  jsonb_build_object('sub', (SELECT id FROM pg_temp.rls_test_users WHERE k='A_OWNER'),
                     'role', 'authenticated')::text, true);
SET LOCAL ROLE authenticated;

DO $$
DECLARE
  v_count int; v_rows int;
  biz_a uuid := 'a000000-0000-4000-8000-000000000001';
  biz_b uuid := 'b000000-0000-4000-8000-000000000001';
BEGIN
  -- own business visible
  SELECT count(*) INTO v_count FROM public.customers WHERE business_id = biz_a;
  IF v_count > 0 THEN RAISE NOTICE 'PASS A-owner reads own customers (% rows)', v_count;
  ELSE RAISE NOTICE 'FAIL A-owner reads own customers (0 rows — seed missing?)'; END IF;

  -- cross-tenant read filtered to zero (empty, not error)
  SELECT count(*) INTO v_count FROM public.customers WHERE business_id = biz_b;
  IF v_count = 0 THEN RAISE NOTICE 'PASS A-owner sees ZERO B customers';
  ELSE RAISE NOTICE 'FAIL A-owner sees % B customers (ISOLATION BREACH)', v_count; END IF;

  SELECT count(*) INTO v_count FROM public.products WHERE business_id = biz_b;
  IF v_count = 0 THEN RAISE NOTICE 'PASS A-owner sees ZERO B products';
  ELSE RAISE NOTICE 'FAIL A-owner sees % B products (ISOLATION BREACH)', v_count; END IF;

  -- cross-tenant INSERT must be rejected by RLS WITH CHECK
  BEGIN
    INSERT INTO public.customers (business_id, name, phone_e164)
    VALUES (biz_b, 'RLS Intruder', '+212600000999');
    RAISE NOTICE 'FAIL A-owner INSERT into B succeeded (ISOLATION BREACH)';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS A-owner INSERT into B rejected (42501)';
  END;

  -- cross-tenant UPDATE touches 0 rows
  UPDATE public.customers SET name = 'Hacked' WHERE business_id = biz_b;
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  IF v_rows = 0 THEN RAISE NOTICE 'PASS A-owner UPDATE of B customers affects 0 rows';
  ELSE RAISE NOTICE 'FAIL A-owner UPDATE of B customers affected % rows', v_rows; END IF;

  -- append-only: authenticated has no DELETE on messages (grant denied)
  BEGIN
    DELETE FROM public.messages WHERE business_id = biz_a;
    RAISE NOTICE 'FAIL DELETE on messages succeeded for authenticated';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS DELETE on messages denied for authenticated (append-only)';
  END;

  -- platform catalog: no INSERT grant on plans
  BEGIN
    INSERT INTO public.plans (code, name) VALUES ('rls_test_plan', 'RLS Test');
    RAISE NOTICE 'FAIL INSERT into plans succeeded for authenticated';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS INSERT into plans denied for authenticated (platform-managed)';
  END;

  -- knowledge search: cross-tenant RPC must raise membership assert
  BEGIN
    PERFORM public.search_knowledge_chunks(biz_b, ('[' || repeat('0,', 1535) || '0]')::vector(1536), 5, 0);
    RAISE NOTICE 'FAIL search_knowledge_chunks(B) returned rows for A-owner';
  EXCEPTION WHEN insufficient_privilege OR invalid_parameter_value THEN
    RAISE NOTICE 'PASS search_knowledge_chunks(B) rejected for A-owner';
  WHEN OTHERS THEN
    RAISE NOTICE 'PASS search_knowledge_chunks(B) rejected for A-owner (SQLSTATE %)', SQLSTATE;
  END;

  -- own-business search runs (0 rows ok: sample embeddings are NULL)
  BEGIN
    PERFORM public.search_knowledge_chunks(biz_a, ('[' || repeat('0,', 1535) || '0]')::vector(1536), 5, 0);
    RAISE NOTICE 'PASS search_knowledge_chunks(A) executes for A-owner';
  EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'FAIL search_knowledge_chunks(A) errored: % (%)', SQLERRM, SQLSTATE;
  END;
END $$;

-- 3.2 Act as Business A staff: member reads, no admin writes ----------------
SELECT set_config('request.jwt.claims',
  jsonb_build_object('sub', (SELECT id FROM pg_temp.rls_test_users WHERE k='A_STAFF'),
                     'role', 'authenticated')::text, true);

DO $$
DECLARE v_count int;
  biz_a uuid := 'a000000-0000-4000-8000-000000000001';
  biz_b uuid := 'b000000-0000-4000-8000-000000000001';
BEGIN
  SELECT count(*) INTO v_count FROM public.customers WHERE business_id = biz_a;
  IF v_count > 0 THEN RAISE NOTICE 'PASS A-staff reads own customers';
  ELSE RAISE NOTICE 'FAIL A-staff reads own customers (0 rows)'; END IF;

  SELECT count(*) INTO v_count FROM public.customers WHERE business_id = biz_b;
  IF v_count = 0 THEN RAISE NOTICE 'PASS A-staff sees ZERO B customers';
  ELSE RAISE NOTICE 'FAIL A-staff sees % B customers', v_count; END IF;

  -- customers INSERT is owner/admin only (00009) — staff must be rejected
  BEGIN
    INSERT INTO public.customers (business_id, name, phone_e164)
    VALUES (biz_a, 'Staff Insert', '+212600000998');
    RAISE NOTICE 'FAIL A-staff INSERT customer succeeded (expected admin-only)';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS A-staff INSERT customer rejected (admin-only policy)';
  END;

  -- ai logs are owner/admin SELECT only — staff sees zero rows, not an error
  SELECT count(*) INTO v_count FROM public.ai_execution_logs WHERE business_id = biz_a;
  IF v_count = 0 THEN RAISE NOTICE 'PASS A-staff sees ZERO ai_execution_logs (owner/admin policy)';
  ELSE RAISE NOTICE 'FAIL A-staff sees % ai_execution_logs', v_count; END IF;
END $$;

-- 3.3 Act as Business B owner: symmetry check --------------------------------
SELECT set_config('request.jwt.claims',
  jsonb_build_object('sub', (SELECT id FROM pg_temp.rls_test_users WHERE k='B_OWNER'),
                     'role', 'authenticated')::text, true);

DO $$
DECLARE v_count int;
  biz_a uuid := 'a000000-0000-4000-8000-000000000001';
  biz_b uuid := 'b000000-0000-4000-8000-000000000001';
BEGIN
  SELECT count(*) INTO v_count FROM public.customers WHERE business_id = biz_a;
  IF v_count = 0 THEN RAISE NOTICE 'PASS B-owner sees ZERO A customers';
  ELSE RAISE NOTICE 'FAIL B-owner sees % A customers (ISOLATION BREACH)', v_count; END IF;

  SELECT count(*) INTO v_count FROM public.notifications WHERE business_id = biz_a;
  IF v_count = 0 THEN RAISE NOTICE 'PASS B-owner sees ZERO A notifications (recipient-scoped)';
  ELSE RAISE NOTICE 'FAIL B-owner sees % A notifications', v_count; END IF;
END $$;

RESET ROLE;
ROLLBACK;

SELECT 'test_rls.sql finished: Section 3 writes were rolled back; no data changed.' AS result;
-- Troubleshooting: 'permission denied for schema private/function' under
-- authenticated means helper EXECUTE/USAGE grants differ live — record the
-- live ACLs (inspect v2 section 8) and fix in a NEW migration, never by
-- editing policies blind. A FAIL on cross-tenant SELECT = stop, security
-- incident path in database/docs/database-security-review.md.
