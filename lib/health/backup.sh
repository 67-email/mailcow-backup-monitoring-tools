run_backup_check() {
    printf '\nBACKUP\n'
    printf '%s\n' '------'

    if [[ -r "${BACKUP_STATUS_FILE}" ]]; then
        backup_result="$(read_status_value "${BACKUP_STATUS_FILE}" result)"
        backup_finished="$(read_status_value "${BACKUP_STATUS_FILE}" finished)"
        backup_duration="$(read_status_value "${BACKUP_STATUS_FILE}" duration_seconds)"
        backup_message="$(read_status_value "${BACKUP_STATUS_FILE}" message)"

        printf 'Result:         %s\n' "${backup_result}"
        printf 'Last completed: %s\n' "${backup_finished}"
        printf 'Duration:       %s seconds\n' "${backup_duration}"
        printf 'Message:        %s\n' "${backup_message}"

        if [[ "${backup_result}" == "skipped" ]]; then
            printf '%s Latest backup was skipped: %s\n' \
                "$(status_icon warning)" \
                "${backup_message:-the Restic repository was in use}"
            set_status warning "Latest backup was skipped"
        elif [[ "${backup_result}" != "success" ]]; then
            printf '%s Latest backup did not complete successfully.\n' \
                "$(status_icon warning)"
            set_status warning "Latest backup failed"
        else
            backup_age_seconds="$(
                calculate_age_seconds "${backup_finished}"
            )"

            backup_max_age_seconds="$(
                printf '%s\n' "$((HEALTH_BACKUP_MAX_AGE_HOURS * 3600))"
            )"

            if (( backup_age_seconds > backup_max_age_seconds )); then
                printf '%s Latest backup is older than %s hours.\n' \
                    "$(status_icon warning)" \
                    "${HEALTH_BACKUP_MAX_AGE_HOURS}"
                set_status warning "Latest backup is too old"
            else
                printf '%s Latest backup is recent and successful.\n' \
                    "$(status_icon success)"
            fi
        fi
    else
        printf '%s Backup status file is missing.\n' \
            "$(status_icon error)"
        set_status error "Backup status file is missing"
    fi
}
