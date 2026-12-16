# Knowledge Retrieval Interface

Machine-readable: `embedding-specification.json`; function SQL verbatim in
`knowledge-functions.sql` (extracted from migration 00016).

## Storage side (00015, verified in saved migration)

- Extension: **`vector`** (pgvector) — `CREATE EXTENSION IF NOT EXISTS vector`.
- `knowledge_documents`: `document_type` ∈ faq/manual/pdf/other (default
  manual); `status` ∈ pending/processing/ready/failed (default pending);
  `chunk_count`, `storage_path`, `source_url`, `content`, `error_message`,
  `metadata`, `created_by`. RLS: members read; owner/admin write (all ops).
- `knowledge_chunks`: `embedding vector(1536)` **nullable** (NULL = chunk
  not yet embedded by the backend worker); `UNIQUE(business_id,document_id,chunk_index)`;
  composite FK to documents. Same RLS shape as documents.
  *(Repo-file note: 00015:108 in the saved file mis-targets the chunks
  DELETE policy at `knowledge_documents`; live DB verified correct and the
  handover snapshot uses the live placement.)*
- Index: `idx_knowledge_chunks_embedding_hnsw USING hnsw (embedding vector_cosine_ops)`.
- Operator: cosine distance `<=>`; similarity reported as `1 - (a <=> b)`.

## Embedding model (explicit, not guessed)

**`text-embedding-3-small`, 1536 dimensions.** Basis: owner-confirmed and
recorded in the 00015 header and `docs/database-progress.md` *before* the
column was created; the dimension is a consequence of that choice.
Changing models later requires rebuilding every embedding (and a
re-dimensioning migration for any non-1536 model) — query vectors of the
wrong dimension are rejected by PostgreSQL's `vector(1536)` typing.
Sample data deliberately stores `embedding=NULL` everywhere (no fake
vectors); retrieval returns nothing until the embedding worker runs.

## Retrieval function — EXISTS (no proposal needed)

`public.search_knowledge_chunks` (00016, applied + tested Step 4.4):

```sql
search_knowledge_chunks(
  p_business_id       uuid,
  p_query_embedding   vector(1536),
  p_match_count       int DEFAULT 5,          -- validated 1..100
  p_min_similarity    double precision DEFAULT 0
) RETURNS TABLE (
  chunk_id uuid, document_id uuid, chunk_index int,
  content text, similarity double precision)
```

Semantics/security:

- Tenant filter **inside SQL**: `knowledge_chunks.business_id = p_business_id`,
  joined documents must have `status='ready'` and same business; chunks
  with NULL embeddings excluded; ordered by cosine distance, `LIMIT p_match_count`,
  similarity threshold applied.
- `SECURITY DEFINER`, `STABLE`; authenticated callers must pass
  `private.assert_business_member(p_business_id)` (non-members get
  `42501`); `auth.uid() IS NULL` (service_role/backend) is trusted and must
  supply the correct business server-side.
- `search_path = public, extensions` — the documented exception to the
  empty-search-path rule (pgvector operator/type live in the extension
  schema; all app tables schema-qualified).
- EXECUTE revoked from PUBLIC; granted `authenticated`, `service_role`.

Because a secure tenant-aware function already exists and is tested,
**no proposed replacement migration is included**. (The earlier draft
concern — “prepare one if it does not exist” — does not arise.)

## Documents flow for integrators

1. Backend/worker creates document (pending) → chunks with `embedding=NULL`.
2. Worker embeds with `text-embedding-3-small`, updates chunks, sets
   document `ready` + `chunk_count` (or `failed` + `error_message`).
3. AI layer embeds the user query with the **same model** and calls
   `search_knowledge_chunks` (via RPC as the user's JWT, or server-side as
   service_role with a verified business context). Never query
   `knowledge_chunks` directly across businesses; never fabricate vectors.

Live column type confirmation: inspect v2 section 11 / bundle key
`embedding_column` (expected `vector(1536)`).
