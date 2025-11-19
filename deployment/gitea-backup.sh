#!/bin/bash

################################################################################
# Gitea Automated Backup Script
# Organization: Athryan (git.athryan.com)
# Description: Creates full backup of Gitea including repositories, database,
#              configuration, and data files
################################################################################

set -e  # Exit on any error

# Configuration
BACKUP_ROOT="/opt/gitea-backup"
BACKUP_DIR="${BACKUP_ROOT}/backups"
LOG_FILE="${BACKUP_ROOT}/backup.log"
GITEA_DOCKER_COMPOSE_PATH="/opt/gitea"
RETENTION_DAYS=30  # Keep backups for 30 days
DATE=$(date +%Y%m%d_%H%M%S)
BACKUP_NAME="gitea-backup-${DATE}"

# Notification settings (optional - configure for email/slack notifications)
ENABLE_NOTIFICATIONS=false
NOTIFICATION_EMAIL="admin@athryan.com"
SLACK_WEBHOOK_URL=""

# Remote backup settings (optional - for offsite backup)
ENABLE_REMOTE_BACKUP=false
REMOTE_USER="backup"
REMOTE_HOST="backup-server.athryan.com"
REMOTE_PATH="/backups/gitea"

################################################################################
# Functions
################################################################################

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

error_exit() {
    log "ERROR: $1"
    send_notification "❌ Gitea Backup Failed" "$1"
    exit 1
}

send_notification() {
    if [ "$ENABLE_NOTIFICATIONS" = true ]; then
        local subject="$1"
        local message="$2"

        # Email notification
        if command -v mail &> /dev/null; then
            echo "$message" | mail -s "$subject" "$NOTIFICATION_EMAIL"
        fi

        # Slack notification
        if [ -n "$SLACK_WEBHOOK_URL" ]; then
            curl -X POST -H 'Content-type: application/json' \
                --data "{\"text\":\"${subject}\n${message}\"}" \
                "$SLACK_WEBHOOK_URL" 2>/dev/null || true
        fi
    fi
}

check_prerequisites() {
    log "Checking prerequisites..."

    # Check if Docker is running
    if ! docker ps &> /dev/null; then
        error_exit "Docker is not running"
    fi

    # Check if Gitea container exists
    if ! docker ps -a | grep -q gitea; then
        error_exit "Gitea container not found"
    fi

    # Check disk space (need at least 10GB free)
    local available_space=$(df -BG "$BACKUP_ROOT" | awk 'NR==2 {print $4}' | sed 's/G//')
    if [ "$available_space" -lt 10 ]; then
        error_exit "Insufficient disk space. Available: ${available_space}GB, Required: 10GB"
    fi

    log "Prerequisites check passed"
}

create_backup() {
    log "Starting Gitea backup: ${BACKUP_NAME}"

    cd "$GITEA_DOCKER_COMPOSE_PATH" || error_exit "Cannot access Gitea directory"

    # Create backup directory
    mkdir -p "$BACKUP_DIR"

    # Execute Gitea's built-in backup command
    log "Creating Gitea dump..."
    docker exec gitea /usr/local/bin/gitea dump \
        -c /data/gitea/conf/app.ini \
        -f "/data/${BACKUP_NAME}.zip" \
        --verbose \
        || error_exit "Gitea dump command failed"

    # Copy backup from container to host
    log "Copying backup from container..."
    docker cp "gitea:/data/${BACKUP_NAME}.zip" "${BACKUP_DIR}/" \
        || error_exit "Failed to copy backup from container"

    # Clean up backup file from container
    docker exec gitea rm -f "/data/${BACKUP_NAME}.zip"

    # Create additional database backup (separate from dump)
    log "Creating separate database backup..."
    docker exec gitea-db pg_dump -U gitea gitea > "${BACKUP_DIR}/${BACKUP_NAME}-database.sql" \
        || log "Warning: Separate database backup failed (not critical)"

    # Compress database backup
    gzip "${BACKUP_DIR}/${BACKUP_NAME}-database.sql"

    # Calculate backup size
    local backup_size=$(du -h "${BACKUP_DIR}/${BACKUP_NAME}.zip" | cut -f1)
    log "Backup created successfully. Size: ${backup_size}"

    # Create backup manifest
    create_manifest
}

create_manifest() {
    local manifest_file="${BACKUP_DIR}/${BACKUP_NAME}-manifest.txt"

    cat > "$manifest_file" << EOF
Gitea Backup Manifest
=====================
Backup Date: $(date)
Backup Name: ${BACKUP_NAME}
Organization: Athryan (git.athryan.com)

Files:
------
$(ls -lh "${BACKUP_DIR}/${BACKUP_NAME}"* | awk '{print $9, "-", $5}')

System Information:
-------------------
Hostname: $(hostname)
Gitea Version: $(docker exec gitea /usr/local/bin/gitea --version | head -n1)
PostgreSQL Version: $(docker exec gitea-db psql --version)

Docker Container Status:
------------------------
$(docker ps --filter name=gitea --format "table {{.Names}}\t{{.Status}}\t{{.Size}}")

Repository Count:
-----------------
$(docker exec gitea sqlite3 /data/gitea/gitea.db "SELECT COUNT(*) FROM repository;" 2>/dev/null || echo "N/A")

Backup Integrity:
-----------------
SHA256: $(sha256sum "${BACKUP_DIR}/${BACKUP_NAME}.zip" | awk '{print $1}')
EOF

    log "Manifest created: ${manifest_file}"
}

verify_backup() {
    log "Verifying backup integrity..."

    # Check if backup file exists and is not empty
    if [ ! -s "${BACKUP_DIR}/${BACKUP_NAME}.zip" ]; then
        error_exit "Backup file is empty or does not exist"
    fi

    # Test zip file integrity
    if ! unzip -t "${BACKUP_DIR}/${BACKUP_NAME}.zip" &> /dev/null; then
        error_exit "Backup file is corrupted"
    fi

    log "Backup verification passed"
}

cleanup_old_backups() {
    log "Cleaning up backups older than ${RETENTION_DAYS} days..."

    # Find and delete old backups
    local deleted_count=$(find "$BACKUP_DIR" -name "gitea-backup-*" -type f -mtime +${RETENTION_DAYS} -delete -print | wc -l)

    if [ "$deleted_count" -gt 0 ]; then
        log "Deleted ${deleted_count} old backup files"
    else
        log "No old backups to delete"
    fi

    # Show current backup disk usage
    local backup_size=$(du -sh "$BACKUP_DIR" | cut -f1)
    log "Total backup directory size: ${backup_size}"
}

upload_to_remote() {
    if [ "$ENABLE_REMOTE_BACKUP" = true ]; then
        log "Uploading backup to remote server..."

        # Check if SSH key is configured
        if ! ssh -o BatchMode=yes -o ConnectTimeout=5 "${REMOTE_USER}@${REMOTE_HOST}" exit &>/dev/null; then
            log "Warning: Remote backup failed - SSH connection not available"
            return 1
        fi

        # Upload backup files using rsync
        rsync -avz --progress \
            "${BACKUP_DIR}/${BACKUP_NAME}"* \
            "${REMOTE_USER}@${REMOTE_HOST}:${REMOTE_PATH}/" \
            && log "Remote backup completed successfully" \
            || log "Warning: Remote backup failed"
    fi
}

generate_backup_report() {
    local report="${BACKUP_ROOT}/backup-report.txt"

    cat > "$report" << EOF
Gitea Backup Report - $(date)
======================================

Latest Backup: ${BACKUP_NAME}
Backup Location: ${BACKUP_DIR}
Status: SUCCESS ✓

Recent Backups:
---------------
$(ls -lht "$BACKUP_DIR" | grep "gitea-backup-" | head -5)

Disk Usage:
-----------
Total: $(du -sh "$BACKUP_DIR" | cut -f1)

$(df -h "$BACKUP_ROOT" | awk 'NR==2 {printf "Available: %s / %s (%.0f%% used)\n", $4, $2, ($3/$2)*100}')

Retention Policy: ${RETENTION_DAYS} days
Remote Backup: $([ "$ENABLE_REMOTE_BACKUP" = true ] && echo "Enabled" || echo "Disabled")
EOF

    log "Backup report generated: $report"
}

################################################################################
# Main Execution
################################################################################

main() {
    log "=========================================="
    log "Gitea Backup Script Started"
    log "=========================================="

    # Check if script is run as root or with sudo
    if [ "$EUID" -ne 0 ]; then
        log "Warning: Script not running as root. Some operations may fail."
    fi

    # Run backup process
    check_prerequisites
    create_backup
    verify_backup
    cleanup_old_backups
    upload_to_remote
    generate_backup_report

    log "=========================================="
    log "Backup completed successfully!"
    log "Backup file: ${BACKUP_DIR}/${BACKUP_NAME}.zip"
    log "=========================================="

    send_notification "✅ Gitea Backup Successful" "Backup ${BACKUP_NAME} completed successfully"

    exit 0
}

# Execute main function
main "$@"
