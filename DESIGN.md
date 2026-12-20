# Design System: Pancake (macOS Menu Bar Translator)

## 1. Visual Theme & Atmosphere
A serene, studio-grade macOS utility guided by Dieter Rams restraint and native Apple glass craft. Rather than slicing the interface with edge-to-edge horizontal rules, Pancake structures information through **calibrated negative space**, **subtle tonal elevation**, and **pure GPU spring choreography**.

- **Density:** Calm & Airy (4/10) — generous 16–20pt internal gutters and purposeful vertical breathing room; zero cramped bars.
- **Hierarchy:** Figure-Ground Tonal Separation — quiet translucent glass for header and source input; a softly luminous, inset tonal reading card for the translated hero output.
- **Motion:** 120Hz GPU Spring Physics (`response: 0.28, dampingFraction: 0.88`) running inside a fixed transparent canvas — zero window-buffer jitter, immovable header.

## 2. Color Palette & Roles
Strict Zinc neutral scale paired with **one** warm honey-gold accent (Pancake's signature hue, saturation < 75%). Pure `#000000` is strictly banned.

### Light Mode
- **Glass Shell** (Native `.popover` behind-window vibrancy) — Outer architectural canvas
- **Elevated Reading Surface** (`#FFFFFF` at 68% opacity) — Inset hero translation card & active controls
- **Specular Glass Rim** (`#FFFFFF` 65% → 15% top-down gradient, `0.5pt`) — Subtle native edge catch-light
- **Charcoal Ink** (`#18181B`) — Hero translation text, headwords
- **Muted Slate** (`#52525B`) — Source input text, quiet secondary copy
- **Quiet Steel** (`#71717A`) — Placeholders, IPA phonetics, subtle icons
- **Warm Honey Gold** (`#C9941E` text / `#E8B438` fills) — Single calibrated accent for active toggles, dictionary POS tags, quote rails, and saved stars

### Dark Mode
- **Obsidian Glass Shell** (Native `.popover` dark vibrancy) — Outer architectural canvas
- **Luminous Tonal Surface** (`#FFFFFF` at 6.5% opacity) — Inset hero translation card creating calm figure-ground contrast without harsh dividers
- **Specular Glass Rim** (`#FFFFFF` 16% → 4% top-down gradient, `0.5pt`) — Crisp Apple-grade glass bevel
- **Off-White Ink** (`#F4F4F5`) — Hero translation text, headwords
- **Silver Slate** (`#A1A1AA`) — Source input text
- **Dim Pewter** (`#71717A`) — Placeholders, IPA phonetics, subtle icons
- **Soft Honey Gold** (`#F0C24B`) — Single calibrated dark-mode accent

## 3. Typography Rules
- **Hero Translation:** Native SF Pro Text / PingFang SC (`16.5pt`, Regular, `5.5pt` line spacing) — unmistakable visual priority.
- **Dictionary Headword:** SF Pro Display (`20pt`, Semibold, `-0.35pt` tracking).
- **Source Input:** SF Pro Text / PingFang SC (`14.5pt`, Regular, `4pt` line spacing, Muted Slate) — deliberately calmer than the translation.
- **Phonetics / POS / Metadata:** SF Mono (`11–11.5pt`, Medium).
- **Banned:** `Inter`, generic serifs, pure `#000000`, neon glows, emojis in chrome.

## 4. Spatial & Component Architecture
- **No Horizontal Divider Bars in Translator Panel:** Separation comes strictly from negative space (`8–14pt` air) and the `10pt`-inset rounded (`12pt`) tonal reading surface.
- **Integrated Action Row:** Copy, Speak, and Save icon buttons rest quietly inside the bottom padding of the reading card — no fenced-off 4th footer strip.
- **Floating Library Rows:** History & Saved items use spaced rounded rows (`cornerRadius: 10`, `4pt` gap) with soft hover washes — zero table dividers.
- **Skeletal Shimmer Loaders:** Animated 3-bar soft shimmer inside the reading card — zero generic circular spinners.
