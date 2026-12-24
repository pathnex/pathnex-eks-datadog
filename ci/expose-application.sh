#!/usr/bin/env bash
set -euo pipefail
port=$(kubectl -n "$PATHNEX_NAMESPACE" get service pathnex -o jsonpath='{.spec.ports[0].nodePort}')
test "$port" = "$PATHNEX_APP_NODE_PORT"
sh ci/pathnex-allow-nodeport.sh API "$port" "${PATHNEX_APP_SOURCE_CIDR:-}"
kubectl get nodes -o wide
printf 'Pathnex URL: http://<reachable-node-ip>:%s/\n' "$port"
