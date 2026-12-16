# Tenant Isolation — how it works, and what would break it

Companion to `rls-policies.md` (matrix) and `rls-policies.sql` (statements).

## The invariant

A row belonging to business A can never be read, written, or referenced by
a user whose active membership is only in business B — at three independent
layers, so any single layer failing does not silently leak:

1. **RLS predicates (read/write scoping).** Every tenant table filters on
   `business_id` via `private.is_business_member` (SELECT) or
   `private.current_user_role` (writes), with `WITH CHECK` on INSERT/UPDATE.
   Results for cross-tenant reads are *empty*, cross-tenant writes *error*
   (INSERT) or *affect 0 rows* (UPDATE/DELETE) — tests must assert exactly
   those shapes (see `testing/test_rls.sql` header).
2. **Composite foreign keys (reference scoping).** Child rows reference
   parents by `(business_id, …) → (business_id, id)` (three-column variants
   where needed, e.g. `order_items.(business,business_id,product_id,variant_id)`,
   `conversations.(business_id,customer_id,channel_identity_id)`). Even a
   privileged direct insert cannot point business A's order at business B's
   customer. Migration 00025 closed the last single-column FKs
   (products→categories, variants/images/inventory→products/variants).
   Exceptions by design: `audit_logs.target_id` and automation/message
   reference columns are polymorphic (no FK) — application must not treat
   them as authorization.
3. **Function-internal asserts (privileged-write scoping).** SECURITY
   DEFINER functions (`create_order`, `set_order_status`,
   `search_knowledge_chunks`, membership lifecycle) re-check membership for
   authenticated callers and filter by `business_id` inside SQL (knowledge
   search additionally restricts to `status='ready'` documents).

Plus: grants aligned to policies (00025: `anon`/`PUBLIC` nothing,
`authenticated` least-privilege per table, `service_role` full backend);
`private` schema not exposed via the Data API; storage paths tenant-prefixed.

## Roles

- `owner` — full business control, billing/subscription writes, membership
  management (via `update_membership`: cannot demote owners, cannot remove
  the last owner, cannot edit oneself), business update.
- `admin` — configure AI/knowledge/integrations/automations, manage
  customers/products/inventory, read audit/AI logs & subscriptions.
- `staff` — handle orders/conversations/leads/follow_ups/messages,
  read catalog/customers; cannot manage billing, integrations, knowledge,
  audit logs, or delete orders.
- `service_role` (backend) — bypasses RLS; trusted only server-side.
  Webhooks/jobs must resolve and pass the correct `business_id` themselves
  (e.g. webhook → integration → business before logging `webhook_events`).
- `anon` — no grants, no policies: unauthenticated Data-API access denied
  (verified expectation in Step 6.1, still to run).

## What is proven vs not

Historically verified (recorded PASS in `docs/database-progress.md`):
first isolation tests (1.8), Phase-2 transactional negatives (2.7),
Phase-3 negatives (3.3), knowledge-search isolation + wrong-dimension
rejection (4.4), final inventory — 33 tables RLS-enabled, no PUBLIC-executable
SECURITY DEFINER app functions (5.7), advisors-equivalent checks (5.8),
Batch-1 bundle (all RLS on; 00025/00026 fixes applied + post-checked).

**Not yet proven:** real-user Data-API isolation (Step 6.1 script ready,
expected `pass=10 fail=0`, not run); Segment-A (00001–00008) policy/helper
bodies as recovered history (inspection bundle ran 2026-12-15 and drove
Batches 1–2, but Segment A stays a labelled reconstruction pending a full
constraint diff / `supabase db pull`); storage policy count live
(12 expected); dashboard Security/Performance Advisor glance (5.8).

## Failure modes to guard in integration

- Calling SECURITY DEFINER RPCs as `service_role` with a client-supplied
  `business_id` without server-side authorization — DB trusts you there.
- Reading `raw_user_meta_data`/client claims for authorization (forbidden by
  project rules; authorization comes from `memberships` via helpers).
- Direct table writes from the AI worker that bypass `create_order`
  (prices/stock/idempotency live in the function) or that insert
  `messages`/logs with another tenant's ids (composite FKs block most,
  polymorphic references do not).
- Treating empty-result reads as errors (or vice versa) in tests/monitoring.
- Long-lived `service_role` key anywhere client-side; publishable vs secret
  key separation is an application deployment duty.
- `FORCE ROW LEVEL SECURITY` toggled casually (breaks owner-run migrations);
  any change needs the full test suite re-run.
