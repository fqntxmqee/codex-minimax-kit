#!/usr/bin/env bash
set -euo pipefail

KIT_HOME="${CODEX_MINIMAX_HOME:-${HOME}/.local/share/codex-minimax}"
ENV_FILE="${KIT_HOME}/.env"
BRIDGE_PORT="${CODEX_MINIMAX_PORT:-8000}"
FAIL=0

ok() { echo "  ✓ $*"; }
fail() { echo "  ✗ $*"; FAIL=1; }

echo "Codex MiniMax Kit — 诊断"
echo "KIT_HOME: ${KIT_HOME}"
echo

echo "[依赖]"
if command -v codex >/dev/null 2>&1; then
  ok "codex: $(codex --version 2>&1 | head -1)"
else
  fail "codex 未安装 → npm install -g @openai/codex"
fi

if command -v uv >/dev/null 2>&1; then
  ok "uv: $(uv --version 2>&1 | head -1)"
else
  fail "uv 未安装 → curl -LsSf https://astral.sh/uv/install.sh | sh"
fi

if command -v curl >/dev/null 2>&1; then
  ok "curl"
else
  fail "curl 未安装"
fi

echo
echo "[配置]"
if [[ -f "${HOME}/.codex/config.toml" ]] && grep -q '\[profiles.m27\]' "${HOME}/.codex/config.toml"; then
  ok "~/.codex/config.toml 含 profile m27"
else
  fail "缺少 profile m27 → 运行 install.sh"
fi

if [[ -n "${MINIMAX_API_KEY:-}" ]]; then
  ok "MINIMAX_API_KEY 已设置 (env)"
elif [[ -f "${ENV_FILE}" ]] && grep -q '^MINIMAX_API_KEY=' "${ENV_FILE}"; then
  ok "MINIMAX_API_KEY 已设置 (${ENV_FILE})"
else
  fail "MINIMAX_API_KEY 未设置"
fi

echo
echo "[Bridge]"
if [[ -d "${KIT_HOME}/vendor/codex-bridge" ]]; then
  ok "codex-bridge 已安装"
else
  fail "codex-bridge 未安装 → 运行 install.sh"
fi

if curl -sf "http://127.0.0.1:${BRIDGE_PORT}/docs" >/dev/null 2>&1; then
  ok "bridge 运行中 (port ${BRIDGE_PORT})"
else
  fail "bridge 未运行 → codex-minimax bridge start"
fi

echo
echo "[MiniMax API]"
if [[ -n "${MINIMAX_API_KEY:-}" ]] || [[ -f "${ENV_FILE}" ]]; then
  saved_key="${MINIMAX_API_KEY:-}"
  if [[ -f "${ENV_FILE}" ]]; then
    # shellcheck disable=SC1090
    set -a
    source "${ENV_FILE}"
    set +a
    if [[ -n "${saved_key}" ]]; then
      export MINIMAX_API_KEY="${saved_key}"
    fi
  fi
  if [[ -n "${MINIMAX_API_KEY:-}" ]]; then
    REGION="${CODEX_MINIMAX_REGION:-china}"
    case "${REGION}" in
      intl|international|global) BASE="https://api.minimax.io" ;;
      *) BASE="https://api.minimaxi.com" ;;
    esac
    MODEL="${CODEX_MINIMAX_MODEL:-MiniMax-M2.7-highspeed}"
    HTTP_CODE=$(curl -s -o /tmp/codex-minimax-doctor.json -w "%{http_code}" \
      -X POST "${BASE}/v1/chat/completions" \
      -H "Content-Type: application/json" \
      -H "Authorization: Bearer ${MINIMAX_API_KEY}" \
      -d "{\"model\":\"${MODEL}\",\"messages\":[{\"role\":\"user\",\"content\":\"hi\"}],\"max_tokens\":5}")
    if [[ "${HTTP_CODE}" == "200" ]]; then
      ok "MiniMax API 可用 (${MODEL})"
    else
      fail "MiniMax API 返回 HTTP ${HTTP_CODE} — 检查 Key 与区域 (${REGION})"
      if [[ "${HTTP_CODE}" == "401" ]]; then
        echo "    提示: 若手动 curl 正常但 doctor 失败，多半是 ~/.local/share/codex-minimax/.env 里的 Key 与当前 shell 不一致" >&2
        echo "    响应: $(tr -d '\n' < /tmp/codex-minimax-doctor.json 2>/dev/null | head -c 200)" >&2
      fi
    fi
  fi
fi

echo
if [[ "${FAIL}" -eq 0 ]]; then
  echo "全部检查通过。运行: codex-minimax"
else
  echo "存在问题，请按上方提示修复。"
  exit 1
fi
