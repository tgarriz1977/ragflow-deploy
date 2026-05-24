# RAGFlow Deploy — Contexto para el modelo

## Proyecto

Deploy fresco de RAGFlow v0.25.5 en cluster RKE2 de ARBA usando el Helm chart oficial.
Repositorio independiente para no contaminar la instalación actual (v0.20.4).

## Cluster

| Dato | Valor |
|---|---|
| Tipo | RKE2 v1.31.8 |
| API | `https://10.16.21.80:6443` |
| Kubeconfig | via VM `10.16.21.11` |
| Ingress class | `nginx` |
| LB externo | Maneja SSL, Ingress recibe HTTP |

## Stack

- RAGFlow v0.25.5 (infiniflow/ragflow)
- ElasticSearch 8.11.3 (doc engine)
- MySQL 8.0.39 (metadatos)
- MinIO (S3 storage)
- Redis/Valkey 8 (cache)

## Estructura del repo

```
ragflow-new/
├── AGENTS.md
├── README.md
├── deploy.sh / undeploy.sh
├── .helmignore
├── Chart.yaml            # Helm chart oficial v0.1.1
├── values.yaml           # Customizado para ARBA
└── templates/            # Templates oficiales de RAGFlow
```

## Comandos principales

```bash
# Deploy
cd ~/labs/ragflow-new && ./deploy.sh

# Con Ingress
helm upgrade --install ragflow . --namespace ragflow --set ingress.enabled=true

# Undeploy
./undeploy.sh
```

## Notas importantes

- Usa ElasticSearch (no Infinity, no OpenSearch)
- Ingress deshabilitado por defecto — habilitar con `--set ingress.enabled=true`
- Sin TLS en el Ingress (LB externo maneja SSL)
- Host DNS: `ragflow.test.arba.gov.ar`
- LLM y embeddings se configuran desde la WebUI post-deploy
- Es independiente de la instalación actual (namespace distinto o mismo, a elección)
