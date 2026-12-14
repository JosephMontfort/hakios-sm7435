#!/bin/bash
# Pull POCO X6 5G (garnet) vendor firmware out of Android into fw-*/ directories.
# The phone must be connected via adb with Android running.
set -e
cd "$(dirname "$0")/../.."
pull() {
	local dir=$1; shift
	mkdir -p "$dir"
	for f in "$@"; do adb pull "$f" "$dir/" >/dev/null 2>&1 || echo "pull-firmware.sh: $f: not on phone"; done
	echo "pull-firmware.sh: $dir: $(ls -1 "$dir" | wc -l | tr -d ' ') files"
}
adb get-state >/dev/null

# GPU: Adreno 710 (SM7435-AB)
pull fw-gpu /vendor/firmware/gen71100_gmu.bin /vendor/firmware/a702_gmu.bin /vendor/firmware/a702_sqe.fw /vendor/firmware/a702_zap.mdt /vendor/firmware/a702_zap.b00 /vendor/firmware/a702_zap.b01 /vendor/firmware/a702_zap.b02

# Audio: ADSP
pull fw-audio /vendor/firmware_mnt/image/adsp.mdt $(for i in $(seq -w 2 36); do echo /vendor/firmware_mnt/image/adsp.b$i; done)

# Haptic: AW8697 / Awinic
pull fw-haptic /vendor/firmware/aw8697_haptic.bin

# Modem
pull fw-modem /vendor/firmware_mnt/image/modem.mdt $(for i in $(seq -w 0 28); do echo /vendor/firmware_mnt/image/modem.b$i; done)
mkdir -p fw-modem/image && adb pull /vendor/firmware_mnt/image fw-modem/ >/dev/null 2>&1 || true

# Wi-Fi: the WPSS DSP's signed image, which on this phone lives under the radio's own prefix
# (remoteproc-wpss, firmware-name "adrastea/wpss.mdt") and not at the top of image/ as on the
# first phone: wpss.mdt and every segment beside it, the board data the firmware is sent (the
# phone picks one of the bdwlan.* matrix by board id: bdwlan.102 here) and the regulatory
# database. Names are kept as they are on the phone; userland/build.sh installs them as fw/.
pull fw-wifi /vendor/firmware_mnt/image/adrastea/wpss.mdt /vendor/firmware_mnt/image/adrastea/wpss.b00 \
	/vendor/firmware_mnt/image/adrastea/wpss.b01 /vendor/firmware_mnt/image/adrastea/wpss.b02 \
	/vendor/firmware_mnt/image/adrastea/wpss.b03 /vendor/firmware_mnt/image/adrastea/wpss.b04 \
	/vendor/firmware_mnt/image/adrastea/wpss.b05 /vendor/firmware_mnt/image/adrastea/wpss.b06 \
	/vendor/firmware_mnt/image/adrastea/wpss.b07 /vendor/firmware_mnt/image/adrastea/wpss.b08 \
	/vendor/firmware_mnt/image/adrastea/wpss.b09 /vendor/firmware_mnt/image/adrastea/wpss.b10 \
	/vendor/firmware_mnt/image/adrastea/bdwlan.102 /vendor/firmware_mnt/image/adrastea/bd_n16i.bin \
	/vendor/firmware_mnt/image/adrastea/regdb.bin

echo "pull-firmware.sh: done"
