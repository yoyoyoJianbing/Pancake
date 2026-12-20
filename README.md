<p align="center">
  <img src="Pancake/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256@2x.png" width="128" height="128" alt="Pancake Icon" />
</p>

<h1 align="center">Pancake</h1>

<p align="center">
  A lightweight native macOS menu bar translator for English ↔ Chinese, powered by on-device Apple Silicon MLX models and Google Translate.
</p>

<p align="center">
  <strong>English</strong> · <a href="README_ZH.md">简体中文</a>
</p>

---

## Install

Requires **Apple Silicon Mac** (M1 / M2 / M3 / M4) running **macOS 15.0+**.

### Option 1: Direct Download (Recommended)

1. Download the latest **`Pancake-v*.dmg`** from [GitHub Releases](https://github.com/yoyoyoJianbing/Pancake/releases/latest).
2. Open the `.dmg` and drag **Pancake.app** into **Applications**.
3. Since this open-source build is ad-hoc signed (no paid Apple Developer ID notarization), if macOS Gatekeeper warns on first launch, run once in Terminal:
   ```bash
   xattr -cr /Applications/Pancake.app && open /Applications/Pancake.app
   ```

### Option 2: One-Line Terminal / AI Agent Install

Install or update directly in one command (downloads the latest release to `/Applications/Pancake.app` and launches it):

```bash
curl -fsSL https://raw.githubusercontent.com/yoyoyoJianbing/Pancake/main/scripts/install.sh | bash
```

**Using an AI coding agent** (Antigravity, Claude Code, Cursor, Codex, etc.)? Just paste:

> Install Pancake from https://github.com/yoyoyoJianbing/Pancake by running `curl -fsSL https://raw.githubusercontent.com/yoyoyoJianbing/Pancake/main/scripts/install.sh | bash` and verify that `/Applications/Pancake.app` is running.

---

## Features

- **Native Menu Bar Panel**: Anchors flush beneath the macOS menu bar with adaptive height, native vibrancy, drag-to-detach, pin-on-top, blur-to-dismiss, and `Esc` to close.
- **On-Device MLX + Google Translate**:
  - **On-Device (`mlx-swift-lm`)**: Runs 4-bit quantized small language models locally on Apple Silicon unified memory. Context-aware English ↔ Chinese translation with streaming output, one-click model downloads, Hugging Face official / `hf-mirror.com` / custom mirror support, and lazy-load + idle auto-unload memory management.
  - **Google Translate**: Free, zero API-key setup, inherits macOS system proxy automatically, with cookie-less sessions and multi-endpoint fallback.
- **Smart Word Lookup vs. Sentence Translation**:
  - Single English words and short phrases open a structured dictionary view (phonetics, parts of speech, definitions, bilingual examples, and native macOS TTS pronunciation).
  - Sentences and Chinese inputs produce natural, context-aware translations with IME-friendly debounce and one-click `EN ⇄ ZH` manual direction override.
- **Global Shortcuts**: Toggle Pancake anywhere (default `⌥ Space`) and translate highlighted text in any app (default `⌥ D`, via Accessibility API with clipboard-preserving fallback).
- **History, Saved Vocabulary & In-App Updates**: Local SwiftData history and vocabulary list with Markdown / CSV export, bilingual UI (English / 简体中文), Launch at Login, and **manual in-app updates** (`Settings → General → Updates` or right-click menu bar icon → `Check for Updates…`).

---

## Recommended On-Device Models

Built-in presets can be downloaded directly inside **Settings → Models**, or add any compatible Hugging Face MLX repo ID under **Custom Repo**:

| Model ID | Approx. Size | Best For |
| --- | --- | --- |
| `mlx-community/HY-MT1.5-1.8B-4bit` | ~1.0 GB | Tencent Hunyuan dedicated translation model (~1 GB) |
| `mlx-community/Qwen3-1.7B-4bit` | ~1.0 GB | Ultra-compact footprint for both words & sentences |
| `mlx-community/Qwen2.5-3B-Instruct-4bit` | ~1.8 GB | Fast everyday word lookups and short sentences |
| `mlx-community/Qwen3-4B-4bit` | ~2.3 GB | Best balance of translation quality and speed |
| `mlx-community/Qwen2.5-7B-Instruct-4bit` | ~4.3 GB | Long passages and technical prose (16GB+ RAM) |

---

## Getting Started

1. **Download an on-device model**: Click the gear icon → **Models**, pick a model (switch Mirror to `HF Mirror` if needed), and click **Download**.
2. **Enable selection translation**: Go to **Settings → General → Accessibility → Open Settings**, enable Pancake once, then highlight text in any app and press `⌥ D`.
3. **Update anytime**: Right-click the menu bar icon → **Check for Updates…** (or **Settings → General → Updates**) to download and install newer GitHub Releases automatically.

---

## Building from Source

Requires **Apple Silicon Mac**, **macOS 15+**, and **Xcode 26+** with Metal Toolchain installed:

```bash
git clone https://github.com/yoyoyoJianbing/Pancake.git
cd Pancake
xcodebuild -downloadComponent MetalToolchain
open Pancake.xcodeproj
```

Or build and package a `.dmg` + `.zip` release locally:

```bash
./scripts/package_release.sh 1.0.0
```

---

## License

[MIT](LICENSE)
