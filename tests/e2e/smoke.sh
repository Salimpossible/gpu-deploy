#!/usr/bin/env bash
set -euo pipefail

# Basic smoke test run on host to check presence of nvidia-smi and device nodes
if command -v nvidia-smi >/dev/null 2>&1; then
  echo "nvidia-smi present"
  nvidia-smi -L || true
else
  echo "nvidia-smi not found"
  exit 2
fi

if [ -e /dev/nvidia0 ]; then
  echo "/dev/nvidia0 present"
else
  echo "/dev/nvidia0 missing"
  exit 3
fi

echo "Smoke tests passed (host checks)"