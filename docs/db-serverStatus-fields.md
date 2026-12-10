# Top-Level Fields Returned by db.serverStatus()

## Instance & Process Metadata

- **host** — Hostname of the system running the MongoDB process.
- **version** — MongoDB server version.
- **process** — Process type (e.g., mongod or mongos).
- **pid** — Operating system process ID.
- **uptime** — Number of seconds the process has been running.
- **uptimeMillis** — Uptime in milliseconds.
- **uptimeEstimate** — Uptime estimate from an internal timer.
- **localTime** — Current local time on the server.
- **ok** — Command status indicator (1 if successful).

## Connections, Network & Concurrency

- **connections** — Current, available, active, threaded, rejected, and monitoring/queued connection counts.
- **network** — Network traffic counters (bytesIn, bytesOut, numRequests, compression metrics).
- **globalLock** — High-level lock queue (currentQueue) and active client (activeClients) counts for readers and writers.
- **locks** — Granular lock acquisition, wait time, and deadlock statistics by lock resource type.
- **queues** — Execution queue and admission/prioritization metrics (such as queues.execution in newer releases).
- **flowControl** — Write flow-control metrics used to manage replication lag on primaries.

## Operations, Queries, Cursors & Transactions

- **opcounters** — Counts of insert, query, update, delete, getmore, and command operations since startup.
- **opcountersRepl** — Replicated operation counts (insert, query, update, delete, getmore, command).
- **oplogTruncation** — Oplog truncation statistics (on replica set members).
- **metrics** — Broad operational counters covering commands, cursor, document, getLastError, operation, query (including plan cache, CBR/cost-based stats, etc.), record, repl, storage, ttl, and extension.
- **transactions** — Multi-document transaction counts, active transactions, commits, and aborts.
- **cursor / metrics.cursor** — Open cursors, pinned cursors, and timed-out cursors.
- **changeStreamPreImages** — Change stream pre-image retention and background purging job metrics.
- **bucketCatalog** — Internal time series collection bucket counts, memory usage, and close/commit reasons.
- **catalogStats** — Counts of user and internal collections, views, capped collections, and time series collections.

## Storage Engine, Memory & System

- **storageEngine** — Name and capabilities of the active storage engine (typically wiredTiger).
- **wiredTiger** — Detailed WiredTiger cache, checkpoint, block manager, transaction, concurrent ticket, and session statistics (plus wiredTiger.version).
- **mem** — Memory usage metrics (such as resident and virtual memory, platform-dependent).
- **tcmalloc** — Memory allocator (tcmalloc) statistics and heap/page breakdown (verbosity can be adjusted or disabled in the command).
- **extra_info** — Platform-specific OS details, including page_faults and heap/system counters where supported.
- **asserts** — Counts of regular, warning, msg, user assertions, and counter rollovers since startup.

## Replication, Sharding, Security & Configuration

- **repl** — Replica set topology state, set name, primary/secondary status, sync source, and replication metrics (some sub-fields are omitted unless explicitly requested).
- **electionMetrics** — Replica set election attempts, successes, step-downs, and catch-up statistics (on replica set members).
- **sharding / shardingStatistics** — Sharding router (mongos) or shard critical-section, routing, and version statistics (when sharding is active).
- **defaultRWConcern** — Last known global default read concern and write concern settings and timestamps.
- **security** — Security-related status fields (e.g., encryption/authentication/KMIP or credential status when applicable).
- **mirroredReads** — Read mirroring statistics (excluded by default; must be explicitly requested with `{ mirroredReads: 1 }`).
- **latchAnalysis** — Internal latch contention analysis (excluded by default in versions that support it; explicitly requested with `{ latchAnalysis: 1 }`).

## Practical Tips When Querying db.serverStatus()

### Inspect a single sub-document
Access fields directly in mongosh, such as:
```javascript
db.serverStatus().connections
db.serverStatus().wiredTiger.cache
```

### Suppress noisy sections
Pass `0` to omit large sections you don't need—for example:
```javascript
db.serverStatus({ wiredTiger: 0, metrics: 0, locks: 0 })
```

### Include opt-in sections
Pass `1` for fields that are off by default, such as:
```javascript
db.serverStatus({ mirroredReads: 1 })
```

### Minimal / selective output (newer server versions)
Starting in MongoDB 7.0.38+ and 8.3+, you can use `{ none: 1, <field>: 1 }` to exclude optional sections first and only pull specific fields.
