run_mailcow_check() {
    printf '\nMAILCOW\n'
    printf '%s\n' '-------'

    mapfile -t all_services < <(
        cd "${MAILCOW_DIR}"
        docker compose config --services
    )

    mapfile -t running_services < <(
        cd "${MAILCOW_DIR}"
        docker compose ps --services --filter status=running
    )

    total_services="${#all_services[@]}"
    running_count="${#running_services[@]}"

    stopped_services=()

    for service_name in "${all_services[@]}"; do
        service_running=false

        for running_service in "${running_services[@]}"; do
            if [[ "${service_name}" == "${running_service}" ]]; then
                service_running=true
                break
            fi
        done

        if [[ "${service_running}" == false ]]; then
            stopped_services+=("${service_name}")
        fi
    done

    stopped_count="${#stopped_services[@]}"

    unhealthy_services=()

    while IFS= read -r container_id; do
        [[ -n "${container_id}" ]] || continue

        service_name="$(
            docker inspect \
                --format '{{ index .Config.Labels "com.docker.compose.service" }}' \
                "${container_id}"
        )"

        container_health="$(
            docker inspect \
                --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' \
                "${container_id}"
        )"

        if [[ "${container_health}" == "unhealthy" ]]; then
            unhealthy_services+=("${service_name}")
        fi
    done < <(
        cd "${MAILCOW_DIR}"
        docker compose ps -q
    )

    queue_count=""
    queue_query_ok=true

    queue_output="$(
        cd "${MAILCOW_DIR}"
        docker compose exec -T postfix-mailcow postqueue -p 2>/dev/null
    )" || queue_query_ok=false

    if [[ "${queue_query_ok}" == true ]]; then
        queue_count="$(
            printf '%s\n' "${queue_output}" |
            awk '/^[A-F0-9][A-F0-9]*[*!]?[[:space:]]/ {count++} END {print count + 0}'
        )"
    fi

    printf 'Running containers: %s/%s\n' \
        "${running_count}" \
        "${total_services}"

    if (( stopped_count > 0 )); then
        printf 'Stopped containers: %s\n' \
            "${stopped_services[*]}"
    fi

    if [[ "${queue_query_ok}" == true ]]; then
        printf 'Mail queue:         %s message(s)\n' "${queue_count}"
    else
        printf 'Mail queue:         unavailable\n'
    fi

    if (( running_count == total_services )); then
        printf '%s All Mailcow containers are running.\n' \
            "$(status_icon success)"
    else
        printf '%s %s Mailcow container(s) are not running: %s\n' \
            "$(status_icon error)" \
            "${stopped_count}" \
            "${stopped_services[*]}"

        set_status error "Mailcow containers are not fully operational"
    fi

    if (( ${#unhealthy_services[@]} == 0 )); then
        printf '%s No unhealthy containers detected.\n' \
            "$(status_icon success)"
    else
        printf '%s Unhealthy containers: %s\n' \
            "$(status_icon error)" \
            "${unhealthy_services[*]}"
        set_status error "Unhealthy Mailcow containers detected"
    fi

    if [[ "${queue_query_ok}" != true ]]; then
        printf '%s Unable to query the Mailcow mail queue.\n' \
            "$(status_icon error)"
        set_status error "Unable to query the Mailcow mail queue"
    elif (( queue_count > 20 )); then
        printf '%s Mail queue contains an unusual number of messages.\n' \
            "$(status_icon warning)"
        set_status warning "Mail queue requires attention"
    else
        printf '%s Mail queue is within limits.\n' \
            "$(status_icon success)"
    fi
}
