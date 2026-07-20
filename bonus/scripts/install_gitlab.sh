#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CONFS_DIR="$ROOT_DIR/confs"

echo "Instalando GitLab en el clúster (namespace: gitlab) via Helm..."

command -v kubectl >/dev/null 2>&1 || { echo "kubectl no encontrado"; exit 1; }

# Intentar instalar helm localmente si no existe
if ! command -v helm >/dev/null 2>&1; then
  echo "helm no encontrado. Descargando helm localmente en ~/.local/bin..."
  mkdir -p "$HOME/.local/bin"
  export PATH="$HOME/.local/bin:$PATH"
  HELM_TMP=$(mktemp -d)
  pushd "$HELM_TMP" >/dev/null
  HELM_VER="v3.13.4"
  curl -sSL "https://get.helm.sh/helm-${HELM_VER}-linux-amd64.tar.gz" -o helm.tgz
  tar xzf helm.tgz
  mv linux-amd64/helm "$HOME/.local/bin/helm"
  chmod +x "$HOME/.local/bin/helm"
  popd >/dev/null
  rm -rf "$HELM_TMP"
  echo "helm instalado en ~/.local/bin/helm"
fi

kubectl create ns gitlab --dry-run=client -o yaml | kubectl apply -f -

echo "Añadiendo repositorio de Helm de GitLab y actualizando..."
helm repo add gitlab https://charts.gitlab.io || true
helm repo update

VALUES_FILE="$CONFS_DIR/gitlab-values.yaml"

echo "Desplegando release 'gitlab' en namespace gitlab (puede tardar mucho)..."
helm upgrade --install gitlab gitlab/gitlab -n gitlab -f "$VALUES_FILE" --wait --timeout 30m || {
  echo "Helm install falló. Revisa 'kubectl -n gitlab get pods' y los logs.";
  exit 1;
}

echo "Instalación solicitada. Listando pods (puede seguir inicializándose):"
kubectl -n gitlab get pods -o wide

echo "Para obtener credenciales iniciales usa:"
echo "  kubectl -n gitlab get secret gitlab-gitlab-initial-root-password -ojsonpath='{.data.password}' | base64 --decode"

echo "Web UI (si se expuso por NodePort):"
kubectl -n gitlab get svc | sed -n '1,200p'

echo "Si quieres crear un proyecto automáticamente, añade pasos aquí para usar la API de GitLab una vez la instancia esté lista."
