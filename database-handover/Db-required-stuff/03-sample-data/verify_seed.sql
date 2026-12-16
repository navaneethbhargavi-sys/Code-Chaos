-- =====================================================================
-- verify_seed.sql — post-seed verification (run AFTER seed.sql)
-- File: database-handover/testing/verify_seed.sql
-- Run: Supabase SQL Editor. READ-ONLY (SELECTs only). SQL Editor bypasses
-- RLS, so this verifies DATA integrity/counts, NOT tenant isolation
-- (use test_rls.sql + real Data-API calls for isolation).
-- Expected: every check returns status='OK'. 'CHECK' = investigate.
-- Counts below are the manifest counts for the 3 sample businesses only,
-- so pre-existing rows (2.7 verify fixture) do not cause false failures.
-- =====================================================================

-- Explicit per-table counts for sample businesses (all must match manifest)
SELECT 'businesses' AS table_name, count(*) AS actual, 3 AS expected,
       CASE WHEN count(*)=3 THEN 'OK' ELSE 'CHECK' END AS status
  FROM public.businesses WHERE id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001')
UNION ALL SELECT 'memberships', count(*), 7, CASE WHEN count(*)=7 THEN 'OK' ELSE 'CHECK' END
  FROM public.memberships WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001')
UNION ALL SELECT 'products', count(*), 32, CASE WHEN count(*)=32 THEN 'OK' ELSE 'CHECK' END
  FROM public.products WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001')
UNION ALL SELECT 'product_variants', count(*), 47, CASE WHEN count(*)=47 THEN 'OK' ELSE 'CHECK' END
  FROM public.product_variants WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001')
UNION ALL SELECT 'customers', count(*), 38, CASE WHEN count(*)=38 THEN 'OK' ELSE 'CHECK' END
  FROM public.customers WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001')
UNION ALL SELECT 'orders', count(*), 26, CASE WHEN count(*)=26 THEN 'OK' ELSE 'CHECK' END
  FROM public.orders WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001')
UNION ALL SELECT 'order_items', count(*), 39, CASE WHEN count(*)=39 THEN 'OK' ELSE 'CHECK' END
  FROM public.order_items WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001')
UNION ALL SELECT 'conversations', count(*), 18, CASE WHEN count(*)=18 THEN 'OK' ELSE 'CHECK' END
  FROM public.conversations WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001')
UNION ALL SELECT 'messages', count(*), 108, CASE WHEN count(*)=108 THEN 'OK' ELSE 'CHECK' END
  FROM public.messages WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001')
UNION ALL SELECT 'knowledge_chunks', count(*), 36, CASE WHEN count(*)=36 THEN 'OK' ELSE 'CHECK' END
  FROM public.knowledge_chunks WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001')
ORDER BY table_name;

-- Totals across ALL rows for the remaining sample tables (informational OK/CHECK)
SELECT 'TOTAL sample-business rows (all tenant tables)' AS check_name,
       (SELECT (SELECT count(*) FROM public.business_settings WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.assistant_settings WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.business_invitations WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.product_categories WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.product_images WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.inventory_movements WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.customer_channel_identities WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.customer_consent_records WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.leads WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.follow_ups WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.knowledge_documents WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.ai_execution_logs WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.ai_model_usage WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.integrations WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.webhook_events WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.audit_logs WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.subscriptions WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.usage_records WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.automations WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.automation_runs WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
             + (SELECT count(*) FROM public.notifications WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001'))
        ) AS actual,
       337 AS expected,
       'OK if equal (337 = 701 - first-list tables - profiles(7) - plans(3, no business_id))' AS status;

-- Monetary consistency (expect 0 rows returned by each)
SELECT o.id, o.subtotal_centimes, o.total_centimes
FROM public.orders o
WHERE o.business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001')
  AND o.total_centimes <> o.subtotal_centimes + o.delivery_fee_centimes - o.discount_centimes;

SELECT oi.order_id, oi.line_total_centimes, oi.quantity * oi.unit_price_centimes AS computed
FROM public.order_items oi
WHERE oi.business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001')
  AND oi.line_total_centimes <> oi.quantity::bigint * oi.unit_price_centimes;

-- Cross-tenant FK smoke checks (composite FKs should make these impossible; expect 0)
SELECT count(*) AS order_customer_cross_tenant
FROM public.orders o JOIN public.customers c ON c.id = o.customer_id
WHERE c.business_id <> o.business_id;
SELECT count(*) AS message_conversation_cross_tenant
FROM public.messages m JOIN public.conversations v ON v.id = m.conversation_id
WHERE v.business_id <> m.business_id;
SELECT count(*) AS chunk_document_cross_tenant
FROM public.knowledge_chunks k JOIN public.knowledge_documents d ON d.id = k.document_id
WHERE d.business_id <> k.business_id;

-- Knowledge: embeddings intentionally NULL in sample data (expect 36)
SELECT count(*) AS chunks_with_null_embedding,
       CASE WHEN count(*) = 36 THEN 'OK (by design — no fake vectors)' ELSE 'CHECK' END AS status
FROM public.knowledge_chunks
WHERE business_id IN ('a000000-0000-4000-8000-000000000001','b000000-0000-4000-8000-000000000001','c000000-0000-4000-8000-000000000001')
  AND embedding IS NULL;

-- Plans: sample plans are seed rows; live catalog decision still pending founders.
-- Report what is present without asserting it is the commercial catalog.
SELECT code, monthly_price_centimes, currency, is_active
FROM public.plans ORDER BY sort_order;

-- No secrets should exist in sample integrations (expect 0)
SELECT count(*) AS integrations_with_vault_secret FROM public.integrations WHERE vault_secret_id IS NOT NULL;
