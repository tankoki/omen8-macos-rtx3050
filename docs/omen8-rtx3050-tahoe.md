# HP OMEN 8（i5-12500H + RTX 3050 + SoundWire RT1316/RT711）macOS Tahoe 26.7.4 安装与适配记录

> 更新日期：2026-12-31  
> 本分支基于 [`sourire0/omen8-macos`](https://github.com/sourire0/omen8-macos) 适配，针对 **RTX 3050 Laptop GPU** 与 **SoundWire RT1316/RT711 + Intel DMIC** 声卡硬件差异完成定制、脱敏与验证。

---

## 1. 硬件配置与系统环境

| 项目 | 规格 / 信息 |
| --- | --- |
| 机型 | HP OMEN 8 笔记本（主板 Subsystem `103c:8a4e`） |
| CPU | Intel Core i5-12500H（Alder Lake-H） |
| 内存 | 16 GB |
| 核显 | Intel Iris Xe Graphics（`8086:46a6`，1536 MB，Metal 2） |
| 独显 | NVIDIA GeForce RTX 3050 Laptop GPU（`10de:25a2`，4 GB，Metal 4，GA107）+ NVIDIA HDA（`10de:2291`） |
| 内置屏幕 | 1080p 60Hz / 40Hz 面板（BOE `DisplayVendorID-9e5` / `DisplayProductID-9b7`） |
| 无线 / 蓝牙 | Intel AX211（Wi-Fi `8086:51f0` + Bluetooth `8087:0033`） |
| 声卡 | Intel cAVS 2.5 Audio DSP（`8086:51c8`）+ Realtek RT1316 SoundWire 功放（Link 3）+ RT711（Link 0）+ Intel DMIC |
| 系统版本 | macOS Tahoe `26.7.4`（Build `25G429`） |
| SMBIOS | `MacBookPro16,2`（仓库内公开 EFI 已清空三码，使用前请自行生成填入） |
| 引导程序 | OpenCore `1.0.9 RELEASE`（`REL-109-2026-12-18`） |

---

## 2. 安装与适配全过程

### 阶段一：基础引导、USB 定制、触控板与亮度
- **USB 映射**：使用定制 `UTBMap.kext`（`HS10` 对应内置蓝牙）。
- **触控板**：使用 `OmenI2C-51E8.kext` + `VoodooI2C 2.9.1` 组合，并在 `boot-args` 中加入 `-vi2c-force-polling`（触控板正常工作所必需）。
- **背光调节**：使用 `SSDT-PNLF.aml`、`BrightnessKeys.kext`，并在 `boot-args` 中加入 `nvrmacpibl=1`（确保 RTX 3050 直连模式下亮度控制正常）。

### 阶段二：Wi-Fi、蓝牙与隔空投送（AirDrop）
- 使用 `ForbiddenItlwm.kext (0.8.0-alpha.1)` 驱动 AX211 Wi-Fi，搭配 `BTLEAdvFixup.kext (0.9.14)` 与 `-btleadv` 启用隔空投送（AWDL 已验证：`ItlwmAWDLBuildCheck = "verified"`）。
- 蓝牙使用 `IntelBluetoothFirmware.kext (2.5.1)` + `BlueToolFixup.kext (2.7.3)`。
- **关键避坑**：**必须禁用 `IntelBTPatcher.kext`**，防止与 `BTLEAdvFixup.kext` 冲突引发 Lilu 内核崩溃。

### 阶段三：SoundWire 声卡与内置麦克风（与上游主要差异 1）
上游仓库机型使用 ALC245 声卡（`AppleALC.kext` + `SimpleHDA` + `HPIPC4Audio.driver`）。本分支实机为 **Intel cAVS 2.5 SoundWire (`8086:51c8`) + RT1316 (Link 3) / RT711 (Link 0) + Intel DMIC**，改用来自 [`Hackintosh-XPS13Plus-IrisXe-Tahoe`](https://github.com/JulioNectar/Hackintosh-XPS13Plus-IrisXe-Tahoe) 的定制方案：
- 内核驱动：`EFI/OC/Kexts/AudShim.kext`（已包含在 `efi/full/EFI` 中，匹配 `0x51c88086`，适配 Link 3 立体声 RT1316 功放与 Intel DMIC）。
- 用户态插件：`components/current/XeSpeakers.driver`（安装到 `/Library/Audio/Plug-Ins/HAL/XeSpeakers.driver`，设备显示名称为 `内置扬声器` / `内置麦克风`）。
- 实测外放与麦克风录音均正常。

### 阶段四：双显卡加速、RTX 3050 定制 `OmenGT.kext` 与三模式切换（与上游主要差异 2）
- **核显驱动**：`WhateverXe.kext`（定制 `0.9.0` `DispWake` / `DC9PwrOff` 版本，补丁见 [`patches/WhateverXe-0.9.0-OMEN8-DispWake.patch`](../patches/WhateverXe-0.9.0-OMEN8-DispWake.patch)）+ `WhateverXe-Graphics 0.4.6`（`AppleIntelTGLCompat.kext`、`AppleIntelTGLGraphics.kext`、`AppleIntelTGLGraphicsFramebuffer.kext`）。
- **独显驱动**：NullMoth `3.4.1`（`NVRM.kext`、`NVAccel.kext`、`NVRMFB.kext`、`NVRMAGDC.kext`、`NMXAudio.kext`、`NMTrustList.kext`）与 `AMFIAnchor 0.1.2`。
- **RTX 3050 定制 `OmenGT.kext`**：
  - 将上游默认的 RTX 3060 设备 ID（`0x252010de` / `0x228e10de`）替换为本机 RTX 3050（`0x25a210de` / `0x229110de`）。
  - 在 `Info.plist` 中新增 `OmenXeAccelReserve` 与 `OmenXeNVRMReserve` 占位匹配项，并在 `OmenGT.cpp` 中补充 `0x030200` 3D class-code 支持。
  - 源码位于 [`src/gt/`](../src/gt/)，预编译产物位于 [`components/current/OmenGT.kext`](../components/current/OmenGT.kext)。
  - 可通过通用安装脚本安装到 `/Library/Extensions/OmenGT.kext` 并自动备份/重建 `AuxiliaryKernelExtensions.kc`：
    ```zsh
    sudo zsh scripts/install-omengt-rtx3050.sh
    ```
- **OMEN MUX 权限与服务**：
  - 预编译组件位于 [`components/current/`](../components/current/)（`local.omen.xe`、`local.omen.xe.plist`、`OMEN MUX.app`）。
  - 使用通用脚本安装系统服务与 sudoers 规则（自动识别当前 `sudo` 执行用户，仅放行 6 条固定 `sysctl`/`pmset` 免密命令）：
    ```zsh
    sudo zsh scripts/install-omen-mux-services.sh
    ```
  - 若从源码重新编译 `local.omen.xe`，请按当前用户 UID（如 `id -u`）编译。
- **三模式验证**：
  - **纯核显模式**：`nvram omen-xe-mode=XE1`，仅加载 Intel Iris Xe（1536 MB，Metal 2），完全屏蔽 RTX 3050。
  - **混合模式**：核显负责内屏显示合成，RTX 3050 在线提供 Metal 4 / 4 GB 独立显存与外接独显口能力。
  - **独显直连模式**：RTX 3050 直接驱动内屏（1080p @ 60Hz，Metal 4）。

### 阶段五：S0ix 深度睡眠与 `WhateverXe 0.9.0 DispWake` 唤醒修复
1. **问题 1（唤醒内核崩溃 `r113 EL-null` / `tglHostCSBFatal`）**：
   - 原因：启用 `SSDT-DEEPIDLE.aml` 但未加载 `S0ixStandby.kext` 且缺少 `-nodisplaysleepDC6`。
   - 处理：加入 `S0ixStandby.kext (0.10.9)`、`DeepIdleInputWake.kext (1.1.1)` 以及 `-nodisplaysleepDC6`。
2. **问题 2（背光亮起但黑屏并继续 `r113 EL-null` 崩溃）**：
   - 原因：`S0ixStandby 0.10.9` 默认仅在 Tiger Lake 上启用唤醒时 GT Reset，Alder Lake（`0x46a6`）默认关闭。
   - 处理：在 `boot-args` 中新增 **`-s0ixgpureset`**（并补充 `-s0ixrefclk -s0ixd3` 协同控制参考时钟与 D3 电源状态）。
3. **问题 3（原版 `WhateverXe 0.9.0` 唤醒黑屏）**：
   - 原因：原版 `WhateverXe 0.9.0` 缺少 Display 13 S0ix DC9 电源关闭与唤醒恢复补丁。
   - 处理：在 `WhateverXe 0.9.0` 源码基础上移植 `DC9PwrOff` / `DispWake` / `omen_panel_identity` 等修改（完整补丁见 [`patches/WhateverXe-0.9.0-OMEN8-DispWake.patch`](../patches/WhateverXe-0.9.0-OMEN8-DispWake.patch)）。
4. **验证结果**：
   - `Sleep count = 1`、`Last sleep type = 7`（Deep Idle）
   - `GPU reset = done in 48 us (engines ready 0x3)`
   - 无内核崩溃、无黑屏，深度睡眠与唤醒稳定通过。

### 阶段六：OpenCore `1.0.9 RELEASE` 与公开 EFI 配置
- 引导二进制使用 **`OpenCore 1.0.9 RELEASE`**（`BOOTx64.efi`、`OpenCore.efi`、`OpenRuntime.efi`、`OpenCanopy.efi`、`ResetNvramEntry.efi`）。
- 关闭控制台调试输出（`Misc -> Debug`: `Target=0`、`DisplayLevel=0`、`AppleDebug=False`、`ApplePanic=False`，保留 `DisableWatchDog=True`），并从 `boot-args` 移除 `-v`。
- 为方便首次 U 盘验证，仓库内的公开 `config.plist` **默认保持 `ShowPicker=True`**、`HideAuxiliary=True`、`Timeout=5`；日常稳定后如需静默启动，可自行改为 `ShowPicker=False`（开机按住 `Esc` 仍可唤出启动菜单）。
- 补齐 OC `1.0.9` schema 字段并通过 `plutil -lint` 与 `ocvalidate`（`No issues found.`）校验。

### 阶段七：已知现象与使用经验
1. **开机登录页绿色横条与壁纸偏色**：
   - 原因：macOS Tahoe 默认动态航拍视频壁纸（`WallpaperAerialsExtension` + `VTDecoderXPCService`）在 `26.7.4` + `WhateverXe` 路径下解码异常，对应 `WhateverXe` Issue `#358` / `#344`。
   - 缓解：切换为纯静态图片或纯色壁纸。
2. **独显直连桌面流畅度不如核显**：
   - 原因：NullMoth `3.4.1` 走 `Metal -> SPIR-V -> Vulkan -> Mesa NVK -> NVRM` 多层转译，日常内屏办公优先建议**纯核显**或**混合模式**；有外接独显输出口或重渲染需求时再切独显直连。
3. **1080p 内屏 HiDPI**：
   - 实测静态 `DisplayVendorID-9e5/DisplayProductID-9b7` override 无法直接放行 HiDPI；如需缩放可使用 `BetterDisplay`，或用 `defaults -currentHost write -g AppleFontSmoothing -int 2` 微调字体粗细。
4. **登录并发窗口期的 Flutter/Metal 渲染崩溃规避**：
   - 实机在 `-disablegfxfirmware` 的 Host Preemptive 调度下，开机刚登录并发恢复窗口时若 Flutter/Metal 应用（如 `Karing`）触发 `gpuRestart`，后续 Blit 提交可能命中 `submitToRing: Work queue failure detected` 内核 Panic。建议关闭此类应用的「开机自启」或改为后台静默启动。

---

## 3. 最终生效配置总览

### 3.1 `boot-args`
```text
debug=0x100 keepsyms=1 -allow3d -disablegfxfirmware -igfxdvmt -nodisplaysleepDC6 -s0ixgpureset -s0ixrefclk -s0ixd3 -vi2c-force-polling ctrsmt=full -ibtcompatbeta revpatch=sbvmm nvfb=1 nvaccel=1 nvfbheads=4 -nvkmsnosmooth nvrmacpibl=1 -btleadv amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0
```

| 参数 | 作用 |
| --- | --- |
| `-nodisplaysleepDC6` | 配合 Display 13 S0ix 唤醒，避免 DC6 睡死/黑屏 |
| `-s0ixgpureset` | Alder Lake（`0x46a6`）S0ix 唤醒时强制重置 GT，修复 `r113 EL-null` 崩溃 |
| `-s0ixrefclk -s0ixd3` | 配合 `S0ixStandby` 控制唤醒/休眠时的参考时钟与 D3 状态 |
| `-vi2c-force-polling` | 强制轮询模式驱动 I2C 触控板 |
| `nvrmacpibl=1` | 启用 RTX 3050 直连时的 ACPI 背光控制 |
| `-btleadv` | 配合 `BTLEAdvFixup` 开启隔空投送广播（**系统增量升级前建议临时移除**） |
| `ctrsmt=full` | 配合 `CpuTopologyRebuild` 优化大小核调度 |
| `-allow3d -disablegfxfirmware -igfxdvmt` | `WhateverXe` 核显加速与 DVMT 相关参数 |
| `nvfb=1 nvaccel=1 nvfbheads=4 -nvkmsnosmooth` | NullMoth 独显帧缓冲与加速参数 |
| `amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0` | 第三方内核/用户态图形插件加载兼容参数 |

### 3.2 已启用的 ACPI SSDT（12 个）
`SSDT-ALS0.aml`、`SSDT-SBUS.aml`、`SSDT-EC.aml`、`SSDT-GPI0.aml`、`SSDT-MCHC.aml`、`SSDT-PLUG-ALT.aml`、`SSDT-PNLF.aml`、`SSDT-RTCAWAC.aml`、`SSDT-USB-Reset.aml`、`SSDT-USBX.aml`、`SSDT-XOSI.aml`、`SSDT-DEEPIDLE.aml`

### 3.3 已启用的 UEFI Drivers（5 个）
`apfs_aligned.efi`、`HfsPlus.efi`、`OpenCanopy.efi`、`OpenRuntime.efi`、`ResetNvramEntry.efi`

### 3.4 EFI 内核扩展（Kexts）
- **已启用**：
  `Lilu.kext`、`NMTrust.kext`、`AMFIAnchor.kext`、`AMFIAnchorInjector.kext`、`AMFIPass.kext`、`BlueToolFixup.kext`、`BrightnessKeys.kext`、`CpuTopologyRebuild.kext`、`ECEnabler.kext`、`IntelBluetoothFirmware.kext`、`BTLEAdvFixup.kext`、`NVMeFix.kext`、`RealtekRTL8111.kext`、`RestrictEvents.kext`、`VirtualSMC.kext`、`SMCBatteryManager.kext`、`SMCLightSensor.kext`、`SMCProcessor.kext`、`SMCSuperIO.kext`、`USBToolBox.kext`、`UTBMap.kext`、`VoodooI2CServices.kext`、`VoodooGPIO.kext`、`VoodooI2C.kext`、`VoodooInput.kext`（VoodooI2C 插件）、`VoodooI2CHID.kext`、`VoodooPS2Controller.kext`、`VoodooPS2Keyboard.kext`、`VoodooPS2Mouse.kext`、`VoodooPS2Trackpad.kext`、`WhateverXe.kext`（定制 `0.9.0 DispWake` 补丁版）、`XHCI-unsupported.kext`、`ForbiddenItlwm.kext`、`AudShim.kext`、`OmenI2C-51E8.kext`、`OmenMuxProbe.kext`、`OmenHwpProbe.kext`、`S0ixStandby.kext`、`DeepIdleInputWake.kext`
- **已禁用**：
  `IntelBTPatcher.kext`（与 `BTLEAdvFixup.kext` 冲突）、`VoodooPS2Controller.kext/Contents/PlugIns/VoodooInput.kext`（避免与 VoodooI2C 的 `VoodooInput` 重复）、`NMKbdBacklight.kext`

### 3.5 系统目录组件
- `/Library/Extensions/`：`AppleIntelTGLCompat.kext`、`AppleIntelTGLGraphics.kext`、`AppleIntelTGLGraphicsFramebuffer.kext`（来自 `WhateverXe-Graphics 0.4.6`）、`NMTrustList.kext`、`NMXAudio.kext`、`NVAccel.kext`、`NVRM.kext`、`NVRMAGDC.kext`、`NVRMFB.kext`（来自 NullMoth `3.4.1`）、`OmenGT.kext`（RTX 3050 定制版）
- `/Library/Audio/Plug-Ins/HAL/`：`XeSpeakers.driver`
- 服务与权限：`/Library/PrivilegedHelperTools/local.omen.xe`、`/Library/LaunchDaemons/local.omen.xe.plist`、`~/Library/LaunchAgents/local.omen.profile-service.plist`、`/etc/sudoers.d/omen-mux`

---

## 4. 日常维护注意事项与安全护栏

1. **勿用未打补丁的原版 `WhateverXe 0.9.0` 覆盖当前的定制 `WhateverXe.kext`**：缺少 `DispWake` / `DC9PwrOff` 补丁会导致睡眠唤醒黑屏。
2. **系统增量升级前临时移除 `-btleadv`**：避免升级安装阶段出现蓝牙/Wi-Fi 早期加载异常，升级完成后再加回。
3. **切勿同时启用 `IntelBTPatcher.kext` 和 `BTLEAdvFixup.kext`**：两者同时启用会引发 Lilu 内核崩溃。
4. **切勿安装 `AppleALC` / `SimpleHDA` 或注入 `layout-id`**：本机使用 SoundWire 方案（`AudShim.kext` + `XeSpeakers.driver`），注入传统 HDA 补丁会导致声卡冲突。
5. **勿轻易添加 `-s0ixhdapm`**：可能影响 `AudShim` 声卡在睡眠唤醒后的恢复。
6. **请务必自行生成三码**：公开 EFI 中的 `MLB`、`SystemSerialNumber`、`SystemUUID`、`ROM` 已清空，直接启动前请使用 GenSMBIOS 生成自己独一无二的 `MacBookPro16,2` 序列号。

---

## 5. 参考文献与开源项目

- 上游参考仓库：[`sourire0/omen8-macos`](https://github.com/sourire0/omen8-macos)
- Intel Iris Xe 核显内核补丁：[`b00t0x/WhateverXe`](https://github.com/b00t0x/WhateverXe)
- Intel Iris Xe 核显图形插件包：[`b00t0x/WhateverXe-Graphics`](https://github.com/b00t0x/WhateverXe-Graphics)
- AMFI 锚定插件：[`b00t0x/AMFIAnchor`](https://github.com/b00t0x/AMFIAnchor)
- SoundWire `AudShim` / `XeSpeakers` 来源：[`JulioNectar/Hackintosh-XPS13Plus-IrisXe-Tahoe`](https://github.com/JulioNectar/Hackintosh-XPS13Plus-IrisXe-Tahoe)
- Intel Wi-Fi / AWDL 驱动：[`retropineaple/ForbiddenItlwm`](https://github.com/retropineaple/ForbiddenItlwm)
- Intel 蓝牙固件：[`OpenIntelWireless/IntelBluetoothFirmware`](https://github.com/OpenIntelWireless/IntelBluetoothFirmware)
- 蓝牙补丁：[`acidanthera/BrcmPatchRAM`](https://github.com/acidanthera/BrcmPatchRAM)
- S0ix 深度睡眠驱动：[`labrouss/S0ixStandby`](https://github.com/labrouss/S0ixStandby)
- OpenCore 引导器：[`acidanthera/OpenCorePkg`](https://github.com/acidanthera/OpenCorePkg)
- OpenCore RELEASE 预编译：[`dortania/build-repo`](https://github.com/dortania/build-repo)
