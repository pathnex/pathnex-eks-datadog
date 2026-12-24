#!/usr/bin/env bash
set -euo pipefail
: "${DD_API_KEY:?Set DD_API_KEY}"
case "$DD_SITE" in
  datadoghq.com|datadoghq.eu|us3.datadoghq.com|us5.datadoghq.com|ap1.datadoghq.com|ap2.datadoghq.com|uk1.datadoghq.com|ddog-gov.com) ;;
  *) echo "Unsupported DD_SITE" >&2; exit 1 ;;
esac
printf 'DD-API-KEY: %s\n' "$DD_API_KEY" |
  curl -fsS --header @- "https://api.$DD_SITE/api/v1/validate" | jq -e '.valid == true'
helm repo add datadog https://helm.datadoghq.com
kubectl create namespace datadog --dry-run=client -o yaml | kubectl apply -f -
printf '%s' "$DD_API_KEY" | kubectl -n datadog create secret generic datadog-secret \
  --from-file=api-key=/dev/stdin --dry-run=client -o yaml | kubectl apply --server-side -f -
unset DD_API_KEY
helm upgrade --install datadog datadog/datadog --version 3.276.0 -n datadog \
  -f deploy/datadog/values.yaml --set-string datadog.site="$DD_SITE" \
  --set-string datadog.clusterName="$EKS_CLUSTER_NAME" --atomic --timeout 10m
