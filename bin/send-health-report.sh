#!/usr/bin/env bash
set -Eeuo pipefail

source /opt/sixseven/lib/common.sh

readonly MAIL_CONFIG_FILE="/etc/sixseven/mail.conf"
readonly HEALTH_SCRIPT="/opt/sixseven/bin/health.sh"

readonly HEALTH_STATUS_FILE="${SIXSEVEN_STATE_DIR}/health.status"
readonly HEALTH_REPORT_FILE="${SIXSEVEN_STATE_DIR}/health-report.txt"
readonly NOTIFICATION_STATE_FILE="${SIXSEVEN_STATE_DIR}/health-notification.status"
readonly LOG_FILE="${SIXSEVEN_LOG_DIR}/health-mail.log"

MODE="${1:-normal}"

case "${MODE}" in
    normal|--weekly)
        ;;
    *)
        log_error "Unknown mode: ${MODE}"
        exit 2
        ;;
esac

mkdir -p "${SIXSEVEN_LOG_DIR}" "${SIXSEVEN_STATE_DIR}"
exec > >(tee -a "${LOG_FILE}") 2>&1

require_root
require_command msmtp
require_readable_file "${MAIL_CONFIG_FILE}"

source "${MAIL_CONFIG_FILE}"

: "${HEALTH_MAIL_FROM:?HEALTH_MAIL_FROM is not configured}"
: "${HEALTH_MAIL_TO:?HEALTH_MAIL_TO is not configured}"
: "${EMERGENCY_MAIL_FROM:?EMERGENCY_MAIL_FROM is not configured}"
: "${EMERGENCY_MAIL_TO:?EMERGENCY_MAIL_TO is not configured}"

read_state_value() {
    local key="$1"

    if [[ ! -r "${NOTIFICATION_STATE_FILE}" ]]; then
        return 0
    fi

    awk -F= -v key="${key}" '
        $1 == key {
            sub(/^[^=]*=/, "")
            print
            exit
        }
    ' "${NOTIFICATION_STATE_FILE}"
}

write_notification_state() {
    local last_status="$1"
    local last_warning_date="$2"
    local last_warning_fingerprint="$3"
    local last_error_fingerprint="$4"

    cat > "${NOTIFICATION_STATE_FILE}" <<STATE
last_status=${last_status}
last_warning_date=${last_warning_date}
last_warning_fingerprint=${last_warning_fingerprint}
last_error_fingerprint=${last_error_fingerprint}
updated=$(date --iso-8601=seconds)
STATE
}

send_mail() {
    local account="$1"
    local from_address="$2"
    local to_address="$3"
    local subject="$4"
    local body_file="$5"

    {
        printf 'From: %s\n' "${from_address}"
        printf 'To: %s\n' "${to_address}"
        printf 'Subject: %s\n' "${subject}"
        printf 'MIME-Version: 1.0\n'
        printf 'Content-Type: text/plain; charset=UTF-8\n'
        printf 'Content-Transfer-Encoding: 8bit\n'
        printf '\n'
        cat "${body_file}"
    } | msmtp -a "${account}" "${to_address}"
}

log_info "Running health check."

set +e
"${HEALTH_SCRIPT}" >/dev/null
health_exit_code=$?
set -e

require_readable_file "${HEALTH_STATUS_FILE}"
require_readable_file "${HEALTH_REPORT_FILE}"

health_status="$(
    awk -F= '
        $1 == "result" {
            print $2
            exit
        }
    ' "${HEALTH_STATUS_FILE}"
)"

if [[ "${MODE}" == "--weekly" ]]; then
    case "${health_status}" in
        success)
            subject_status="OK"
            ;;
        warning)
            subject_status="WARNING"
            ;;
        error)
            subject_status="ERROR"
            ;;
        *)
            subject_status="UNKNOWN"
            ;;
    esac

    log_info "Sending weekly health report."

    send_mail \
        "sixseven" \
        "${HEALTH_MAIL_FROM}" \
        "${HEALTH_MAIL_TO}" \
        "sixseven Weekly Health Report - ${subject_status}" \
        "${HEALTH_REPORT_FILE}"

    log_success "Weekly health report sent."

    exit "${health_exit_code}"
fi

previous_status="$(read_state_value last_status)"
last_warning_date="$(read_state_value last_warning_date)"
previous_warning_fingerprint="$(read_state_value last_warning_fingerprint)"
previous_error_fingerprint="$(read_state_value last_error_fingerprint)"

today="$(date '+%Y-%m-%d')"
current_hour="$(date '+%H')"

current_warning_fingerprint=""
current_error_fingerprint=""

if grep -q '^\[WARNING\]' "${HEALTH_REPORT_FILE}"; then
    current_warning_fingerprint="$(
        grep '^\[WARNING\]' "${HEALTH_REPORT_FILE}" |
            sha256sum |
            awk '{print $1}'
    )"
fi

if grep -q '^\[ERROR\]' "${HEALTH_REPORT_FILE}"; then
    current_error_fingerprint="$(
        grep '^\[ERROR\]' "${HEALTH_REPORT_FILE}" |
            sha256sum |
            awk '{print $1}'
    )"
fi

previous_status="${previous_status:-unknown}"
last_warning_date="${last_warning_date:-}"
previous_warning_fingerprint="${previous_warning_fingerprint:-}"
previous_error_fingerprint="${previous_error_fingerprint:-}"

case "${health_status}" in
    success)
        if [[ "${previous_status}" == "error" ]]; then
            log_info "Health status recovered from ERROR to SUCCESS."
            send_mail \
                "emergency" \
                "${EMERGENCY_MAIL_FROM}" \
                "${EMERGENCY_MAIL_TO}" \
                "sixseven Recovery - SUCCESS" \
                "${HEALTH_REPORT_FILE}"
            log_success "Recovery report sent via emergency channel."
        else
            log_info "Health status is SUCCESS. No notification required."
        fi

        write_notification_state \
            "success" \
            "${last_warning_date}" \
            "" \
            ""
        ;;

    warning)
        if [[ "${previous_status}" == "error" ]]; then
            log_info "Health status recovered from ERROR to WARNING."

            send_mail \
                "emergency" \
                "${EMERGENCY_MAIL_FROM}" \
                "${EMERGENCY_MAIL_TO}" \
                "sixseven Recovery - WARNING" \
                "${HEALTH_REPORT_FILE}"

            log_success "Recovery report sent via emergency channel."
        fi

        if [[ "${current_warning_fingerprint}" != "${previous_warning_fingerprint}" ]]; then
            log_info "WARNING state is new or changed. Sending report immediately."

            send_mail \
                "sixseven" \
                "${HEALTH_MAIL_FROM}" \
                "${HEALTH_MAIL_TO}" \
                "sixseven Health Report - WARNING" \
                "${HEALTH_REPORT_FILE}"

            last_warning_date="${today}"
            log_success "New or changed WARNING report sent."

        elif (( 10#${current_hour} >= 9 )) && [[ "${last_warning_date}" != "${today}" ]]; then
            log_info "WARNING state is unchanged. Sending daily report after 09:00."

            send_mail \
                "sixseven" \
                "${HEALTH_MAIL_FROM}" \
                "${HEALTH_MAIL_TO}" \
                "sixseven Health Report - WARNING" \
                "${HEALTH_REPORT_FILE}"

            last_warning_date="${today}"
            log_success "Daily WARNING report sent."

        elif (( 10#${current_hour} < 9 )); then
            log_info "WARNING state is unchanged. Daily report deferred until 09:00."

        else
            log_info "WARNING state is unchanged and already reported today. Skipping."
        fi

        write_notification_state \
            "warning" \
            "${last_warning_date}" \
            "${current_warning_fingerprint}" \
            ""
        ;;

    error)
        if [[ "${previous_status}" != "error" ]]; then
            log_info "New ERROR state detected."

            send_mail \
                "emergency" \
                "${EMERGENCY_MAIL_FROM}" \
                "${EMERGENCY_MAIL_TO}" \
                "sixseven Emergency - ERROR" \
                "${HEALTH_REPORT_FILE}"

            log_success "Emergency ERROR report sent."

        elif [[ "${current_error_fingerprint}" != "${previous_error_fingerprint}" ]]; then
            log_info "ERROR state changed. Sending updated emergency report."

            send_mail \
                "emergency" \
                "${EMERGENCY_MAIL_FROM}" \
                "${EMERGENCY_MAIL_TO}" \
                "sixseven Emergency - ERROR UPDATED" \
                "${HEALTH_REPORT_FILE}"

            log_success "Updated emergency ERROR report sent."

        else
            log_info "ERROR state is unchanged. Emergency notification already sent."
        fi

        write_notification_state \
            "error" \
            "${last_warning_date}" \
            "" \
            "${current_error_fingerprint}"
        ;;

    *)
        log_error "Unknown health status: ${health_status}"
        exit 2
        ;;
esac

exit "${health_exit_code}"
