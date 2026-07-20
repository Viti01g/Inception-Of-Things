#!/bin/bash
# setup_server.sh — Installs K3s in server (controller) mode

set -e

echo "=== Installing K3s Server ==="

# Asegurar curl instalado
apt-get update && apt-get install -y curl

# Detectar interfaz de red asociada a la IP 192.168.56.x (funciona en Windows, Linux y macOS)
IFACE=$(ip -o addr show | grep '192.168.56.' | awk '{print $2}' | head -n 1)
IFACE=${IFACE:-eth1}

export INSTALL_K3S_EXEC="server"
export K3S_TOKEN="token-secreto-vruiz"

curl -sfL https://get.k3s.io | sh -s - server \
  --node-ip 192.168.56.110 \
  --flannel-iface "$IFACE" \
  --write-kubeconfig-mode 644

echo "=== K3s Server installed successfully ==="
echo "Waiting for K3s to be ready..."
sleep 10

# Verify the node is up
k3s kubectl get nodes
echo "=== Server setup complete ==="
