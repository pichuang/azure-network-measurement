#!/bin/bash

# Source this script to set two environment variables in the current Bash shell.
# Executing it only prints the values; neither mode changes network settings.
update_source_ip() {
    # Replace these example defaults with your own addresses, or pass overrides.
    local private_ip="${SOURCE_PRIVATE_IP:-10.0.0.3}"
    local public_ip="${SOURCE_PUBLIC_IP:-203.0.113.1}"

    while (( $# )); do
        case "$1" in
            --private-source-ip|--public-source-ip)
                if [[ -z "${2:-}" || "$2" == -* ]]; then
                    printf 'Error: %s requires an IP address.\n' "$1" >&2
                    break
                fi
                if [[ "$1" == --private-source-ip ]]; then
                    private_ip="$2"
                else
                    public_ip="$2"
                fi
                shift 2
                ;;
            *)
                printf 'Error: unknown argument: %s\n' "$1" >&2
                break
                ;;
        esac
    done

    if (( $# )); then
        printf 'Usage: source ./update-source-ip.sh [--private-source-ip IP] [--public-source-ip IP]\n' >&2
        return 1
    fi

    export SOURCE_PRIVATE_IP="$private_ip" SOURCE_PUBLIC_IP="$public_ip"
    printf 'SOURCE_PRIVATE_IP: %s\nSOURCE_PUBLIC_IP: %s\n' "$SOURCE_PRIVATE_IP" "$SOURCE_PUBLIC_IP"
}

if ! update_source_ip "$@"; then
    unset -f update_source_ip
    if [[ "${BASH_SOURCE[0]}" != "$0" ]]; then
        return 1
    fi
    exit 1
fi
unset -f update_source_ip
