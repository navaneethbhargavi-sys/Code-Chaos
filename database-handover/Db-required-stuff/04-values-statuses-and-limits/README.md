# 04 — Exact Values: Roles, Statuses, Subscription Limits, Capabilities
Show in this order:
1. `database-constants.md` — every allowed value in one table (roles, order/lead/message statuses, channels, payment methods, currencies...). `database-constants.json` is the same data machine-readable, each value cited to its migration CHECK.
2. `subscription-limits.md` + `subscription-plans.json` — IMPORTANT: the live plans table contains ONLY the 3 seeded sample placeholders (starter/growth/scale, seeded 2026-12-16; migration 00022 itself seeds none and founder production pricing is still pending). Say this explicitly so nobody quotes them as real pricing. NULL limit = unlimited.
3. Permitted AI capabilities (in database-constants): search_products, get_product_details, check_stock, get_product_price, search_knowledge_base, create_order_draft, create_lead, schedule_followup, handoff_to_human.
Rule: only values enforced by a database CHECK/function are listed as supported; anything sample-only is flagged unverified in the JSON.
