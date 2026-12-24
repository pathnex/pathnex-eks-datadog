#!/usr/bin/env bash
set -euo pipefail
repository=$(printf '%s' "${IMAGE:-}" | tr '[:upper:]' '[:lower:]')
if [[ ! "$repository" =~ ^ghcr[.]io/[a-z0-9._-]+/[a-z0-9._-]+/pathnex$ ]]; then
  echo "Missing or invalid GHCR image name. Check the workflow IMAGE variable." >&2
  exit 1
fi
if [[ ! "${IMAGE_DIGEST:-}" =~ ^sha256:[0-9a-f]{64}$ ]]; then
  echo "Missing or invalid image digest from the publish job." >&2
  exit 1
fi
image="$repository@$IMAGE_DIGEST"
registry_auth_file="$(mktemp)"
trap 'rm -f "$registry_auth_file"' EXIT
auth=$(printf '%s:%s' "$PATHNEX_REGISTRY_USER" "$PATHNEX_REGISTRY_TOKEN" | base64 | tr -d '\n')
printf '{"auths":{"%s":{"auth":"%s"}}}' "ghcr.io" "$auth" > "$registry_auth_file"
if ! skopeo inspect --raw --authfile "$registry_auth_file" "docker://$image" > /dev/null; then
  echo "Unable to read the image manifest. For 401 or 403, check the GHCR token username, value, expiration, and read:packages scope." >&2
  exit 1
fi

kubectl create namespace "$PATHNEX_NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
kubectl -n "$PATHNEX_NAMESPACE" create secret generic ghcr-registry \
  --type=kubernetes.io/dockerconfigjson --from-file=".dockerconfigjson=$registry_auth_file" \
  --dry-run=client -o yaml | kubectl apply --server-side -f -
helm lint deploy/pathnex
if helm upgrade --install pathnex deploy/pathnex --namespace "$PATHNEX_NAMESPACE" \
  --set-string "image.reference=$image" \
  --set-string "version=$GITHUB_SHA" \
  --set "service.nodePort=$PATHNEX_APP_NODE_PORT" \
  --set-string 'imagePullSecrets[0].name=ghcr-registry' --atomic --timeout 5m; then
  kubectl -n "$PATHNEX_NAMESPACE" get pods -l app.kubernetes.io/instance=pathnex
else
  kubectl -n "$PATHNEX_NAMESPACE" get events --sort-by=.metadata.creationTimestamp || true
  exit 1
fi
