#!/usr/bin/env bash
# Create a "VM": an Ubuntu 22.04 container running systemd.
source "$(dirname "$0")/lib.sh"

docker info >/dev/null 2>&1 || die "Docker is not running (try: open -a Docker)."

if docker inspect "$VM_NAME" >/dev/null 2>&1; then
  step "$VM_NAME already exists; starting it"
  run docker start "$VM_NAME"
  exit 0
fi

step "Build image $IMAGE"
log "docker build -t $IMAGE -   # Dockerfile is inline in 01-create-vm.sh"
docker build -t "$IMAGE" - <<'DOCKERFILE'
FROM ubuntu:22.04
ENV container=docker
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      systemd systemd-sysv dbus sudo ca-certificates curl \
 && rm -rf /var/lib/apt/lists/* \
 && systemctl mask getty.target console-getty.service systemd-logind.service
STOPSIGNAL SIGRTMIN+3
CMD ["/sbin/init"]
DOCKERFILE

step "Create network $NETWORK (if missing)"
docker network inspect "$NETWORK" >/dev/null 2>&1 || run docker network create "$NETWORK"

step "Run $VM_NAME ($VM_CPUS CPUs, $VM_MEMORY RAM)"
# --privileged is needed for systemd. It applies to Docker Desktop's Linux VM.
run docker run -d \
  --name "$VM_NAME" \
  --hostname "$VM_FQDN" \
  --network "$NETWORK" \
  --network-alias "$VM_FQDN" \
  --privileged \
  --tmpfs /run --tmpfs /run/lock \
  --cpus "$VM_CPUS" --memory "$VM_MEMORY" \
  --ulimit nofile=64000:64000 --ulimit nproc=64000:64000 \
  -p "127.0.0.1:$HOST_PORT:27017" \
  -v "$VM_NAME-data:/data" \
  --restart unless-stopped \
  "$IMAGE"

step "Wait for systemd to boot"
for _ in $(seq 1 30); do
  state="$(docker exec "$VM_NAME" systemctl is-system-running 2>/dev/null || true)"
  case "$state" in running|degraded) echo "systemd: $state"; exit 0 ;; esac
  /bin/sleep 2
done
die "systemd did not come up. Check: docker logs $VM_NAME"
