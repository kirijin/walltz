# Walltz design system

Read this file before any UI change. It is the standing rule set the design
lint (verify-features.sh §22) enforces increment by increment.

## Direction (five lines)

- **Product**: a wallpaper composer — the user's photo becomes a calm desktop.
- **Character**: quiet, exact, film-stock warm. Darkroom discipline, not
  decoration.
- **World**: photography and print — Kodachrome tones, matte paper, optical
  margins.
- **Moments**: the live preview pane and the preset thumbnail grids are the
  one bright element; everything else stays quiet so they read instantly.
- **Signature**: the mood engine and the golden-ratio 5% margins.

Banned direction words for this product: clean, modern, sleek, premium.
Calm is the brand, not a synonym for empty.

## Invariants

- **Spacing**: Kirigami.Units tokens only (`smallSpacing`, `largeSpacing`,
  `gridUnit` multiples). Raw px is reserved for thumbnail/tile grids
  (PatternTile, swatches) and the Flickable viewport math.
- **Type**: three levels — window title, section header, control text.
  `font.bold` only on section headers. ≤7 font sizes total.
- **Accent**: `Kirigami.Theme.highlightColor` for selection/focus only.
  One accent, zero hardcoded chrome hex (palette model data is content,
  not chrome). ≤3 grays, always via Theme roles.
- **Radius**: `Kirigami.Units.cornerRadius` everywhere.
- **One filled button per screen region**; the rest are flat/checkable.
- **Alignment**: every section left-aligns to the leading edge; only the
  preview centers. No `Item { Layout.fillWidth: true }` spacer rows.
- **Motion**: conditional sections animate (150–200ms, Kirigami duration
  tokens). Nothing pops.
- **Values visible**: every SliderRow shows its value persistently —
  hover-only values are a defect.

## Procedure for UI changes (unslop order)

1. Audit — run the element census, write every tell down (one line each).
2. Direction — this file; do not invent a new one per task.
3. Spacing/rhythm pass first — it changes everything downstream.
4. Copy pass — humanize-checked UI strings (tooltips, titles, actions).
5. Structure pass — grouping, sections, disclosure.
6. Visuals and motion LAST.

Each pass lands behind a green `verify-features.sh` (run on HOST) and the
baseline render hash. The user's eye is the acceptance gate for visual
steps; HTML sketch variants (see ~/notes/research/walltz-ui-practices/) are
the pre-QML comparison tool.
