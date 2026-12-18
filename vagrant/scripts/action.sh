#!/bin/bash
clear
set -euo pipefail

: "${GITHUB_TOKEN:?GITHUB_TOKEN is not set}"

echo "Triggering GitHub Actions via repository_dispatch..."

status=$(curl -s -o /dev/null -w "%{http_code}" \
  -X POST https://api.github.com/repos/afourteene/action-tower-end-to-end-ansible/dispatches \
  -H "Accept: application/vnd.github+json" \
  -H "Authorization: Bearer $GITHUB_TOKEN" \
  -d '{"event_type":"vagrant_up"}')

if [[ $status -eq 204 ]]; then
  echo "GitHub Actions workflow triggered!"
else
  echo "Failed: HTTP $status"
  exit 1
fi