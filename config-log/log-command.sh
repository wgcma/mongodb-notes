#!/bin/bash
# Helper script to log MongoDB commands to date-based log files
# Usage: ./log-command.sh "your command here"
#        ./log-command.sh "your command" "optional description"

LOG_DIR="/Users/wing/devws/mongodb-notes/config-log"
DATE=$(date +%m-%d-%Y)
LOG_FILE="$LOG_DIR/$DATE.log"
TIMESTAMP=$(date "+%Y-%m-%d %H:%M:%S")

# Create log file if it doesn't exist
if [ ! -f "$LOG_FILE" ]; then
    echo "# MongoDB Cluster Configuration Log" > "$LOG_FILE"
    echo "# Date: $(date +%B' '%d', '%Y)" >> "$LOG_FILE"
    echo "" >> "$LOG_FILE"
fi

# Get command and optional description
COMMAND="$1"
DESCRIPTION="$2"

# Append to log file
echo "" >> "$LOG_FILE"
echo "## [$TIMESTAMP]" >> "$LOG_FILE"
if [ -n "$DESCRIPTION" ]; then
    echo "# $DESCRIPTION" >> "$LOG_FILE"
fi
echo "$COMMAND" >> "$LOG_FILE"

# Execute the command and capture output
echo "" >> "$LOG_FILE"
echo "# Output:" >> "$LOG_FILE"
eval "$COMMAND" 2>&1 | sed 's/^/# /' >> "$LOG_FILE"

echo "✓ Command logged to $LOG_FILE"
