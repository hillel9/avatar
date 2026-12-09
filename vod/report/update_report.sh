#!/bin/bash
# Runs all Databricks queries for each date range (day, week, month, 3 months),
# saves the results to data.json and embeds them in index.html.
# Usage: ./update_report.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
HOST="https://kaltura-etl-prod-nvp.cloud.databricks.com"
WAREHOUSE_ID="ccae3439c77a865d"
DATABRICKS_CLI=~/bin/databricks

# Get OAuth token
TOKEN=$($DATABRICKS_CLI auth token --host "$HOST" 2>&1 | python3 -c "import json,sys;print(json.load(sys.stdin)['access_token'])" 2>/dev/null) || true

if [ -z "$TOKEN" ]; then
  echo "Error: Not authenticated. Run: ~/bin/databricks auth login --host $HOST"
  exit 1
fi

# Validate token with a simple API call
AUTH_CHECK=$(curl -s -o /dev/null -w "%{http_code}" "$HOST/api/2.0/sql/warehouses/$WAREHOUSE_ID" -H "Authorization: Bearer $TOKEN")
if [ "$AUTH_CHECK" != "200" ]; then
  echo "Error: Token is invalid or expired (HTTP $AUTH_CHECK). Run: ~/bin/databricks auth login --host $HOST"
  exit 1
fi
echo "  Auth validated ✓"

DATABRICKS_TOKEN="$TOKEN" python3 "$SCRIPT_DIR/fetch_data.py"

echo ""
echo "Done! Open index.html to see the report."
