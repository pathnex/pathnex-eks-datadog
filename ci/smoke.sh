#!/usr/bin/env bash
set -euo pipefail

# Exercise the actual Service and its ready endpoints from the Python API pod.
kubectl -n pathnex rollout status deployment/pathnex --timeout=2m
kubectl -n pathnex exec deployment/pathnex -c pathnex -- python -c '
import urllib.request
client = urllib.request.build_opener(urllib.request.ProxyHandler({}))
with client.open("http://pathnex.pathnex.svc:80/readyz", timeout=10) as response:
    print(response.read().decode())
' | jq -e '.status == "ok"'
