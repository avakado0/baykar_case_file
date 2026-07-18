#!/bin/sh

LOG_FILE=$(mktemp)
python ETL.py > "$LOG_FILE" 2>&1
EXIT_CODE=$?

cat "$LOG_FILE"

if [ "$EXIT_CODE" -ne 0 ] && [ -n "$WEBHOOK_URL" ]; then
  LOGS=$(tail -c 1500 "$LOG_FILE")
  /app/alert-webhook.sh "$WEBHOOK_URL" "etl-cronjob" "Failed" "$LOGS"
fi

rm -f "$LOG_FILE"
exit $EXIT_CODE
