# 06 — Knowledge Retrieval (Embeddings & Search)
Show in this order:
1. `knowledge-retrieval.md` — the whole interface on one page.
2. `embedding-specification.json` — the numbers: pgvector, column `vector(1536)`, model `text-embedding-3-small` (explicitly confirmed by the team, not guessed from the dimension count), HNSW cosine index, operator `<=>`.
3. `knowledge-functions.sql` — the existing search function verbatim: `search_knowledge_chunks(business_id, query_embedding vector(1536), match_count=5, min_similarity=0)` returns chunk_id/document_id/chunk_index/content/similarity. Tenant filter + ready-documents-only are inside the SQL; wrong-dimension query vectors are rejected by PostgreSQL.
Note: sample data has NULL embeddings on purpose — real vectors come from the embedding worker at runtime.
