#!/bin/bash

################################################################################
# Gitea Restore Script
# Organization: Athryan (git.athryan.com)
# Description: Restores Gitea from backup
################################################################################

set -e

# Configuration
BACKUP_DIR="/opt/gitea-backup/backups"
GITEA_DOCKER_COMPOSE_PATH="/opt/gitea"
LOG_FILE="/opt/gitea-backup/restore.log"

################################################################################
# Functions
################################################################################

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

error_exit() {
    log "ERROR: $1"
    exit 1
}

list_backups() {
    log "Available backups:"
    echo ""
    ls -lht "$BACKUP_DIR" | grep "gitea-backup-.*\.zip$" | nl
    echo ""
}

select_backup() {
    list_backups

    echo -n "Enter the backup filename to restore (e.g., gitea-backup-20250119_020000.zip): "
    read BACKUP_FILE

    BACKUP_PATH="${BACKUP_DIR}/${BACKUP_FILE}"

    if [ ! -f "$BACKUP_PATH" ]; then
        error_exit "Backup file not found: $BACKUP_PATH"
    fi

    log "Selected backup: $BACKUP_FILE"
}

confirm_restore() {
    echo ""
    echo "⚠️  WARNING ⚠️"
    echo "============================================"
    echo "This will REPLACE all current Gitea data!"
    echo "All repositories, users, and settings will be overwritten."
    echo "Backup file: $BACKUP_FILE"
    echo "============================================"
    echo ""
    echo -n "Are you absolutely sure you want to continue? (type 'yes' to proceed): "
    read CONFIRMATION

    if [ "$CONFIRMATION" != "yes" ]; then
        log "Restore cancelled by user"
        exit 0
    fi
}

stop_gitea() {
    log "Stopping Gitea services..."
    cd "$GITEA_DOCKER_COMPOSE_PATH" || error_exit "Cannot access Gitea directory"

    docker-compose down || error_exit "Failed to stop Gitea services"
    log "Gitea services stopped"
}

backup_current_data() {
    log "Creating backup of current data before restore..."

    if [ -d "${GITEA_DOCKER_COMPOSE_PATH}/data" ]; then
        local emergency_backup="${BACKUP_DIR}/pre-restore-backup-$(date +%Y%m%d_%H%M%S).tar.gz"
        tar -czf "$emergency_backup" -C "$GITEA_DOCKER_COMPOSE_PATH" data/ \
            && log "Emergency backup created: $emergency_backup" \
            || log "Warning: Could not create emergency backup"
    fi
}

clear_current_data() {
    log "Clearing current Gitea data..."

    if [ -d "${GITEA_DOCKER_COMPOSE_PATH}/data" ]; then
        rm -rf "${GITEA_DOCKER_COMPOSE_PATH}/data"/*
        log "Current data cleared"
    fi
}

restore_from_backup() {
    log "Restoring from backup: $BACKUP_FILE"

    # Extract backup to temp directory
    local temp_dir=$(mktemp -d)
    log "Extracting backup to temporary directory..."

    unzip -q "$BACKUP_PATH" -d "$temp_dir" || error_exit "Failed to extract backup"

    # Find the gitea-dump directory
    local dump_dir=$(find "$temp_dir" -type d -name "gitea-dump-*" | head -n1)

    if [ -z "$dump_dir" ]; then
        error_exit "Could not find gitea-dump directory in backup"
    fi

    log "Found dump directory: $dump_dir"

    # Restore data
    if [ -d "${dump_dir}/data" ]; then
        log "Restoring data directory..."
        cp -r "${dump_dir}/data/"* "${GITEA_DOCKER_COMPOSE_PATH}/data/"
    fi

    # Restore custom directory
    if [ -d "${dump_dir}/custom" ]; then
        log "Restoring custom directory..."
        mkdir -p "${GITEA_DOCKER_COMPOSE_PATH}/data/gitea"
        cp -r "${dump_dir}/custom" "${GITEA_DOCKER_COMPOSE_PATH}/data/gitea/"
    fi

    # Restore configuration
    if [ -f "${dump_dir}/app.ini" ]; then
        log "Restoring configuration..."
        mkdir -p "${GITEA_DOCKER_COMPOSE_PATH}/data/gitea/conf"
        cp "${dump_dir}/app.ini" "${GITEA_DOCKER_COMPOSE_PATH}/data/gitea/conf/"
    fi

    # Restore repositories
    if [ -d "${dump_dir}/repos" ]; then
        log "Restoring repositories..."
        mkdir -p "${GITEA_DOCKER_COMPOSE_PATH}/data/git/repositories"
        cp -r "${dump_dir}/repos/"* "${GITEA_DOCKER_COMPOSE_PATH}/data/git/repositories/"
    fi

    # Clean up temp directory
    rm -rf "$temp_dir"

    log "Data restoration completed"
}

restore_database() {
    log "Restoring database..."

    # Start only the database container
    cd "$GITEA_DOCKER_COMPOSE_PATH"
    docker-compose up -d db
    sleep 10  # Wait for database to be ready

    # Find database backup
    local db_backup="${BACKUP_DIR}/${BACKUP_FILE%-*.zip}-database.sql.gz"

    if [ -f "$db_backup" ]; then
        log "Found separate database backup, restoring..."

        # Drop and recreate database
        docker exec gitea-db psql -U gitea -c "DROP DATABASE IF EXISTS gitea;"
        docker exec gitea-db psql -U gitea -c "CREATE DATABASE gitea OWNER gitea;"

        # Restore database
        gunzip -c "$db_backup" | docker exec -i gitea-db psql -U gitea gitea \
            && log "Database restored successfully" \
            || log "Warning: Database restore had issues"
    else
        log "No separate database backup found, database should be in main dump"
    fi
}

fix_permissions() {
    log "Fixing file permissions..."

    # Fix ownership
    sudo chown -R 1000:1000 "${GITEA_DOCKER_COMPOSE_PATH}/data"

    log "Permissions fixed"
}

start_gitea() {
    log "Starting Gitea services..."

    cd "$GITEA_DOCKER_COMPOSE_PATH"
    docker-compose up -d || error_exit "Failed to start Gitea services"

    log "Waiting for Gitea to start..."
    sleep 15

    # Check if Gitea is running
    if docker ps | grep -q gitea; then
        log "Gitea services started successfully"
    else
        error_exit "Gitea failed to start"
    fi
}

verify_restore() {
    log "Verifying restore..."

    # Check if web interface is accessible
    if curl -f -s -o /dev/null http://localhost:3000; then
        log "✓ Web interface is accessible"
    else
        log "⚠ Warning: Web interface not accessible yet (may need more time)"
    fi

    # Check database connection
    if docker exec gitea-db psql -U gitea -d gitea -c "SELECT 1;" &>/dev/null; then
        log "✓ Database connection successful"
    else
        log "✗ Database connection failed"
    fi

    log "Restore verification completed"
}

################################################################################
# Main Execution
################################################################################

main() {
    log "=========================================="
    log "Gitea Restore Script Started"
    log "=========================================="

    # Check if running as root
    if [ "$EUID" -ne 0 ]; then
        error_exit "This script must be run as root or with sudo"
    fi

    # Select backup to restore
    select_backup

    # Confirm before proceeding
    confirm_restore

    # Execute restore process
    stop_gitea
    backup_current_data
    clear_current_data
    restore_from_backup
    restore_database
    fix_permissions
    start_gitea
    verify_restore

    log "=========================================="
    log "Restore completed successfully!"
    log "Please verify your Gitea instance at: https://git.athryan.com"
    log "=========================================="

    echo ""
    echo "Next steps:"
    echo "1. Access https://git.athryan.com in your browser"
    echo "2. Login with your administrator account"
    echo "3. Verify that repositories and users are restored correctly"
    echo "4. Check logs: docker-compose logs -f"

    exit 0
}

# Execute main function
main "$@"
