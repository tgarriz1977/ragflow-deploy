#!/bin/bash
set -euo pipefail

NAMESPACE="${1:-ragflow}"
RELEASE="ragflow"

echo "=== Desplegando RAGFlow v0.25.5 en namespace: $NAMESPACE ==="

kubectl get namespace "$NAMESPACE" 2>/dev/null || kubectl create namespace "$NAMESPACE"

helm upgrade --install "$RELEASE" . \
  --namespace "$NAMESPACE" \
  --create-namespace \
  "$@"

echo ""
echo "=== Deploy completado ==="
echo ""
echo "Para exponer via Ingress (despues del DNS):"
echo "  helm upgrade --install $RELEASE . --namespace $NAMESPACE \\"
echo "    --set ingress.enabled=true"
echo "  Host: https://ragflow.test.arba.gov.ar"
echo ""
echo "Para obtener la password de admin:"
echo "  kubectl get secret -n $NAMESPACE ragflow-env-config -o jsonpath='{.data.MYSQL_PASSWORD}' | base64 -d"
echo ""
echo "Test rapido (port-forward):"
echo "  kubectl -n $NAMESPACE port-forward svc/$RELEASE-ragflow 80:80"
