# MongoDB "VM" in Docker, Community Edition

An Ubuntu 22.04 arm64 container running systemd, standing in for a VM.

## Procedure

1. `./01-create-vm.sh` builds the image and starts `mongo-vm1`.
2. `./02-prepare-vm.sh` installs dependencies and checks the host.
3. `./03-install-mongodb.sh` installs MongoDB 8.0 (APT) and initializes `rs0`.

Instead of step 3, `./03-5-mlaunch-cluster.sh [sharded|replicaset]` builds a test
cluster with mlaunch (default: 2 shards x 3 members, 1 config server, 1 mongos).
Use 03 or 03-5 on a VM, not both.

Scripts 01 to 03-5 are safe to re-run. After a VM restart, run 03-5 again to start
the mlaunch processes. Commands are logged to `../config-log/MM-DD-YYYY.log`.

## Layout on the VM

- Config `/etc/mongod.conf`, data `/data/db`, log `/var/log/mongodb/mongod.log`
- Service: `systemctl status mongod`

## Grow to three members

    VM_NAME=mongo-vm2 HOST_PORT=28018 ./01-create-vm.sh && VM_NAME=mongo-vm2 ./02-prepare-vm.sh
    VM_NAME=mongo-vm3 HOST_PORT=28019 ./01-create-vm.sh && VM_NAME=mongo-vm3 ./02-prepare-vm.sh
    ./03-install-mongodb.sh mongo-vm1 mongo-vm2 mongo-vm3

## Notes

- Port 27017 in the VM is published on `127.0.0.1:28017`; connect with `directConnection=true`.
- Authentication is not enabled. Practice use only.

## Start over

    ./00-cleanup.sh              # delete every VM and its data (asks first)
    ./00-cleanup.sh mongo-vm1    # just one
    ./00-cleanup.sh --image      # also rebuild the image next time

Then run 01, 02, and 03 or 03-5.
