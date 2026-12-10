# MongoDB Configuration Log

This directory contains date-based logs of all MongoDB cluster configuration commands.

## Log Format

Logs are stored in files named: `MM-DD-YYYY.log`

Example: `11-11-2026.log`

## Manual Logging

To manually log a command and its output:

```bash
# Log a command with automatic execution and output capture
./log-command.sh "docker exec mongo-rs1 mongosh --eval 'rs.status()'" "Check replica set status"

# Simple usage without description
./log-command.sh "mongosh --version"
```

## Direct Logging (without execution)

You can also directly append to today's log:

```bash
# Get today's log file
LOG_FILE="/Users/wing/devws/mongodb-notes/config-log/$(date +%m-%d-%Y).log"

# Append your command
echo "" >> "$LOG_FILE"
echo "## [$(date '+%Y-%m-%d %H:%M:%S')]" >> "$LOG_FILE"
echo "# Your description here" >> "$LOG_FILE"
echo "your command here" >> "$LOG_FILE"
```

## Quick Log Function

Add this to your `~/.zshrc` for easy logging:

```bash
# MongoDB command logger
mglog() {
  /Users/wing/devws/mongodb-notes/config-log/log-command.sh "$@"
}
```

Then reload: `source ~/.zshrc`

Usage:
```bash
mglog "docker-compose up -d" "Start replica set"
mglog "mongosh --eval 'rs.status()'"
```

## Log Structure

Each log entry includes:
- Timestamp
- Optional description
- Command executed
- Command output (commented)

Example:
```
## [2026-11-11 14:30:15]
# Check replica set status
docker exec mongo-rs1 mongosh --eval 'rs.status()'

# Output:
# { set: 'rs0', ... }
```
