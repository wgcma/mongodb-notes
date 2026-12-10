#!/usr/bin/env bash
# Alternative to 03: build a test cluster on one VM with mlaunch (mtools).
# Usage: ./03-5-mlaunch-cluster.sh [sharded|replicaset]     (default: sharded)
# Settings: SHARDS=2 NODES=3 CONFIGS=1 CACHE_GB=0.25
# Safe to re-run: an existing cluster is started, not rebuilt.
source "$(dirname "$0")/lib.sh"
require_vm

TYPE="${1:-sharded}"
SHARDS="${SHARDS:-2}" NODES="${NODES:-3}" CONFIGS="${CONFIGS:-1}" CACHE_GB="${CACHE_GB:-0.25}"
DIR="/data/mlaunch"
MLAUNCH=/opt/mtools/bin/mlaunch
case "$TYPE" in
  sharded)    LAYOUT=(--sharded "$SHARDS" --replicaset --nodes "$NODES" --config "$CONFIGS" --mongos 1) ;;
  replicaset) LAYOUT=(--replicaset --nodes "$NODES") ;;
  *) die "usage: $(basename "$0") [sharded|replicaset]" ;;
esac

[ "$(docker exec "$VM_NAME" systemctl is-active mongod 2>/dev/null)" != "active" ] \
  || die "$VM_NAME already runs the mongod from script 03. Run ./00-cleanup.sh $VM_NAME and start over."

install_mongodb

if ! docker exec "$VM_NAME" test -x "$MLAUNCH"; then
  step "Install mtools (mlaunch)"
  vm apt-get update -qq
  vm env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq python3-venv python3-pip
  vm python3 -m venv /opt/mtools
  vm /opt/mtools/bin/pip install --quiet 'mtools[mlaunch]'
fi

# Run as the mongodb user so the database files are not owned by root.
ml() { vm runuser -u mongodb -- "$MLAUNCH" "$@"; }

if docker exec "$VM_NAME" test -f "$DIR/.mlaunch_startup"; then
  step "Cluster already exists in $DIR; starting anything that is stopped"
  echo "To change the layout, run ./00-cleanup.sh $VM_NAME and start over."
  # mlaunch exits 1 when everything is already running; that is not a failure here.
  # Retry because a process that is still shutting down keeps its port for a while.
  for try in 1 2 3 4; do
    out="$(ml start --dir "$DIR" 2>&1)" && break
    case "$out" in *"no nodes started"*) echo "Everything is already running."; break ;; esac
    [ "$try" -lt 4 ] || { echo "$out" >&2; die "mlaunch start failed."; }
    echo "Start failed; retrying in 10 seconds..."
    /bin/sleep 10
  done
else
  step "mlaunch init ($TYPE)"
  # Port 27017 goes to mongos (sharded) or the first member, which Docker publishes.
  ml init "${LAYOUT[@]}" --dir "$DIR" --port 27017 \
    --wiredTigerCacheSizeGB "$CACHE_GB" --bind_ip_all
fi

step "Cluster processes"
ml list --dir "$DIR"
echo "Connect from the Mac: mongosh 'mongodb://localhost:$(docker port "$VM_NAME" 27017 | head -1 | awk -F: '{print $NF}')/?directConnection=true'"
