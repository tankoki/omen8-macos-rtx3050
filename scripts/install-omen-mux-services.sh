#!/bin/zsh
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "请使用 sudo 运行此脚本：" >&2
    echo "  sudo zsh $0" >&2
    exit 1
fi

TARGET_USER="${SUDO_USER:-$(stat -f%Su /dev/console)}"
if [[ -z "$TARGET_USER" || "$TARGET_USER" == "root" ]]; then
    echo "错误：无法确定目标普通用户。请使用普通用户通过 sudo 运行此脚本：" >&2
    echo "  sudo zsh $0" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
SRC_DIR="$REPO_ROOT/components/current"
HELPER_BIN="$SRC_DIR/local.omen.xe"
HELPER_PLIST="$SRC_DIR/local.omen.xe.plist"

if [[ ! -x "$HELPER_BIN" ]]; then
    echo "错误：找不到可执行文件 $HELPER_BIN" >&2
    exit 1
fi
if [[ ! -f "$HELPER_PLIST" ]]; then
    echo "错误：找不到配置文件 $HELPER_PLIST" >&2
    exit 1
fi

echo "==> 安装 local.omen.xe 到 /Library/PrivilegedHelperTools ..."
install -d -o root -g wheel -m 755 /Library/PrivilegedHelperTools
install -o root -g wheel -m 755 "$HELPER_BIN" /Library/PrivilegedHelperTools/local.omen.xe
install -o root -g wheel -m 644 "$HELPER_PLIST" /Library/LaunchDaemons/local.omen.xe.plist

echo "==> 加载系统服务 local.omen.xe ..."
launchctl bootout system/local.omen.xe 2>/dev/null || true
launchctl bootstrap system /Library/LaunchDaemons/local.omen.xe.plist

echo "==> 校验并写入 /etc/sudoers.d/omen-mux (用户: $TARGET_USER) ..."
TMP_SUDOERS="$(mktemp /tmp/omen-mux-sudoers.XXXXXX)"
trap 'rm -f "$TMP_SUDOERS"' EXIT

cat > "$TMP_SUDOERS" <<EOF
${TARGET_USER} ALL=(root) NOPASSWD: /usr/sbin/sysctl -w debug.omen_hwp.autonomous=0, /usr/sbin/sysctl -w debug.omen_hwp.autonomous=1, /usr/bin/pmset -b lowpowermode 0, /usr/bin/pmset -b lowpowermode 1, /usr/bin/pmset -b displaysleep 0, /usr/bin/pmset -b displaysleep 15
EOF

/usr/sbin/visudo -cf "$TMP_SUDOERS"
install -o root -g wheel -m 440 "$TMP_SUDOERS" /etc/sudoers.d/omen-mux
/usr/sbin/visudo -cf /etc/sudoers.d/omen-mux

echo "==> 验证安装结果 ..."
sudo -u "$TARGET_USER" /Library/PrivilegedHelperTools/local.omen.xe '?'
launchctl print system/local.omen.xe | grep -E "state =|path ="
sudo -u "$TARGET_USER" sudo -n -l

echo "全部配置已完成并验证通过。"
