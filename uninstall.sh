#!/usr/bin/env bash
set -euo pipefail

KIT_HOME="${CODEX_MINIMAX_HOME:-${HOME}/.local/share/codex-minimax}"
BIN_LINK="${HOME}/.local/bin/codex-minimax"
MARKER="# codex-minimax-kit"

echo "==> 卸载 Codex MiniMax Kit"

if [[ -L "${BIN_LINK}" ]] || [[ -f "${BIN_LINK}" ]]; then
  rm -f "${BIN_LINK}"
  echo "已删除: ${BIN_LINK}"
fi

if command -v codex-minimax >/dev/null 2>&1; then
  codex-minimax bridge stop 2>/dev/null || true
fi

if [[ -d "${KIT_HOME}" ]]; then
  read -r -p "删除安装目录 ${KIT_HOME}? [y/N] " ans
  if [[ "${ans}" == "y" || "${ans}" == "Y" ]]; then
    rm -rf "${KIT_HOME}"
    echo "已删除: ${KIT_HOME}"
  else
    echo "保留: ${KIT_HOME}"
  fi
fi

CODEX_CONFIG="${HOME}/.codex/config.toml"
if [[ -f "${CODEX_CONFIG}" ]] && grep -q "${MARKER}" "${CODEX_CONFIG}"; then
  read -r -p "从 ~/.codex/config.toml 移除 m27 配置? [y/N] " ans
  if [[ "${ans}" == "y" || "${ans}" == "Y" ]]; then
    awk -v marker="${MARKER}" '
      $0 == marker { skip=1; next }
      skip && /^\[/ { skip=0 }
      !skip { print }
    ' "${CODEX_CONFIG}" > "${CODEX_CONFIG}.tmp"
    mv "${CODEX_CONFIG}.tmp" "${CODEX_CONFIG}"
    echo "已清理 Codex 配置片段"
  fi
fi

echo "卸载完成。"
