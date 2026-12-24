#!/usr/bin/env bash
set -euo pipefail
# Probe from inside the cluster without opening public ingress.
kubectl get --raw '/api/v1/namespaces/pathnex/services/http:pathnex:http/proxy/readyz' | jq -e '.status == "ok"'
