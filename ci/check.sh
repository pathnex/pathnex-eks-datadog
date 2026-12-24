#!/usr/bin/env bash
set -euo pipefail
python3 -B -m unittest discover -s pathnex -v
helm lint deploy/pathnex
for file in ci/*.sh; do bash -n "$file"; done
for file in setup/*.json; do jq -e '.Statement | length > 0' "$file" >/dev/null; done
terraform fmt -check -recursive
for dir in terraform/*; do
  terraform -chdir="$dir" init -backend=false
  terraform -chdir="$dir" validate
done
