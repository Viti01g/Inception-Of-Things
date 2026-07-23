# Parte Bonus: GitLab + Argo CD en Kubernetes (GitOps Local)

Esta guía explica **qué hace** y **cómo usar** la parte bonus del proyecto *Inception-of-Things*, la cual integra una instancia de **GitLab Community Edition (CE)** completamente local dentro del clúster de K3d, conectada con **Argo CD** para realizar todo el flujo de GitOps de forma autónoma y sin dependencias externas.

---

## 🚀 Requisitos y Configuración de Recursos
> [!IMPORTANT]
> **Recursos de Hardware**
> Debido a que GitLab y Argo CD se ejecutan simultáneamente en el clúster local, la máquina virtual de Vagrant ha sido configurada con **4096 MB (4GB) de RAM** y **2 vCPUs**. Asegúrate de disponer de estos recursos en tu host antes de ejecutar `vagrant up`.

---

## 💻 Flujo de Trabajo y Comandos del Makefile

### 1. Levantar y Configurar el Entorno
Ejecuta el aprovisionamiento de Vagrant o ejecuta el setup directamente en la máquina virtual:

```bash
make setup
```
* **¿Qué hace?**:
  1. Crea el clúster de K3d (`iot-cluster`) con puertos expuestos para la aplicación y GitLab.
  2. Crea los namespaces `argocd`, `dev` (para la app) y `gitlab` (para GitLab).
  3. Instala Argo CD oficial en su namespace.
  4. Despliega GitLab CE mediante un manifiesto Kubernetes optimizado (gitlab.yaml) con configuraciones de memoria reducidas (Puma en Single Mode y monitorización desactivada).
  5. Realiza un Healthcheck esperando a que GitLab esté 100% disponible.
  6. Genera un Personal Access Token (PAT) programático para el administrador `root`.
  7. Crea el repositorio `inception-of-things` a través de la API REST de GitLab.
  8. Añade el remoto `local-gitlab` a tu repositorio local en la VM y empuja las ramas.
  9. Despliega la aplicación de Argo CD apuntando al repositorio local de GitLab.

* **Resultado**: Al finalizar, imprimirá las credenciales de acceso de Argo CD y GitLab.

---

### 2. Recuperación de Credenciales
Si necesitas recordar las credenciales de acceso de las interfaces:

```bash
make password
```
* **¿Qué hace?**: Imprime las credenciales por defecto de administrador tanto para Argo CD como para el GitLab local.

---

### 3. Acceso a la Interfaz de Argo CD
Para abrir el panel de control gráfico de Argo CD:

```bash
make port-forward
```
* **¿Qué hace?**: Levanta un reenvío de puertos a la interfaz web de Argo CD.
* **Acceso**: Abre en tu navegador `https://localhost:8081` (inicia sesión con `admin` y la contraseña recuperada).

---

### 4. Consultar el Estado del Clúster
Verifica si todos los servicios y Pods están en ejecución:

```bash
make status
```
* **¿Qué hace?**: Muestra de forma detallada todos los Pods, Ingress y Services en los namespaces `dev`, `argocd` y `gitlab`.

---

### 5. Probar la Aplicación
Verifica qué versión de la aplicación responde en este momento:

```bash
make test
```
* **¿Qué hace?**: Envía un `curl` al puerto expuesto `8888` e imprime la versión activa de la app (`v1` o `v2`).

---

### 6. Demostración de GitOps (Cambio de Versión Local)
Durante la evaluación, demuestra la sincronización automática a través de GitLab:

```bash
make deploy
```
* **¿Qué hace?**:
  1. Alterna el tag de la imagen de la aplicación (`v1` <-> `v2`) en `bonus/confs/deployment.yaml`.
  2. Realiza un `git commit` de forma automática.
  3. Empuja los cambios al remoto `local-gitlab` (nuestro GitLab local dentro del clúster).
  4. Argo CD detectará los cambios aplicados en GitLab a través del DNS interno y los sincronizará de inmediato.

---

### 7. Limpieza Total
Elimina el clúster y libera los recursos del sistema:

```bash
make clean
```
* **¿Qué hace?**: Borra completamente el clúster de K3d y todos sus volúmenes de almacenamiento asociados.

---

## 🌐 Direcciones y Credenciales de Acceso

* **GitLab CE Web UI**: `http://gitlab.local:8888`
  * **Usuario**: `root`
  * **Contraseña**: `Password123!`
* **Argo CD Web UI**: `https://localhost:8081` (requiere `make port-forward` activo)
  * **Usuario**: `admin`
  * **Contraseña**: (Obtenida con `make password`)
* **Aplicación en Producción**: `http://localhost:8888` (o `http://127.0.0.1:8888`)
