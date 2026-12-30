# Workflow: Chatbot with persistence

Source of truth: [`workflows/chatbot-with-persistence.json`](../../workflows/chatbot-with-persistence.json)
and [`docs/assets/chatbot-workflow.png`](../assets/chatbot-workflow.png).

## Flow

```mermaid
flowchart TD
    Chat["When chat message received<br/>(Chat Trigger, v1.4)"] --> Cooldown["Hardware Cooldown<br/>(Wait, 1 minute)"]
    Cooldown --> Agent["AI Agent<br/>(Agent, v3.1)"]
    Model["Ollama Chat Model<br/>granite4:1b"] -.->|ai_languageModel| Agent
    Memory["Postgres Chat Memory<br/>(v1.3, default parameters)"] -.->|ai_memory| Agent
    Tool["Postgres PGVector Store<br/>mode: retrieve-as-tool<br/>table: n8n_vectors"] -.->|ai_tool| Agent
    Emb["Embeddings Ollama<br/>nomic-embed-text:latest"] -.->|ai_embedding| Tool
```

## Nodes

| Node | Type | Version | Settings captured in JSON |
|---|---|---|---|
| When chat message received | `@n8n/n8n-nodes-langchain.chatTrigger` | 1.4 | `options: {}` |
| Hardware Cooldown | `n8n-nodes-base.wait` | 1.1 | waits **1 minute** |
| AI Agent | `@n8n/n8n-nodes-langchain.agent` | 3.1 | system message (below) |
| Postgres Chat Memory | `@n8n/n8n-nodes-langchain.memoryPostgresChat` | 1.3 | default parameters (`parameters: {}`) |
| Postgres PGVector Store | `@n8n/n8n-nodes-langchain.vectorStorePGVector` | 1.3 | `mode: retrieve-as-tool`, `tableName: n8n_vectors`, `includeDocumentMetadata: false`, `options: {}` |
| Ollama Chat Model | `@n8n/n8n-nodes-langchain.lmChatOllama` | 1 | `model: granite4:1b`, `options: {}` |
| Embeddings Ollama | `@n8n/n8n-nodes-langchain.embeddingsOllama` | 1 | `model: nomic-embed-text:latest` |

Workflow settings: `executionOrder: v1`, `availableInMCP: false`, active: `false`.

## System message

Captured verbatim from the exported JSON:

```text
You are a helpful assistant.
Always search the knowledge base tool before answering.
If no relevant results are found, say you don’t know.
Return the resultants as concise as possible.
```

## Retrieval tool description

Captured verbatim from the exported JSON:

```text
This is a vector search tool that queries a PostgreSQL (pgvector) knowledge base.

Use this tool to find relevant documents, answers, or context when the user asks factual, technical, or knowledge-based questions.

Input should be a natural language search query describing what information is needed.

The tool returns the most semantically relevant stored documents, which should be used to ground your final answer.

If the tool returns no useful results, respond that you do not have enough information to answer accurately.
```

## Sanitization applied

The exported JSON was sanitized before committing. Removed:

- `credentials` blocks on Postgres Chat Memory, Postgres PGVector Store,
  Ollama Chat Model, and Embeddings Ollama (Postgres and Ollama credential IDs and
  credential names).
- Workflow `id`, `versionId`, `webhookId` values, and `meta.instanceId`.

After importing, create your own credentials in n8n:

- **Postgres** credential for Postgres Chat Memory and Postgres PGVector Store
- **Ollama** credential for Ollama Chat Model and Embeddings Ollama

Infrastructure credentials (n8n, Postgres, MinIO) are configured via `.env`;
see `.env.example` for placeholders.

Per the author, n8n automatically creates the pgvector table (`n8n_vectors`) and
the Postgres Chat Memory table once the Postgres credential is connected.

The workflow is exposed only on `localhost`; no external network exposure.

## Screenshot

![Chatbot workflow screenshot](../assets/chatbot-workflow.png)

> **Note:** the screenshot shows a warning icon on the Postgres PGVector Store
> node. The author waived this warning as non-blocking; n8n creates the pgvector
> table automatically once the Postgres credential is connected.

## Unknowns

- `TODO(author):` session key strategy and context window length for Postgres Chat
  Memory (node uses default parameters in the export; table is created by n8n).
- Chat model: `granite4:1b`, unquantized (per author).
- `TODO(author):` whether nomic task prefixes (`search_document:` / `search_query:`)
  are used; if not, document the retrieval-quality impact.
- Exposure: localhost only. `TODO(author):` whether any authentication is configured.
- `TODO(author):` whether retrieval is designed as an agent tool vs. always-on
  retrieval, and why.
- `TODO(author):` confirm the system message and tool description are shareable as-is.
