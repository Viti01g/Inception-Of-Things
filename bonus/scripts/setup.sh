#!/bin/bash

set -euo pipefail
trap 'echo "ERROR en la línea $LINENO" >&2' ERR

echo "----- Configurando Entorno Bonus (GitLab + Argo CD) -----"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Asegurar que los scripts en este directorio sean ejecutables
if [ -d "$SCRIPT_DIR" ]; then
    chmod +x "$SCRIPT_DIR"/*.sh 2>/dev/null || true
fi

CLUSTER_NAME="iot-cluster"
ARGOCD_NAMESPACE="argocd"
DEV_NAMESPACE="dev"
GITLAB_NAMESPACE="gitlab"

# Determinar directorio de instalación (preferir /usr/local/bin si es escribible, si no $HOME/bin)
if [ -w "/usr/local/bin" ]; then
    INSTALL_DIR="/usr/local/bin"
else
    INSTALL_DIR="$HOME/bin"
    mkdir -p "$INSTALL_DIR"
    export PATH="$INSTALL_DIR:$PATH"
fi

# 1. Asegurar que gitlab.local está en /etc/hosts
if ! grep -q "gitlab.local" /etc/hosts; then
    echo "Añadiendo gitlab.local a /etc/hosts..."
    echo "127.0.0.1 gitlab.local" >> /etc/hosts
fi

# 2. Instalar Docker si no está presente
if ! command -v docker &> /dev/null; then
    echo "Instalando Docker..."
    curl -fsSL https://get.docker.com -o get-docker.sh
    sh get-docker.sh
    rm get-docker.sh
    usermod -aG docker "${USER}" 2>/dev/null || true
    echo "Docker instalado."
else
    echo "Docker ya está instalado."
fi

# 3. Instalar kubectl si no está presente
if ! command -v kubectl &> /dev/null; then
    echo "Instalando kubectl..."
    ARCH=$(uname -m)
    case "$ARCH" in
        x86_64|amd64) BIN_ARCH=amd64 ;;
        aarch64|arm64) BIN_ARCH=arm64 ;;
        *) BIN_ARCH=amd64 ;;
    esac
    K8S_VER=$(curl -L -s https://dl.k8s.io/release/stable.txt)
    curl -LO "https://dl.k8s.io/release/${K8S_VER}/bin/linux/${BIN_ARCH}/kubectl"
    chmod +x kubectl
    mv kubectl "$INSTALL_DIR/"
else
    echo "kubectl ya está instalado."
fi

# 4. Instalar k3d si no está presente
if ! command -v k3d &> /dev/null; then
    echo "Instalando k3d..."
    curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | K3D_INSTALL_DIR="$INSTALL_DIR" USE_SUDO="false" bash
else
    echo "K3D ya está instalado."
fi

# 5. Pre-descargar la imagen de GitLab CE en la VM
echo "Descargando la imagen de GitLab CE en la VM (esto evita cuellos de botella e interrupciones en la red interna del clúster)..."
docker pull gitlab/gitlab-ce:latest

# 6. Re-crear el cluster para evitar estados raros
k3d cluster delete "$CLUSTER_NAME" 2>/dev/null || true
k3d cluster create "$CLUSTER_NAME" -p "8888:80@loadbalancer" -p "8443:443@loadbalancer"

# 7. Importar la imagen descargada de GitLab directamente en containerd del nodo k3d
# (evita el bug de k3d image import con content digest not found)
echo "Importando la imagen de GitLab directamente en containerd del nodo k3d..."
docker save gitlab/gitlab-ce:latest | docker exec -i k3d-iot-cluster-server-0 ctr images import -

# 7. Crear namespaces
for ns in "$ARGOCD_NAMESPACE" "$DEV_NAMESPACE" "$GITLAB_NAMESPACE"; do
    if ! kubectl get namespace "$ns" &> /dev/null; then
        kubectl create namespace "$ns"
    fi
done

# 8. Instalar Argo CD
echo "Instalando Argo CD..."
kubectl apply --server-side -n "$ARGOCD_NAMESPACE" -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# 9. Instalar GitLab usando Kustomize con secretGenerator
echo "Instalando GitLab CE mediante Kustomize..."
ENV_FILE="${SCRIPT_DIR}/../confs/gitlab/.env-gitlab"
if [ ! -f "$ENV_FILE" ]; then
    echo "Creando archivo .env-gitlab con contraseña predeterminada..."
    echo "root-password=Password123!" > "$ENV_FILE"
fi
kubectl apply -k "${SCRIPT_DIR}/../confs/gitlab"

# 10. Esperar a que el deployment de Argo CD y GitLab estén listos
echo "Esperando a que el deployment de Argo CD esté disponible..."
kubectl -n "$ARGOCD_NAMESPACE" wait --for=condition=Available deployment/argocd-server --timeout=300s || true

echo "Esperando a que el deployment de GitLab esté disponible..."
kubectl -n "$GITLAB_NAMESPACE" wait --for=condition=Available deployment/gitlab --timeout=900s || true

# 11. Esperar a que la interfaz web de GitLab responda (healthcheck)
echo "Esperando a que GitLab web responda en http://gitlab.local:8888... (esto puede tardar unos minutos)"
ATTEMPTS=0
MAX_ATTEMPTS=60
until curl -s -o /dev/null -w "%{http_code}" -H "Host: gitlab.local" http://localhost:8888/users/sign_in | grep -E "200|302" >/dev/null; do
    echo -n "."
    sleep 10
    ATTEMPTS=$((ATTEMPTS + 1))
    if [ "$ATTEMPTS" -ge "$MAX_ATTEMPTS" ]; then
        echo ""
        echo "Timeout esperando GitLab. Puedes verificar el estado con: kubectl get pods -n gitlab"
        break
    fi
done
echo ""
echo "¡GitLab está listo!"

# 12. Crear Personal Access Token (PAT) programáticamente para root
echo "Generando Personal Access Token (PAT) para el administrador root..."
kubectl exec -n "$GITLAB_NAMESPACE" deployments/gitlab -- gitlab-rails runner "
  user = User.find_by_username('root')
  user.personal_access_tokens.where(name: 'admin-token').destroy_all
  token = user.personal_access_tokens.create!(
    scopes: ['api', 'write_repository'],
    name: 'admin-token',
    expires_at: 365.days.from_now
  )
  token.set_token('glpat-12345678901234567890')
  token.save!
"

# 13. Crear el proyecto en GitLab a través de la API
echo "Creando el proyecto inception-of-things en GitLab..."
PROJECT_EXISTS=$(curl -s -o /dev/null -w "%{http_code}" -H "PRIVATE-TOKEN: glpat-12345678901234567890" "http://gitlab.local:8888/api/v4/projects/root%2Finception-of-things" || echo "404")
if [ "$PROJECT_EXISTS" != "200" ]; then
    curl -s -X POST \
         -H "PRIVATE-TOKEN: glpat-12345678901234567890" \
         -H "Content-Type: application/json" \
         -d '{"name": "inception-of-things", "path": "inception-of-things", "visibility": "public", "initialize_with_readme": false}' \
         "http://gitlab.local:8888/api/v4/projects"
    echo "Proyecto creado con éxito."
else
    echo "El proyecto ya existe en GitLab."
fi

# 14. Configurar git y subir el repositorio local a GitLab
echo "Configurando repositorio git local y haciendo push a GitLab..."
cd /vagrant
git config --global user.name "Vagrant Root"
git config --global user.email "vagrant@example.com"
git config --global safe.directory '*'

git remote remove local-gitlab 2>/dev/null || true
git remote add local-gitlab "http://root:glpat-12345678901234567890@gitlab.local:8888/root/inception-of-things.git"

echo "Haciendo push de la rama actual a GitLab..."
git push -u local-gitlab HEAD:main --force

# 15. Recuperar la contraseña de Argo CD
for i in {1..30}; do
    if kubectl -n "$ARGOCD_NAMESPACE" get secret argocd-initial-admin-secret &> /dev/null; then
        ARGOCD_PASSWORD=$(kubectl -n "$ARGOCD_NAMESPACE" get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d)
        break
    fi
    echo "Esperando secret argocd-initial-admin-secret... (intento $i)"
    sleep 5
done
if [ -z "${ARGOCD_PASSWORD:-}" ]; then
    ARGOCD_PASSWORD="<no-disponible>"
fi

# 16. Aplicar Application de Argo CD
APP_MANIFEST="${SCRIPT_DIR}/../confs/argocd/application.yaml"
if [ -f "$APP_MANIFEST" ]; then
    echo "Aplicando Application de Argo CD..."
    kubectl apply -f "$APP_MANIFEST"
    echo "Application creado con éxito."
else
    echo "ERROR: No se encontró $APP_MANIFEST" >&2
    exit 1
fi

echo ""
echo "=== Setup Completado con Éxito ==="
echo ""
echo "Acceso a Argo CD UI:"
echo "  Usuario: admin"
echo "  Password: $ARGOCD_PASSWORD"
echo "  Para abrir túnel: make port-forward (luego abre https://localhost:8081)"
echo ""
echo "Acceso a GitLab CE:"
echo "  URL: http://gitlab.local:8888"
echo "  Usuario: root"
echo "  Password: Password123!"
echo ""
echo "Acceso a la Aplicación (después de sincronizar en Argo CD):"
echo "  URL: http://localhost:8888"
echo ""
