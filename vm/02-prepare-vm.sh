#!/usr/bin/env bash
# Prepare the VM for a Cloud Manager managed MongoDB install. Safe to re-run.
source "$(dirname "$0")/lib.sh"
require_vm

step "Install MongoDB runtime dependencies"
vm apt-get update -qq
vm env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
  libcurl4 openssl liblzma5 libgssapi-krb5-2 libwrap0 libldap-2.5-0 \
  libsasl2-2 libsasl2-modules libsasl2-modules-gssapi-mit procps jq

step "Create mongodb user and /data"
vm bash -c 'id mongodb >/dev/null 2>&1 || useradd --system --user-group --no-create-home --shell /usr/sbin/nologin mongodb'
vm install -d -o mongodb -g mongodb -m 750 /data

step "Raise systemd service limits"
vm bash -c 'mkdir -p /etc/systemd/system.conf.d && printf "[Manager]\nDefaultLimitNOFILE=64000\nDefaultLimitNPROC=64000\n" > /etc/systemd/system.conf.d/mongodb.conf && systemctl daemon-reexec'

step "Verify"
vm hostname -f
[ "$(docker exec "$VM_NAME" hostname -f)" = "$VM_FQDN" ] || die "FQDN is not $VM_FQDN"
vm getent hosts "$VM_FQDN"
vm bash -c 'echo "nofile=$(ulimit -n) nproc=$(ulimit -u)"'
vm bash -c 'echo "max_map_count=$(cat /proc/sys/vm/max_map_count) THP=$(cat /sys/kernel/mm/transparent_hugepage/enabled)"'
for url in https://cloud.mongodb.com https://api-agents.mongodb.com; do
  # Any HTTP response means the host is reachable.
  vm curl -s -o /dev/null -w "$url -> HTTP %{http_code}\n" "$url" || die "cannot reach $url"
done
echo "VM is ready."
