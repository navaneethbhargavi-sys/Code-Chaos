# Database Constants — supported values

Machine-readable source: `database-constants.json` (generated, source-cited
per entry). **Rule:** a value is listed as supported only if a CHECK,
function guard, or live-inspected default in the saved migrations enforces
or produces it. Sample-data frequencies never promote a value to
“supported”. Entries marked *unverified* need inspect-v2 diffing.

## Verified domains (text + CHECK; there are no PG enum types)

| Domain | Values | Default | Source |
|---|---|---|---|
| Languages (`en/fr/ar/darija`) | en, fr, ar, darija | en | 00009 customers CHECK |
| Consent purpose | marketing, transactional, analytics, ai_processing | — | 00009 |
| Consent status | granted, revoked, pending | granted | 00009 |
| Consent source | customer_action, webhook, manual, import | — | 00009 |
| Channels | whatsapp, instagram, messenger, web | — | 00009/13/14; automations.channel_type nullable |
| Order status | draft, confirmed, processing, shipped, delivered, cancelled, returned | draft | 00010; transitions in 00012 (see JSON) |
| Payment method | cash_on_delivery, prepaid, online | cash_on_delivery | 00010, re-checked 00011 |
| Conversation status | open, pending, resolved, closed | open | 00013 |
| Message direction / sender | inbound↔customer; outbound↔staff/ai/system | — | 00013 CHECK pair |
| Message type | text, image, audio, video, document, other | text | 00013 |
| Message status | received, sent, delivered, read, failed | received | 00013 |
| Lead status | new, contacted, interested, qualified, converted, lost | new | 00014 (open = first four) |
| Lead source | whatsapp, instagram, messenger, web, manual, import, ai | — | 00014 |
| Follow-up status | pending, sent, cancelled, failed, skipped_no_consent | pending | 00014 |
| Knowledge doc type | faq, manual, pdf, other | manual | 00015 |
| Knowledge status | pending, processing, ready, failed | pending | 00015 |
| AI execution status | success, failed, pending | success | 00017 |
| Audit actor type / role | user/ai/system/webhook; owner/admin/staff/null | — | 00021 |
| Integration type | whatsapp, instagram, messenger, web, other | — | 00019 |
| Integration status | connected, disconnected, error, pending | disconnected | 00019 |
| Webhook status | received, processing, processed, failed, ignored | received | 00020 |
| Subscription status | trialing, active, past_due, cancelled, expired | trialing | 00022 |
| Usage metric | ai_messages, input_tokens, output_tokens, total_tokens, knowledge_documents, team_members, products, customers, channels, storage_bytes, automation_runs | — | 00023 |
| Usage source | rollup, manual, provider | rollup | 00023 |
| Automation trigger | scheduled, lead_created, conversation_idle, order_status_changed, manual | — | 00024 |
| Automation action | send_follow_up, create_follow_up, notify_staff, webhook | — | 00024 |
| Automation status | draft, active, paused, archived | draft | 00024 |
| Automation run status | pending, running, success, failed, skipped | pending | 00024 |
| Notification type | order_created, order_confirmed, order_cancelled, handoff_requested, lead_created, follow_up_failed, system, other | — | 00024 |
| Currency | any 3-char code | MAD (USD for AI cost) | 00010/00017/00022 `char_length=3` |
| Money | bigint centimes ≥ 0; `line_total = qty × unit_price` | — | 00010 |

Order lifecycle (enforced in `set_order_status`, 00012; same-status retry is
a no-op and never double-restocks):
`draft→confirmed→processing→shipped→delivered`, `draft/confirmed/processing→cancelled`,
`shipped/delivered→returned`; cancelled/returned terminal, both restock variants.

## Verified by function/policy code (column CHECK in missing 00001–00008)

- Membership roles: `owner`, `admin`, `staff` (hierarchy owner>admin>staff).
- Membership statuses: `active`, `removed` are the only values any saved code
  reads/writes. **Other statuses are unverified** — do not code against them.
- Invitation statuses: `pending`, `accepted`, `revoked` (00026 bodies).
  Expiry is computed from `expires_at`; there is no proven stored `expired`.
- Permitted AI capabilities (assistant_settings `text[]` **default**,
  live-inspected 2026-12-15): `search_products`, `get_product_details`,
  `check_stock`, `get_product_price`, `search_knowledge_base`,
  `create_order_draft`, `create_lead`, `schedule_followup`, `handoff_to_human`.
  No element CHECK is proven — the AI layer must treat unknown capability
  strings as untrusted, not as DB-validated.

## Unverified / sample-only — do not build on these

- **Business statuses** beyond sample-observed `active` (no CHECK available).
- Full `inventory_movements.reason` list: proven minimum is
  `sale`, `restock`, `return` (00011/00012). `adjustment`/`purchase` etc.
  are *not* proven legal. Exactly-one-of(product_id, variant_id) is recorded
  from Step 2.2 notes (missing 00008).
- `inventory_movements.reference_type` values beyond `order` (free text;
  sample `seed_stock` is sample-only).
- Invitation role `owner` legality; products `is_available`/`is_archived`
  defaults (fields proven by 00011, defaults inferred).
- Exact `assistant_settings` defaults for `supported_languages`,
  `automation_enabled`, `handoff_rules` (missing 00005).
- Any domain appearing only in sample JSON (e.g. industries
  `fashion_ecommerce`, audit `action` strings like `order.created`,
  automation `template_key='sample_v1'`, integration `provider='meta'`):
  these are fictional sample values, not DB constraints. `audit_logs.action`,
  `ai_execution_logs.action`, `target_type`, `reference_type`, `provider`,
  `model`, `template_key` are free text by design.

## Extensions / types surface

Installed by saved migrations: `citext` (00009), `vector` (00015);
`pgcrypto` recorded live in Batch 1 (also reconstructed Segment A).
**No custom types/enums and no triggers** exist in saved migrations 00009–00026.
Live trigger/type inventory is an inspect-v2 deliverable (bundle sections
`custom_types`/`triggers`) — until then, assume the app owns `updated_at`
maintenance semantics (sample/seed always set it explicitly; functions set
it on writes they perform).
