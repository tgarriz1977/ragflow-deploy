# RAGFlow — Deploy desde cero en cluster ARBA

[RAGFlow](https://ragflow.io/) es un motor RAG open-source todo-en-uno con agentes, chunking inteligente (DeepDoc), múltiples fuentes de datos y WebUI.

Versión: **v0.25.5** — Helm chart oficial.

## Stack

| Componente | Imagen | Propósito |
|---|---|---|
| **ragflow** | `infiniflow/ragflow:v0.25.5` | App principal + WebUI + API |
| **ElasticSearch** | `elasticsearch:8.11.3` | Motor de búsqueda / doc engine |
| **MySQL** | `mysql:8.0.39` | Metadatos, usuarios, sesiones |
| **MinIO** | `minio:RELEASE.2023-12-20` | Almacenamiento S3 de archivos |
| **Redis** | `valkey/valkey:8` | Cache y colas |

## Deploy

```bash
cd ~/labs/ragflow-new
./deploy.sh ragflow
# o Helm directo:
helm upgrade --install ragflow . --namespace ragflow --create-namespace
```

## Acceso

### Con Ingress (recomendado)

```bash
helm upgrade --install ragflow . --namespace ragflow \
  --set ingress.enabled=true
# DNS: ragflow.test.arba.gov.ar → LB externo
```

### Port-forward (testing)

```bash
kubectl -n ragflow port-forward svc/ragflow-ragflow 80:80
# Abrir http://localhost:80
```

## Configuración

Ver `values.yaml`. Puntos clave:

- **DOC_ENGINE**: `elasticsearch` (compatible con la instalación anterior)
- **TZ**: `America/Argentina/Buenos_Aires`
- **LLM**: configurable desde la WebUI después del deploy (ARBA Qwen-Thinking)
- **Embeddings**: configurable desde la WebUI (Qwen3-Embedding)
- **Ingress**: deshabilitado por defecto, habilitar con `--set ingress.enabled=true`
- **TLS**: no configurado (el LB externo maneja SSL)

## Undeploy

```bash
./undeploy.sh ragflow
```

## Diferencia con la instalación actual

| Aspecto | Actual (v0.20.4) | Nueva (v0.25.5) |
|---|---|---|
| Versión | `v0.20.4-slim` | `v0.25.5` |
| Helm chart | Custom (desprendido) | **Oficial (v0.1.1)** |
| Doc engine | ElasticSearch | ElasticSearch |
| Timezone | UTC | Buenos Aires |
| Deploy script | Ninguno | `deploy.sh` / `undeploy.sh` |
