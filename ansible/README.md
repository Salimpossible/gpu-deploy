# Homelab K3s + GPU Automation

Complete automation to set up a single-node k3s cluster with GPU support from scratch.

## What this does

1. **Installs k3s** (control-plane + worker on same machine)
2. **Installs NVIDIA drivers** (via ubuntu-drivers)
3. **Configures container runtime** for GPU support
4. **Deploys systemd helper** for persistent GPU availability
5. **Sets up kubeconfig** for local kubectl access

## Prerequisites

**Minimal requirements** (everything else is automated):
- Ubuntu machine (20.04, 22.04, or 24.04)
- An NVIDIA GPU physically installed in the machine
- Sudo access

**Only Ansible needs to be pre-installed:**
```bash
sudo apt update && sudo apt install -y ansible
```

Everything else (curl, jq, git, python3, k3s, drivers, toolkit) is installed automatically by the playbook.

## Deployment modes

This role supports two modes:

### Host-driver mode (default, recommended for homelab)
- Installs drivers on host via `ubuntu-drivers`
- Installs `nvidia-container-toolkit` and configures containerd
- Deploys NVIDIA device-plugin DaemonSet
- Adds systemd helper for boot-time GPU availability
- Simpler to debug, fewer moving parts
- **Best for**: Single-node homelab, direct SSH access

### GPU Operator mode (cloud/multi-node)
- Deploys NVIDIA GPU Operator via Helm
- Operator manages drivers (via DKMS), toolkit, device-plugin, monitoring
- Consistent across fleet, declarative lifecycle management
- **Best for**: Cloud K8s (GKE/EKS/AKS), multi-node clusters, autoscaling

Switch modes by setting `gpu_use_operator: true/false` in `site.yaml`.
The role conditionally includes the host-driver or operator task file based on that flag.

## Quick start

```bash
# 1. Run the playbook (installs everything from scratch)
cd ansible
ansible-playbook -i inventory.ini site.yaml --ask-become-pass

# 2. After completion, verify
kubectl get nodes
kubectl get pods -A
nvidia-smi
```

## What happens during the run

### Phase 0: Prerequisites (~1 minute)
- Updates apt cache
- Installs curl, jq, git, python3
- Ensures time synchronization

### Phase 1: k3s installation (~2-3 minutes)
- Downloads k3s install script
- Installs k3s v1.28.5
- Waits for cluster to be ready
- Copies kubeconfig to ~/.kube/config

### Phase 2: GPU setup (~10-15 minutes, includes reboot)
- Installs ubuntu-drivers-common
- Runs ubuntu-drivers autoinstall
- **Reboots machine** (playbook waits and reconnects)
- Installs nvidia-container-toolkit
- Configures containerd for GPU
- Deploys NVIDIA device-plugin DaemonSet
- Installs systemd helper (nvidia-device-ready.service)
- Waits for device-plugin pods to be ready

### Total time: ~15-20 minutes

## After completion

Check everything works:

```bash
# Cluster is running
kubectl get nodes

# GPU is visible
nvidia-smi

# Deploy a GPU test workload
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: gpu-test
spec:
  restartPolicy: Never
  containers:
  - name: cuda
    image: nvidia/cuda:12.2.0-runtime-ubuntu22.04
    command: ["nvidia-smi"]
    resources:
      limits:
        nvidia.com/gpu: 1
EOF

# Wait for it to complete
kubectl wait --for=condition=Succeeded pod/gpu-test --timeout=120s

# Check logs
kubectl logs gpu-test
```

Expected output: nvidia-smi info showing your GPU.

## Customization

Edit `site.yaml` to customize:

### Host-driver mode (homelab)
```yaml
- role: k3s
  vars:
    k3s_version: v1.28.5+k3s1  # Change k3s version

- role: gpu
  vars:
    gpu_use_operator: false  # Host-driver mode
    gpu_install_driver: true  # Install drivers via ubuntu-drivers
    gpu_reboot_after_driver_install: true
```

### GPU Operator mode (cloud)
```yaml
- role: gpu
  vars:
    gpu_use_operator: true  # Operator mode
    gpu_operator_driver_enabled: true  # Let operator manage drivers
    gpu_operator_dcgm_exporter_enabled: true  # Enable GPU metrics
    # No host driver install or reboot needed
```

## Troubleshooting

### Playbook fails at reboot step
- This is expected; Ansible waits for machine to come back
- If it times out, manually reconnect and re-run the playbook (it will skip completed steps)

### k3s not starting
```bash
sudo systemctl status k3s
sudo journalctl -u k3s -n 200
```

### GPU not visible after reboot
```bash
sudo systemctl status nvidia-device-ready.service
sudo journalctl -u nvidia-device-ready.service -b
```

## Next steps

Once working, you can:
1. Run GPU workloads (see `../cuda-vectoradd.yaml`)
2. Add more worker nodes by creating a multi-node inventory
3. Set up monitoring (DCGM exporter) by enabling operator mode

## Learning resources

- [Ansible documentation](https://docs.ansible.com/)
- [k3s documentation](https://docs.k3s.io/)
- [NVIDIA GPU on Kubernetes guide](../GPU-Kubernetes-Tutorial.md)
