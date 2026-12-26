---
name: "Circuitry & Co."
description: "Precision-sharp light-mode retail and micro-repair design system combining crisp neutral hardware surfaces, high-contrast crimson deal accents, and technical grotesque typography."
---

## Overview

**Circuitry & Co.** is a mobile-first electronics e-commerce and micro-repair platform that pairs fast-moving accessory deals with certified TV and chip-level motherboard repair services. The interface draws inspiration from major electronics retailers while stripping away visual clutter in favor of **Precision Sharp** modularity: crisp `1px` structural dividers, zero heavy drop shadows, and generous breathing room around product photography and pricing.

- **Brand Personality:** Technical, dependable, and deal-sharp.
- **Target Audience:** Everyday tech buyers hunting weekly accessory deals and device owners needing trustworthy TV or board-level repair.
- **Design Style:** Corporate / Modern Retail with Precision Sharp structural grids.

## Colors

The palette pairs a crisp neutral hardware canvas (`#FAFAFA` / `#FFFFFF`) with a saturated **Precision Crimson** (`#B91C1C`) primary reserved for flash deals, primary actions, and savings badges, and **Graphite Ink** (`#1F2937`) for secondary hardware controls and repair-bench accents.

- **Primary (`#B91C1C`):** Drives weekly deal highlights, flash-sale countdowns, and primary purchase CTAs.
- **Secondary (`#1F2937`):** Anchors repair-bench cards, category navigation, and dark hardware contrast blocks.
- **Neutral Surfaces:** Pure white (`#FFFFFF`) product cards sit on an off-white (`#FAFAFA`) canvas separated by crisp `1px` neutral borders (`#E4E4E7`), avoiding pinkish or muddy tints.
- **Semantic Status:** Emerald (`#15803D`) for in-stock and certified warranty states; Amber (`#B45309`) for low-stock or ending-soon alerts.

```yaml
colors:
  accent: "#1F2937"
  success: "#15803D"
  on-success: "#FFFFFF"
  warning: "#B45309"
  on-warning: "#FFFFFF"
  light:
    primary: "#B91C1C"
    on-primary: "#FFFFFF"
    primary-container: "#FEE2E2"
    on-primary-container: "#7F1D1D"
    secondary: "#1F2937"
    on-secondary: "#FFFFFF"
    secondary-container: "#F3F4F6"
    on-secondary-container: "#111827"
    tertiary: "#0F766E"
    on-tertiary: "#FFFFFF"
    tertiary-container: "#CCFBF1"
    on-tertiary-container: "#134E4A"
    error: "#BA1A1A"
    on-error: "#FFFFFF"
    error-container: "#FFDAD6"
    on-error-container: "#93000A"
    background: "#FAFAFA"
    on-background: "#18181B"
    surface: "#FAFAFA"
    surface-dim: "#E4E4E7"
    surface-bright: "#FFFFFF"
    surface-container-lowest: "#FFFFFF"
    surface-container-low: "#F4F4F5"
    surface-container: "#EFEFEF"
    surface-container-high: "#E4E4E7"
    surface-container-highest: "#D4D4D8"
    on-surface: "#18181B"
    surface-variant: "#F4F4F5"
    on-surface-variant: "#52525B"
    outline: "#71717A"
    outline-variant: "#E4E4E7"
    inverse-surface: "#18181B"
    inverse-on-surface: "#FAFAFA"
    inverse-primary: "#FCA5A5"
  dark:
    primary: "#FCA5A5"
    on-primary: "#7F1D1D"
    primary-container: "#991B1B"
    on-primary-container: "#FEE2E2"
    secondary: "#D1D5DB"
    on-secondary: "#111827"
    secondary-container: "#374151"
    on-secondary-container: "#F9FAFB"
    tertiary: "#5EEAD4"
    on-tertiary: "#134E4A"
    tertiary-container: "#115E59"
    on-tertiary-container: "#CCFBF1"
    error: "#FFB4AB"
    on-error: "#690005"
    error-container: "#93000A"
    on-error-container: "#FFDAD6"
    background: "#111827"
    on-background: "#F9FAFB"
    surface: "#111827"
    surface-dim: "#0B0F19"
    surface-bright: "#1F2937"
    surface-container-lowest: "#0B0F19"
    surface-container-low: "#18181B"
    surface-container: "#1F2937"
    surface-container-high: "#27272A"
    surface-container-highest: "#3F3F46"
    on-surface: "#F9FAFB"
    surface-variant: "#27272A"
    on-surface-variant: "#A1A1AA"
    outline: "#71717A"
    outline-variant: "#3F3F46"
    inverse-surface: "#FAFAFA"
    inverse-on-surface: "#18181B"
    inverse-primary: "#B91C1C"
```

## Typography

**Archivo** delivers tight, retail-sharp display headlines for flash-sale banners and section headers, paired with **Instrument Sans** for clean product titles, specs, and UI controls. **Source Code Pro** is used for SKU codes, wattage specs, and countdown timers with `tabular-nums`.

```yaml
typography:
  display-lg:
    fontFamily: "Archivo"
    fontSize: 40px
    fontWeight: 700
    lineHeight: 44px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Archivo"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 32px
    letterSpacing: -0.4px
  headline-lg:
    fontFamily: "Archivo"
    fontSize: 34px
    fontWeight: 700
    lineHeight: 40px
    letterSpacing: -0.3px
  headline-lg-mobile:
    fontFamily: "Archivo"
    fontSize: 22px
    fontWeight: 700
    lineHeight: 28px
    letterSpacing: -0.2px
  headline-md:
    fontFamily: "Archivo"
    fontSize: 18px
    fontWeight: 700
    lineHeight: 24px
    letterSpacing: -0.1px
  title-md:
    fontFamily: "Instrument Sans"
    fontSize: 15px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  title-sm:
    fontFamily: "Instrument Sans"
    fontSize: 13px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: 0px
  body-md:
    fontFamily: "Instrument Sans"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 18px
    letterSpacing: 0.1px
  label-lg:
    fontFamily: "Instrument Sans"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: 0.1px
  label-sm:
    fontFamily: "Instrument Sans"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 14px
    letterSpacing: 0.3px
  mono-sm:
    fontFamily: "Source Code Pro"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0px
```

## Layout & Spacing

Mobile-first `390px` fluid grid with `16px` outer page gutters and `12px` card-to-card gaps. Two-column product grids align strictly on a `4px` base step. Sections are separated by `24px` vertical rhythm. On tablet (`768px`) and desktop (`1280px`), the 2-column accessory grid expands to 4 columns within a `1200px` max-width container.

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 12px
  gutter-lg: 16px
  gutter-xl: 24px
  section: 28px
  page-margin: 16px
```

## Elevation & Depth

**Precision Sharp — Flat with Structural Borders.** Cards and interactive panels sit on `surface-container-lowest` (`#FFFFFF`) over `surface` (`#FAFAFA`) with crisp `1px` `outline-variant` (`#E4E4E7`) borders and **zero drop shadows**. Sticky headers use solid `surface-container-lowest` with a `1px` bottom border (no `backdrop-blur` or glassmorphism).

## Shapes

Micro-rounded technical geometry: `4px` (`DEFAULT`) on product cards, buttons, and inputs; `2px` (`sm`) on discount/spec tags; `8px` (`md`) on hero banners and repair-bench containers; `9999px` (`full`) reserved strictly for category filter pills and cart count badges.

```yaml
rounded:
  sm: 2px
  DEFAULT: 4px
  md: 8px
  lg: 12px
  full: 9999px
```

## Motion & Micro-interaction

Fast, mechanical state changes (`100ms` `ease-out`) on filter chips, `+ Add` cart buttons, and repair service toggles. Expandable repair diagnostic panels transition smoothly over `200ms` with `cubic-bezier(0.2, 0, 0, 1)`. Only `transform`, `opacity`, and color properties animate; `prefers-reduced-motion` disables transitions.

```yaml
motion:
  state-change:
    duration: 100ms
    delay: 0ms
    timingFunction: ease-out
  panel-expand:
    duration: 200ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
```

## Voice & Content Strategy

- **Tone of Voice:** Direct, spec-literate, and transparent. Quote exact wattage, refresh rates, and repair turnaround times rather than hype ("140W GaN 3-Port Charger", "48-Hour Chip-Level Diagnostics").
- **Capitalisation:** Sentence case for UI labels, buttons, and product descriptions; Title Case for brand/product names.
- **Button & Action Labels:** Action-oriented verb phrases (`+ Add`, `Book Repair`, `Shop Flash Deals`, `View All`).
- **Numbers & Pricing:** Always use `tabular-nums` (`$39.99`, `Save 35%`, `04:18:52`).

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Chip** → `@components/chip.html` — `chip-action`, `chip-input`, `chip-with-icon`
- **Searchbar** → `@components/searchbar.html` — `searchbar-standard`, `searchbar-with-suggestions`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`
