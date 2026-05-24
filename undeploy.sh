#!/bin/bash
set -euo pipefail

NAMESPACE="${1:-ragflow}"
RELEASE="ragflow"

echo "=== Eliminando RAGFlow del namespace: $NAMESPACE ==="

helm uninstall "$RELEASE" --namespace "$NAMESPACE" 2>/dev/null || echo "Helm release not found"

echo ""
echo "Para eliminar los PVCs (opcional):"
echo "  kubectl delete pvc -n $NAMESPACE --all"

echo "=== Undeploy completado ==="
