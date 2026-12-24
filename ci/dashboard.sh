#!/usr/bin/env bash
set -euo pipefail
: "${DD_API_KEY:?Set DD_API_KEY}" "${DD_APP_KEY:?Set DD_APP_KEY}"
case "$DD_SITE" in
  datadoghq.com|datadoghq.eu|us3.datadoghq.com|us5.datadoghq.com|ap1.datadoghq.com|ap2.datadoghq.com|uk1.datadoghq.com|ddog-gov.com) ;;
  *) echo "Unsupported DD_SITE" >&2; exit 1 ;;
esac
file=deploy/datadog/dashboard.json
url="https://api.$DD_SITE/api/v1/dashboard"
api() {
  printf 'DD-API-KEY: %s\nDD-APPLICATION-KEY: %s\n' "$DD_API_KEY" "$DD_APP_KEY" |
    curl -fsS --header @- -H 'Content-Type: application/json' "$@"
}
method=POST
if [[ -n "${DASHBOARD_ID:-}" ]]; then
  [[ "$DASHBOARD_ID" =~ ^[a-zA-Z0-9-]+$ ]] || { echo 'Enter a dashboard ID, not a URL.' >&2; exit 1; }
  url="$url/$DASHBOARD_ID"
  existing=$(api "$url")
  jq -e --slurpfile target "$file" '.title == $target[0].title and (.description | contains("managed by pathnex-eks-datadog"))' <<<"$existing" >/dev/null ||
    { echo 'Refusing to overwrite an unrelated dashboard.' >&2; exit 1; }
  method=PUT
fi
result=$(api -X "$method" --data-binary "@$file" "$url")
id=$(jq -er '.id' <<<"$result")
path=$(jq -er '.url' <<<"$result")
case "$DD_SITE" in
  datadoghq.com|datadoghq.eu|ddog-gov.com) host="app.$DD_SITE" ;;
  *) host="$DD_SITE" ;;
esac
printf '[Open Kubernetes dashboard](https://%s%s) — ID `%s`\n' "$host" "$path" "$id" | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
