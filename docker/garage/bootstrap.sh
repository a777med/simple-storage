#!/bin/sh
set -e
export GARAGE_RPC_SECRET=0000000000000000000000000000000000000000000000000000000000000000

NODE_ID=$(
  curl -sf -H "Authorization: Bearer dev-admin-token" \
    "http://garage:3903/v2/GetClusterStatus" \
    | grep -o '"id": "[^"]*"' \
    | head -1 \
    | cut -d'"' -f4
)
RPC_HOST="${NODE_ID}@garage:3901"

/garage -h "$RPC_HOST" layout assign "$NODE_ID" -z dev -c 1G || true
/garage -h "$RPC_HOST" layout apply --version 1 || true

/garage -h "$RPC_HOST" bucket create simple-drive || true
/garage -h "$RPC_HOST" key import --yes -n simple-drive-key \
  GKDEVDEVDEVDEVDEVDEVD DEVSECRETDEVSECRETDEVSECRETDEVSECRETDEVS || true
/garage -h "$RPC_HOST" bucket allow simple-drive --read --write --key simple-drive-key || true
