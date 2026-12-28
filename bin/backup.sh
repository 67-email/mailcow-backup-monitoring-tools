#!/usr/bin/env bash
set -Eeuo pipefail

source /opt/sixseven/lib/common.sh

readonly CONFIG_FILE="/etc/sixseven/backup.conf"
readonly LOG_FILE="${SIXSEVEN_LOG_DIR}/backup.log"
readonly MAILCOW_LOG_DIR="${SIXSEVEN_LOG_DIR}/mailcow"
readonly STATUS_FILE="${SIXSEVEN_STATE_DIR}/backup.status"
readonly SNAPSHOT_FILE="${SIXSEVEN_STATE_DIR}/latest-snapshot.json"
readonly RESTIC_LOCK_FILE="${SIXSEVEN_STATE_DIR}/restic.lock"

START_EPOCH="$(date +%s)"
START_TIME="$(date --iso-8601=seconds)"

mkdir -p "${SIXSEVEN_LOG_DIR}" "${SIXSEVEN_STATE_DIR}"
exec > >(tee -a "${LOG_FILE}") 2>&1

write_status() {
    local result="$1"
    local message="$2"
    local end_epoch
    local duration

    end_epoch="$(date +%s)"
    duration="$((end_epoch - START_EPOCH))"

    cat > "${STATUS_FILE}" <<STATUS
result=${result}
started=${START_TIME}
finished=$(date --iso-8601=seconds)
duration_seconds=${duration}
message=${message}
STATUS
}

handle_error() {
    local exit_code=$?
    local line_number="${BASH_LINENO[0]:-unknown}"

    log_error "Backup failed at line ${line_number} with exit code ${exit_code}."
    write_status "error" "Backup failed with exit code ${exit_code}"
    exit "${exit_code}"
}

trap handle_error ERR

require_root
require_command docker
require_command find
require_command restic
require_readable_file "${CONFIG_FILE}"

source "${CONFIG_FILE}"

: "${RESTIC_REPOSITORY:?RESTIC_REPOSITORY is not configured}"
: "${RESTIC_PASSWORD_FILE:?RESTIC_PASSWORD_FILE is not configured}"
: "${MAILCOW_DIR:?MAILCOW_DIR is not configured}"
: "${MAILCOW_BACKUP_LOCATION:?MAILCOW_BACKUP_LOCATION is not configured}"
: "${MAILCOW_BACKUP_THREADS:?MAILCOW_BACKUP_THREADS is not configured}"
: "${MAILCOW_LOG_KEEP:?MAILCOW_LOG_KEEP is not configured}"

readonly MAILCOW_BACKUP_SCRIPT="${MAILCOW_DIR}/helper-scripts/backup_and_restore.sh"

if [[ ! -x "${MAILCOW_BACKUP_SCRIPT}" ]]; then
    log_error "Mailcow backup script is missing or not executable: ${MAILCOW_BACKUP_SCRIPT}"
    exit 2
fi

mkdir -p "${MAILCOW_BACKUP_LOCATION}"
chmod 755 "${MAILCOW_BACKUP_LOCATION}"

MAILCOW_LOG_FILE="$(
    create_timestamped_log \
        "${MAILCOW_LOG_DIR}" \
        "backup"
)"
readonly MAILCOW_LOG_FILE

if ! acquire_lock "${RESTIC_LOCK_FILE}"; then
    log_warning "Backup skipped because the Restic repository is currently in use."
    write_status "skipped" "Backup skipped because the Restic repository is in use by another process"
    exit 0
fi
log_info "Backup started."
log_info "Creating Mailcow backup."
log_info "Writing Mailcow log to ${MAILCOW_LOG_FILE}."

if ! (
    cd "${MAILCOW_DIR}"

    MAILCOW_BACKUP_LOCATION="${MAILCOW_BACKUP_LOCATION}" \
    THREADS="${MAILCOW_BACKUP_THREADS}" \
    "${MAILCOW_BACKUP_SCRIPT}" backup all
) > "${MAILCOW_LOG_FILE}" 2>&1; then
    log_error "Mailcow backup failed. See ${MAILCOW_LOG_FILE} for details."
    exit 1
fi

log_info "Mailcow backup completed."

cleanup_old_logs \
    "${MAILCOW_LOG_DIR}" \
    'backup-*.log' \
    "${MAILCOW_LOG_KEEP}"

log_info "Mailcow backup log rotation completed. Keeping the latest ${MAILCOW_LOG_KEEP} logs."

log_info "Uploading backup data to the Restic repository."

backup_paths=(
    "${MAILCOW_BACKUP_LOCATION}"
    /etc
    /root
    /opt/sixseven
)

# Optional: back up additional directories, for example an administrator
# home directory. Provide a whitespace separated list in the configuration.
if [[ -n "${EXTRA_BACKUP_PATHS:-}" ]]; then
    read -r -a extra_paths <<< "${EXTRA_BACKUP_PATHS}"
    backup_paths+=("${extra_paths[@]}")
fi

restic backup \
    --tag sixseven-daily \
    "${backup_paths[@]}"

log_info "Restic snapshot created."

restic snapshots \
    --host "$(hostname -f)" \
    --tag sixseven-daily \
    --latest 1 \
    --json > "${SNAPSHOT_FILE}"

log_info "Removing local Mailcow backup files."

find "${MAILCOW_BACKUP_LOCATION}" \
    -mindepth 1 \
    -maxdepth 1 \
    -exec rm -rf -- {} +

log_info "Local Mailcow backup files removed."

write_status "success" "Backup completed successfully"
log_success "Backup completed successfully."
