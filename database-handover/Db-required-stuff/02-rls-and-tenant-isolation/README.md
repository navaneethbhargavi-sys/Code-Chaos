# 02 — RLS Policies & Tenant Isolation
Show in this order:
1. `tenant-isolation.md` — the 3-layer model in one page: RLS predicates + composite FKs + function asserts. Start here.
2. `rls-policies.md` — who (owner/admin/staff) can do what on each of the 33 tables.
3. `rls-policies.sql` — the actual policy statements (reference; do not run on live).
4. `test_rls.sql` — how isolation is tested: cross-tenant reads return 0 rows, cross-tenant inserts are rejected.
Key line: one business cannot read or write another business's records, and even a direct insert cannot reference another tenant's customer/product (composite FKs).
