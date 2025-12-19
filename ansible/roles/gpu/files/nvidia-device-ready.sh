#!/usr/bin/env bash
set -euo pipefail

# Wait for /dev/nvidia0 to appear (timeout 60s)
echo "Waiting for /dev/nvidia0 to appear..."
for i in $(seq 1 60); do
  if [ -e /dev/nvidia0 ]; then
    echo "nvidia device found at /dev/nvidia0"
    break
  fi
  sleep 1
done

if [ ! -e /dev/nvidia0 ]; then
  echo "ERROR: /dev/nvidia0 not found after 60s" >&2
  exit 1
fi

# Restart container runtime
echo "Restarting container runtime..."
if systemctl is-enabled --quiet containerd 2>/dev/null; then
  systemctl restart containerd
  echo "containerd restarted"
elif systemctl is-enabled --quiet docker 2>/dev/null; then
  systemctl restart docker
  echo "docker restarted"
else
  echo "WARNING: no container runtime service found" >&2
fi

# Refresh device plugin if kubectl is available
if command -v kubectl >/dev/null 2>&1; then
  export KUBECONFIG="${KUBECONFIG:-/etc/rancher/k3s/k3s.yaml}"
  echo "Refreshing device-plugin pods..."
  kubectl delete pod -n kube-system -l name=nvidia-device-plugin-ds --ignore-not-found=true || true
  echo "device-plugin refresh complete"
fi

echo "nvidia-device-ready script completed successfully"
