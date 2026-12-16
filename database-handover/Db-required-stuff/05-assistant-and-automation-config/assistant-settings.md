# Assistant Settings — reference

Machine-readable: `assistant-settings-reference.json`. Table:
`public.assistant_settings`, PK/FK `business_id` → `businesses.id`
(one row per business; created by `create_business()`).

## Columns (verified set; defaults per missing 00005 mostly unverified)

| Column | Type | Null? | Default | Notes |
|---|---|---|---|---|
| business_id | uuid PK | NOT NULL | — | singleton per business |
| assistant_name | text | nullable | unverified (NULL inferred) | free text, e.g. sample `Sara`/`Adam`/`Nour` |
| personality | text | nullable | unverified | free text; sample value on all businesses: `helpful and professional` |
| supported_languages | text[] | nullable | **unverified** (baseline reconstruction: en/fr/ar/darija) | no element CHECK proven; element domain mirrors `en/fr/ar/darija` languages elsewere |
| automation_enabled | boolean | NOT NULL | **unverified** (reconstruction: false) | master switch read by backend automation workers |
| handoff_rules | jsonb | nullable | unverified (reconstruction `'{}'`) | **no DB-enforced structure** (below) |
| permitted_capabilities | text[] | nullable | **live-inspected**: search_products, get_product_details, check_stock, get_product_price, search_knowledge_base, create_order_draft, create_lead, schedule_followup, handoff_to_human | no element CHECK proven |
| created_at / updated_at | timestamptz | NOT NULL | now() (inferred) | seed sets explicitly |

RLS (reconstructed †/master §10, live shape unverified): members SELECT;
owner/admin INSERT/UPDATE; no DELETE grant (00025 matrix: SELECT, INSERT,
UPDATE for authenticated).

## JSONB: `handoff_rules` has no formally defined structure

No CHECK, trigger or function in saved migrations constrains its keys.
Observed in sample data (all 3 fictional businesses, inserted explicitly by
the seed — not DB-produced):

```json
{"technical_issue": true, "angry_customer": true}
```

**PROPOSED contract (not implemented, adopt by app convention if wanted):**

```json
{
  "technical_issue": true,
  "angry_customer": true,
  "payment_dispute": true,
  "legal_request": true,
  "keywords": ["human", "agent", "manager"]
}
```

Rationale: keeps the two observed boolean triggers, adds the two dispute
classes a commerce assistant realistically must escalate, and one keyword
list for explicit human requests. Anything richer (per-language rules,
confidence thresholds, routing targets) should be versioned in the keys
(e.g. `{"version": 1, …}`) rather than assumed. Until the AI developer
publishes a contract, integrators must treat unknown/absent keys as
“no handoff rule” and never crash on shape changes.

## Arrays

- `supported_languages`: sample rows all use
  `["en","fr","ar","darija"]`. DB does not validate elements (proven);
  mirror the language CHECK domain (`en/fr/ar/darija`) in app code.
- `permitted_capabilities`: the 9-value default above is the *only*
  DB-produced evidence. Sample rows repeat it verbatim. Treat the array as
  the capability allow-list: AI tools not listed must not be callable for
  that business. Adding proposed service capabilities
  (`search_services`, …, see proposed-extensions doc) later is a data
  change per business — no array-element migration is needed unless a
  CHECK is added deliberately.

## Fictional examples (from sample-data/assistant_settings.json)

- A Atlas Mode Maroc — name `Sara`, languages en/fr/ar/darija, all 9
  capabilities, `automation_enabled=true`.
- B TechDar Store — name `Adam`, same languages/capabilities.
- C Salon Beauté Zellij — name `Nour`, same languages/capabilities
  (product capabilities only; service capabilities are PROPOSED until the
  extension is approved).

## Verification owed

Inspect v2 bundle `tables` (column defaults for this table) + live
`pg_get_constraintdef` diff will confirm/replace every “unverified” cell
above. Until then, do not depend on defaults for `supported_languages`,
`automation_enabled` or `handoff_rules` on a freshly created business —
set them explicitly at provisioning time.
