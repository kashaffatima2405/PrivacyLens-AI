# Brand — PrivacyLens AI, Premium Edition

## Tagline

**See the Risk. Hear the Truth. Stay in Control.**

## Logo

An original logo, drawn for this project — not a stock icon:

- **Shield** — the outer shape: protection, the product's promise.
- **Camera lens aperture** — six blades forming a swirl inside the
  shield: the "Lens" in PrivacyLens.
- **Small padlock** — at the base of the shield: control, the user
  decides.
- **Gradient** — cyan (`#22A9EC`) → turquoise (`#00F5D4`) →
  violet (`#9C4DFF`), left to right, on a midnight background
  (`#090E1B`).

The logo was generated as raster assets with a Python/PIL script
and as a hand-written vector (`mobile/assets/brand/logo.svg`).
The same drawing is also implemented as a Flutter `CustomPainter`
(`LogoPainter` in `lib/presentation/widgets/brand_painters.dart`),
so the header and splash can draw it crisply at any size.

### Assets

| Asset | Used for |
| --- | --- |
| `mobile/assets/brand/logo.png` (1024) | App header, About screen, README |
| `mobile/assets/brand/logo_splash.png` (512) | Splash screen (`launch_background.xml`) |
| `mobile/assets/brand/logo_foreground.png` (432, transparent) | Adaptive launcher icon foreground |
| `mobile/assets/brand/logo_background.png` | Adaptive launcher icon background (solid `#090E1B`) |
| `mobile/assets/brand/logo_mono.png` (white silhouette) | Notification icon |
| `mobile/assets/brand/logo.svg` | Vector source of truth |
| `mobile/android/app/src/main/res/mipmap-*/ic_launcher.png` | Launcher icon (mdpi 48 → xxxhdpi 192) |
| `mobile/android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml` | Adaptive icon |
| `mobile/android/app/src/main/res/drawable/launch_background.xml` | Splash: midnight + logo |
| `mobile/android/app/src/main/res/drawable/ic_notification.png` | Notification icon (`NotificationHelper.kt`) |

No default Flutter or Android icon remains anywhere in the app.

## Design tokens

Single source of truth: `lib/core/theme/app_theme.dart`.

| Token | Value | Use |
| --- | --- | --- |
| Background | `#090E1B` | App background (dark theme) |
| Deep surface | `#111827` | Sheets, nav bar |
| Card surface | `#151E30` | Cards |
| Neon turquoise | `#00F5D4` | Accent, selected states |
| Electric cyan | `#22A9EC` | Accent, gradient start |
| Violet | `#9C4DFF` | Accent, gradient end |
| Lavender | `#B69CFF` | Light-theme accent, highlights |
| Text | `#F8FAFC` | Primary text |
| Secondary text | `#A5B4C8` | Secondary text |

Risk colours (never replaced by the brand gradient):

| Level | Colour |
| --- | --- |
| Low | `#22C55E` (green) |
| Moderate | `#FACC15` (yellow) |
| High | `#F97316` (orange) |
| Critical | `#EF4444` (red) |
| Unknown | `#94A3B8` (grey) |

### Light theme

An optional light lavender theme exists (`AppTheme.lightTheme`):
background `#F4F1FF`, violet primary, same risk colours. It is
selectable in Settings > Language and Appearance. It has **not**
been checked on a physical device — see
`docs/FINAL_TESTING_CHECKLIST.md` §11.

## Rules

- Cyan–violet gradients are for **branding** (logo, hero, Scan
  button, Lens). They never colour a risk level, a score, or a
  finding — risk is always green / yellow / orange / red / grey.
- The logo is never used as a background image, never stretched,
  and never placed on a busy photo.
- The assistant ("Lens") uses the same cyan/violet palette with
  glowing cyan eyes, so the brand and the assistant read as one
  product.
- Glassmorphism is restrained: translucent surfaces with a
  visible border, only on the hero, the nav bar, and the player
  bar — never over text that must stay readable.
