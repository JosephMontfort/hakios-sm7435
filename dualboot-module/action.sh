#!/system/bin/sh
MODDIR=${0%/*}
BIN="$MODDIR/system/bin/hakios-dualboot"
[ -x "$BIN" ] || BIN="/system/bin/hakios-dualboot"

echo "=========================================="
echo " HakiOS Garnet Dual-Boot Manager (Safe)"
echo "=========================================="
"$BIN" status
echo "------------------------------------------"
echo "Volume Up   : Boot iOS 27 (Switch to Slot B)"
echo "Volume Down : Setup / Update DSU + Flash boot_b"
echo "Wait 8s     : Read last iOS boot log & exit"
echo "Return to Android: Vol Down + Power -> fastboot set_active a && fastboot reboot"
echo "------------------------------------------"

choice=""
end=$(( $(date +%s) + 8 ))
while [ "$(date +%s)" -lt "$end" ]; do
  ev=$(timeout 1 getevent -lqc 1 2>/dev/null || true)
  case "$ev" in
    *KEY_VOLUMEUP*DOWN*) choice="ios"; break ;;
    *KEY_VOLUMEDOWN*DOWN*) choice="setup"; break ;;
  esac
done

case "$choice" in
  ios)
    echo ">> Booting iOS 27 (Slot B)..."
    "$BIN" boot-ios
    ;;
  setup)
    echo ">> Installing DSU (system.apfs)..."
    "$BIN" install-dsu
    echo ">> Flashing garnet-ios27-dualboot.img to boot_b..."
    "$BIN" flash-boot-b
    echo ">> Done! Tap WebUI or Action -> Vol Up to reboot into iOS."
    ;;
  *)
    echo ">> No key pressed. Checking persistent dual-boot log..."
    "$BIN" read-log 2>/dev/null || true
    ;;
esac
