# RAGFlow + Open WebUI — Integración

## 1. Descripción de la integración

RAGFlow expone una API compatible con OpenAI (`/api/v1/openai/{chat_id}/chat/completions`)
que permite que cualquier cliente OpenAI-compatible lo use como provider de LLM.
Open WebUI soporta providers OpenAI-compatibles de forma nativa en su configuración
de "Conexiones Externas" (External Connections > OpenAI).

La integración propuesta consiste en **conectar Open WebUI a RAGFlow como un provider
más**, de modo que los usuarios de Open WebUI puedan chatear contra documentos alojados
en RAGFlow sin salir de la interfaz de Open WebUI.

Sin embargo, hay diferencias importantes entre cómo cada sistema maneja las **citas**
y las **preguntas siguientes (following questions)**, lo que impone limitaciones
a la integración directa.

---

## 2. Endpoints necesarios

RAGFlow ya incluye la API compatible con OpenAI. No requiere endpoints adicionales.

| Endpoint | Descripción |
|---|---|
| `POST /api/v1/openai/{chat_id}/chat/completions` | Chat con RAG sobre un `chat_id` específico |
| `POST /api/v1/api_key` | Crear API key |
| `GET /api/v1/retrieval` | Recuperar chunks (búsqueda semántica, útil para ingestion externa) |
| `GET /api/v1/dataset/list` | Listar datasets (knowledge bases) |
| `PUT /api/v1/dataset/{dataset_id}` | Actualizar dataset |
| `POST /api/v1/dataset/{dataset_id}/document` | Subir documento a un dataset |
| `GET /api/v1/dataset/{dataset_id}/document/{doc_id}/chunk` | Obtener chunks de un documento |

**URL del provider en Open WebUI:**

```
https://ragflow.test.arba.gov.ar/api/v1/openai/{chat_id}
```

Cada `chat_id` en RAGFlow representa una sesión de chat asociada a un **dataset**
específico (knowledge base). Esto significa que por cada knowledge base que se quiera
exponer en Open WebUI, se necesita un provider separado.

---

## 3. Formato request/response OpenAI

### Request (idéntico a OpenAI)

```http
POST /api/v1/openai/abc123/chat/completions
Content-Type: application/json
Authorization: Bearer <api-key>
```

```json
{
    "model": "ragflow-llm",
    "messages": [
        {"role": "system", "content": "Eres un asistente experto en documentos legales."},
        {"role": "user", "content": "¿Qué dice el artículo 5 del reglamento?"}
    ],
    "stream": true,
    "temperature": 0.1,
    "max_tokens": 2048
}
```

Notas:
- El `model` se ignora; RAGFlow usa el LLM configurado en su WebUI.
- `stream: true` funciona correctamente (SSE chunks estilo OpenAI).
- `chat_id` en la URL determina qué dataset se consulta.

### Response (OpenAI-compatible)

```json
{
    "id": "chatcmpl-xxx",
    "object": "chat.completion",
    "created": 1712345678,
    "model": "ragflow-llm",
    "choices": [{
        "index": 0,
        "message": {
            "role": "assistant",
            "content": "El artículo 5 del reglamento establece que..."
        },
        "finish_reason": "stop"
    }],
    "usage": {
        "prompt_tokens": 450,
        "completion_tokens": 120,
        "total_tokens": 570
    },
    "extra_body": {
        "citation": true,
        "citations": [
            {
                "chunk_id": "chunk_001",
                "document_id": "doc_abc",
                "document_name": "Reglamento_2024.pdf",
                "content": "Artículo 5: ...",
                "page_number": 3,
                "similarity": 0.92,
                "positions": [35, 180]
            },
            {
                "chunk_id": "chunk_042",
                "document_id": "doc_abc",
                "document_name": "Reglamento_2024.pdf",
                "content": "Modificación del Artículo 5: ...",
                "page_number": 7,
                "similarity": 0.85,
                "positions": [12, 95]
            }
        ]
    }
}
```

### Formato Stream (SSE)

Cada chunk SSE incluye metadatos de citas en el campo `extra_body`:

```text
data: {"id":"...","object":"chat.completion.chunk","choices":[{"index":0,"delta":{"content":"El artículo 5..."}}],"extra_body":{"citations":[...]}}

data: [DONE]
```

---

## 4. Citas (RAGFlow vs Open WebUI)

### Cómo maneja RAGFlow las citas

RAGFlow envía las citas en `extra_body.citations` tanto en respuestas no-stream
como en cada chunk stream. Cada cita contiene:
- `chunk_id`, `document_id`, `document_name`
- `content`: texto del chunk recuperado
- `page_number`: página de origen (si aplica)
- `similarity`: score de similitud
- `positions`: offsets dentro de la respuesta donde aplica la cita

Internamente RAGFlow usa su pipeline DeepDoc + re-ranking para garantizar citas
precisas y trazables.

### Cómo maneja Open WebUI las citas

Open WebUI **espera que las citas lleguen como elementos específicos del protocolo
OpenAI extendido**:
- Si el provider es Ollama: formato Ollama (documentos en el mensaje)
- Si el provider es OpenAI: Open WebUI parsea el `extra_body` en busca de un campo
  `citations` del provider
- Si es un pipeline MCP/Tool: Open WebUI renderiza el output de la tool

Open WebUI reconoce `extra_body.citations` en el **último chunk stream** o en la
**respuesta no-stream** y los renderiza como citas clickeables con el texto del chunk,
similar a cómo lo hace RAGFlow en su propia WebUI.

**Problema conocido:** Open WebUI no renderiza las citas de RAGFlow de forma nativa
con el mismo nivel de detalle (no reconoce `page_number`, ni los `positions` específicos).
Solo muestra el chunk content y el document name.

### Solución propuesta

Configurar en Open WebUI un **Pipeline** (Python, en el servidor de Pipelines de
Open WebUI) que:
1. Envíe el prompt a RAGFlow API
2. Capture la respuesta completa (no-stream)
3. Extraiga `extra_body.citations`
4. Devuelva el mensaje al frontend con las citas parseadas al formato que Open WebUI
   entiende nativamente (transformando a su estructura interna de `sources`)

Alternativa más simple: usar `stream: false` para obtener toda la respuesta de una vez
y confiar en que Open WebUI renderice `extra_body.citations`. Esto funciona en versiones
recientes de Open WebUI (>=0.3.0).

---

## 5. Following Questions

### RAGFlow

RAGFlow genera preguntas siguientes (following questions) y las incluye también en
`extra_body`:

```json
{
    "extra_body": {
        "citation": true,
        "following_questions": [
            "¿Cómo se aplica el artículo 5 en casos prácticos?",
            "¿Qué sanciones establece el reglamento?",
            "¿Cuál es el procedimiento para modificar el artículo 5?"
        ],
        "citations": [...]
    }
}
```

### Open WebUI

Open WebUI tiene su propio sistema de "Suggested Questions" que se genera localmente
usando el LLM configurado o se recibe del provider en el formato que Open WebUI espera.

Open WebUI **no reconoce** `extra_body.following_questions` de RAGFlow de forma nativa.
El campo `following_questions` simplemente se ignora.

### Soluciones

1. **Pipeline personalizado**: un Pipeline en Open WebUI que reciba la respuesta de
   RAGFlow, extraiga las `following_questions` y las devuelva en un formato que Open
   WebUI pueda renderizar (por ejemplo, como parte del contenido del mensaje o usando
   la API de sugerencias de Open WebUI).

2. **Inyectar en el contenido**: modificar el Pipeline para que agregue las preguntas
   siguientes al final del contenido del mensaje, p.ej.:
   ```
   ...respuesta del asistente...

   **Preguntas sugeridas:**
   - ¿Cómo se aplica el artículo 5 en casos prácticos?
   - ¿Qué sanciones establece el reglamento?
   ```

3. **Deshabilitar las following questions de RAGFlow** y dejar que Open WebUI genere
   las suyas propias usando su LLM configurado (puede ser el mismo RAGFlow, pero sin
   el contexto RAG, lo que da resultados menos precisos).

---

## 6. Desafíos

| Desafío | Descripción | Impacto |
|---|---|---|
| **Citas no nativas** | Open WebUI no renderiza `page_number`, `positions` ni el formato detallado de citas de RAGFlow | Medio — las citas se muestran pero con menos información |
| **Following questions ignoradas** | Open WebUI ignora `extra_body.following_questions` | Medio — se pierde una feature valiosa de RAGFlow |
| **Un chat_id por provider** | Cada knowledge base (dataset) necesita un provider separado en Open WebUI | Alto — mala UX, muchos providers que configurar manualmente |
| **Autenticación** | RAGFlow requiere API key por header; Open WebUI debe enviarla correctamente en cada request | Bajo — es configuración estándar |
| **Streaming y citas** | En modo stream, Open WebUI puede no ensamblar correctamente las citas del último chunk | Medio — recomendar no-stream para confiabilidad |
| **Ingesta externa** | Subir documentos desde Open WebUI no es posible directamente; requiere usar API de RAGFlow aparte | Alto — el usuario debe salir de Open WebUI para ingestar |
| **Múltiples datasets** | No hay una forma sencilla de consultar múltiples datasets en un mismo chat desde Open WebUI | Alto — cada chat_id apunta a un solo dataset |
| **Configuración de LLM** | El LLM se configura en la WebUI de RAGFlow, no en Open WebUI. El modelo en el request se ignora | Medio — puede confundir al usuario |

---

## 7. Alternativas

### Alternativa A: Uso directo de la WebUI de RAGFlow (recomendada para casos complejos)

Para equipos que necesitan **citas detalladas, following questions, y múltiples
knowledge bases**, la WebUI nativa de RAGFlow es superior. Open WebUI se usa solo
como interfaz genérica de chat, y los usuarios van a RAGFlow para consultas que
requieren RAG.

**Pros:** funcionalidad completa sin pérdida de features.
**Contras:** dos interfaces, experiencia fragmentada.

### Alternativa B: Pipeline personalizado en Open WebUI

Crear un Pipeline Python que envuelva la API de RAGFlow y normalice las respuestas
al formato que Open WebUI entiende, incluyendo citas y following questions.

```python
# Pseudocódigo del Pipeline
class RAGFlowPipeline:
    def __init__(self):
        self.url = "https://ragflow.test.arba.gov.ar"
        self.api_key = os.getenv("RAGFLOW_API_KEY")

    async def on_chat(self, body):
        chat_id = body.get("chat_id", "default")
        response = await self._call_ragflow(chat_id, body["messages"])
        citations = response.get("extra_body", {}).get("citations", [])
        questions = response.get("extra_body", {}).get("following_questions", [])
        return self._format_response(response, citations, questions)
```

**Pros:** integración más profunda, se preservan citas y following questions.
**Contras:** requiere desarrollo y mantenimiento del Pipeline.

### Alternativa C: MCP Server

Implementar un servidor MCP (Model Context Protocol) que exponga las capacidades
de RAGFlow como tools de MCP. Open WebUI puede consumir MCP servers nativamente.

Tools expuestas:
- `ragflow_query(dataset_id, query)` — consulta RAG sobre un dataset
- `ragflow_list_datasets()` — lista knowledge bases disponibles
- `ragflow_upload_document(dataset_id, file_path)` — sube documento

**Pros:** integración nativa con el ecosistema MCP de Open WebUI, ingesta externa
posible via tool.
**Contras:** requiere implementar un MCP server; las citas se renderizan como output
de tool, no como citas nativas de Open WebUI.

### Alternativa D: Proxy de normalización

Desplegar un proxy ligero (FastAPI/Express) entre Open WebUI y RAGFlow que:
1. Recibe requests de Open WebUI
2. Los traduce al formato de RAGFlow
3. Procesa la respuesta: extrae citas, following questions, y las reformatea
4. Devuelve una respuesta completamente compatible con Open WebUI

**Pros:** sin modificar ni Open WebUI ni RAGFlow; capa de abstracción centralizada.
**Contras:** un componente más en la infraestructura; latencia añadida.

### Tabla comparativa

| Alternativa | Citas | Following Questions | Múltiples datasets | Ingesta externa | Esfuerzo |
|---|---|---|---|---|---|
| **A: WebUI RAGFlow directa** | ✅ Completas | ✅ | ✅ | ✅ (nativa) | Nulo |
| **B: Pipeline Open WebUI** | ✅ Parciales | ✅ (inyectadas) | ❌ | ❌ | Medio |
| **C: MCP Server** | ⚠️ (vía tool) | ⚠️ (vía tool) | ✅ | ✅ (vía tool) | Alto |
| **D: Proxy** | ✅ Reformateadas | ✅ Reformateadas | ✅ | ✅ | Alto |

---

## Decisión recomendada

Para el entorno ARBA (RAGFlow `ragflow.test.arba.gov.ar`):

**Fase 1 — Integración rápida:** Configurar RAGFlow como provider OpenAI-compatible
en Open WebUI con `stream: false`. Las citas se mostrarán (aunque sin page_number)
y las following questions se pierden. Suficiente para POC.

**Fase 2 — Pipeline:** Desarrollar un Pipeline en Open WebUI que normalice citas y
following questions al formato que Open WebUI entiende.

**Fase 3 — MCP/Proxy:** Si se necesita consultar múltiples datasets o hacer ingesta
externa desde Open WebUI, implementar un MCP Server o proxy de normalización.
