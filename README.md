<p align="center">
  <img src="Pancake/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256@2x.png" width="128" height="128" alt="Pancake Icon" />
</p>

<h1 align="center">Pancake</h1>

<p align="center">
  轻量原生的 macOS 菜单栏英汉翻译工具 · 支持 Apple Silicon 本地小模型（MLX）与谷歌翻译
</p>

<p align="center">
  <em>A native macOS menu bar English ↔ Chinese translator powered by on-device MLX small language models and Google Translate.</em>
</p>

---

## 特性 / Features

- **原生菜单栏体验**：常驻 macOS 状态栏，面板紧贴状态栏下方展开并随内容自适应高度；支持自由拖动、一键置顶、失焦自动收起与 `Esc` 关闭。
- **双引擎一键切换**：
  - **本地小模型（`mlx-swift-lm`）**：完全离线运行在 Apple Silicon 统一内存上，自动感知日常口语 / 技术文档 / 正式书面语境，流式输出；支持软件内一键下载、切换、删除模型，支持 Hugging Face 官方源 / `hf-mirror.com` 国内镜像及自定义模型 ID，采用**按需懒加载 + 空闲自动卸载**释放内存。
  - **谷歌翻译**：无需 API Key，自动复用 macOS 系统代理，无 Cookie 会话 + 多公共端点自动容灾降级。
- **自动检测 + 手动切换**：输入法（IME）友好防抖，拼音上屏前不误触发；自动区分「英文查词（音标 / 词性 / 释义 / 双语例句）」与「自然译句」，并支持一键手动切换 `英 ⇄ 中`。
- **全局快捷键 & 划词即译**：支持自定义呼出面板（默认 `⌥ Space`）与选中文本快捷键翻译（默认 `⌥ D`，优先通过辅助功能 API 取词，回退 `⌘C` 时无痕还原剪贴板）。
- **实用辅助能力**：一键复制、macOS 原生语音朗读、SwiftData 本地历史记录、生词本收藏（支持导出 Markdown / CSV）、开机自启动。

---

## 推荐本地小模型 / Recommended MLX Models

内置精选 4-bit 量化模型，也可在「设置 → 本地模型 → 自定义模型」中添加任意兼容的 Hugging Face MLX 模型 ID：

| 模型 ID | 约占空间 | 特点 |
| --- | --- | --- |
| `mlx-community/Qwen2.5-3B-Instruct-4bit` | ~1.8 GB | 轻量极速，适合高频日常查词与短句 |
| `mlx-community/Qwen3-4B-4bit` | ~2.3 GB | 均衡主力，英汉互译质量与速度兼顾 |
| `mlx-community/Qwen2.5-7B-Instruct-4bit` | ~4.3 GB | 长难句与技术文档表现更佳（建议 16GB+ 内存） |
| `mlx-community/Qwen3-1.7B-4bit`（可手动添加） | ~1.0 GB | 超小体积，查词与译句均衡 |
| `mlx-community/HY-MT1.5-1.8B-4bit`（可手动添加） | ~1.0 GB | 腾讯混元专用翻译小模型，句子翻译精准 |

---

## 环境要求 / Requirements

- **Apple Silicon Mac**（M1 / M2 / M3 / M4）
- **macOS 15.0+**
- **Xcode 26+**（首次编译 MLX 需安装 Metal Toolchain：`xcodebuild -downloadComponent MetalToolchain`）

---

## 编译与运行 / Build & Run

### 方式一：Xcode 直接运行

```bash
git clone https://github.com/zenoncao/Pancake.git
cd Pancake
open Pancake.xcodeproj
```

在 Xcode 中选择 `Pancake` Scheme，直接 `⌘R` 运行即可。

### 方式二：命令行构建 Release 版本并安装到「应用程序」

```bash
git clone https://github.com/zenoncao/Pancake.git
cd Pancake

# 如未安装 Metal Toolchain（Xcode 26+）
xcodebuild -downloadComponent MetalToolchain

# 构建 Release 版本
xcodebuild -project Pancake.xcodeproj \
  -scheme Pancake \
  -configuration Release \
  -derivedDataPath .build/DerivedData \
  -skipMacroValidation \
  build

# 复制到 /Applications 并启动
cp -R .build/DerivedData/Build/Products/Release/Pancake.app /Applications/
open /Applications/Pancake.app
```

---

## 使用说明 / Usage Notes

1. **下载本地模型**：点击面板右上角齿轮图标 →「本地模型」，国内网络可切换为「国内镜像（`hf-mirror.com`）」，点击「下载」完成后即可完全离线翻译。
2. **开启划词翻译**：在「设置 → 通用 → 划词权限」中前往系统设置授予一次辅助功能权限，之后在任意应用选中文字按 `⌥ D` 即可弹窗翻译。

---

## License

[MIT](LICENSE)
