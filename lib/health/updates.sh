run_updates_check() {
    printf '\nUPDATES\n'
    printf '%s\n' '-------'

    # Collect Debian package update information

    update_count="$(
        apt-get \
            -s \
            -o Debug::NoLocking=1 \
            upgrade 2>/dev/null |
            awk '/^Inst / {count++} END {print count + 0}'
    )"

    security_update_count="$(
        apt-get \
            -s \
            -o Debug::NoLocking=1 \
            upgrade 2>/dev/null |
            awk '/^Inst / && /Debian-Security|security\.debian\.org|-security/ {count++} END {print count + 0}'
    )"

    # Collect Mailcow update information

    mailcow_update_status="unknown"

    if (
        cd "${MAILCOW_DIR}"
        ./update.sh --check >/dev/null 2>&1
    ); then
        mailcow_update_exit_code=0
    else
        mailcow_update_exit_code=$?
    fi


    case "${mailcow_update_exit_code}" in
        0)
            mailcow_update_status="available"
            ;;
        3)
            mailcow_update_status="current"
            ;;
        *)
            mailcow_update_status="unknown"
            ;;
    esac

    # Print facts

    printf 'Available package updates: %s\n' "${update_count}"
    printf 'Security updates:          %s\n' "${security_update_count}"
    printf 'Mailcow update:            %s\n' "${mailcow_update_status}"

    # Evaluate Debian updates

    if (( update_count > 0 )); then
        printf '%s %s package update(s) are available.\n' \
            "$(status_icon warning)" \
            "${update_count}"
        set_status warning "Package updates are available"
    else
        printf '%s No package updates are currently available.\n' \
            "$(status_icon success)"
    fi

    # Evaluate security updates

    if (( security_update_count > 0 )); then
        printf '%s %s security update(s) are available.\n' \
            "$(status_icon warning)" \
            "${security_update_count}"
        set_status warning "Security updates are available"
    else
        printf '%s No security updates are currently available.\n' \
            "$(status_icon success)"
    fi

    # Evaluate Mailcow updates

    case "${mailcow_update_status}" in
        available)
            printf '%s A Mailcow update is available.\n' \
                "$(status_icon warning)"
            set_status warning "Mailcow update is available"
            ;;
        current)
            printf '%s Mailcow is up to date.\n' \
                "$(status_icon success)"
            ;;
        unknown)
            printf '%s Mailcow update status could not be determined.\n' \
                "$(status_icon warning)"
            set_status warning "Mailcow update status could not be determined"
            ;;
    esac

    # Evaluate reboot requirement

    if [[ -e /var/run/reboot-required ]]; then
        printf '%s A system reboot is required.\n' \
            "$(status_icon warning)"
        set_status warning "System reboot is required"
    else
        printf '%s No system reboot is required.\n' \
            "$(status_icon success)"
    fi
}
