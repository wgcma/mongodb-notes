# Shared settings and logging. Sourced by the numbered scripts.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="$SCRIPT_DIR/../config-log/$(date +%m-%d-%Y).log"

VM_NAME="${VM_NAME:-mongo-vm1}"
NETWORK="${NETWORK:-mongonet}"
VM_FQDN="$VM_NAME.$NETWORK"
IMAGE="mongo-vm:ubuntu2204"
HOST_PORT="${HOST_PORT:-28017}"     # published on 127.0.0.1 only
VM_CPUS="${VM_CPUS:-2}"
VM_MEMORY="${VM_MEMORY:-3g}"

mkdir -p "$(dirname "$LOG_FILE")"
log()  { printf '%s\n' "$*" >> "$LOG_FILE"; }
step() { echo "==> $*"; log ""; log "# [$(date +%H:%M:%S)] $(basename "$0"): $*"; }
# Log a command, then run it. Never pass secrets through this.
run()  { log "$(printf '%q ' "$@")"; "$@"; }
vm()   { run docker exec "$VM_NAME" "$@"; }
die()  { echo "ERROR: $*" >&2; log "# ERROR: $*"; exit 1; }

require_vm() {
  [ "$(docker inspect -f '{{.State.Running}}' "$VM_NAME" 2>/dev/null)" = "true" ] \
    || die "$VM_NAME is not running. Run ./01-create-vm.sh first."
}

# Install MongoDB Community 8.0 on $VM_NAME from MongoDB's APT repository.
install_mongodb() {
  local key=/usr/share/keyrings/mongodb-server-8.0.asc
  local repo="deb [ arch=arm64 signed-by=$key ] https://repo.mongodb.org/apt/ubuntu jammy/mongodb-org/8.0 multiverse"
  if docker exec "$VM_NAME" dpkg -s mongodb-org >/dev/null 2>&1; then
    step "$VM_NAME: mongodb-org already installed"
    return 0
  fi
  step "$VM_NAME: install mongodb-org 8.0"
  vm curl -fsSL -o "$key" https://www.mongodb.org/static/pgp/server-8.0.asc
  vm bash -c "echo '$repo' > /etc/apt/sources.list.d/mongodb-org-8.0.list"
  vm apt-get update -qq
  vm env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq mongodb-org
}
