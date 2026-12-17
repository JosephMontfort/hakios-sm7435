#!/system/bin/sh
# Run on the phone's Android as root (Termux: su -c "sh pull-gcc.sh"). It saves what the clock controller (GCC) says about
# the touch's serial engine (QUP1 SE3, 0xa8c000) so that board.dts can be told right: the three CBCRs the touch driver
# writes, the registers around them, and the voted branch-enable registers. Send back /sdcard/Download/garnet-gcc.txt.
OUT=/sdcard/Download/garnet-gcc.txt
GCC=0x100000
: > $OUT
echo "# date $(date)" >> $OUT
# 1) the kernel's own register view, when it has one
for d in /sys/kernel/debug/regmap/*clock-controller* /sys/kernel/debug/regmap/*gcc*; do
  [ -r "$d/registers" ] && { echo "## $d/registers" >> $OUT; cat "$d/registers" >> $OUT; }
done
# 2) /dev/mem through dd, 4 bytes at a time, for the offsets of interest
rd() { dd if=/dev/mem bs=4 count=1 skip=$(( ($GCC + $1) / 4 )) 2>/dev/null | od -An -tx4 | tr -d ' \n'; }
echo "## /dev/mem (offset: value)" >> $OUT
for o in 0x28004 0x28008 0x283a8 0x283ac 0x283b0 0x283b4 0x283b8 0x52008 0x5200c 0x52010 0x52014 0x52018 0x62008 0x6200c 0x62010 0x62014 0x62018; do
  echo "$o: $(rd $o)" >> $OUT
done
# 3) the clocks as the kernel names them (enable counts, rates), the touch's in particular
grep -E "qupv3_wrap1_(s3|m_ahb|s_ahb|core)" /sys/kernel/debug/clk/clk_summary >> $OUT 2>/dev/null
ls /sys/kernel/debug/clk 2>/dev/null | grep -E "qupv3_wrap1_s3|qupv3_wrap1_m_ahb|qupv3_wrap1_s_ahb" >> $OUT
echo "saved to $OUT ($(wc -l < $OUT) lines)"
