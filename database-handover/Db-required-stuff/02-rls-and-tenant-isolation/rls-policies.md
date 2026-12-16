# RLS Policies — extraction and matrix

Verified source: saved migrations 00009–00026 (policies verbatim in
`rls-policies.sql`), plus 00026 live function bodies. Segment A policies
(00001–00008, missing files) are **RECONSTRUCTED/UNVERIFIED** and marked as
such everywhere. Live confirmation route: `testing/inspect_database.sql`
sections 6–8 (`pg_policies` incl. `storage` schema + function ACLs).

## Model

- Every table: RLS enabled in the same migration that creates it; separate
  policy per operation; INSERT includes `WITH CHECK`; UPDATE includes both
  `USING` (old row must be visible/writable) and `WITH CHECK` (new row must
  satisfy the same predicate) — so a row's `business_id` cannot be moved to
  another tenant by UPDATE.
- Predicates use `private.is_business_member(business_id)` (any active role)
  or `private.current_user_role(business_id) IN (…)`. Helpers are
  SECURITY DEFINER in the non-exposed `private` schema (avoids recursive
  policies on `memberships`, which the helpers themselves read).
- Role hierarchy: `owner` > `admin` > `staff`. Grants were aligned to the
  policy matrix by migration **00025** (live `anon`/`authenticated` had
  ALL privileges incl. TRUNCATE from Supabase defaults — fixed and
  post-checked 2026-12-15; `anon`/`PUBLIC` now hold nothing, `service_role`
  keeps full backend access and bypasses RLS).
- Append-only tables (`messages` has no DELETE, `inventory_movements`,
  `customer_consent_records`, `ai_execution_logs`, `ai_model_usage`,
  `audit_logs`, `webhook_events`, `usage_records`, `automation_runs`,
  `appointment_status_history` proposed): no INSERT/UPDATE/DELETE policy
  and/or grant for `authenticated`; writes are `service_role` backend only.
  Denied writes return **permission errors** (grant) or **RLS errors**
  (42501); denied reads return **empty results**, not errors.

## Matrix (authenticated role; `service_role` bypasses RLS everywhere)

`M` = any active member, `A` = owner/admin, `O` = owner only, `—` = denied
(no policy/grant). Segment A rows marked † are reconstructed/unverified.

| Table | SELECT | INSERT | UPDATE | DELETE | Notes |
|---|---|---|---|---|---|
| profiles † | own (`user_id=auth.uid()`) | own | own | — | no DELETE grant (00025) |
| businesses † | M | — (function only) | O | — | creation via `create_business()` |
| business_settings † | M | A | A | — | created by `create_business()` |
| assistant_settings † | M | A | A | — | created by `create_business()` |
| memberships † | own or O | O | O | — | role changes via `update_membership()` (last-owner + self-edit guards) |
| business_invitations † | A | A | A | — | accept via `accept_invitation()` (email match + expiry in function) |
| product_categories † | M | M | M | A | reconstructed (00007 missing) |
| products † | M | M | M | A | reconstructed (00007 missing) |
| product_variants † | M | M | M | A | reconstructed |
| product_images † | M | M | M | A | reconstructed |
| inventory_movements † | M | M | — | — | append-only; CHECK exactly one of product/variant (unverified full shape) |
| customers | M | A | A | A | 00009 |
| customer_channel_identities | M | A | A | — | no DELETE grant (00025 matrix); integration FK added 00019 |
| customer_consent_records | M | A | — | — | append-only audit |
| orders | M | M (all roles) | M | A | staff handle orders; delete admin (Guide 3.7) |
| order_items | M | M | M | A | snapshot rows; writes normally via `create_order()` |
| conversations | M | M | M | A | takeover fields are plain columns (app-enforced semantics) |
| messages | M | M | M | — | no DELETE policy/grant; UPDATE not column-restricted (see gaps) |
| leads | M | M | M | A | |
| follow_ups | M | M | M | A | consent gate is a *status*, app/backend-enforced |
| knowledge_documents | M | A | A | A | “Configure AI” permission |
| knowledge_chunks | M | A | A | A | **live-correct placement**; repo 00015:108 slip corrected in snapshot |
| ai_execution_logs | A | — | — | — | backend writes; staff SELECT returns empty |
| ai_model_usage | A | — | — | — | backend writes |
| integrations | A | A | A | A | only `vault_secret_id` stored; `config` must stay secret-free (app duty) |
| webhook_events | A | — | — | — | payload may contain PII (Law 09-08) |
| audit_logs | A | — | — | — | backend must sanitize before insert |
| plans | active rows only (`is_active`) | — | — | — | platform catalog; any authenticated user reads active plans |
| subscriptions | A | O | O | — | lifecycle via status; partial-unique one-current |
| usage_records | A | — | — | — | backend rollups (upsert on period unique) |
| automations | M | A | A | A | |
| automation_runs | M | — | — | — | worker-written; dedup partial-unique |
| notifications | own (`user_id=auth.uid()`) | — | own | own | recipient-scoped even within a business; backend inserts |

### Privileged functions (not policies, but part of the boundary)

`create_order`, `set_order_status` (00011/00012), `search_knowledge_chunks`
(00016), and the 00026 five (`create_business`, `invite_member`,
`accept_invitation`, `revoke_invitation`, `update_membership`): SECURITY
DEFINER, `search_path=''` except `search_knowledge_chunks`
(`public, extensions`, documented pgvector exception), EXECUTE revoked from
PUBLIC. Authenticated callers are membership/role-asserted inside the
function (`private.assert_business_member` / `assert_business_role`);
`auth.uid() IS NULL` (service_role/backend) is the trusted path and the
caller *must* pass the correct `business_id` — that is a backend contract,
not DB enforcement.

### Storage policies (`storage.objects`, 12 policies, 00018)

Buckets: `product-images` public, `knowledge-documents`/`avatars` private.
Tenant buckets: path prefix `{business_id}/…`; SELECT = active member of
that business; INSERT/UPDATE/DELETE = owner/admin of that business
(text compare on `split_part(name,'/',1)`, no uuid cast). Avatars:
`{user_id}/…` owner-folder only. Note: a *public bucket* still serves
direct public URLs by design; API listing/reading is membership-gated.

## Known gaps / hardening candidates (not silently fixed)

1. **Segment A unverified** — the inspection bundle ran 2026-12-15 and
   drove Batches 1–2, but live policies for profiles/businesses/
   settings/memberships/invitations/products-family remain a labelled
   reconstruction in the † rows above until a full constraint diff /
   `supabase db pull` replaces Segment A.
2. **`messages` UPDATE** can change any column (incl. `body`), not just
   `status`/`read_at` — column-level grants deferred (security review
   Optional item 5). No DELETE exists; integrity risk is low but real.
3. **Step 6.1 Data-API test not run** — isolation is designed + SQL-tested
   (4.4/5.7 PASS historically; `test_rls.sql` structural Part 1 also ran
   owner-run on 2026-12-16 against the seeded sample DB), not yet
   demonstrated over PostgREST with real JWTs. Part 2 narrows but does
   not close this until actually run.
4. **FORCE RLS not enabled** (standard Supabase pattern; table owner is
   bypass-capable). Revisit only with tests — can break migrations.
5. **Backend trusted path**: `service_role` + functions with
   `auth.uid() IS NULL` bypass membership asserts by design; security
   depends on the backend passing correct `business_id` and verifying
   JWTs/webhooks server-side.
6. Cross-tenant references are FK-blocked by composite FKs everywhere
   after 00025 (products category/variants/images/inventory included) —
   verified by construction in saved migrations; the 00025 pre-checks
   expected (and, per apply confirmation, found) 0 legacy violations.

Corrective changes, if inspect v2 reveals drift, belong in **new**
migrations (never edits to applied ones), each justified by the bundle.
