<p align="center">
  <img src="Pancake/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256@2x.png" width="128" height="128" alt="Pancake Icon" />
</p>

<h1 align="center">Pancake</h1>

<p align="center">
  轻量原生的 macOS 菜单栏英汉翻译工具 · 支持 Apple Silicon 本地小模型（MLX）与谷歌翻译
</p>

<p align="center">
  <a href="README.md">English</a> · <strong>简体中文</strong>
</p>

---

## 安装方式

需要 **Apple Silicon Mac**（M1 / M2 / M3 / M4）且系统版本为 **macOS 15.0+**。

### 方式一：直接下载安装包（推荐）

1. 前往 [GitHub Releases](https://github.com/yoyoyoJianbing/Pancake/releases/latest) 下载最新版 **`Pancake-v*.dmg`**。
2. 双击打开 `.dmg`，将 **Pancake.app** 拖入 **Applications（应用程序）** 文件夹。
3. 由于开源免费版采用本地 ad-hoc 签名（未做苹果付费开发者公证），首次打开若遇到系统安全提示，在终端执行一次以下命令即可正常启动：
   ```bash
   xattr -cr /Applications/Pancake.app && open /Applications/Pancake.app
   ```

### 方式二：一行命令 / AI Agent 自动安装

在终端执行一行脚本，自动从 GitHub Releases 拉取最新版并安装到 `/Applications/Pancake.app`：

```bash
curl -fsSL https://raw.githubusercontent.com/yoyoyoJianbing/Pancake/main/scripts/install.sh | bash
```

**如果你正在使用 AI Agent**（Antigravity、Claude Code、Cursor、Codex 等），直接把下面这句话发给它即可完成安装：

> 请帮我安装 https://github.com/yoyoyoJianbing/Pancake，执行 `curl -fsSL https://raw.githubusercontent.com/yoyoyoJianbing/Pancake/main/scripts/install.sh | bash` 并确认 `/Applications/Pancake.app` 已正常运行。

---

## 核心功能

- **原生菜单栏体验**：常驻 macOS 状态栏，面板紧贴状态栏下方展开并随内容自适应高度；原生毛玻璃材质，支持拖动、置顶、失焦自动收起与 `Esc` 关闭。
- **本地小模型 + 谷歌翻译双引擎**：
  - **本地模型（`mlx-swift-lm`）**：完全离线运行在 Apple Silicon 统一内存上，自动感知口语 / 技术文档 / 正式书面语境，流式输出；内置模型一键下载与管理，支持官方源 / `hf-mirror.com` 国内镜像及自定义模型 ID，采用**按需懒加载 + 空闲自动释放内存**。
  - **谷歌翻译**：无需 API Key，自动复用 macOS 系统代理，无 Cookie 会话 + 多公共端点自动容灾切换。
- **智能查词 & 译句**：
  - 英文单词与常见短语自动展示结构化词典卡片（音标、词性、释义、双语例句与原生语音朗读）；
  - 句子与中文输入自动输出自然流畅译文，原生中文输入法（IME）友好防抖，并支持一键手动切换 `英 ⇄ 中`。
- **全局快捷键 & 划词即译**：支持自定义呼出面板（默认 `⌥ Space`）与选中文本快捷键翻译（默认 `⌥ D`，优先读取辅助功能 API，回退 `⌘C` 时无痕还原剪贴板）。
- **历史记录、生词本、双语界面 & 应用内更新**：SwiftData 本地保存历史与生词本（支持导出 Markdown / CSV），支持中英文界面切换，开机自启，并支持**在软件内手动检查并一键下载更新**（设置 → 通用 → 软件更新，或右键状态栏图标 → 检查更新…）。

---

## 推荐本地小模型

可在「设置 → 本地模型」中一键下载内置模型，也可以在「自定义模型」填入任意兼容的 Hugging Face MLX 模型 ID：

| 模型 ID | 约占空间 | 适用场景 |
| --- | --- | --- |
| `mlx-community/HY-MT1.5-1.8B-4bit` | ~1.0 GB | 腾讯混元专用翻译小模型，句子翻译精准 |
| `mlx-community/Qwen3-1.7B-4bit` | ~1.0 GB | 1 GB 级超轻量，查词与译句均衡 |
| `mlx-community/Qwen2.5-3B-Instruct-4bit` | ~1.8 GB | 轻量极速，适合高频日常查词与短句 |
| `mlx-community/Qwen3-4B-4bit` | ~2.3 GB | 均衡主力，英汉互译质量与速度兼顾 |
| `mlx-community/Qwen2.5-7B-Instruct-4bit` | ~4.3 GB | 长难句与技术文档表现更佳（建议 16GB+ 内存） |

---

## 上手提示

1. **下载本地模型**：点面板右上角齿轮图标 →「本地模型」，国内网络可将下载源切换为「国内镜像」，点击「下载」完成后即可离线高精度翻译。
2. **开启划词翻译**：在「设置 → 通用 → 划词权限」中前往系统设置授予一次辅助功能权限，之后在任意软件选中文字按 `⌥ D` 即可弹窗翻译。
3. **手动升级软件**：右键状态栏薄饼图标 →「检查更新…」（或打开「设置 → 通用 → 软件更新」），发现新版后可直接在软件内下载并自动重启升级。

---

## 从源码编译（开发者）

需要 **Apple Silicon Mac**、**macOS 15+** 与 **Xcode 26+**（含 Metal Toolchain）：

```bash
git clone https://github.com/yoyoyoJianbing/Pancake.git
cd Pancake
xcodebuild -downloadComponent MetalToolchain
open Pancake.xcodeproj
```

一键打包 Release `.dmg` 和 `.zip` 安装包：

```bash
./scripts/package_release.sh 1.0.0
```

---

## 开源协议

[MIT](LICENSE)
