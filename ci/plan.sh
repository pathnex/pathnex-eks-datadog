#!/usr/bin/env bash
set -euo pipefail
cd "terraform/$COMPONENT"
terraform validate
flags=()
case "$OPERATION" in
  destroy) flags+=(-destroy) ;;
  apply) ;;
  *) exit 1 ;;
esac
status=0
terraform plan "${flags[@]}" -lock-timeout=5m -detailed-exitcode -out=saved.tfplan || status=$?
case $status in
  0) echo 'changed=false' >> "$GITHUB_OUTPUT"; exit 0 ;;
  2) ;;
  *) exit "$status" ;;
esac
key="pathnex/datadog/plans/$GITHUB_RUN_ID/$GITHUB_RUN_ATTEMPT/$COMPONENT.tgz"
tar czf plan.tgz saved.tfplan .terraform.lock.hcl
aws s3 cp plan.tgz "s3://$TF_STATE_BUCKET/$key" --only-show-errors
{
  echo "key=$key"
  echo "checksum=$(sha256sum plan.tgz | cut -d' ' -f1)"
  echo 'changed=true'
} >> "$GITHUB_OUTPUT"
