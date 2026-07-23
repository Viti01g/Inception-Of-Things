# Variables
CLUSTER_NAME = iot-cluster
ARGOCD_NS = argocd
DEV_NS = dev
GITLAB_NS = gitlab

.PHONY: all setup deploy clean port-forward password status test help

all: help

help:
	@echo 
	@echo "  make setup        - Ejecuta el script de instalación (setup.sh) para crear el clúster, GitLab y Argo CD"
	@echo "  make deploy       - Alterna la versión de la app v1 <-> v2 y sube los cambios a GitLab local (deploy.sh)"
	@echo "  make port-forward - Levanta el túnel para acceder a Argo CD en https://localhost:8081"
	@echo "  make password     - Muestra las credenciales de Argo CD y GitLab local"
	@echo "  make status       - Muestra el estado de todos los recursos en 'dev', 'argocd' y 'gitlab'"
	@echo "  make test         - Realiza un curl a http://localhost:8888/ para comprobar la versión de la app"
	@echo "  make clean        - Elimina el clúster de K3d y limpia los recursos"

setup:
	@chmod +x scripts/setup.sh
	./scripts/setup.sh

deploy:
	@chmod +x scripts/deploy.sh
	./scripts/deploy.sh $(VERSION)

port-forward:
	@echo "Iniciando reenvío de puertos para Argo CD..."
	@echo "Abre https://localhost:8081 en tu navegador."
	kubectl port-forward svc/argocd-server -n $(ARGOCD_NS) 8081:443 --address 0.0.0.0

password:
	@echo "=== Credenciales de Argo CD ==="
	@echo "Usuario: admin"
	@echo -n "Contraseña: "
	@kubectl -n $(ARGOCD_NS) get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" 2>/dev/null | base64 -d || echo "Secreto no encontrado."
	@echo ""
	@echo ""
	@echo "=== Credenciales de GitLab ==="
	@echo "URL: http://gitlab.local:8888"
	@echo "Usuario: root"
	@echo "Contraseña: Password123!"
	@echo ""

status:
	@echo "=== Recursos en namespace: $(DEV_NS) ==="
	kubectl get all,ingress -n $(DEV_NS)
	@echo ""
	@echo "=== Recursos en namespace: $(ARGOCD_NS) ==="
	kubectl get pods -n $(ARGOCD_NS)
	@echo ""
	@echo "=== Recursos en namespace: $(GITLAB_NS) ==="
	kubectl get all,ingress -n $(GITLAB_NS)

test:
	@curl -s -H "Host: localhost" http://localhost:8888/ || echo "Error: La aplicación no responde. ¿Se ha sincronizado Argo CD y creado el Ingress?"
	@echo ""

clean:
	@echo "Eliminando clúster k3d: $(CLUSTER_NAME)..."
	k3d cluster delete $(CLUSTER_NAME)
