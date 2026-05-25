#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIT_SRC="${SCRIPT_DIR}"
KIT_HOME="${CODEX_MINIMAX_HOME:-${HOME}/.local/share/codex-minimax}"
BIN_DIR="${HOME}/.local/bin"
CODEX_CONFIG="${HOME}/.codex/config.toml"
BRIDGE_REPO="${CODEX_MINIMAX_BRIDGE_REPO:-https://github.com/nicholasyangyang/codex-bridge.git}"
MARKER="# codex-minimax-kit"

echo "==> Codex MiniMax Kit 安装"
echo "    源目录: ${KIT_SRC}"
echo "    安装到: ${KIT_HOME}"
echo

need_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "错误: 缺少命令 '$1'" >&2
    exit 1
  fi
}

need_cmd git
need_cmd curl

if ! command -v codex >/dev/null 2>&1; then
  echo "警告: 未检测到 codex CLI，请先安装:"
  echo "  npm install -g @openai/codex"
  echo
fi

if ! command -v uv >/dev/null 2>&1; then
  echo "警告: 未检测到 uv，请先安装:"
  echo "  curl -LsSf https://astral.sh/uv/install.sh | sh"
  echo
fi

mkdir -p "${KIT_HOME}/bin" "${KIT_HOME}/scripts" "${KIT_HOME}/config" "${KIT_HOME}/vendor"
mkdir -p "${BIN_DIR}" "${HOME}/.codex"

# Sync kit files (exclude install artifacts)
cp "${KIT_SRC}/bin/codex-minimax" "${KIT_HOME}/bin/codex-minimax"
cp "${KIT_SRC}/scripts/doctor.sh" "${KIT_HOME}/scripts/doctor.sh"
cp "${KIT_SRC}/config/minimax.toml" "${KIT_HOME}/config/minimax.toml"
cp "${KIT_SRC}/config/minimax-model-catalog.json" "${KIT_HOME}/config/minimax-model-catalog.json"
cp "${KIT_SRC}/config/env.example" "${KIT_HOME}/config/env.example"
chmod +x "${KIT_HOME}/bin/codex-minimax" "${KIT_HOME}/scripts/doctor.sh"

# Install launcher symlink
ln -sf "${KIT_HOME}/bin/codex-minimax" "${BIN_DIR}/codex-minimax"
echo "==> 已安装命令: ${BIN_DIR}/codex-minimax"

# Clone / update codex-bridge
if [[ ! -d "${KIT_HOME}/vendor/codex-bridge/.git" ]]; then
  echo "==> 克隆 codex-bridge ..."
  git clone --depth 1 "${BRIDGE_REPO}" "${KIT_HOME}/vendor/codex-bridge"
else
  echo "==> 更新 codex-bridge ..."
  git -C "${KIT_HOME}/vendor/codex-bridge" pull --ff-only || true
fi

if command -v uv >/dev/null 2>&1; then
  echo "==> 安装 bridge Python 依赖 ..."
  (cd "${KIT_HOME}/vendor/codex-bridge" && uv sync)
else
  echo "警告: 跳过 uv sync（未安装 uv）"
fi

mkdir -p "${HOME}/.codex/model-catalogs"
cp "${KIT_SRC}/config/minimax-model-catalog.json" "${HOME}/.codex/model-catalogs/minimax-m27.json"
echo "==> 已安装/更新 model catalog: ~/.codex/model-catalogs/minimax-m27.json"

patch_codex_profile_m27() {
  local catalog_path="${HOME}/.codex/model-catalogs/minimax-m27.json"
  if [[ ! -f "${CODEX_CONFIG}" ]] || ! grep -q '\[profiles\.m27\]' "${CODEX_CONFIG}"; then
    return 0
  fi

  local tmp
  tmp="$(mktemp)"
  python3 - <<'PY' "${CODEX_CONFIG}" "${catalog_path}" "${tmp}"
import sys
from pathlib import Path

config_path, catalog_path, out_path = sys.argv[1:4]
text = Path(config_path).read_text()
lines = text.splitlines(keepends=True)

if "model_catalog_json" in text:
    Path(out_path).write_text(text)
    sys.exit(0)

start = None
end = None
for i, line in enumerate(lines):
    if line.strip() == "[profiles.m27]":
        start = i
        continue
    if start is not None and line.startswith("[") and not line.startswith("[profiles.m27]"):
        end = i
        break
if start is None:
    Path(out_path).write_text(text)
    sys.exit(0)
if end is None:
    end = len(lines)

insert_at = end
for i in range(start + 1, end):
    if lines[i].strip().startswith("model_context_window"):
        insert_at = i + 1
        break
    if lines[i].strip().startswith("model_provider"):
        insert_at = i + 1

new_line = f'model_catalog_json = "{catalog_path}"\n'
lines.insert(insert_at, new_line)
Path(out_path).write_text("".join(lines))
PY
  if ! diff -q "${CODEX_CONFIG}" "${tmp}" >/dev/null 2>&1; then
    cp "${tmp}" "${CODEX_CONFIG}"
    echo "==> 已为现有 profile m27 补充 model_catalog_json"
  fi
  rm -f "${tmp}"
}

# Merge Codex config
mkdir -p "$(dirname "${CODEX_CONFIG}")"
if [[ ! -f "${CODEX_CONFIG}" ]]; then
  touch "${CODEX_CONFIG}"
fi

if grep -q '\[profiles.m27\]' "${CODEX_CONFIG}" 2>/dev/null; then
  echo "==> ~/.codex/config.toml 已含 profile m27，跳过合并"
  patch_codex_profile_m27
else
  echo "==> 合并 Codex 配置到 ~/.codex/config.toml"
  sed "s|/Users/PLACEHOLDER|${HOME}|g" "${KIT_HOME}/config/minimax.toml" > "${KIT_HOME}/config/minimax.resolved.toml"
  {
    echo
    echo "${MARKER}"
    cat "${KIT_HOME}/config/minimax.resolved.toml"
  } >> "${CODEX_CONFIG}"
fi

# Env template
if [[ ! -f "${KIT_HOME}/.env" ]]; then
  cp "${KIT_HOME}/config/env.example" "${KIT_HOME}/.env"
  chmod 600 "${KIT_HOME}/.env"
  echo "==> 已创建 ${KIT_HOME}/.env（请填入 MINIMAX_API_KEY）"
fi

echo
echo "安装完成。"
echo
echo "下一步:"
echo "  1. 设置 API Key:"
echo "     export MINIMAX_API_KEY='sk-cp-...'"
echo "     或编辑 ${KIT_HOME}/.env"
echo "  2. 诊断:"
echo "     codex-minimax doctor"
echo "  3. 启动:"
echo "     codex-minimax"
echo
echo "其他命令:"
echo "  codex-minimax bridge start|stop|status|logs"
echo "  codex-minimax exec --skip-git-repo-check '你的任务' < /dev/null"
