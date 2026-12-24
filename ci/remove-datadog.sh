#!/usr/bin/env bash
set -euo pipefail
helm uninstall datadog -n datadog --ignore-not-found --wait --timeout 10m
kubectl -n datadog delete secret datadog-secret --ignore-not-found
