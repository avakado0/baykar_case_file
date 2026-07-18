#!/bin/bash

# Alert webhook script for posting failure notifications to Discord/Slack
# Usage: ./alert-webhook.sh <webhook_url> <job_name> <status> <logs>

WEBHOOK_URL="${1}"
JOB_NAME="${2}"
STATUS="${3}"
LOGS="${4:-No logs available}"

if [ -z "$WEBHOOK_URL" ]; then
  echo "Error: WEBHOOK_URL not provided"
  exit 1
fi

TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

# Format message for Discord/Slack
MESSAGE=$(cat <<EOF
{
  "username": "Baykar K8s Alert",
  "embeds": [
    {
      "color": 16711680,
      "title": "Job Failed: $JOB_NAME",
      "description": "Status: $STATUS",
      "fields": [
        {
          "name": "Timestamp",
          "value": "$TIMESTAMP",
          "inline": true
        },
        {
          "name": "Logs",
          "value": "\`\`\`$LOGS\`\`\`",
          "inline": false
        }
      ]
    }
  ]
}
EOF
)

# POST to webhook
curl -s -X POST "$WEBHOOK_URL" \
  -H "Content-Type: application/json" \
  -d "$MESSAGE"

exit 0
