# Design System: Pancake (macOS Menu Bar Translator)

## 1. Visual Theme & Atmosphere
A tactile, Swiss-precision macOS utility with a calm editorial atmosphere. Instead of noisy boxes-inside-boxes or loud neon controls, Pancake behaves like a native extension of macOS: a single translucent neutral architectural surface anchored precisely beneath the menu bar icon, structured exclusively by 1px whisper hairlines, crisp typographic hierarchy, and fluid spring physics.

- **Density:** Daily App Balanced (5/10) — compact and adaptive vertically, expanding downward only as content demands, eliminating dead empty space.
- **Variance:** Refined Asymmetric Utility (5/10) — left-aligned functional controls, clear visual weight separation between source input (quiet secondary) and translated output (unmistakable primary hero).
- **Motion:** Fluid Spring Physics (6/10) — weighted tactile transitions (`response: 0.28, dampingFraction: 0.82`) for engine switching, content reveals, and state morphs; skeletal shimmer loaders in place of generic spinners.

## 2. Color Palette & Roles
Strict Zinc neutral scale with **one** restrained warm accent (saturation < 70%). Pure `#000000` is strictly banned.

### Light Mode
- **Translucent Canvas** (`#F9FAFB` over `.hudWindow` / `.popover` vibrancy) — Primary unified panel surface
- **Elevated Micro-Surface** (`#FFFFFF` at 72% opacity) — Active segmented thumb, keycaps, hover pills
- **Charcoal Ink** (`#18181B`) — Primary translation hero text, headwords, active icons
- **Muted Slate** (`#52525B`) — Source input text, secondary labels
- **Quiet Steel** (`#71717A`) — Metadata, phonetics, timestamps, placeholders
- **Whisper Hairline** (`rgba(24, 24, 27, 0.08)`) — 0.5pt–1pt structural horizontal dividers and outer rim
- **Warm Terracotta** (`#C85A32`) — Single calibrated accent (parts-of-speech tags, active pin indicator, example quote rail, primary download action)

### Dark Mode
- **Obsidian Glass** (`#18181B` over dark vibrancy) — Primary unified panel surface
- **Raised Zinc** (`#27272A` at 82% opacity) — Active thumb, keycaps, hover pills
- **Off-White Ink** (`#F4F4F5`) — Primary translation hero text, headwords
- **Silver Slate** (`#A1A1AA`) — Source input text, secondary labels
- **Dim Pewter** (`#71717A`) — Metadata, phonetics, placeholders
- **Whisper Dark Hairline** (`rgba(244, 244, 245, 0.10)`) — Structural dividers and outer rim
- **Soft Terracotta** (`#E07850`) — Single calibrated accent adapted for dark contrast

## 3. Typography Rules
- **Headword / Display:** Native SF Pro Display (Semibold, 19pt, tight tracking `-0.3pt`) — weight-driven authority without oversized banners.
- **Hero Translation Body:** Native SF Pro Text / PingFang SC (Regular/Medium, 15.5pt, `5pt` line spacing) — calm readability with relaxed leading.
- **Source Input Text:** Native SF Pro Text / PingFang SC (Regular, 14pt, Muted Slate `#52525B`) — intentionally quieter than the translated result so the eye immediately locks onto the output.
- **Metadata / Phonetics / POS / Shortcuts:** SF Mono (Medium, 11–12pt) — crisp alignment for IPA phonetics, part-of-speech tags (`n.`, `v.`, `adj.`), model sizes, download percentages, and keycaps.
- **Banned:** `Inter`, generic serif fonts (`Times New Roman`, `Georgia`, `Garamond`), pure `#000000`, oversized gradient text.

## 4. Component Stylings
- **Unified Panel Shell:** Borderless floating `NSPanel` (width `400pt`, adaptive height `200pt–480pt`), corner radius `14pt` continuous, crisp `0.5pt` hairline border, soft diffused system shadow. Anchored exactly `6pt` below the macOS menu bar and horizontally centered beneath the Pancake status bar icon; top edge stays locked while height adapts downward.
- **Engine Switcher:** Custom sliding pill track (`height: 26pt`) with monochrome high-contrast thumb (`#18181B` light / `#F4F4F5` dark) and spring-animated `matchedGeometryEffect` indicator. Zero oversaturated yellow or purple fills.
- **Surface Separation:** No nested rounded white cards inside gray shells. Zones (Header, Input, Output, Footer) sit directly on the unified canvas separated by `0.5pt` Whisper Hairlines.
- **Buttons:** Flat ghost icon buttons (`26x26pt`) with subtle hover fill (`6%` ink opacity) and tactile `0.96` active press scale. Maximum one primary accent CTA in Settings; zero outer neon glows.
- **Dictionary Card:** Left-aligned editorial hierarchy — Headword + mono IPA + inline speaker button -> aligned mono POS tags + definitions -> bilingual examples accented by a `2pt` vertical Warm Terracotta rail instead of a boxed container.
- **Loading States:** Animated 3-line skeletal shimmer bars matching output text proportions, paired with a quiet monospace status line. Generic circular spinners are banned in the output area.
- **Empty States:** Calm editorial composition with physical macOS keycap badges (`⌥ Space`, `⌥ D`) showing how to invoke Pancake immediately.

## 5. Layout Principles
- Single unified vertical column (`400pt` width) with `16pt` horizontal gutters and balanced vertical rhythm (`10–14pt` section padding).
- Adaptive height driven by content: compact when idle or translating a single line, smoothly expanding downward for dictionary entries, long paragraphs, or History/Vocab browsing.
- Clean spatial separation with zero overlapping floating widgets over text.

## 6. Motion & Interaction
- **Spring Physics:** `Animation.spring(response: 0.28, dampingFraction: 0.82)` for engine switcher, tab transitions, and button press feedback.
- **Perpetual Micro-Interactions:** Subtle linear shimmer sweep across skeleton loader bars; smooth streaming text reveal; brief green checkmark morph on Copy.
- **Performance:** Animate exclusively via SwiftUI transforms and opacity; never animate window origin jitter.

## 7. Anti-Patterns (Banned)
- No emojis in UI chrome
- No pure black (`#000000`)
- No oversaturated yellow/purple/neon buttons or outer glows
- No nested double-box white cards surrounded by gray padding
- No static oversized empty whitespace boxes
- No generic circular loading spinners in primary content areas
- No redundant brand headers or duplicate action buttons
- No fabricated metrics or filler copy
