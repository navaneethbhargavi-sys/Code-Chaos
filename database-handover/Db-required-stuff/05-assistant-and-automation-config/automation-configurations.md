# Automation Configurations — reference

Machine-readable: `automation-config-reference.json`. Tables:
`public.automations`, `public.automation_runs` (migration 00024).

## Enforced by the DB (verified)

**automations** — `UNIQUE(business_id,name)`; RLS member-read,
owner/admin-write.

- `trigger_type` ∈ `scheduled`, `lead_created`, `conversation_idle`,
  `order_status_changed`, `manual`
- `action_type` ∈ `send_follow_up`, `create_follow_up`, `notify_staff`, `webhook`
- `channel_type` ∈ `whatsapp`, `instagram`, `messenger`, `web`, or NULL
- `status` ∈ `draft` (default), `active`, `paused`, `archived`
- `template_key` text NULL — free-text key into the backend template
  registry; no FK/CHECK. `config` jsonb default `'{}'` — **no key
  structure enforced**. `metadata` likewise free-form.

**automation_runs** (backend/worker-written; authenticated SELECT only,
member-scoped) — `trigger_type` is a denormalized copy of the automation's
trigger with the same CHECK; `status` ∈ `pending` (default), `running`,
`success`, `failed`, `skipped`; `finished_at >= started_at` CHECK.

- **Deduplication:** partial unique `(business_id, dedup_key)` where
  `dedup_key IS NOT NULL` — claim a trigger idempotently; a duplicate
  insert fails and the worker treats it as already-handled.
- **Retries:** `attempt_count int >= 0`, `error_message text`,
  `started_at`/`finished_at`; scheduling/threshold policy itself is not
  stored as columns — it belongs in `config` (proposed below) or worker
  code. There is no DB retry scheduler.
- `reference_type`/`reference_id`: free-text + uuid polymorphic pointer
  (lead/order/conversation…), intentionally no FK.
- `result_details` jsonb NULL: unstructured outcome payload (proposed
  shapes below).

## Not enforced — proposed contracts (NOT implemented)

No function/trigger/CHECK in the DB validates `config` keys, template
existence, or trigger↔action↔channel pairing. Sample rows use
`config={"sample":true}`, `template_key="sample_v1"` placeholders only.
The following are the **minimum proposed shapes** for the automation
developer to adopt/version; the DB will accept deviations silently, so
workers must validate defensively.

| Trigger → Action | Channel | template_key | Proposed `config` |
|---|---|---|---|
| conversation_idle → send_follow_up | whatsapp/… required | e.g. `follow_up_v1` | `{"idle_minutes":1440,"consent_required":true}` |
| lead_created → notify_staff | NULL | `staff_new_lead_v1` | `{"role":"admin"}` |
| scheduled → create_follow_up | whatsapp/… | `follow_up_v1` | `{"cron":"0 9 * * *","timezone":"Africa/Casablanca"}` |
| order_status_changed → webhook | NULL | NULL | `{"url_ref":"vault:orders_webhook","events":["shipped","delivered"]}` (endpoint *reference*, never a raw secret — Vault pattern from `integrations`) |
| manual → notify_staff | NULL | `manual_test_v1` | `{}` |

Proposed `result_details` examples: send/create follow-up →
`{"follow_up_id":uuid,"external_message_id":text}`; notify →
`{"notified_user_ids":[…]}`; webhook → `{"http_status":200}`; failure →
`{"error": "…"}` mirrored in `error_message`.

Consent note: `send_follow_up` must respect the follow-up consent gate
(`follow_ups.status='skipped_no_consent'`, `consent_checked_at`) — that
logic lives in the worker/backend, not in a DB constraint.

## Fictional sample rows

6 automations (2 per sample business: conversation_idle→send_follow_up and
lead_created→notify_staff, all `active`, `template_key='sample_v1'`,
`config={"sample":true}`) and 12 successful runs. They exercise the enums
and dedup columns only; they are **not** a configuration contract.
