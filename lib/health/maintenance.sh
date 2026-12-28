run_maintenance_check() {
    printf '\nMAINTENANCE\n'
    printf '%s\n' '-----------'

    if [[ -r "${MAINTENANCE_STATUS_FILE}" ]]; then
        maintenance_result="$(
            read_status_value "${MAINTENANCE_STATUS_FILE}" result
        )"

        maintenance_finished="$(
            read_status_value "${MAINTENANCE_STATUS_FILE}" finished
        )"

        maintenance_duration="$(
            read_status_value "${MAINTENANCE_STATUS_FILE}" duration_seconds
        )"

        printf 'Result:         %s\n' "${maintenance_result}"
        printf 'Last completed: %s\n' "${maintenance_finished}"
        printf 'Duration:       %s seconds\n' "${maintenance_duration}"

        if [[ "${maintenance_result}" != "success" ]]; then
            printf '%s Latest maintenance run failed.\n' \
                "$(status_icon warning)"
            set_status warning "Latest maintenance run failed"
        else
            maintenance_age_seconds="$(
                calculate_age_seconds "${maintenance_finished}"
            )"

            maintenance_max_age_seconds="$(
                printf '%s\n' \
                    "$((HEALTH_MAINTENANCE_MAX_AGE_DAYS * 86400))"
            )"

            if (( maintenance_age_seconds > maintenance_max_age_seconds )); then
                printf '%s Maintenance is older than %s days.\n' \
                    "$(status_icon warning)" \
                    "${HEALTH_MAINTENANCE_MAX_AGE_DAYS}"
                set_status warning "Repository maintenance is overdue"
            else
                printf '%s Repository maintenance is current.\n' \
                    "$(status_icon success)"
            fi
        fi
    else
        printf '%s Maintenance status file is missing.\n' \
            "$(status_icon warning)"
        set_status warning "Maintenance status file is missing"
    fi
}
