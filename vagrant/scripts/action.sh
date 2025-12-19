#!/bin/bash

echo "Triggering GitHub Actions via repository_dispatch..."
IP=$(curl -s https://ipv4.icanhazip.com)
echo "Current public IP is: $IP"
status=$(curl -s -o /dev/null -w "%{http_code}" \
  -X POST https://api.github.com/repos/afourteene/action-tower-end-to-end-ansible/dispatches \
  -H "Accept: application/vnd.github.v3+json" \
  -H "Authorization: token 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" \
  -d "{
    \"event_type\": \"vagrant_up\",
    \"client_payload\": {
      \"ip\": \"$IP\"
    }
  }")

if [[ $status -eq 201 || $status -eq 204 ]]; then
  echo "GitHub Actions workflow triggered!"
else
  echo "Failed HTTP $status – something went wrong"
  exit 1
fi