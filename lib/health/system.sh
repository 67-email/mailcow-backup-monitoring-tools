run_system_check() {
    printf '\nSYSTEM\n'
    printf '%s\n' '------'

    uptime_text="$(uptime -p)"
    load_average="$(awk '{print $1, $2, $3}' /proc/loadavg)"
    memory_percent="$(free | awk '/^Mem:/ {printf "%.0f", ($3 / $2) * 100}')"
    disk_percent="$(df -P / | awk 'NR == 2 {gsub("%", "", $5); print $5}')"

    printf 'Uptime:        %s\n' "${uptime_text}"
    printf 'Load average:  %s\n' "${load_average}"
    printf 'Memory usage:  %s%%\n' "${memory_percent}"
    printf 'Disk usage:    %s%%\n' "${disk_percent}"

    if (( memory_percent >= HEALTH_MEMORY_WARNING_PERCENT )); then
        printf '%s Memory usage exceeds the configured threshold.\n' \
            "$(status_icon warning)"
        set_status warning "High memory usage"
    else
        printf '%s Memory usage is within limits.\n' \
            "$(status_icon success)"
    fi

    if (( disk_percent >= HEALTH_DISK_WARNING_PERCENT )); then
        printf '%s Disk usage exceeds the configured threshold.\n' \
            "$(status_icon warning)"
        set_status warning "High disk usage"
    else
        printf '%s Disk usage is within limits.\n' \
            "$(status_icon success)"
    fi
}
