#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "$(uname -s)" != Darwin ]]; then
    echo '请在需要更新 LG TV 的 Mac 上运行。'
    exit 1
fi
if (( $(sw_vers -productVersion | cut -d. -f1) < 14 )); then
    echo '需要 macOS 14 或更高版本。'
    exit 1
fi
if ! xcrun --find swiftc >/dev/null 2>&1 || ! /usr/bin/python3 --version >/dev/null 2>&1; then
    echo '需要 Xcode 命令行工具。请在终端运行 xcode-select --install，安装后重新双击此文件。'
    exit 1
fi

installed="/Applications/LG TV.app"
if [[ ! -d "$installed" || -L "$installed" ]]; then
    echo "没有在 $installed 找到可替换的应用，已停止。"
    exit 1
fi
if [[ ! -w /Applications ]]; then
    echo '当前账户没有写入“应用程序”文件夹的权限，旧版未修改。'
    exit 1
fi
/usr/bin/codesign --verify --deep --strict "$installed"
if [[ -z "${LGTV_SIGNING_IDENTITY:-}" ]]; then
    LGTV_SIGNING_IDENTITY=$(/usr/bin/python3 script/signing_identity.py "$installed")
    export LGTV_SIGNING_IDENTITY
    if [[ "$LGTV_SIGNING_IDENTITY" != "-" ]]; then
        echo "已按证书指纹匹配旧版签名（末 8 位 ${LGTV_SIGNING_IDENTITY: -8}）。"
    fi
fi

export LGTV_BUILD_DIR="$HOME/Library/Caches/local.friday.LGTVMenu/build-17"
export LGTV_RECEIPTS_DIR="$HOME/Library/Application Support/LGTVMenu/install-receipts"
echo '更新前的版本检查结果'
/bin/bash ./检查已安装版本.command || echo '副本检查未完成，安装器仍会独立验证签名和启动版本。'
echo '正在运行测试和内存检查…'
/bin/bash script/build_and_run.sh --test
echo '正在构建 LG TV 0.2.3 (17)…'
/bin/bash script/build_and_run.sh --build-only
echo '正在验证签名、备份并替换应用…'
/usr/bin/python3 script/install_local_app.py
echo "LG TV 0.2.3 (17) 已安装并启动。备份和安装记录位于 $LGTV_RECEIPTS_DIR"
