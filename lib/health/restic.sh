run_restic_check() {
    printf '\nRESTIC REPOSITORY\n'
    printf '%s\n' '-----------------'

    restic_snapshot_json="$(
        restic snapshots \
            --host "$(hostname -f)" \
            --tag sixseven-daily \
            --latest 1 \
            --json \
            2>/dev/null
    )" || restic_snapshot_json=""

    if [[ -z "${restic_snapshot_json}" ]]; then
        printf 'Repository:      unreachable or unavailable\n'
        printf 'Latest snapshot: unavailable\n'
        printf 'Snapshot time:   unavailable\n'

        printf '%s Restic repository could not be queried.\n' \
            "$(status_icon error)"

        set_status error "Restic repository could not be queried"
        return
    fi

    restic_snapshot_id="$(
        printf '%s\n' "${restic_snapshot_json}" |
            sed -n 's/.*"short_id":"\([^"]*\)".*/\1/p' |
            head -n 1
    )"

    restic_snapshot_time="$(
        printf '%s\n' "${restic_snapshot_json}" |
            sed -n 's/.*"time":"\([^"]*\)".*/\1/p' |
            head -n 1
    )"

    printf 'Repository:      reachable\n'
    printf 'Latest snapshot: %s\n' "${restic_snapshot_id:-unknown}"
    printf 'Snapshot time:   %s\n' "${restic_snapshot_time:-unknown}"

    if [[ -z "${restic_snapshot_id}" || -z "${restic_snapshot_time}" ]]; then
        printf '%s No valid production snapshot was found.\n' \
            "$(status_icon error)"

        set_status error "No valid Restic snapshot was found"
        return
    fi

    restic_snapshot_age="$(
        calculate_age_seconds "${restic_snapshot_time}"
    )"

    restic_max_age="$(
        printf '%s\n' "$((HEALTH_BACKUP_MAX_AGE_HOURS * 3600))"
    )"

    if (( restic_snapshot_age > restic_max_age )); then
        printf '%s Latest Restic snapshot is older than %s hours.\n' \
            "$(status_icon warning)" \
            "${HEALTH_BACKUP_MAX_AGE_HOURS}"

        set_status warning "Latest Restic snapshot is too old"
    else
        printf '%s Restic repository is reachable and the latest snapshot is current.\n' \
            "$(status_icon success)"
    fi
}
