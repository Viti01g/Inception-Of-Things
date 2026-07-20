# Bonus: GitLab local para Argo CD (P3)

Este directorio contiene scripts y configuraciones para desplegar una instancia
local de GitLab en el clúster creado en la parte 3 (K3d) y configurar Argo CD
para usarla como repositorio de configuración.

IMPORTANTE: El chart oficial de GitLab es pesado y necesita recursos. Ejecuta
estos scripts en una máquina con suficiente memoria y CPU (>= 4 CPU, >= 8GB RAM
recomendado). Puede tardar varios minutos.

Pasos rápidos (si tu entorno permite instalar Helm/GitLab):

1. Desde la máquina con `k3d` y `kubectl` funcionando, y si quieres intentar
   GitLab via Helm, ejecutar:

```bash
cd bonus
./scripts/install_gitlab.sh
```

Fallback (recomendado en entornos restringidos / aulas): desplegar una instancia
ligera de Gitea (no requiere instalar nada en el host, solo `kubectl`):

```bash
cd bonus
./scripts/install_gitea.sh
```

2. Accede a Gitea en `http://localhost:30080` (o la IP/NodePort de tu VM). Crea
   un usuario y un repositorio público. Sube la carpeta `p3/confs` a ese repo.

3. Aplica la `Application` de Argo CD que apunta a Gitea (edita `confs/argocd-application-gitea.yaml` para poner la URL real del repo):

```bash
kubectl apply -f confs/argocd-application-gitea.yaml -n argocd
```

Notas:
- GitLab es la opción pedida en el subject, pero suele ser pesado y requiere Helm
  y recursos. En aulas restringidas donde no puedes instalar paquetes en el host,
  `Gitea` es una alternativa práctica y funcional para el flujo Git → Argo CD.
- Si más adelante puedes usar Helm, el script `install_gitlab.sh` intenta
  apoyar la instalación (requiere conexión a Internet y recursos suficientes).
