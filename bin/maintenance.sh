#!/usr/bin/env bash
set -Eeuo pipefail

source /opt/sixseven/lib/common.sh

readonly CONFIG_FILE="/etc/sixseven/backup.conf"
readonly LOG_FILE="${SIXSEVEN_LOG_DIR}/maintenance.log"
readonly STATUS_FILE="${SIXSEVEN_STATE_DIR}/maintenance.status"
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

    log_error "Maintenance failed at line ${line_number} with exit code ${exit_code}."
    write_status "error" "Maintenance failed with exit code ${exit_code}"
    exit "${exit_code}"
}

trap handle_error ERR

require_root
require_command restic
require_readable_file "${CONFIG_FILE}"

source "${CONFIG_FILE}"

: "${RESTIC_REPOSITORY:?RESTIC_REPOSITORY is not configured}"
: "${RESTIC_PASSWORD_FILE:?RESTIC_PASSWORD_FILE is not configured}"
: "${RESTIC_KEEP_DAILY:?RESTIC_KEEP_DAILY is not configured}"
: "${RESTIC_KEEP_WEEKLY:?RESTIC_KEEP_WEEKLY is not configured}"
: "${RESTIC_KEEP_MONTHLY:?RESTIC_KEEP_MONTHLY is not configured}"
: "${RESTIC_CHECK_READ_DATA_SUBSET:?RESTIC_CHECK_READ_DATA_SUBSET is not configured}"
: "${RESTIC_LOG_KEEP:?RESTIC_LOG_KEEP is not configured}"

RESTIC_FORGET_LOG="$(create_detail_log restic forget)"
readonly RESTIC_FORGET_LOG

RESTIC_CHECK_LOG="$(create_detail_log restic check)"
readonly RESTIC_CHECK_LOG

if ! acquire_lock "${RESTIC_LOCK_FILE}"; then
    log_info "Maintenance skipped because the Restic repository is currently in use."
    exit 0
fi
log_info "Restic maintenance started."

log_info "Applying retention policy: daily=${RESTIC_KEEP_DAILY}, weekly=${RESTIC_KEEP_WEEKLY}, monthly=${RESTIC_KEEP_MONTHLY}."
log_info "Restic forget log: ${RESTIC_FORGET_LOG}"

if ! restic forget \
    --host "$(hostname -f)" \
    --tag sixseven-daily \
    --keep-daily "${RESTIC_KEEP_DAILY}" \
    --keep-weekly "${RESTIC_KEEP_WEEKLY}" \
    --keep-monthly "${RESTIC_KEEP_MONTHLY}" \
    --prune \
    > "${RESTIC_FORGET_LOG}" 2>&1
then
    log_error "Retention policy failed. See ${RESTIC_FORGET_LOG}."
    exit 1
fi

log_info "Retention policy completed."

log_info "Checking repository integrity using data subset ${RESTIC_CHECK_READ_DATA_SUBSET}."
log_info "Restic check log: ${RESTIC_CHECK_LOG}"

if ! restic check \
    --read-data-subset="${RESTIC_CHECK_READ_DATA_SUBSET}" \
    > "${RESTIC_CHECK_LOG}" 2>&1
then
    log_error "Repository integrity check failed. See ${RESTIC_CHECK_LOG}."
    exit 1
fi

log_info "Repository integrity check completed."

cleanup_old_logs \
    "${SIXSEVEN_LOG_DIR}/restic" \
    '*.log' \
    "${RESTIC_LOG_KEEP}"

log_info "Restic log rotation completed. Keeping the latest ${RESTIC_LOG_KEEP} logs."

write_status "success" "Restic maintenance completed successfully"
log_success "Restic maintenance completed successfully."
