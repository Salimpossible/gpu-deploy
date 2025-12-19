# Operation notes

## Installing on a host

### Quick single-host run

```bash
# Create inventory
echo "myhost ansible_host=192.168.1.100 ansible_user=ubuntu" > inventory.ini

# Run playbook (will prompt for sudo password)
ansible-playbook -i inventory.ini ansible/playbook.yaml --ask-become-pass
```

### With driver installation enabled

Edit `ansible/playbook.yaml` and set:
```yaml
vars:
  gpu_install_driver: true
  gpu_reboot_after_driver_install: true
```

Then run:
```bash
ansible-playbook -i inventory.ini ansible/playbook.yaml --ask-become-pass
```

The role will:
1. Install `ubuntu-drivers-common` and run `ubuntu-drivers autoinstall`
2. Reboot if required (and wait for system to come back)
3. Install `nvidia-container-toolkit`
4. Configure container runtime (`containerd` or `docker`)
5. Deploy systemd helper (`nvidia-device-ready.service` + script)
6. Enable and start the service
7. Refresh device-plugin pods (if kubectl is available)

## Post-install verification

On the target host:
```bash
# Check driver
nvidia-smi
ls -l /dev/nvidia*

# Check container runtime config
cat /etc/containerd/conf.d/99-nvidia.toml

# Check systemd unit
systemctl status nvidia-device-ready.service
journalctl -u nvidia-device-ready.service -b --no-pager
```

On the Kubernetes cluster (if applicable):
```bash
# Check node allocatable
kubectl get node <node> -o json | jq '.status.allocatable["nvidia.com/gpu"]'

# Check device-plugin pods
kubectl get pods -n kube-system -l name=nvidia-device-plugin-ds -o wide

# Run a GPU test workload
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

kubectl logs gpu-test
```

## Troubleshooting

### Driver not loading after install
- Check `dmesg | grep -i nvidia`
- Verify kernel modules: `lsmod | grep nvidia`
- Reboot if needed: `sudo reboot`

### Container runtime not configured
- Re-run: `sudo nvidia-ctk runtime configure --runtime=containerd && sudo systemctl restart containerd`
- Check config: `cat /etc/containerd/conf.d/99-nvidia.toml`

### Device-plugin not seeing GPU
- Check logs: `kubectl logs -n kube-system -l name=nvidia-device-plugin-ds --tail=200`
- Ensure device-plugin has privileged security context and mounts for `/dev` and `/sys`
- Restart runtime + delete plugin pods: `sudo systemctl restart containerd && kubectl delete pod -n kube-system -l name=nvidia-device-plugin-ds`

### Systemd helper not running
- Check device unit: `systemctl status dev-nvidia0.device`
- Check helper unit: `systemctl status nvidia-device-ready.service`
- View logs: `journalctl -u nvidia-device-ready.service -b --no-pager`
- Manually trigger: `sudo systemctl start nvidia-device-ready.service`