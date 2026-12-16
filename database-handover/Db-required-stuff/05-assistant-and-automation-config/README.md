# 05 — Assistant Settings & Automation Configuration Structures
Show in this order:
1. `assistant-settings.md` + `assistant-settings-reference.json` — every column of assistant_settings (name, personality, supported_languages, automation_enabled, handoff_rules, permitted_capabilities) with types. Key point: handoff_rules JSON has NO database-enforced structure — observed sample shape is labelled separate from the proposed contract.
2. `automation-configurations.md` + `automation-config-reference.json` — trigger/action/status enums ARE enforced by the database; the JSON `config` content is NOT (proposed example shapes per trigger/action pair are labelled PROPOSED, sample rows use placeholders).
Takeaway for partner: database guarantees the enum values and dedup/retry columns; the meaning of config JSON is a backend/AI-layer contract to agree together.
