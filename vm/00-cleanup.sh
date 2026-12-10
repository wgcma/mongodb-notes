#!/usr/bin/env bash
# Delete the VMs and their data so you can start again from 01.
# Usage: ./00-cleanup.sh [-y] [--image] [vm ...]     (default: every VM made by 01)
#   -y       do not ask for confirmation
#   --image  also delete the VM image, so 01 rebuilds it
# Other containers and volumes (such as practice/) are not touched.
source "$(dirname "$0")/lib.sh"

YES= RM_IMAGE= VMS=()
for a in "$@"; do
  case "$a" in
    -y) YES=1 ;;
    --image) RM_IMAGE=1 ;;
    -*) die "unknown option $a" ;;
    *) VMS+=("$a") ;;
  esac
done
docker info >/dev/null 2>&1 || die "Docker is not running (try: open -a Docker)."

if [ ${#VMS[@]} -eq 0 ]; then
  # Containers built from the VM image, plus data volumes left behind.
  for n in $( { docker ps -a --filter "ancestor=$IMAGE" --format '{{.Names}}'
                docker volume ls -q | sed -nE 's/^(mongo-vm[0-9]*)-data$/\1/p'; } | sort -u ); do
    VMS+=("$n")
  done
fi

if [ ${#VMS[@]} -eq 0 ]; then
  echo "No VMs to remove."
else
  echo "This permanently deletes these VMs and their databases: ${VMS[*]}"
  if [ -z "$YES" ]; then
    read -r -p "Continue? [y/N] " ans || ans=n
    [ "$ans" = y ] || [ "$ans" = Y ] || { echo "Nothing removed."; exit 0; }
  fi
  for n in "${VMS[@]}"; do
    step "Remove $n"
    if docker inspect --type container "$n" >/dev/null 2>&1; then run docker rm -f "$n"; fi
    if docker volume inspect "$n-data" >/dev/null 2>&1; then run docker volume rm "$n-data"; fi
  done
fi

if docker network inspect "$NETWORK" >/dev/null 2>&1 \
   && [ -z "$(docker ps -aq --filter "network=$NETWORK")" ]; then
  step "Remove network $NETWORK"
  run docker network rm "$NETWORK"
fi
if [ -n "$RM_IMAGE" ] && docker image inspect "$IMAGE" >/dev/null 2>&1; then
  step "Remove image $IMAGE"
  run docker rmi "$IMAGE"
fi
echo "Cleanup done."
