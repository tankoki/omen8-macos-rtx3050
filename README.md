# HP OMEN 8 macOS Tahoe 适配分支（RTX 3050 + SoundWire RT1316/RT711）

本仓库基于上游项目 [`sourire0/omen8-macos`](https://github.com/sourire0/omen8-macos) Fork 适配，面向同为 **Core i5-12500H**、但采用 **RTX 3050 Laptop GPU** 与 **SoundWire RT1316/RT711 + Intel DMIC** 声卡的 HP OMEN 8 机型。

> **重要提示**：[`efi/full/EFI`](efi/full/EFI) 中的 `config.plist` 已完成脱敏（`MLB`、`SystemSerialNumber`、`SystemUUID`、`ROM` 已清空），**使用前请务必自行生成 `MacBookPro16,2` 三码并先在 U 盘验证**。

## 与上游 `sourire0/omen8-macos` 的主要差异

| 项目 | 上游 `sourire0/omen8-macos` | 本分支 `tankoki/omen8-macos-rtx3050` |
| --- | --- | --- |
| 独显 | RTX 3060 Laptop（`10de:2520` / `228e`） | **RTX 3050 Laptop（`10de:25a2` / `2291`）**，定制 `OmenGT.kext` 新增 `OmenXeAccelReserve` / `OmenXeNVRMReserve` 与 `0x030200` 支持 |
| 声卡 | ALC245 + `AppleALC.kext` + `SimpleHDA` + `HPIPC4Audio.driver` | **Intel cAVS 2.5 SoundWire（`8086:51c8`）+ RT1316 (Link 3) / RT711 (Link 0) + Intel DMIC**，使用 `AudShim.kext` + `XeSpeakers.driver`（源自 [`Hackintosh-XPS13Plus-IrisXe-Tahoe`](https://github.com/JulioNectar/Hackintosh-XPS13Plus-IrisXe-Tahoe)） |
| 核显 | `WhateverXe 0.9.0`（上游 OMEN 补丁） | **`WhateverXe 0.9.0` 定制 `DispWake` / `DC9PwrOff` 构建**，补丁见 [`patches/WhateverXe-0.9.0-OMEN8-DispWake.patch`](patches/WhateverXe-0.9.0-OMEN8-DispWake.patch) |
| Wi-Fi / 隔空投送 | `AirportItlwm.kext` | **`ForbiddenItlwm.kext (0.8.0-alpha.1)` + `BTLEAdvFixup.kext` + `-btleadv`**（禁用 `IntelBTPatcher.kext`） |
| S0ix 深度睡眠 | `S0ixStandby`（基础配置） | **`S0ixStandby 0.10.9` + `DeepIdleInputWake 1.1.1`** + `-nodisplaysleepDC6 -s0ixgpureset -s0ixrefclk -s0ixd3` |
| 系统验证基线 | macOS Tahoe `26.7.4` | macOS Tahoe `26.7.4`（Build `25G429`），OpenCore `1.0.9 RELEASE` |

## 本分支新增 / 更新内容入口

- **完整安装与适配记录**：[`docs/omen8-rtx3050-tahoe.md`](docs/omen8-rtx3050-tahoe.md)
- **完整脱敏 EFI（177 个文件，`ocvalidate 1.0.9` 零错误）**：[`efi/full/EFI`](efi/full/EFI) · [`efi/OMEN8-reference.plist`](efi/OMEN8-reference.plist) · [`efi/SHA256.json`](efi/SHA256.json)
- **RTX 3050 定制 `OmenGT` 源码与产物**：[`src/gt/`](src/gt/) · [`components/current/OmenGT.kext`](components/current/OmenGT.kext)
- **SoundWire 音频 HAL 插件**：[`components/current/XeSpeakers.driver`](components/current/XeSpeakers.driver)（`components/current/HPIPC4Audio.driver` 为上游 ALC245 机型保留，本机 SoundWire 方案不使用）
- **`WhateverXe 0.9.0 DispWake` 源码补丁**：[`patches/WhateverXe-0.9.0-OMEN8-DispWake.patch`](patches/WhateverXe-0.9.0-OMEN8-DispWake.patch)
- **通用安装脚本（无硬编码用户/路径）**：
  - 安装 RTX 3050 版 `OmenGT.kext` 并自动备份/重建 `AuxiliaryKernelExtensions.kc`：`sudo zsh scripts/install-omengt-rtx3050.sh`
  - 安装 `local.omen.xe` 系统服务与 sudoers 规则（自动适配当前用户）：`sudo zsh scripts/install-omen-mux-services.sh`

## 快速部署摘要

1. 备份现有 EFI，将 [`efi/full/EFI`](efi/full/EFI) 写入测试 U 盘，使用 GenSMBIOS 填入自己生成的 `MacBookPro16,2` 三码（`MLB`、`SystemSerialNumber`、`SystemUUID`、`ROM`）。
2. 系统安装完成后，按需安装 `WhateverXe-Graphics 0.4.6` 与 NullMoth `3.4.1` 用户态/内核图形包。
3. 复制 `components/current/XeSpeakers.driver` 到 `/Library/Audio/Plug-Ins/HAL/`（`chown -R root:wheel` 后重启 `coreaudiod` 或重启系统）。
4. 运行 `sudo zsh scripts/install-omengt-rtx3050.sh` 与 `sudo zsh scripts/install-omen-mux-services.sh` 完成 RTX 3050 `OmenGT.kext` 与 OMEN MUX 权限服务安装。
5. **维护提醒**：切勿同时启用 `IntelBTPatcher.kext` 与 `BTLEAdvFixup.kext`；切勿安装 `AppleALC` / `SimpleHDA` 或注入 `layout-id`；系统增量升级前建议临时移除 `-btleadv`。

---

## 上游项目说明与致谢

本仓库完整保留了上游 [`sourire0/omen8-macos`](https://github.com/sourire0/omen8-macos) 的历史文档、工程手册、源码与补丁：

- [上游工程手册](docs/engineering.md) · [2026-12-20 更新记录](docs/2026-12-20-update.md) · [Windows 制作启动盘教程](docs/install-from-windows.md) · [构建说明](docs/build.md) · [v0.2.0 历史说明](docs/v0.2.0.md)
- 上游核心依赖致谢：[`sourire0/omen8-macos`](https://github.com/sourire0/omen8-macos)、[`b00t0x/WhateverXe`](https://github.com/b00t0x/WhateverXe)、[`b00t0x/WhateverXe-Graphics`](https://github.com/b00t0x/WhateverXe-Graphics)、[`b00t0x/AMFIAnchor`](https://github.com/b00t0x/AMFIAnchor)、[`JulioNectar/Hackintosh-XPS13Plus-IrisXe-Tahoe`](https://github.com/JulioNectar/Hackintosh-XPS13Plus-IrisXe-Tahoe)、[`retropineaple/ForbiddenItlwm`](https://github.com/retropineaple/ForbiddenItlwm)、[`labrouss/S0ixStandby`](https://github.com/labrouss/S0ixStandby)、[`acidanthera/OpenCorePkg`](https://github.com/acidanthera/OpenCorePkg)。
