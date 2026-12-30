# Architecture

This page describes the system as captured in the exported n8n workflows
(`workflows/`) and the project brief. Anything not verifiable from those sources
is marked `TODO(author)`.

## System architecture

```mermaid
flowchart LR
    User([User / Browser]) --> N8N

    subgraph Docker["Docker Compose stack"]
        N8N["n8n<br/>(chat + ingestion workflows)"]
        OLLAMA["Ollama (CPU)<br/>chat: granite4:1b<br/>embeddings: nomic-embed-text:latest"]
        PG["PostgreSQL + pgvector<br/>chat memory + vector table n8n_vectors<br/>(created automatically by n8n)"]
        MINIO["MinIO (S3-compatible)<br/>source documents bucket"]
    end

    N8N -->|"Ollama Chat Model / Embeddings Ollama"| OLLAMA
    N8N -->|"Postgres Chat Memory / PGVector Store"| PG
    N8N -->|"S3 Search / Download"| MINIO
```

Notes:

- Both workflows run inside n8n and share the same embedding model
  (`nomic-embed-text:latest`) and vector table (`n8n_vectors`).
- Services are exposed only on `localhost`; no external network exposure.
- Credentials are supplied via `.env` (see `.env.example`); placeholders only in the repo.
- The pgvector table and Postgres Chat Memory table are created automatically by
  n8n once the Postgres credential is connected.
- Ports, volumes, healthchecks, and resource limits are not yet defined; they
  belong to Phase 2 (`docs/03-infrastructure.md`).
- `TODO(author):` confirm whether MinIO is accessed through the n8n S3 node with
  a custom endpoint (the node type is `n8n-nodes-base.s3`), and document the
  configuration pattern without keys.

## Ingestion flow

Source: `workflows/bucket-to-pgvector-ingestion.json`.

```mermaid
flowchart TD
    Trigger["When clicking ‘Execute workflow’<br/>(Manual Trigger)"] --> Search["Search a bucket<br/>(S3, bucket: your-bucket)"]
    Search --> Loop["Loop Over Items<br/>(Split In Batches, reset: false)"]
    Loop --> Download["Download a file<br/>(S3, fileKey: {{$json.Key}})"]
    Download --> PGVector["Postgres PGVector<br/>(mode: insert, table: n8n_vectors)"]
    PGVector --> Cooldown["Hardware Cooldown<br/>(Wait, 4 minutes)"]
    Cooldown --> Loop

    Embeddings["Embeddings Ollama<br/>(nomic-embed-text:latest)"] -.->|ai_embedding| PGVector
    Loader["Default Data Loader<br/>(dataType: binary)"] -.->|ai_document| PGVector
```

> **Known issue in the exported JSON:** connection entries reference
> `Postgres PGVector Store`, `Postgres PGVector Store1`, and `Default Data Loader1`,
> which do not match the node names `Postgres PGVector` and `Default Data Loader`.
> The flow above shows the intended path as described in the brief; verify and fix
> the connection names in Phase 3. `TODO(author)`.

## Query flow

Source: `workflows/chatbot-with-persistence.json`.

```mermaid
sequenceDiagram
    actor User
    participant Trigger as When chat message received
    participant Cooldown as Hardware Cooldown (1 min)
    participant Agent as AI Agent
    participant Memory as Postgres Chat Memory
    participant Model as Ollama Chat Model (granite4:1b)
    participant Tool as Postgres PGVector Store (retrieve-as-tool)
    participant Emb as Embeddings Ollama (nomic-embed-text:latest)
    participant PG as PostgreSQL (n8n_vectors)

    User->>Trigger: chat message
    Trigger->>Cooldown: wait 1 minute
    Cooldown->>Agent: trigger
    Agent->>Memory: load session history
    Agent->>Model: prompt (+ history, tools)
    opt Agent calls the retrieval tool
        Agent->>Tool: natural language search query
        Tool->>Emb: embed query
        Emb-->>Tool: query vector
        Tool->>PG: similarity search on n8n_vectors
        PG-->>Tool: matching documents
        Tool-->>Agent: retrieved context
    end
    Model-->>Agent: answer
    Agent->>Memory: save conversation
    Agent-->>User: response
```

## Data model

Source: table name `n8n_vectors` is taken from the workflow JSON. Per the author,
both the pgvector table and the Postgres Chat Memory table are created
automatically by n8n once the Postgres credential is connected.

```mermaid
erDiagram
    N8N_VECTORS {
        TODO_AUTHOR columns "Created automatically by n8n; exact schema not captured in workflow JSON"
    }
    POSTGRES_CHAT_MEMORY {
        TODO_AUTHOR columns "Created automatically by n8n; exact table name and schema not captured in workflow JSON"
    }
```

- `n8n_vectors` is the pgvector table used for both insertion and retrieval.
- The embedding dimension is expected to be 768 per the project brief; the vector
  table is managed by n8n. `TODO(author):` confirm the created vector dimension.
- The Postgres Chat Memory node uses default parameters in the exported workflow;
  n8n creates its table automatically. `TODO(author):` session key strategy and
  context window length.
