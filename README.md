# Codex + MiniMax 一键套件

让 **OpenAI Codex CLI** 通过本地 bridge 使用 **国内 MiniMax API**（`MiniMax-M2.7-highspeed`）。

## 为什么需要 bridge

| 组件 | 协议 |
|------|------|
| Codex ≥ 0.130 | OpenAI **Responses API** (`/v1/responses`) |
| MiniMax 国内 API | **Anthropic** / Chat Completions（无 `/responses`） |

本套件安装 [codex-bridge](https://github.com/nicholasyangyang/codex-bridge)，在本地 `127.0.0.1:8000` 做协议翻译。

```
Codex CLI ──Responses──> bridge:8000 ──Anthropic──> api.minimaxi.com
```

## 前置条件

- macOS / Linux
- [Codex CLI](https://github.com/openai/codex): `npm install -g @openai/codex`
- [uv](https://docs.astral.sh/uv/): `curl -LsSf https://astral.sh/uv/install.sh | sh`
- MiniMax 国内账号 API Key（`sk-cp-...`）
- `~/.local/bin` 在 PATH 中

## 在新机器上安装

### 方式 A：拷贝整个目录

```bash
# 在源机器打包
cd /path/to
tar czf codex-minimax-kit.tgz codex-minimax-kit/

# 在目标机器
tar xzf codex-minimax-kit.tgz
cd codex-minimax-kit
chmod +x install.sh uninstall.sh
./install.sh
```

### 方式 B：Git 克隆

```bash
git clone <your-repo-url> codex-minimax-kit
cd codex-minimax-kit
./install.sh
```

## 配置 API Key

任选其一：

```bash
# 临时（当前终端）
export MINIMAX_API_KEY='sk-cp-...'

# 持久（推荐写入 shell profile）
echo 'export MINIMAX_API_KEY=sk-cp-...' >> ~/.zshrc

# 或编辑安装后的 env 文件
vim ~/.local/share/codex-minimax/.env
```

`.env` 可选变量：

| 变量 | 默认 | 说明 |
|------|------|------|
| `MINIMAX_API_KEY` | — | 必填 |
| `CODEX_MINIMAX_REGION` | `china` | `china` 或 `intl` |
| `CODEX_MINIMAX_MODEL` | `MiniMax-M2.7-highspeed` | 模型名 |
| `CODEX_MINIMAX_PORT` | `8000` | bridge 端口 |
| `CODEX_MINIMAX_PROFILE` | `m27` | Codex profile 名 |

## 使用

```bash
# 诊断环境
codex-minimax doctor

# 交互模式（自动启动 bridge）
codex-minimax

# 非交互
codex-minimax exec --skip-git-repo-check '你的任务' < /dev/null

# 管理 bridge
codex-minimax bridge start
codex-minimax bridge stop
codex-minimax bridge status
codex-minimax bridge logs 100
```

## 安装位置

| 路径 | 内容 |
|------|------|
| `~/.local/share/codex-minimax/` | 套件主目录 |
| `~/.local/share/codex-minimax/vendor/codex-bridge/` | bridge 源码 |
| `~/.local/bin/codex-minimax` | 启动命令 |
| `~/.codex/config.toml` | 追加 `m27` profile（首次安装） |
| `~/.codex/model-catalogs/minimax-m27.json` | MiniMax 模型元数据（消除 metadata 警告） |

自定义安装目录：

```bash
CODEX_MINIMAX_HOME=/opt/codex-minimax ./install.sh
```

## 卸载

```bash
./uninstall.sh
```

## 故障排查

**`wire_api = "chat" is no longer supported`**
- Codex 版本过新且未走 bridge。确认 `~/.codex/config.toml` 中 `model_provider = "minimax"` 的 `base_url` 为 `http://127.0.0.1:8000`。

**403 / subscription required**
- 误用了 Ollama 的 `minimax-m2.7:cloud`，与本套件无关。请用 `codex-minimax`。

**bridge 启动失败**
- 查看 `~/.local/share/codex-minimax/bridge.log`
- 确认 `uv sync` 已成功执行

**MiniMax API 失败**
- 国内 Key 配 `CODEX_MINIMAX_REGION=china`
- 国际 Key 配 `CODEX_MINIMAX_REGION=intl`

**Model metadata 警告**
- Codex 需要 `model_catalog_json` 才能识别自定义模型。安装脚本会自动写入；若手动安装，确认 `[profiles.m27]` 含：
  ```toml
  model_context_window = 196608
  model_catalog_json = "/Users/you/.codex/model-catalogs/minimax-m27.json"
  ```

## 文件结构

```
codex-minimax-kit/
├── README.md
├── install.sh
├── uninstall.sh
├── bin/codex-minimax      # 主入口
├── config/
│   ├── minimax.toml                 # Codex profile 片段
│   ├── minimax-model-catalog.json # 模型 catalog 模板
│   └── env.example
└── scripts/doctor.sh      # 环境诊断
```
