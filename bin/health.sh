#!/usr/bin/env bash
set -Eeuo pipefail

source /opt/sixseven/lib/common.sh

source /opt/sixseven/lib/health/system.sh
source /opt/sixseven/lib/health/mailcow.sh
source /opt/sixseven/lib/health/backup.sh
source /opt/sixseven/lib/health/restic.sh
source /opt/sixseven/lib/health/maintenance.sh
source /opt/sixseven/lib/health/tls.sh
source /opt/sixseven/lib/health/updates.sh

readonly BACKUP_CONFIG_FILE="/etc/sixseven/backup.conf"
readonly HEALTH_CONFIG_FILE="/etc/sixseven/health.conf"

readonly LOG_FILE="${SIXSEVEN_LOG_DIR}/health.log"
readonly STATUS_FILE="${SIXSEVEN_STATE_DIR}/health.status"
readonly REPORT_FILE="${SIXSEVEN_STATE_DIR}/health-report.txt"

START_EPOCH="$(date +%s)"
START_TIME="$(date --iso-8601=seconds)"

overall_status="success"
overall_message="All checks passed"

warning_count=0
error_count=0

mkdir -p "${SIXSEVEN_LOG_DIR}" "${SIXSEVEN_STATE_DIR}"
exec > >(tee -a "${LOG_FILE}") 2>&1

set_status() {
    local new_status="$1"
    local message="$2"

    case "${new_status}" in
        error)
            ((++error_count))
            overall_status="error"
            overall_message="${message}"
            ;;
        warning)
            ((++warning_count))
            if [[ "${overall_status}" != "error" ]]; then
                overall_status="warning"
                overall_message="${message}"
            fi
            ;;
    esac
}

status_icon() {
    case "$1" in
        success) printf '[OK]' ;;
        warning) printf '[WARNING]' ;;
        error)   printf '[ERROR]' ;;
        *)       printf '[UNKNOWN]' ;;
    esac
}

read_status_value() {
    local file_path="$1"
    local key="$2"

    awk -F= -v key="${key}" '
        $1 == key {
            sub(/^[^=]*=/, "")
            print
            exit
        }
    ' "${file_path}"
}

calculate_age_seconds() {
    local timestamp_value="$1"
    local timestamp_epoch

    timestamp_epoch="$(
        date -d "${timestamp_value}" +%s 2>/dev/null
    )" || return 1

    printf '%s\n' "$(( $(date +%s) - timestamp_epoch ))"
}

write_final_status() {
    local end_epoch
    local duration

    end_epoch="$(date +%s)"
    duration="$((end_epoch - START_EPOCH))"

    cat > "${STATUS_FILE}" <<STATUS
result=${overall_status}
started=${START_TIME}
finished=$(date --iso-8601=seconds)
duration_seconds=${duration}
message=${overall_message}
report=${REPORT_FILE}
STATUS
}

handle_error() {
    local exit_code=$?
    local line_number="${BASH_LINENO[0]:-unknown}"

    log_error \
        "Health check failed at line ${line_number} with exit code ${exit_code}."

    overall_status="error"
    overall_message="Health check execution failed"

    write_final_status
    exit 2
}

trap handle_error ERR

require_root
require_command apt-get
require_command docker
require_command openssl
require_command restic

require_readable_file "${BACKUP_CONFIG_FILE}"
require_readable_file "${HEALTH_CONFIG_FILE}"

source "${BACKUP_CONFIG_FILE}"
source "${HEALTH_CONFIG_FILE}"

: "${MAILCOW_DIR:?MAILCOW_DIR is not configured}"
: "${HEALTH_BACKUP_MAX_AGE_HOURS:?HEALTH_BACKUP_MAX_AGE_HOURS is not configured}"
: "${HEALTH_MAINTENANCE_MAX_AGE_DAYS:?HEALTH_MAINTENANCE_MAX_AGE_DAYS is not configured}"
: "${HEALTH_TLS_WARNING_DAYS:?HEALTH_TLS_WARNING_DAYS is not configured}"
: "${HEALTH_DISK_WARNING_PERCENT:?HEALTH_DISK_WARNING_PERCENT is not configured}"
: "${HEALTH_MEMORY_WARNING_PERCENT:?HEALTH_MEMORY_WARNING_PERCENT is not configured}"

readonly BACKUP_STATUS_FILE="${SIXSEVEN_STATE_DIR}/backup.status"
readonly MAINTENANCE_STATUS_FILE="${SIXSEVEN_STATE_DIR}/maintenance.status"
readonly TLS_CERT_FILE="${MAILCOW_DIR}/data/assets/ssl/cert.pem"

log_info "Health check started."

{
    printf 'sixseven Mail Server Health Report\n'
    printf '==================================\n'
    printf 'Generated: %s\n' "$(date --iso-8601=seconds)"
    printf 'Hostname:  %s\n' "$(hostname -f)"

    run_system_check
    run_mailcow_check
    run_backup_check
    run_restic_check
    run_maintenance_check
    run_tls_check
    run_updates_check

    printf '\nOVERALL STATUS\n'
    printf '%s\n' '--------------'

    case "${overall_status}" in
        success)
            overall_message="All checks passed"
            ;;
        warning)
            overall_message="${warning_count} check(s) require attention"
            ;;
        error)
            overall_message="${error_count} error(s), ${warning_count} warning(s)"
            ;;
    esac

    printf '%s %s\n' \
        "$(status_icon "${overall_status}")" \
        "${overall_message}"

} > "${REPORT_FILE}"

write_final_status

log_info "Health report written to ${REPORT_FILE}."
log_info "Overall status: ${overall_status}."
log_success "Health check completed."

cat "${REPORT_FILE}"

case "${overall_status}" in
    success) exit 0 ;;
    warning) exit 1 ;;
    error)   exit 2 ;;
esac
