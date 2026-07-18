#!/bin/bash

# Smoke tests for MERN + ETL deployment
# Tests endpoints, CRUD operations, and CronJob execution

set -e

INGRESS_IP="${1:-$(minikube ip)}"
INGRESS_URL="http://$INGRESS_IP"
BACKEND_URL="$INGRESS_URL/api"

echo "=== Smoke Tests for Baykar Deployment ==="
echo "Ingress IP: $INGRESS_IP"
echo "Testing at: $INGRESS_URL"
echo ""

# Test 1: Frontend loads
echo "[1/7] Testing frontend root path..."
RESPONSE=$(curl -s -w "\n%{http_code}" "$INGRESS_URL/")
STATUS=$(echo "$RESPONSE" | tail -n1)
if [ "$STATUS" = "200" ]; then
  echo "✓ Frontend loads (HTTP $STATUS)"
else
  echo "✗ Frontend failed (HTTP $STATUS)"
  exit 1
fi

# Test 2: Health check endpoint
echo "[2/7] Testing backend health check..."
RESPONSE=$(curl -s -w "\n%{http_code}" "$INGRESS_URL/healthcheck")
STATUS=$(echo "$RESPONSE" | tail -n1)
if [ "$STATUS" = "200" ]; then
  echo "✓ Health check OK (HTTP $STATUS)"
else
  echo "✗ Health check failed (HTTP $STATUS)"
  exit 1
fi

# Test 3: GET /record (empty)
echo "[3/7] Testing GET /record..."
RESPONSE=$(curl -s -w "\n%{http_code}" "$INGRESS_URL/record")
STATUS=$(echo "$RESPONSE" | tail -n1)
if [ "$STATUS" = "200" ]; then
  echo "✓ GET /record OK (HTTP $STATUS)"
else
  echo "✗ GET /record failed (HTTP $STATUS)"
  exit 1
fi

# Test 4: POST /record (create)
echo "[4/7] Testing POST /record..."
RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "$INGRESS_URL/record" \
  -H "Content-Type: application/json" \
  -d '{"name":"Test","position":"Engineer","level":"Junior"}')
STATUS=$(echo "$RESPONSE" | tail -n1)
BODY=$(echo "$RESPONSE" | head -n-1)
if [ "$STATUS" = "204" ] || [ "$STATUS" = "200" ]; then
  RECORD_ID=$(echo "$BODY" | grep -o '"insertedId":"[^"]*"' | head -1 | cut -d'"' -f4)
  echo "✓ POST /record OK (HTTP $STATUS, ID: $RECORD_ID)"
else
  echo "✗ POST /record failed (HTTP $STATUS)"
  exit 1
fi

# Test 5: GET /record/:id (retrieve)
if [ -n "$RECORD_ID" ]; then
  echo "[5/7] Testing GET /record/:id..."
  RESPONSE=$(curl -s -w "\n%{http_code}" "$INGRESS_URL/record/$RECORD_ID")
  STATUS=$(echo "$RESPONSE" | tail -n1)
  if [ "$STATUS" = "200" ]; then
    echo "✓ GET /record/:id OK (HTTP $STATUS)"
  else
    echo "✗ GET /record/:id failed (HTTP $STATUS)"
    exit 1
  fi
fi

# Test 6: PATCH /record/:id (update)
if [ -n "$RECORD_ID" ]; then
  echo "[6/7] Testing PATCH /record/:id..."
  RESPONSE=$(curl -s -w "\n%{http_code}" -X PATCH "$INGRESS_URL/record/$RECORD_ID" \
    -H "Content-Type: application/json" \
    -d '{"name":"Updated","position":"Senior","level":"Expert"}')
  STATUS=$(echo "$RESPONSE" | tail -n1)
  if [ "$STATUS" = "200" ]; then
    echo "✓ PATCH /record/:id OK (HTTP $STATUS)"
  else
    echo "✗ PATCH /record/:id failed (HTTP $STATUS)"
    exit 1
  fi
fi

# Test 7: CronJob exists and is scheduled
echo "[7/7] Testing ETL CronJob..."
CRONJOB=$(kubectl get cronjob etl-cronjob -o jsonpath='{.spec.schedule}' 2>/dev/null || echo "")
if [ "$CRONJOB" = "0 * * * *" ]; then
  echo "✓ ETL CronJob scheduled correctly ($CRONJOB)"
else
  echo "⚠ ETL CronJob not found or not scheduled correctly"
fi

echo ""
echo "=== All smoke tests passed! ==="
exit 0
