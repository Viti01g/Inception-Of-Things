#!/bin/bash
# setup_agent.sh — Installs K3s in agent (worker) mode

set -e

echo "=== Installing K3s Agent ==="

# Asegurar curl instalado
apt-get update && apt-get install -y curl

# Detectar interfaz de red asociada a la IP 192.168.56.x (funciona en Windows, Linux y macOS)
IFACE=$(ip -o addr show | grep '192.168.56.' | awk '{print $2}' | head -n 1)
IFACE=${IFACE:-eth1}

export K3S_URL="https://192.168.56.110:6443"
export K3S_TOKEN="token-secreto-vruiz"

curl -sfL https://get.k3s.io | sh -s - agent \
  --node-ip 192.168.56.111 \
  --flannel-iface "$IFACE"

echo "=== K3s Agent installed successfully ==="
