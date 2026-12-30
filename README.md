# Private RAG Chatbot (n8n + Ollama)

A fully local retrieval-augmented chatbot: n8n, Ollama, PostgreSQL with pgvector, and MinIO, orchestrated with Docker Compose. No data leaves your machine.

## Demo

<video src="docs/assets/n8n-chatbot-demo.mp4" controls width="100%"></video>

[Watch the chatbot demo (MP4)](docs/assets/n8n-chatbot-demo.mp4)

## What this demonstrates

- Local LLM inference on CPU-only hardware
- Retrieval-augmented generation (RAG) over documents in object storage
- Vector search with pgvector
- Workflow orchestration with n8n
- Persistent per-session chat memory in PostgreSQL
- Containerized, privacy-by-design deployment

## Architecture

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

See [docs/02-architecture.md](docs/02-architecture.md) for the full set of diagrams.

## Stack

| Layer | Component | Role |
|---|---|---|
| Orchestration | n8n | Hosts both workflows (chat + ingestion) |
| LLM runtime | Ollama (CPU compute) | Chat model + embedding model, fully local |
| Chat model | `granite4:1b` (unquantized) | Main model for the AI Agent |
| Embedding model | `nomic-embed-text:latest` | Embeds documents at ingestion and queries at chat time |
| Chat memory | PostgreSQL | Persistent conversation memory per session |
| Vector store | pgvector (in PostgreSQL) | Document embeddings for semantic search (`n8n_vectors` table) |
| Document store | MinIO (S3-compatible) | Source documents |
| Packaging | Docker / Docker Compose | Everything containerized |

> The chat model is unquantized `granite4:1b`. The embedding model is
> `nomic-embed-text:latest`, and embeddings are 768-dimensional.

## Quick start

**Prerequisites:** Docker with Docker Compose, `curl`, and the MinIO Client (`mc`)
on your `PATH` for seeding sample documents. Configure the stack on a machine
with enough RAM/disk for the unquantized `granite4:1b` model.

1. **Clone the repository.**

   ```bash
   git clone https://github.com/RakhaHafishSetiawan/private-rag-chatbot.git
   cd private-rag-chatbot
   chmod +x scripts/*.sh
   ```

2. **Create and fill `.env`.**

   ```bash
   cp .env.example .env
   ```

   - Set the four image variables (`N8N_IMAGE`, `POSTGRES_IMAGE`, `MINIO_IMAGE`,
     `OLLAMA_IMAGE`) to pinned image tags for your environment.
   - Replace every `replace-with-...` value. Generate secrets locally, e.g.
     `openssl rand -hex 32`, for `N8N_ENCRYPTION_KEY`, `POSTGRES_PASSWORD`, and
     `MINIO_ROOT_PASSWORD`.
   - `MINIO_BUCKET` is not required: the seed script and the workflow default to
     `your-bucket`. If you change it, update the bucket name in both S3 nodes in
     the ingestion workflow.

3. **Start the stack.**

   ```bash
   docker compose up -d
   ```

   All ports are bound to `127.0.0.1`: n8n `5678`, Ollama `11434`, PostgreSQL
   `5432`, MinIO API `9000`, MinIO console `9001`.

4. **Pull the local models into Ollama.**

   ```bash
   ./scripts/pull-models.sh
   ```

   Pulls `granite4:1b` (chat) and `nomic-embed-text:latest` (embeddings).

5. **Seed MinIO with the sample PDFs.**

   ```bash
   ./scripts/seed-minio.sh
   ```

   Creates the `your-bucket` bucket and uploads `sample-docs/`. Defaults:
   endpoint `http://localhost:9000`, bucket `your-bucket`, directory `sample-docs`.
   Override with `MINIO_ENDPOINT`, `MINIO_BUCKET`, or `SAMPLE_DOCS_DIR` if needed.

6. **Verify the services.**

   ```bash
   ./scripts/smoke-test.sh
   ```

7. **Import the workflows in n8n.**

   Open `http://localhost:5678` and import both files from `workflows/`:

   - `workflows/chatbot-with-persistence.json`
   - `workflows/bucket-to-pgvector-ingestion.json`

   Credentials were stripped from the exports. Create credentials inside n8n and
   attach them to the nodes:

   | Credential | Used by | Connection values |
   |---|---|---|
   | PostgreSQL | Postgres Chat Memory, Postgres PGVector Store / Postgres PGVector | Host `postgres`, port `5432`, database/user/password from `.env` |
   | Ollama | Ollama Chat Model, Embeddings Ollama | Base URL `http://ollama:11434` (inside Compose network) |
   | S3 | Search a bucket, Download a file | MinIO endpoint `http://minio:9000`, access/secret keys from `.env` |

   The Postgres tables (`n8n_vectors` and the chat memory table) are created
   automatically by n8n once the Postgres credential is connected.

8. **Run ingestion.** Open the `Document Embedder` workflow in n8n and click
   **Execute workflow**. It searches the bucket, downloads each file, embeds it
   with `nomic-embed-text:latest`, inserts into `n8n_vectors`, then waits 4 minutes
   before the next item.

   > **Known issue:** the exported ingestion JSON contains mismatched connection
   > names (`Postgres PGVector Store`, `Postgres PGVector Store1`,
   > `Default Data Loader1`). Verify/fix the connections before running ingestion;
   > see [the workflow doc](docs/04-workflows/bucket-to-pgvector-ingestion.md).

9. **Chat.** Open the `Chatbot` workflow in n8n and start a chat from the chat
   trigger UI. Ask a question about the ingested stories; the agent calls the
   PGVector retrieval tool and persists memory in Postgres. The chat interface is
   reachable only on `localhost`.

## Workflows

- [Chatbot with persistence](docs/04-workflows/chatbot-with-memory.md) — [workflows/chatbot-with-persistence.json](workflows/chatbot-with-persistence.json)
- [Bucket-to-PGVector ingestion](docs/04-workflows/bucket-to-pgvector-ingestion.md) — [workflows/bucket-to-pgvector-ingestion.json](workflows/bucket-to-pgvector-ingestion.json)

Both workflow JSON files have had credentials and instance-specific identifiers
stripped; see the workflow docs for the credentials you need to create after import.

### Chatbot workflow

![Chatbot workflow](docs/assets/chatbot-workflow.png)

## Security and exposure

- Services are exposed only on `localhost` (no external network exposure).
- Credentials are configured through `.env` (see `.env.example`); this repository
  contains placeholders only.
- The pgvector table (`n8n_vectors`) and Postgres Chat Memory table are created
  automatically by n8n once the Postgres credential is connected.

## Hardware and measured performance

Hardware used:

| Component | Spec |
|---|---|
| Machine | Lenovo ThinkCentre M910q |
| CPU | Intel Core i5, 7th generation, 4 cores |
| RAM | 32 GB DDR4 |
| Storage | 512 GB NVMe SSD |

## Limitations

- The hardware used had no dedicated GPU; all inference ran on CPU only.

## Author

**Rakha Hafish Setiawan** — Senior Data Engineer and Research Support
