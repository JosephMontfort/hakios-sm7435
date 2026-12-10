# Xiaomi POCO X6 5G (`garnet`, SM7435-AB)

HakiOS iOS 27 (`common`) device package for the **Xiaomi POCO X6 5G** (`garnet`, Qualcomm Snapdragon 7s Gen 2 / `SM7435-AB` "parrot").

The legacy iOS 16.5 device repository remains untouched on the `main` branch.

## Files

- `board.dts` — Board description for `garnet` (panel, PMIC buttons, RTC, ADSP, screen/loader/UEFI, boot defaults).
- `soc.dtsi` — SoC register map for `sm7435` (clocks, display, TLMM, SPMI, SMMU, IPC, RPMh, Adreno 710, TSENS, EPSS, platform).
- `uefi/` — Mu-Silicium UEFI port (`garnetPkg`, `garnet.toml`, `apply.sh`, `export.sh`).
- `pull-firmware.sh` — Extracts vendor firmware from Android over `adb` (never committed).

## Verified vs. Unverified Gaps

The following hardware parameters are verified from `live_fdt.dts`, `uefi/files/`, and the working iOS 16.5 port:
- Platform memory/GIC/UFS (`0x00400000` / `0x1B000000`, GIC `0x17200000` / `0x17260000`, UFS `0x01d84000`)
- UEFI (`fd-base = 0xA7100000`, `fd-size = 0x300000`, `header-version = 4`, `fb-base = 0xB8000000`, `flip-region = 0x2b00000`)
- TLMM (`0x0f100000`), SPMI v7 bus 0 (`0x0c400000`), RPMh (`0x17a20000`, `cmd-db 0x80860000`), IPC/SMEM (`0x80900000`), ADSP (`0x9f500000`, `0x03100000`)
- CPUFreq EPSS (`0x17d91000`, 4+4 cores), TSENS (`0x0c263000`, `0x0c265000`), PMIC buttons/RTC (`0x013`, `0x188`, `0x061`)
- Adreno 710 addresses in `soc.dtsi` (`gpu`, `gmu`, `gpucc`, `cx-misc`, `rscc`, `smmu`, `pdc`, `qfprom`, `tsens`)

The following items are **unverified gaps** (not present in local device tree / driver files) and are intentionally left out of active `features` rather than guessed:
- **Display clock offsets** (`gcc-disp-ahb-cbcr`, `dispcc-mdss-gdscr`, `dispcc-mdss-ahb-cbcr` from `gcc-parrot.c` / `dispcc-parrot.c`): `backlight` is set to `"soft"` until verified.
- **Touch QUP1 SE3 clock votes** (`vote-register`, `votes` from `gcc-parrot.c`) and **FocalTech FT3683G** driver support in `common`.
- **Speaker TDM pin function** (`sound-function` from `pinctrl-parrot.c`) and Garnet PA reset/spksw GPIOs (`43`, `34`, `106`).
- **Adreno 710** (`gpu-a710` / Gen 7_3_0) driver support in `common`.
- **LPASS / Camera** subsystem offsets (`parrot-audio.dtsi`, `parrot-camera.dtsi`).
