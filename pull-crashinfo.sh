#!/system/bin/sh
# Run on the phone's Android, as root, right after a boot that ended in Qualcomm's crash dump (Termux: su -c "sh pull-crashinfo.sh").
# Saves what Android remembers of why the last reset happened. Send back /sdcard/Download/garnet-crashinfo.txt.
OUT=/sdcard/Download/garnet-crashinfo.txt
: > $OUT
{
echo "# $(date)"
echo "## properties"; getprop | grep -iE "bootreason|boot_reason|restart|reset|warm|abnormal|dload|crash|panic|wdog"
echo "## cmdline (reason-like words)"; tr ' ' '\n' < /proc/cmdline | grep -iE "reason|reset|warm|dload|crash|abnormal|pon|restart"
echo "## pstore"; ls -la /sys/fs/pstore 2>&1
for f in /sys/fs/pstore/*; do [ -f "$f" ] && { echo "-- $f"; tail -n 150 "$f"; }; done
echo "## last_kmsg"; tail -n 120 /proc/last_kmsg 2>&1
echo "## tzdbg"; ls /sys/kernel/debug/tzdbg 2>&1
for f in /sys/kernel/debug/tzdbg/*; do [ -f "$f" ] && { echo "-- $f"; head -c 16000 "$f" | strings; }; done
echo "## dmesg (reset-like lines)"; dmesg | grep -iE "reset|reason|pon_|xpu|tz_|hyp|wdog|watchdog|dload|abnormal|crash|restart|panic|smmu fault|bus error|nonsecure" | head -100
echo "## modem state now"; cat /sys/class/remoteproc/*/state 2>&1; cat /sys/class/remoteproc/*/name 2>&1
} >> $OUT 2>&1
echo "saved to $OUT ($(wc -l < $OUT) lines)"
