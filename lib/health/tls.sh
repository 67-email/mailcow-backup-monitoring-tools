run_tls_check() {
    printf '\nTLS CERTIFICATE\n'
    printf '%s\n' '---------------'

    if [[ -r "${TLS_CERT_FILE}" ]]; then
        certificate_expiry="$(
            openssl x509 \
                -in "${TLS_CERT_FILE}" \
                -noout \
                -enddate |
                cut -d= -f2-
        )"

        certificate_expiry_epoch="$(date -d "${certificate_expiry}" +%s)"
        certificate_days_left="$(
            printf '%s\n' \
                "$(((certificate_expiry_epoch - $(date +%s)) / 86400))"
        )"

        printf 'Expires:        %s\n' "${certificate_expiry}"
        printf 'Days remaining: %s\n' "${certificate_days_left}"

        if (( certificate_days_left < 0 )); then
            printf '%s TLS certificate has expired.\n' \
                "$(status_icon error)"
            set_status error "TLS certificate has expired"
        elif (( certificate_days_left <= HEALTH_TLS_WARNING_DAYS )); then
            printf '%s TLS certificate expires soon.\n' \
                "$(status_icon warning)"
            set_status warning "TLS certificate expires soon"
        else
            printf '%s TLS certificate is valid.\n' \
                "$(status_icon success)"
        fi
    else
        printf '%s TLS certificate file is missing.\n' \
            "$(status_icon error)"
        set_status error "TLS certificate file is missing"
    fi
}
