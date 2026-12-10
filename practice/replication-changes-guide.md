# MongoDB Replication Changes Guide - mongosh Session

Step-by-step instructions for managing a standard replica set (1 primary + 2 secondaries) using mongosh.

## Prerequisites

- Connected to MongoDB replica set via mongosh
- Appropriate privileges (typically `clusterAdmin` or `root` role)
- Replica set already initialized

---

## Step 1: Get Cluster Status

### Check Replica Set Status
```javascript
rs.status()
```

**What to look for:**
- Current primary member
- State of each member (PRIMARY, SECONDARY, ARBITER)
- Health status (1 = healthy)
- Replication lag

### Get Replica Set Configuration
```javascript
rs.conf()
```

**What to look for:**
- Member list and their priorities
- Current settings (writeConcern, election timeouts, etc.)
- Configuration version number

### Quick Status Check
```javascript
rs.isMaster()
```

**What to look for:**
- Which node is primary
- List of all hosts
- Current replica set name

---

## Step 2: Change Write Concern

Write concern controls acknowledgment behavior for write operations.

### Check Current Default Write Concern
```javascript
db.adminCommand({ getDefaultRWConcern: 1 })
```

### Set Write Concern to Majority (Recommended for Production)
```javascript
db.adminCommand({
  setDefaultRWConcern: 1,
  defaultWriteConcern: {
    w: "majority",
    wtimeout: 5000
  }
})
```

**Options for `w` parameter:**
- `1` - Acknowledgment from primary only (fastest, least durable)
- `2` - Acknowledgment from primary + 1 secondary
- `3` - Acknowledgment from primary + 2 secondaries (all nodes in 3-member set)
- `"majority"` - Acknowledgment from majority of voting members (recommended)

### Set Write Concern for a Specific Operation
```javascript
// Insert with majority write concern
db.myCollection.insertOne(
  { name: "test", value: 123 },
  { writeConcern: { w: "majority", wtimeout: 5000 } }
)

// Update with custom write concern
db.myCollection.updateOne(
  { name: "test" },
  { $set: { value: 456 } },
  { writeConcern: { w: 2, wtimeout: 3000 } }
)
```

### Set Write Concern with Journal Sync
```javascript
db.adminCommand({
  setDefaultRWConcern: 1,
  defaultWriteConcern: {
    w: "majority",
    j: true,  // Wait for journal sync
    wtimeout: 5000
  }
})
```

### Verify Write Concern Change
```javascript
db.adminCommand({ getDefaultRWConcern: 1 })
```

---

## Step 3: Change Read Concern

Read concern controls the consistency and isolation properties of read operations.

### Set Default Read Concern
```javascript
db.adminCommand({
  setDefaultRWConcern: 1,
  defaultReadConcern: {
    level: "majority"
  }
})
```

**Read Concern Levels:**
- `"local"` - Returns most recent data (default, fastest)
- `"available"` - Same as local for replica sets
- `"majority"` - Returns data acknowledged by majority (won't be rolled back)
- `"linearizable"` - Guarantees reads reflect all prior majority writes
- `"snapshot"` - For multi-document transactions

### Set Read Concern for a Specific Query
```javascript
// Find with majority read concern
db.myCollection.find({ status: "active" }).readConcern("majority")

// Find with local read concern (fastest)
db.myCollection.find({ status: "active" }).readConcern("local")
```

### Set Read Preference (Where to Read From)
```javascript
// Read from primary only (default)
db.getMongo().setReadPref("primary")

// Read from secondary nodes (distribute read load)
db.getMongo().setReadPref("secondary")

// Read from primary preferred, secondaries if primary unavailable
db.getMongo().setReadPref("primaryPreferred")

// Read from secondary preferred
db.getMongo().setReadPref("secondaryPreferred")

// Read from nearest node (lowest latency)
db.getMongo().setReadPref("nearest")
```

### Check Current Read Preference
```javascript
db.getMongo().getReadPref()
db.getMongo().getReadPrefMode()
```

### Verify Read Concern Change
```javascript
db.adminCommand({ getDefaultRWConcern: 1 })
```

---

## Step 4: Elect a New Primary

There are several methods to trigger a new primary election.

### Method 1: Step Down Current Primary (Graceful)

**Connect to the PRIMARY node first:**
```javascript
// Check you're on primary
rs.isMaster().primary

// Step down for 60 seconds (prevents immediate re-election)
rs.stepDown(60)
```

**What happens:**
- Current primary steps down gracefully
- Becomes a secondary for the specified duration
- Replica set elects a new primary from available secondaries
- Existing connections may be dropped

**Check new primary:**
```javascript
rs.status()
rs.isMaster()
```

### Method 2: Force Election by Changing Priorities

**Get current configuration:**
```javascript
cfg = rs.conf()
```

**Modify member priorities:**
```javascript
// Assume members are at indices 0, 1, 2
// Set member 1 (currently secondary) to highest priority
cfg.members[0].priority = 1  // Current primary
cfg.members[1].priority = 2  // Target new primary (highest)
cfg.members[2].priority = 1  // Other secondary

// Apply configuration
rs.reconfig(cfg)
```

**What happens:**
- Higher priority members are preferred as primary
- Current primary will step down in favor of higher priority member
- Election occurs automatically

### Method 3: Step Down with Force Option
```javascript
// Step down immediately, even with no suitable secondary
rs.stepDown(60, 10)
// 60 = seconds to stay stepped down
// 10 = seconds to wait for secondary to catch up (optional)
```

### Method 4: Freeze a Member (Prevent from Becoming Primary)
```javascript
// Connect to a SECONDARY you want to prevent from becoming primary
rs.freeze(120)  // Freeze for 120 seconds

// Now step down primary - this secondary won't be elected
// (Do this from PRIMARY)
rs.stepDown(60)
```

### Method 5: Reconfigure with Force (Emergency Only)
```javascript
// ONLY use if replica set is broken or majority unavailable
cfg = rs.conf()
cfg.members[1].priority = 10  // Make one member definitely primary
rs.reconfig(cfg, { force: true })
```

⚠️ **Warning:** Force reconfig can cause data loss. Only use in emergencies.

---

## Step 5: Verify Election Results

### Check which member is now primary
```javascript
rs.status()
```

Look for `stateStr: "PRIMARY"` in the output.

### Quick check
```javascript
rs.isMaster()
```

### Verify replication is working
```javascript
// On PRIMARY: Insert test document
db.testElection.insertOne({ 
  timestamp: new Date(), 
  message: "Election test" 
})

// On SECONDARY: Read with secondary read preference
db.getMongo().setReadPref("secondary")
db.testElection.find()
```

### Check replication lag
```javascript
rs.printSecondaryReplicationInfo()
```

---

## Complete Example Workflow

```javascript
// === STEP 1: Get Cluster Status ===
rs.status()
rs.conf()
rs.isMaster()

// === STEP 2: Change Write Concern ===
// Set to majority with 5 second timeout
db.adminCommand({
  setDefaultRWConcern: 1,
  defaultWriteConcern: {
    w: "majority",
    wtimeout: 5000,
    j: true
  }
})

// Verify
db.adminCommand({ getDefaultRWConcern: 1 })

// === STEP 3: Change Read Concern ===
// Set to majority
db.adminCommand({
  setDefaultRWConcern: 1,
  defaultReadConcern: {
    level: "majority"
  }
})

// Set read preference to secondary preferred
db.getMongo().setReadPref("secondaryPreferred")

// Verify
db.adminCommand({ getDefaultRWConcern: 1 })
db.getMongo().getReadPref()

// === STEP 4: Elect New Primary ===
// Check current primary
rs.isMaster().primary

// Step down current primary (must be on PRIMARY)
rs.stepDown(60)

// Wait a few seconds for election
sleep(5000)

// Verify new primary elected
rs.status()
rs.isMaster()

// === STEP 5: Verify Everything ===
// Check replication lag
rs.printSecondaryReplicationInfo()

// Test write to new primary
db.testCollection.insertOne({ 
  test: "after election", 
  timestamp: new Date() 
})

// Verify on secondary
db.getMongo().setReadPref("secondary")
db.testCollection.find({ test: "after election" })
```

---

## Troubleshooting Tips

### Primary won't step down
```javascript
// Check if secondaries are caught up
rs.printSecondaryReplicationInfo()

// If secondaries are too far behind, primary won't step down
// Wait for replication to catch up, or force:
rs.stepDown(60, 0)  // 0 = don't wait for secondaries
```

### No primary elected after step down
```javascript
// Check replica set configuration
rs.conf()

// Ensure majority of members are available
rs.status()

// Check priorities - at least one member must have priority > 0
```

### Write concern errors
```javascript
// If writes fail with write concern timeout:
// 1. Check replication lag: rs.printSecondaryReplicationInfo()
// 2. Check network connectivity between members
// 3. Reduce wtimeout or w value temporarily
```

### Read preference not working
```javascript
// Ensure you're setting it on the connection, not just db
db.getMongo().setReadPref("secondary")

// Check secondary is available
rs.status()

// Try reconnecting
```

---

## Important Notes

1. **Write Concern `w: "majority"`** is recommended for production to ensure durability
2. **Read Concern `"majority"`** ensures you won't read data that could be rolled back
3. **Primary elections** typically complete in 5-15 seconds
4. **Step down gracefully** rather than killing processes when possible
5. **Monitor replication lag** regularly: `rs.printSecondaryReplicationInfo()`
6. **Avoid `force: true`** in reconfig unless absolutely necessary (data loss risk)

---

## Quick Reference Commands

| Task | Command |
|------|---------|
| Check status | `rs.status()` |
| Get config | `rs.conf()` |
| Check primary | `rs.isMaster()` |
| Step down primary | `rs.stepDown(60)` |
| Set write concern | `db.adminCommand({ setDefaultRWConcern: 1, defaultWriteConcern: { w: "majority" } })` |
| Set read concern | `db.adminCommand({ setDefaultRWConcern: 1, defaultReadConcern: { level: "majority" } })` |
| Set read pref | `db.getMongo().setReadPref("secondary")` |
| Check replication lag | `rs.printSecondaryReplicationInfo()` |
| Reconfig replica set | `rs.reconfig(cfg)` |
| Freeze member | `rs.freeze(120)` |

---

**Created:** October 2, 2026  
**For:** MongoDB mongosh session management  
**Cluster Type:** Standard replica set (1 primary + 2 secondaries)
