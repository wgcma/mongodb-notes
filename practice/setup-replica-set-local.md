# Setting Up a Local MongoDB Replica Set

This guide shows how to set up a local 3-member replica set (1 primary + 2 secondaries) for testing and learning.

## Current Situation
You're connected to a standalone MongoDB instance. Error: `not running with --replSet`

---

## Option 1: Quick Setup Using Docker (Recommended for Testing)

### Step 1: Create Docker Compose File

Create `docker-compose.yml`:

```yaml
version: '3.8'

services:
  mongo1:
    image: mongo:7.0
    container_name: mongo1
    command: mongod --replSet rs0 --port 27017
    ports:
      - "27017:27017"
    volumes:
      - mongo1-data:/data/db
    networks:
      - mongo-network

  mongo2:
    image: mongo:7.0
    container_name: mongo2
    command: mongod --replSet rs0 --port 27017
    ports:
      - "27018:27017"
    volumes:
      - mongo2-data:/data/db
    networks:
      - mongo-network

  mongo3:
    image: mongo:7.0
    container_name: mongo3
    command: mongod --replSet rs0 --port 27017
    ports:
      - "27019:27017"
    volumes:
      - mongo3-data:/data/db
    networks:
      - mongo-network

volumes:
  mongo1-data:
  mongo2-data:
  mongo3-data:

networks:
  mongo-network:
    driver: bridge
```

### Step 2: Start the Containers

```bash
docker-compose up -d
```

### Step 3: Initialize Replica Set

Connect to mongo1:
```bash
mongosh --port 27017
```

Run initialization:
```javascript
rs.initiate({
  _id: "rs0",
  members: [
    { _id: 0, host: "localhost:27017" },
    { _id: 1, host: "localhost:27018" },
    { _id: 2, host: "localhost:27019" }
  ]
})
```

### Step 4: Verify Setup

```javascript
rs.status()
```

You should see 1 PRIMARY and 2 SECONDARY members.

---

## Option 2: Local Setup with mongod Processes

### Step 1: Create Data Directories

```bash
mkdir -p /Users/wing/mongodb-replica-set/data/node1
mkdir -p /Users/wing/mongodb-replica-set/data/node2
mkdir -p /Users/wing/mongodb-replica-set/data/node3
mkdir -p /Users/wing/mongodb-replica-set/logs
```

### Step 2: Start Three mongod Instances

**Terminal 1 - Node 1 (Primary candidate):**
```bash
mongod --replSet rs0 --port 27017 \
  --dbpath /Users/wing/mongodb-replica-set/data/node1 \
  --logpath /Users/wing/mongodb-replica-set/logs/node1.log \
  --bind_ip localhost
```

**Terminal 2 - Node 2:**
```bash
mongod --replSet rs0 --port 27018 \
  --dbpath /Users/wing/mongodb-replica-set/data/node2 \
  --logpath /Users/wing/mongodb-replica-set/logs/node2.log \
  --bind_ip localhost
```

**Terminal 3 - Node 3:**
```bash
mongod --replSet rs0 --port 27019 \
  --dbpath /Users/wing/mongodb-replica-set/data/node3 \
  --logpath /Users/wing/mongodb-replica-set/logs/node3.log \
  --bind_ip localhost
```

### Step 3: Initialize Replica Set

**Terminal 4 - mongosh:**
```bash
mongosh --port 27017
```

Initialize the replica set:
```javascript
rs.initiate({
  _id: "rs0",
  members: [
    { _id: 0, host: "localhost:27017", priority: 2 },
    { _id: 1, host: "localhost:27018", priority: 1 },
    { _id: 2, host: "localhost:27019", priority: 1 }
  ]
})
```

**Note:** Node 1 has priority 2, making it more likely to be elected primary.

### Step 4: Verify Replica Set

```javascript
rs.status()
rs.conf()
rs.isMaster()
```

Wait 10-20 seconds for the election to complete.

---

## Option 3: Using Configuration Files

### Step 1: Create Config Files

**node1.conf:**
```yaml
storage:
  dbPath: /Users/wing/mongodb-replica-set/data/node1
systemLog:
  destination: file
  path: /Users/wing/mongodb-replica-set/logs/node1.log
  logAppend: true
net:
  bindIp: localhost
  port: 27017
replication:
  replSetName: rs0
```

**node2.conf:** (change port to 27018 and paths to node2)
**node3.conf:** (change port to 27019 and paths to node3)

### Step 2: Start with Config Files

```bash
# Terminal 1
mongod --config node1.conf

# Terminal 2
mongod --config node2.conf

# Terminal 3
mongod --config node3.conf
```

### Step 3: Initialize (same as Option 2, Step 3)

---

## Quick Verification Checklist

After setup, run these commands in mongosh:

```javascript
// 1. Check replica set status
rs.status()
// Should show: 1 PRIMARY, 2 SECONDARY

// 2. Check configuration
rs.conf()
// Should show 3 members

// 3. Check current primary
rs.isMaster()
// Shows which node is primary

// 4. Test write on primary
db.test.insertOne({ message: "Replica set works!", timestamp: new Date() })

// 5. Read from secondary
db.getMongo().setReadPref("secondary")
db.test.find()
```

---

## Connect to Different Members

```bash
# Connect to primary (typically)
mongosh --port 27017

# Connect to secondary 1
mongosh --port 27018

# Connect to secondary 2
mongosh --port 27019

# Connect with replica set connection string
mongosh "mongodb://localhost:27017,localhost:27018,localhost:27019/?replicaSet=rs0"
```

---

## Common Issues and Solutions

### Issue: "No primary elected"

**Check:**
```javascript
rs.status()
```

**Solution:**
- Wait 20-30 seconds
- Ensure all 3 members are running
- Check network connectivity
- Verify replica set name matches on all nodes

### Issue: "Cannot reach secondary nodes"

**Solution:**
```bash
# Check all processes are running
ps aux | grep mongod

# Check ports are listening
lsof -i :27017
lsof -i :27018
lsof -i :27019
```

### Issue: "Could not find member to sync from"

**Solution:**
- Ensure all nodes can reach each other
- Check firewall settings
- Verify `bind_ip` allows connections

---

## Cleanup / Teardown

### Docker:
```bash
docker-compose down -v  # Remove containers and volumes
```

### Local mongod:
```bash
# Kill all mongod processes
pkill mongod

# Remove data (optional - only if you want fresh start)
rm -rf /Users/wing/mongodb-replica-set
```

---

## Next Steps

Once your replica set is running:

1. ✅ You'll see the prompt change from `test>` to `rs0 [primary]>` or `rs0 [secondary]>`
2. ✅ Follow the [replication-changes-guide.md](./replication-changes-guide.md) to practice:
   - Changing write concerns
   - Changing read concerns
   - Electing new primaries
   - Testing failover scenarios

---

## Production Considerations (Not for this local setup)

When deploying to production:
- Use authentication (`--auth`)
- Enable TLS/SSL (`--tlsMode requireTLS`)
- Configure proper network settings
- Set up monitoring
- Configure backup strategy
- Use MongoDB Atlas for managed replica sets

---

## Quick Start Script

Save this as `start-replica-set.sh`:

```bash
#!/bin/bash

# Create directories
mkdir -p ~/mongodb-rs/{data/{node1,node2,node3},logs}

# Start nodes in background
mongod --replSet rs0 --port 27017 \
  --dbpath ~/mongodb-rs/data/node1 \
  --logpath ~/mongodb-rs/logs/node1.log \
  --bind_ip localhost --fork

mongod --replSet rs0 --port 27018 \
  --dbpath ~/mongodb-rs/data/node2 \
  --logpath ~/mongodb-rs/logs/node2.log \
  --bind_ip localhost --fork

mongod --replSet rs0 --port 27019 \
  --dbpath ~/mongodb-rs/data/node3 \
  --logpath ~/mongodb-rs/logs/node3.log \
  --bind_ip localhost --fork

# Wait for processes to start
sleep 5

# Initialize replica set
mongosh --port 27017 --eval '
rs.initiate({
  _id: "rs0",
  members: [
    { _id: 0, host: "localhost:27017", priority: 2 },
    { _id: 1, host: "localhost:27018", priority: 1 },
    { _id: 2, host: "localhost:27019", priority: 1 }
  ]
})
'

echo "Waiting for replica set to initialize..."
sleep 10

# Check status
mongosh --port 27017 --eval 'rs.status()'
```

Make executable and run:
```bash
chmod +x start-replica-set.sh
./start-replica-set.sh
```

---

**Created:** October 2, 2026  
**Purpose:** Set up local replica set for testing and practice  
**Recommended:** Option 1 (Docker) for easiest setup and cleanup
