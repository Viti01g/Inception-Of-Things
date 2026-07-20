#!/usr/bin/env bash
set -euo pipefail

echo "Desplegando Gitea en namespace 'gitlab' usando kubectl (sin necesidad de helm)."
command -v kubectl >/dev/null 2>&1 || { echo "kubectl no encontrado"; exit 1; }

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CONFS_DIR="$ROOT_DIR/confs"

kubectl create ns gitlab --dry-run=client -o yaml | kubectl apply -f -

kubectl apply -n gitlab -f "$CONFS_DIR/gitea-deployment.yaml"
kubectl apply -n gitlab -f "$CONFS_DIR/gitea-service.yaml"

echo "Gitea desplegado. Esperando pods..."
kubectl -n gitlab wait --for=condition=available --timeout=300s deployment/gitea || true

echo "Pods en gitlab:"
kubectl -n gitlab get pods -o wide

echo "Accede a la UI de Gitea en http://localhost:30080 (si estás en k3d/VM con NodePort mapeado)."
echo "Credenciales iniciales: crea un usuario vía UI."

echo "Después crea un repo en Gitea y sube la carpeta 'p3/confs' para que Argo CD pueda sincronizarla."
