# Workflow: Bucket-to-PGVector ingestion

Source of truth: [`workflows/bucket-to-pgvector-ingestion.json`](../../workflows/bucket-to-pgvector-ingestion.json)
and the project brief.

## Flow

```mermaid
flowchart TD
    Trigger["When clicking ‘Execute workflow’<br/>(Manual Trigger, v1)"] --> Search["Search a bucket<br/>(S3, bucket: your-bucket, returnAll: true)"]
    Search --> Loop["Loop Over Items<br/>(Split In Batches, v3, reset: false)"]
    Loop --> Download["Download a file<br/>(S3, fileKey: {{$json.Key}})"]
    Download --> PGVector["Postgres PGVector<br/>(mode: insert, table: n8n_vectors)"]
    PGVector --> Cooldown["Hardware Cooldown<br/>(Wait, 4 minutes)"]
    Cooldown --> Loop

    Emb["Embeddings Ollama<br/>(nomic-embed-text:latest)"] -.->|ai_embedding| PGVector
    Loader["Default Data Loader<br/>(dataType: binary)"] -.->|ai_document| PGVector
```

## Nodes

| Node | Type | Version | Settings captured in JSON |
|---|---|---|---|
| When clicking ‘Execute workflow’ | `n8n-nodes-base.manualTrigger` | 1 | — |
| Search a bucket | `n8n-nodes-base.s3` | 1 | `resource: bucket`, `operation: search`, `bucketName: your-bucket` (placeholder), `returnAll: true`, `additionalFields: {}` |
| Loop Over Items | `n8n-nodes-base.splitInBatches` | 3 | `options.reset: false` |
| Download a file | `n8n-nodes-base.s3` | 1 | `bucketName: your-bucket` (placeholder), `fileKey: ={{$json["Key"]}}` |
| Postgres PGVector | `@n8n/n8n-nodes-langchain.vectorStorePGVector` | 1.3 | `mode: insert`, `tableName: n8n_vectors`, `options: {}` |
| Default Data Loader | `@n8n/n8n-nodes-langchain.documentDefaultDataLoader` | 1.1 | `dataType: binary`, `options: {}` |
| Embeddings Ollama | `@n8n/n8n-nodes-langchain.embeddingsOllama` | 1 | `model: nomic-embed-text:latest` |
| Hardware Cooldown | `n8n-nodes-base.wait` | 1.1 | waits **4 minutes** |

Workflow settings: `executionOrder: v1`, `availableInMCP: false`, active: `false`.

## Known issue: connection names

The exported JSON contains connection entries whose keys and targets do not match
the actual node names:

- `Download a file` → `Postgres PGVector Store` (actual node name: `Postgres PGVector`)
- `Postgres PGVector Store1` → `Hardware Cooldown` (no node named this)
- `Default Data Loader1` → `Postgres PGVector Store` (actual node name: `Default Data Loader`)

This was preserved as exported rather than guessed. `TODO(author):` verify and fix
the connections in n8n (or re-export) before relying on the workflow in Phase 3.

## Sanitization applied

The exported JSON was sanitized before committing. Removed:

- `credentials` blocks on Search a bucket, Download a file, Postgres PGVector, and
  Embeddings Ollama (S3, Postgres, and Ollama credential IDs and names).
- Workflow `id`, `versionId`, `webhookId` values, and `meta.instanceId`.
- The author's real bucket name in the `Download a file` node was replaced with the
  placeholder `your-bucket` (the search node already used `your-bucket`).

After importing, create your own credentials in n8n:

- **S3** credential for the MinIO bucket (Search a bucket, Download a file)
- **Postgres** credential for Postgres PGVector
- **Ollama** credential for Embeddings Ollama

Infrastructure credentials (n8n, Postgres, MinIO) are configured via `.env`;
see `.env.example` for placeholders. Per the author, n8n automatically creates the
pgvector table (`n8n_vectors`) once the Postgres credential is connected.

`TODO(author):` add exact credential setup steps and confirm the MinIO endpoint
override pattern (without keys) in Phase 3.

## Unknowns

- `TODO(author):` chunk size, overlap, and splitter configuration (Default Data Loader
  has `options: {}`, i.e. defaults).
- `TODO(author):` which file types were ingested and which are untested.
- `TODO(author):` ingestion idempotency (what happens if the workflow runs twice).
- `TODO(author):` why the cooldown is 4 minutes and any measured evidence.
- `TODO(author):` confirm the bucket name placeholder and sample-document seeding plan.
