-- =====================================================================
-- KNOWLEDGE RETRIEVAL FUNCTION — EXISTING (verbatim from migration 00016)
-- GENERATED extraction. This function EXISTS on the live DB (applied
-- 2026-12-15, tested Step 4.4). Not a proposal. Do not re-apply to live.
-- =====================================================================

-- 20261215000016_search_knowledge_chunks.sql
-- Step 4.2 — Tenant-filtered similarity search
--
-- search_knowledge_chunks returns the nearest chunks for ONE
-- business only: the business_id filter is inside the SQL, only
-- chunks of 'ready' documents with embeddings are considered,
-- and results are cosine-similarity ranked (1 - distance).
--
-- Security model mirrors create_order (Step 2.5):
--   * SECURITY DEFINER; authenticated callers must be members of
--     p_business_id (private.assert_business_member); the
--     service_role/backend path (auth.uid() null) is trusted
--     server-side and must pass the correct business_id.
--   * search_path includes public/extensions because the pgvector
--     <=> operator and vector type live in the extension schema;
--     all tables are schema-qualified. Authenticated has no CREATE
--     on public in Supabase, so this does not open a hijack path.
--   * EXECUTE revoked from PUBLIC; authenticated + service_role.
--
-- p_query_embedding is typed vector(1536): a wrong-dimension
-- vector is rejected by Postgres before this body runs.
-- Re-run safe: CREATE OR REPLACE same signature.

CREATE OR REPLACE FUNCTION public.search_knowledge_chunks(
    p_business_id uuid,
    p_query_embedding vector(1536),
    p_match_count int DEFAULT 5,
    p_min_similarity double precision DEFAULT 0
)
RETURNS TABLE (
    chunk_id uuid,
    document_id uuid,
    chunk_index int,
    content text,
    similarity double precision
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, extensions
AS $func$
DECLARE
    v_match_count int := COALESCE(p_match_count, 5);
    v_min_similarity double precision := COALESCE(p_min_similarity, 0);
BEGIN
    IF p_business_id IS NULL THEN
        RAISE EXCEPTION 'business_id is required' USING ERRCODE = '22023';
    END IF;

    IF p_query_embedding IS NULL THEN
        RAISE EXCEPTION 'query embedding is required' USING ERRCODE = '22023';
    END IF;

    IF v_match_count < 1 OR v_match_count > 100 THEN
        RAISE EXCEPTION 'match_count must be between 1 and 100' USING ERRCODE = '22023';
    END IF;

    IF auth.uid() IS NOT NULL THEN
        PERFORM private.assert_business_member(p_business_id);
    END IF;

    RETURN QUERY
    SELECT
        c.id,
        c.document_id,
        c.chunk_index,
        c.content,
        1 - (c.embedding <=> p_query_embedding) AS similarity
    FROM public.knowledge_chunks c
    JOIN public.knowledge_documents d
      ON d.id = c.document_id
     AND d.business_id = c.business_id
    WHERE c.business_id = p_business_id
      AND d.status = 'ready'
      AND c.embedding IS NOT NULL
      AND 1 - (c.embedding <=> p_query_embedding) >= v_min_similarity
    ORDER BY c.embedding <=> p_query_embedding
    LIMIT v_match_count;
END;
$func$;

REVOKE EXECUTE ON FUNCTION public.search_knowledge_chunks(uuid, vector(1536), int, double precision) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.search_knowledge_chunks(uuid, vector(1536), int, double precision) TO authenticated, service_role;
