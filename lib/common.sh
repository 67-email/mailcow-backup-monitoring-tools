#!/usr/bin/env bash

readonly SIXSEVEN_ROOT="/opt/sixseven"
readonly SIXSEVEN_LOG_DIR="${SIXSEVEN_ROOT}/logs"
readonly SIXSEVEN_STATE_DIR="${SIXSEVEN_ROOT}/state"

timestamp() {
    date '+%Y-%m-%d %H:%M:%S'
}

log() {
    local level="$1"
    shift

    printf '%s [%-7s] %s\n' "$(timestamp)" "${level}" "$*"
}

log_info() {
    log "INFO" "$@"
}

log_success() {
    log "SUCCESS" "$@"
}

log_warning() {
    log "WARNING" "$@"
}

log_error() {
    log "ERROR" "$@"
}

log_debug() {
    log "DEBUG" "$@"
}

require_root() {
    if [[ "${EUID}" -ne 0 ]]; then
        log_error "This script must be run as root."
        exit 2
    fi
}

require_command() {
    local command_name="$1"

    if ! command -v "${command_name}" >/dev/null 2>&1; then
        log_error "Required command is not available: ${command_name}"
        exit 2
    fi
}

require_readable_file() {
    local file_path="$1"

    if [[ ! -r "${file_path}" ]]; then
        log_error "Required file is missing or not readable: ${file_path}"
        exit 2
    fi
}

create_timestamped_log() {
    local log_directory="$1"
    local log_prefix="$2"
    local timestamp_value

    timestamp_value="$(date '+%Y%m%d-%H%M%S')"

    mkdir -p "${log_directory}"

    printf '%s/%s-%s.log\n' \
        "${log_directory}" \
        "${log_prefix}" \
        "${timestamp_value}"
}

cleanup_old_logs() {
    local log_directory="$1"
    local log_pattern="$2"
    local keep_count="$3"
    local log_file
    local -a log_files=()

    if [[ ! "${keep_count}" =~ ^[0-9]+$ ]] || (( keep_count < 1 )); then
        log_error "Invalid log retention value: ${keep_count}"
        return 2
    fi

    if [[ ! -d "${log_directory}" ]]; then
        return 0
    fi

    mapfile -t log_files < <(
        find "${log_directory}" \
            -maxdepth 1 \
            -type f \
            -name "${log_pattern}" \
            -print \
        | sort
    )

    if (( ${#log_files[@]} <= keep_count )); then
        return 0
    fi

    for log_file in "${log_files[@]:0:${#log_files[@]}-keep_count}"; do
        rm -f -- "${log_file}"
    done
}

create_detail_log() {
    local category="$1"
    local prefix="$2"

    create_timestamped_log \
        "${SIXSEVEN_LOG_DIR}/${category}" \
        "${prefix}"
}

acquire_lock() {
    local lock_file="$1"
    local lock_fd="${2:-9}"

    mkdir -p "$(dirname "${lock_file}")"

    eval "exec ${lock_fd}>\"${lock_file}\""

    if ! flock -n "${lock_fd}"; then
        return 1
    fi
}
