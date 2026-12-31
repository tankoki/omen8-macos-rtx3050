#!/bin/zsh
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "请使用 sudo 运行此脚本：" >&2
    echo "  sudo zsh $0" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

SRC_KEXT="$REPO_ROOT/components/current/OmenGT.kext"
if [[ ! -d "$SRC_KEXT" ]]; then
    SRC_KEXT="$REPO_ROOT/src/gt/build/OmenGT.kext"
fi

DEST_KEXT="/Library/Extensions/OmenGT.kext"
AUX_KC="/Library/KernelCollections/AuxiliaryKernelExtensions.kc"
BACKUP_KC="/tmp/backup-AuxiliaryKernelExtensions.kc.$(date +%Y%m%d-%H%M%S)"
KERNEL="/System/Library/Kernels/kernel"

if [[ ! -d "$SRC_KEXT" ]]; then
    echo "错误：找不到编译后的驱动 $SRC_KEXT" >&2
    exit 1
fi

plutil -lint "$SRC_KEXT/Contents/Info.plist"
codesign --verify --strict "$SRC_KEXT"

HAD_BACKUP=0
if [[ -f "$AUX_KC" ]]; then
    echo "==> 备份当前 AuxiliaryKernelExtensions.kc 至 $BACKUP_KC ..."
    cp -p "$AUX_KC" "$BACKUP_KC"
    HAD_BACKUP=1
fi

rollback() {
    echo "!! 安装或内核集合重建失败，正在回滚 ..." >&2
    rm -rf "$DEST_KEXT"
    if [[ $HAD_BACKUP -eq 1 && -f "$BACKUP_KC" ]]; then
        cp -p "$BACKUP_KC" "$AUX_KC"
        echo "已恢复备份的 AuxiliaryKernelExtensions.kc ($BACKUP_KC)。" >&2
    fi
    exit 1
}

echo "==> 安装 OmenGT.kext 到 /Library/Extensions ..."
rm -rf "$DEST_KEXT"
cp -R "$SRC_KEXT" "$DEST_KEXT"
chown -R root:wheel "$DEST_KEXT"
find "$DEST_KEXT" -type d -exec chmod 755 {} +
find "$DEST_KEXT" -type f -exec chmod 644 {} +
chmod 755 "$DEST_KEXT/Contents/MacOS/OmenGT"

echo "==> 重建 AuxiliaryKernelExtensions.kc ..."
KA=(--allow-missing-kdk)
[[ -f "$KERNEL" ]] && KA+=(--kernel "$KERNEL")

if ! kmutil create -n aux --volume-root / "${KA[@]}" \
    -B /System/Library/KernelCollections/BootKernelExtensions.kc \
    -S /System/Library/KernelCollections/SystemKernelExtensions.kc \
    --repository /Library/Extensions \
    -A "$AUX_KC" -z; then
    rollback
fi

echo "==> 校验 AuxiliaryKernelExtensions.kc 是否包含 local.omen.GT ..."
if ! kmutil inspect -a x86_64 -A "$AUX_KC" | grep -q 'local\.omen\.GT'; then
    rollback
fi

echo "==> 已验证的图形与 MUX 扩展列表："
kmutil inspect -a x86_64 -A "$AUX_KC" | grep -E 'local\.omen\.GT|AppleIntelTGL|com\.nullmoth' || true

echo "OmenGT.kext (RTX 3050) 安装并重建内核集合成功！"
