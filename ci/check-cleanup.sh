#!/usr/bin/env bash
set -euo pipefail
services=$(kubectl get services -A -o json)
ingresses=$(kubectl get ingress -A -o json)
if printf '%s\n' "$services" | jq -e 'any(.items[]; .spec.type == "LoadBalancer")' > /dev/null ||
    printf '%s\n' "$ingresses" | jq -e '.items | length > 0' > /dev/null; then
    echo "Remove lab-owned LoadBalancer Services and Ingresses before destroying EKS." >&2
    kubectl get svc,ingress -A
    exit 1
fi
