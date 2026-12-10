#!/usr/bin/env bash
# Install MongoDB Community 8.0 from MongoDB's APT repository and form a replica set.
# Usage: ./03-install-mongodb.sh [vm ...]     (default: mongo-vm1)
# Safe to re-run. Naming more VMs later adds them to the replica set.
source "$(dirname "$0")/lib.sh"

if [ $# -gt 0 ]; then VMS=("$@"); else VMS=("$VM_NAME"); fi
RS_NAME="${RS_NAME:-rs0}"
CACHE_GB="${CACHE_GB:-0.5}"
for VM_NAME in "${VMS[@]}"; do require_vm; done

for VM_NAME in "${VMS[@]}"; do
  if docker exec "$VM_NAME" dpkg -s mongodb-mms-automation-agent-manager >/dev/null 2>&1; then
    step "$VM_NAME: remove the unused Cloud Manager agent"
    vm apt-get purge -y -qq mongodb-mms-automation-agent-manager
  fi

  docker exec "$VM_NAME" pgrep -f 'mongo[ds] .*/data/mlaunch' >/dev/null 2>&1 \
    && die "$VM_NAME runs an mlaunch cluster. Run ./00-cleanup.sh $VM_NAME and start over."
  install_mongodb

  step "$VM_NAME: configure and start mongod"
  conf="storage:
  dbPath: /data/db
  wiredTiger:
    engineConfig:
      cacheSizeGB: $CACHE_GB
systemLog:
  destination: file
  logAppend: true
  path: /var/log/mongodb/mongod.log
net:
  port: 27017
  bindIp: 0.0.0.0
processManagement:
  timeZoneInfo: /usr/share/zoneinfo
replication:
  replSetName: $RS_NAME"
  vm install -d -o mongodb -g mongodb -m 750 /data/db
  vm systemctl enable mongod
  if [ "$(docker exec "$VM_NAME" cat /etc/mongod.conf)" != "$conf" ]; then
    log "# write /etc/mongod.conf (contents are in $(basename "$0"))"
    printf '%s\n' "$conf" | docker exec -i "$VM_NAME" tee /etc/mongod.conf >/dev/null
    vm systemctl restart mongod
  else
    vm systemctl start mongod
  fi

  up=
  for _ in $(seq 1 30); do
    docker exec "$VM_NAME" mongosh --quiet --eval 'db.adminCommand({ping:1})' >/dev/null 2>&1 && { up=1; break; }
    /bin/sleep 2
  done
  [ -n "$up" ] || die "mongod did not start on $VM_NAME. Check /var/log/mongodb/mongod.log"
done

step "Replica set $RS_NAME"
# Use a member that is already initialized, if there is one.
SEED=
for n in "${VMS[@]}"; do
  if docker exec "$n" mongosh --quiet --eval 'rs.status().ok' >/dev/null 2>&1; then SEED="$n"; break; fi
done

hosts=
for n in "${VMS[@]}"; do hosts="$hosts'$n.$NETWORK:27017',"; done

if [ -z "$SEED" ]; then
  VM_NAME="${VMS[0]}"
  vm mongosh --quiet --eval "rs.initiate({_id:'$RS_NAME', members:[$hosts].map((h,i)=>({_id:i, host:h}))})"
else
  VM_NAME="$SEED"
fi

URI="mongodb://$VM_NAME.$NETWORK:27017/?replicaSet=$RS_NAME"
vm mongosh "$URI" --quiet --eval "
  const have = rs.conf().members.map(m => m.host);
  [$hosts].filter(h => !have.includes(h)).forEach(h => { printjson(rs.add(h)) });"

step "Wait for a primary and healthy members"
vm mongosh "$URI" --quiet --eval "
  for (let i = 0; i < 60; i++) {
    const m = rs.status().members;
    if (m.every(x => ['PRIMARY','SECONDARY'].includes(x.stateStr)) && m.some(x => x.stateStr === 'PRIMARY')) {
      m.forEach(x => print(x.name + '  ' + x.stateStr)); print('version ' + db.version()); quit(0);
    }
    sleep(2000);
  }
  quit(1);" || die "replica set is not healthy."

echo "Connect from the Mac: mongosh 'mongodb://localhost:$(docker port "$VM_NAME" 27017 | cut -d: -f2)/?directConnection=true'"
