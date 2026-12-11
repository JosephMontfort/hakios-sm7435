#!/bin/bash
# garnet-boot.sh - Interactive HakiOS iOS 27 boot manager for POCO X6 5G (garnet / SM7435-AB)
#
# Automatically handles fastboot staging, resident ramdisk uploads, DeviceTree identity,
# live logging, and kernel returns without cold reboots.

set -u
cd "$(dirname "$(readlink -f "$0")")" || exit 1

if [ -d "/data/data/com.termux/files/usr/tmp" ]; then
    export TMPDIR="/data/data/com.termux/files/usr/tmp"
elif [ -z "${TMPDIR:-}" ] || [ ! -d "${TMPDIR:-}" ]; then
    export TMPDIR="/tmp"
fi
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-$TMPDIR}"

chmod +x ./xl 2>/dev/null || true
[ -f "xnuloader/mkpayload.py" ] && chmod +x xnuloader/mkpayload.py 2>/dev/null || true
[ -f "xnuloader/mkidentity.py" ] && chmod +x xnuloader/mkidentity.py 2>/dev/null || true

CYAN=$'\033[0;36m'
GREEN=$'\033[1;32m'
YELLOW=$'\033[1;33m'
RED=$'\033[1;31m'
BOLD=$'\033[1m'
RESET=$'\033[0m'
SEP='============================================================'
DIV='------------------------------------------------------------'

DEFAULT_ARGS="cpus=8 bootcpu=7 cpufreq=1 ddr=2 buttons=1 battery=1 adsp=1 touchscreen=1 launchd_unsecure_cache=1 gpu_recover=1"
DIAG_ARGS="bootcpu=7 buttons=1 battery=1 touchscreen=1 launchd_unsecure_cache=1"

find_file() {
    for p in "$@"; do
        [ -n "$p" ] && [ -f "$p" ] && { printf '%s' "$p"; return 0; }
    done
    return 1
}

check_prerequisites() {
    if ! command -v python3 >/dev/null 2>&1 && ! command -v python >/dev/null 2>&1; then
        printf '%berror: Python 3 is required by xl and payload tools but is not installed.%b\n' "${RED}" "${RESET}"
        if [ -d "/data/data/com.termux" ]; then
            printf '  pkg install python\n'
        else
            printf '  sudo apt install python3\n'
        fi
        exit 1
    fi
}

show_menu() {
    command -v clear >/dev/null && [ -n "${TERM:-}" ] && clear
    printf '%b\n' "${CYAN}${SEP}${RESET}"
    printf '%b   HakiOS iOS 27 Boot Manager - POCO X6 5G (garnet)%b\n' "${BOLD}" "${RESET}"
    printf '%b\n' "${CYAN}${SEP}${RESET}"
    printf '%bDirectory : %b%s\n' "${CYAN}" "${RESET}" "$PWD"

    local kernel ramdisk rootrd devtree
    kernel=$(find_file "${XL_KERNEL:-}" "mach.development.bcm2837" "prebuilt/mach.development.bcm2837" || true)
    if [ -n "$kernel" ]; then
        printf '%bKernel    : %b%s (%b✓ Found%b)\n' "${CYAN}" "${RESET}" "$kernel" "${GREEN}" "${RESET}"
    else
        printf '%bKernel    : %bmach.development.bcm2837 (%b✗ Missing%b)\n' "${CYAN}" "${RESET}" "${RED}" "${RESET}"
    fi

    ramdisk=$(find_file "userland/system.apfs" "system.apfs" || true)
    if [ -n "$ramdisk" ]; then
        printf '%bSystem RD : %b%s (%s, %b✓ Found%b)\n' "${CYAN}" "${RESET}" "$ramdisk" "$(du -h "$ramdisk" 2>/dev/null | cut -f1)" "${GREEN}" "${RESET}"
    else
        printf '%bSystem RD : %buserland/system.apfs (%b✗ Missing - place system.apfs here or in userland/%b)\n' "${CYAN}" "${RESET}" "${YELLOW}" "${RESET}"
    fi

    rootrd=$(find_file "userland/root26-darwin.apfs" "root26-darwin.apfs" "userland/root.apfs" || true)
    if [ -n "$rootrd" ]; then
        printf '%bRoot RD   : %b%s (%s, %b✓ Found%b)\n' "${CYAN}" "${RESET}" "$rootrd" "$(du -h "$rootrd" 2>/dev/null | cut -f1)" "${GREEN}" "${RESET}"
    else
        printf '%bRoot RD   : %buserland/root26-darwin.apfs (%b✗ Missing%b)\n' "${CYAN}" "${RESET}" "${YELLOW}" "${RESET}"
    fi

    devtree=$(find_file "userland/identity.blob" "identity.blob" "userland/DeviceTree.bin" "DeviceTree.bin" || true)
    if [ -n "$devtree" ]; then
        printf '%bIdentity  : %b%s (%b✓ Found%b)\n' "${CYAN}" "${RESET}" "$devtree" "${GREEN}" "${RESET}"
    else
        printf '%bIdentity  : %bDeviceTree.bin (%b✗ Missing - Darwin will not start without it%b)\n' "${CYAN}" "${RESET}" "${YELLOW}" "${RESET}"
    fi

    printf '%b\n' "${CYAN}${DIV}${RESET}"
    printf '  %b1)%b Push System Ramdisk (system.apfs)\n' "${GREEN}" "${RESET}"
    printf '  %b2)%b Boot HakiOS iOS 27 (Release)\n' "${GREEN}" "${RESET}"
    printf '  %b3)%b Boot HakiOS iOS 27 (Verbose Log)\n' "${GREEN}" "${RESET}"
    printf '  %b4)%b Boot HakiOS iOS 27 (Diagnostic Minimal - no cpufreq/ddr/adsp)\n' "${GREEN}" "${RESET}"
    printf '  %b5)%b Boot HakiOS iOS 27 (Custom Boot Arguments)\n' "${GREEN}" "${RESET}"
    printf '  %b6)%b Return to XNU Loader (Stop current iOS session)\n' "${GREEN}" "${RESET}"
    printf '  %b7)%b Fetch Loader / Kernel Log\n' "${GREEN}" "${RESET}"
    printf '  %b0)%b Exit\n' "${GREEN}" "${RESET}"
    printf '%b\n' "${CYAN}${SEP}${RESET}"
}

need_xl() {
    if [ ! -x ./xl ]; then
        printf '%berror: ./xl not found or not executable.%b\n' "${RED}" "${RESET}"
        return 1
    fi
}

check_loader() {
    local st
    st="$(./xl state 2>/dev/null || echo "absent")"
    if [ "$st" = "loader" ]; then
        return 0
    fi
    if [ "$st" = "absent" ] || [ -z "$st" ]; then
        printf '%berror: no fastboot device detected. Connect device in fastboot mode.%b\n' "${RED}" "${RESET}"
    else
        printf '%bDevice is not in loader state (current state: %s).%b\n' "${YELLOW}" "$st" "${RESET}"
        echo "If device is in stock fastboot mode, boot the loader first:"
        echo "  fastboot boot garnet-ios27-boot.img"
    fi
    return 1
}

push_ramdisk() {
    need_xl || return 1
    local ramdisk
    ramdisk=$(find_file "userland/system.apfs" "system.apfs" || true)
    if [ -z "$ramdisk" ]; then
        printf '%berror: system.apfs not found in . or userland/!%b\n' "${RED}" "${RESET}"
        return 1
    fi
    check_loader || return 1
    printf '%bPushing system ramdisk (%s) to resident memory...%b\n' "${CYAN}" "$ramdisk" "${RESET}"
    ./xl ramdisk "$ramdisk"
}

return_to_loader() {
    need_xl || return 1
    printf '%bRequesting XNU kernel to stop and return to loader...%b\n' "${CYAN}" "${RESET}"
    if ./xl stop; then
        printf '%bKernel returned to resident loader. Resident ramdisk is preserved in RAM.%b\n' "${GREEN}" "${RESET}"
    else
        printf '%bNotice: Phone may already be in loader mode or disconnected.%b\n' "${YELLOW}" "${RESET}"
    fi
}

fetch_log_now() {
    need_xl || return 1

    mkdir -p logs

    local stamp logfile status

    stamp="$(date +%Y%m%d-%H%M%S-%N)"
    logfile="logs/garnet-loader-kernel-$stamp.txt"

    printf '\nFetching loader/kernel log...\n'
    printf 'Saving to: %s\n\n' "$logfile"

    ./xl log > "$logfile" 2>&1
    status=$?

    if [ -s "$logfile" ]; then
        printf '\nLog output saved: %s\n' "$logfile"
        printf 'Size: '
        du -h "$logfile" | cut -f1
    else
        printf '\n[WARNING] xl log produced no output. Exit status: %s\n' "$status" >> "$logfile"
        printf 'No log data received. Check USB loader connection.\n'
    fi

    return "$status"
}

boot_system() {
    local args="$1"
    local with_log="$2"
    local stamp logfile run_pid key kernel

    need_xl || return 1
    check_loader || return 1

    kernel=$(find_file "${XL_KERNEL:-}" "mach.development.bcm2837" "prebuilt/mach.development.bcm2837" || true)
    [ -n "$kernel" ] && export XL_KERNEL="$kernel"

    printf '%bBooting HakiOS iOS 27 with args: %s%b\n' "${CYAN}" "$args" "${RESET}"
    : "${XL_SECS:=900}"
    export XL_SECS

    if [ "$with_log" = "1" ]; then
        mkdir -p logs
        stamp="$(date +%Y%m%d-%H%M%S)"
        logfile="logs/garnet-ios27-boot-$stamp.txt"

        printf '%bLive log active. Press %bS%b to save log and detach.%b\n' "${YELLOW}" "${BOLD}" "${YELLOW}" "${RESET}"
        printf '%bNote: Detaching log keeps iOS running. Use Option 6 to return to loader.%b\n' "${CYAN}" "${RESET}"

        local latest_full="logs/$stamp-run.log"
        XL_FOLLOW=1 XL_CMDLINE="$args" ./xl run > "$latest_full" 2>&1 &
        run_pid=$!

        trap 'kill "$run_pid" 2>/dev/null' INT TERM
        while read -t 0.05 -n 1000 _; do :; done 2>/dev/null

        while kill -0 "$run_pid" 2>/dev/null; do
            local latest_live
            latest_live=$(ls -t logs/*-run.log.live 2>/dev/null | head -n 1)
            if [ -n "$latest_live" ] && [ -s "$latest_live" ]; then
                cp -f "$latest_live" "$logfile" 2>/dev/null
            fi
            if [ -t 0 ]; then
                key=""
                if read -t 1 -n 1 -s key 2>/dev/null; then
                    if [ "$key" = "s" ] || [ "$key" = "S" ]; then
                        printf '\n%bDetaching from log stream... iOS continues running on device.%b\n' "${GREEN}" "${RESET}"
                        kill "$run_pid" 2>/dev/null
                        wait "$run_pid" 2>/dev/null || true
                        break
                    fi
                fi
            else
                sleep 1
            fi
        done
        trap - INT TERM
        wait "$run_pid" 2>/dev/null || true

        if [ -s "logs/last.log" ]; then
            cp -f "logs/last.log" "$logfile" 2>/dev/null
        else
            local final_cand
            final_cand=$(ls -t logs/*-run.log.live logs/*-run.log 2>/dev/null | head -n 1)
            if [ -n "$final_cand" ] && [ -s "$final_cand" ]; then
                cp -f "$final_cand" "$logfile" 2>/dev/null
            fi
        fi

        if [ -f "$logfile" ] && [ -s "$logfile" ]; then
            printf '%bLog saved: %s (%s)%b\n' "${GREEN}" "$logfile" "$(du -h "$logfile" 2>/dev/null | cut -f1)" "${RESET}"
            if [ -d "/storage/emulated/0/Download" ]; then
                cp -f "$logfile" "/storage/emulated/0/Download/$(basename "$logfile")" 2>/dev/null || true
                printf '%bExported copy: %s%b\n' "${CYAN}" "/storage/emulated/0/Download/$(basename "$logfile")" "${RESET}"
            fi
        fi
    else
        XL_CMDLINE="$args" ./xl run
    fi
}

check_prerequisites

while true; do
    show_menu
    read -r -p "$(printf '%bSelect option [0-7]: %b' "${YELLOW}" "${RESET}")" choice || exit 0
    case "$choice" in
        1) push_ramdisk ;;
        2) boot_system "$DEFAULT_ARGS" 0 ;;
        3) boot_system "-v $DEFAULT_ARGS" 1 ;;
        4) boot_system "-v $DIAG_ARGS" 1 ;;
        5)
            read -r -e -i "-v $DEFAULT_ARGS " -p "Edit boot args: " custom
            [ -z "$custom" ] && custom="-v $DEFAULT_ARGS"
            boot_system "$custom" 1
            ;;
        6) return_to_loader ;;
        7) fetch_log_now ;;
        0) echo "Exiting."; exit 0 ;;
        *) printf '%bInvalid selection.%b\n' "${RED}" "${RESET}" ;;
    esac
    sleep 1
done
