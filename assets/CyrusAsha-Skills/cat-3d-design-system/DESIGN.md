# DESIGN.md — CyrusAsha 3D Animated UI/UX
Version 1.0 • 2026-12-14 • Portable cross-project design contract

## 1. Identity and visual direction

**Origin:** the live HamzehResume design is the source of the UI/UX language. A standalone DESIGN.md was not found in its checkout, so this document was extracted from the actual `tokens.css`, `themes.css`, `components.css`, `motion.css`, `scene3d.css`, and the observable site behavior. The original source CSS is bundled unchanged under `references/resume/`. BidarGeneration contributes its exact six palette families, preserved for both modes in `references/bidar/themes.css`. Six additional palette families were curated using researched color-scale and color-harmony guidance; they are explicitly extensions, not pre-existing BG palettes.

Create a **fully 3D, animated, cinematic, technically polished** web experience. The shared style is architectural/neomorphic rather than flat: layered surfaces, translucent glass, luminous bevels, dimensional cards, depth-aware illustrations and isometric/canvas accents. Use the visual signature of the resume without copying its personal content, routes, identity, or business logic. Visual interest should reinforce information hierarchy rather than compete with it.

- Light: Architectural Porcelain — airy blue-white/silver, subtle depth, confident accents, legible dark text.
- Dark: Obsidian Blueprint — deep ink/navy, luminous accent lines, layered slate surfaces and restrained gradient mesh.
- Use selected palette accents for the brand. Keep contextual success, warning, danger and informational colors semantically independent.
- Brand-specific composition: CyrusAsha portfolio can emphasize monolith/profile and orbital skill visuals; BidarGeneration can use dimensional creative illustrations and warm educational accents; DCC can use clean layered workspace panels, progress and status cues, calmer motion for data-dense screens.
- Aesthetic priority: hierarchy, readable contrast, consistency, depth, smooth intentional animation, and responsive behavior. Avoid arbitrary shadows, excessive glow, unreadable glass text, overloaded backgrounds, and superfluous motion.

## 2. Typography, geometry, spacing

Resume implementation (exact reference values):
| Role | Value |
|---|---|
| Main typeface | Vazirmatn; Segoe UI, Tahoma, sans-serif fallback |
| Monospace | JetBrains Mono; ui-monospace fallback |
| Display | clamp(2.1rem, 1.35rem + 2.6vw, 3.4rem) |
| H1 | clamp(1.75rem, 1.2rem + 1.9vw, 2.6rem) |
| H2 | clamp(1.4rem, 1.1rem + 1.1vw, 1.95rem) |
| H3 | clamp(1.15rem, 1.02rem + 0.5vw, 1.4rem) |
| Body / small / micro | 1rem / .875rem / .78rem |
| Heading / body leading | 1.45 / 1.9 |
| Radius xs/sm/md/lg/xl | 8 / 12 / 16 / 22 / 30px |
| Pills | 999px |
| Spacing xs/sm/md/lg/xl/2xl | .35 / .65 / 1 / 1.6 / 2.6 / 4rem |
| Max container | 1180px |
| Section padding | clamp(3rem, 6vw, 5.5rem) |
| Core perspective | 1200px |
| Fast/normal/slow motion | 140 / 240 / 420ms |
| Easing | cubic-bezier(.22, 1, .36, 1); standard in-out; spring only where appropriate |
| Layering | header 1030; menu 1070; overlay 1080; drawer 1090; toast 1100 |

Use existing licensed locally hosted fonts; do not fetch fonts from third parties or copy font files blindly. RTL Persian must use `lang="fa" dir="rtl"`, English `lang="en" dir="ltr"`; mixed code/URLs use direction isolation. Prefer `margin-inline`, `padding-inline`, inset start/end, flex/grid; flip only directional glyphs, never logos or media. Persian readability takes priority over Latin-style letter spacing.

## 3. Surface and accent system

The original HR geometry and surface modes are separate from accent palette. New kit `assets/base.css` provides semantic `--ca-bg`, `--ca-bg-alt`, `--ca-surface`, `--ca-surface-2`, `--ca-surface-3`, `--ca-text`, `--ca-text-soft`, `--ca-text-muted`, borders and shadows. Reference:
| Semantic surface | Light | Dark |
|---|---|---|
| Background | #f4f7fc | #060a14 |
| Alternate background | #eaf0fa | #0b1121 |
| Surface | #ffffff | #10192e |
| Surface 2 | #f8faff | #14203b |
| Surface 3 | #edf2fb | #1b2a4a |
| Text | #0f162c | #eef2ff |
| Secondary text | #3b4466 | #c5cde6 |
| Muted text | #646e91 | #8b96ba |

### Palettes (12 families × 2 modes)

The first six are unchanged accent values from BidarGeneration; its original base surface and Bootstrap/Geeks bridge remain in the reference CSS. The extension names and pairings are original CyrusAsha combinations inspired by researched accessible color scales and brand intent. All use palette-specific solid, primary/hover/metric gradients, focus, glow, and mesh slots.

| Key | Persian | Accent character | Origin |
|---|---|---|---|
| indigo | نیلی | Indigo/violet, corporate default | BidarGeneration |
| teal | فیروزه‌ای | Teal/cyan, clean commerce | BidarGeneration |
| amber | کهربایی/قهوه‌ای | Amber/brown, warm education | BidarGeneration |
| rose | رز | Rose/wine, modern creative | BidarGeneration |
| emerald | سبز زمردی | Emerald/green, natural | BidarGeneration |
| slate | خاکستری اسلیتی | Slate/steel, professional | BidarGeneration |
| cyrus-gold | سایروس طلایی | Bronze/gold + cyan accent, inspired by CyrusAsha emblem | Extension |
| sapphire | یاقوت آبی | Sapphire/electric blue + ice cyan | Extension |
| amethyst | آمتیست کهکشانی | Purple/violet + fuchsia | Extension |
| copper | مس و سفال | Copper/terracotta + warm brown | Extension |
| forest | یشمی جنگلی | Forest/olive + jade | Extension |
| aurora | شفق منشوری | Teal to violet, luminous aurora | Extension |

Recommended selections when requested: **cyrus-gold / dark** for CyrusAsha, **emerald or amber / light** for education, **sapphire or slate / dark or light** for document control. These are options, not hard-coded defaults in existing sites. Use mode and palette independently.

Canonical `assets/palettes.css` exports `--ca-accent` (readable link/heading tint), `--ca-accent-solid` (contrast-safe solid button), `--ca-accent-2/3` (decorative accents, contrast-check before body text), `--ca-solid-end`, `--ca-gradient-primary`, `--ca-gradient-primary-hover`, `--ca-gradient-metric`, `--ca-focus-ring/border`, `--ca-glow`, `--ca-mesh-1/2`. Use white text on validated primary and hover gradient endpoints; keep readable body text on surfaces, not on arbitrary neon. Never use a color alone to signal state. Verify actual gradients, overlays, and all critical component states, not only endpoints.

## 4. Component and page grammar

Use `references/resume/components.css` for precise geometry, and optional neutral kit in `assets/base.css` and `assets/3d.css`. Preserve component purpose:
- Sticky adaptive navigation with recognizable brand/logo, responsive mobile menu and clearly visible language/theme controls.
- Hero: strong heading, concise value proposition, primary and secondary actions, dimensional visual on the opposite side, ambient low-contrast mesh. Do not duplicate a personal photo/monolith on unrelated sites; use domain-specific scene/artifact.
- Cards: elevated 22px radii, 1px edges, frosted surface optional, shadow and bevel, visual hierarchy, clear actions; interactive cards may lift on hover/focus up to 6px. Glass requires a solid/fallback surface and contrast.
- Buttons: pill/soft/outline/ghost styles, strong primary gradient and accessible hover, pressed, disabled and focus-visible states; tactile 2px lift for intentional interaction, never for disabled states.
- Structured grids: two, three or four columns as content permits, one column at narrow widths; minimum widths prevent overflowing fields. Keep data table density and readability; don't turn every spreadsheet into oversized cards.
- Skill/progress visuals, timeline rails, isometric SVG project covers, media gallery with contained thumbnails, descriptive alt, video controls and accessible dialogs. Never crop away important content or autoplay audio/video.
- Forms: associated labels, visible state/error messages, RTL/LTR logical alignment, native validation/server errors, stable layout. Do not modify form actions, field names, permission checks, CSRF, input validation, database, upload restrictions or payment flows just to restyle them.
- Preserve nav and landmarks; keyboard controls and Escape handling for dialogs/drawers. Public and admin designs can have different density while sharing semantic colors/geometry.
- Responsive guide derived from HR: desktop 1024px+, compact/tablet 641–1024px (navigation adapts near 860px); phone <=640px single column, stacked actions and lighter scenes. Test 320/360/390/430/768/1024/1440 widths, 844x390 landscape and real target content. Mandatory detailed gates: references/RESPONSIVE-GATES.md.

## 5. 3D animation engineering

This is a **3D and animated first** visual design, with graceful fallback. Actual reference `references/resume/scene3d.css` contains a perspective stage, interactive profile monolith, orbit/gyro rings, tilt and holographic glare, skill orbital sphere, laser timeline, isometric project cover, quick-message drawer and toast. `references/resume/motion.css` contains levitation, pulsing beacon, reveal, orbit and marquee motion. These are inspiration/implementation references; their selectors and behaviors are resume-specific.

Use the following techniques intentionally:
- Give each major section a distinct visual depth plane with subtle parallax/mesh, layered elevation and readable base surface. Define perspective outside the interactive child; use `transform-style: preserve-3d` only in necessary components. Use `translateZ` for decorative depth and bounded X/Y rotations for interactive cards (4–8 degrees, not extreme).
- Animated entry: reveal using opacity/proportional translate (~22px) with 80ms stagger capped around 400ms. Content is visible by default; only opt into hidden-state animation after initialization. Keep data/controls available while motion runs.
- Microinteractions: 140–420ms feedback for navigation, buttons, tabs and panels; use CSS opacity/transforms instead of layout-thrashing animation. Progress controls must reflect actual progress; don't fabricate activity.
- Ambient effects: slow 5–7s float, glow pulse (~2.6s), orbital lines or an isometric mesh, lightweight local vector/canvas. For canvas, pause offscreen/hidden, cap DPR / node density, avoid multiple unbounded animation loops, and use requestAnimationFrame. Provide static fallback on touch, low-power or unsupported browsers; reduce visual detail on mobile. Don't use WebGL/large engines if CSS/SVG/canvas suffice. No remote dependencies just for decoration.
- Full 3D animated design must not mean full-page spinning, inaccessible motion, surprise parallax, or animated form/table text. Honor OS `prefers-reduced-motion: reduce` and an accessible motion toggle if project offers one; pause decorative motion on request. Primary content, keyboard interaction, and focus order cannot depend on tilt, scroll animations or mouse location.
- User asked for 3D animated look; choose depth and motion as visible default, but never disable accessibility preferences.

## 6. Adoption contract

Use the skill locally, no deployment implied:
1. Inspect the target's current tokens, selectors, CSS order and init script. If adopting HR visual geometry into a different namespace, map by component purpose; do not rename functional IDs or use source snippets with site-specific links.
2. For new apps load base.css → palettes.css → 3d.css → responsive.css and opt-in classes. For HR existing: keep HR base styles; palettes.css then adapter-hr.css after HR themes, and audit remaining hardcoded indigo/cyan decoration. For BG keep native base/Geeks CSS, add palettes.css/adapter-bg.css only after its themes; preserve native six by comparing computed styles. For DCC map semantic vars to present classes; preserve document workflow and compact tables.
3. Set `data-mode` and `data-theme` on html before first paint. Mode (system/light/dark) and palette are distinct, persisted and validated against whitelist. Reuse existing project storage keys/API and CSP. For new websites use the example generic controller and the small prepaint snippet in `examples/preview.html`. Never create two competing theme controllers.
4. Keep color overrides in semantic layers. No global `!important` hacks or hardcoded palette in views. Use `asp-append-version` or the existing build asset hashing where applicable to avoid stale CSS. Ensure assets are versioned and editable in the user's normal development workflow.
5. Build and verify actual UI for both languages, palette changes, persistence, background on low-end devices, reduced motion, contrast on text/buttons/inputs, native focus, overflow, keyboard, and no application regression. Do not claim all sites altered if only a portable skill was requested.

## 7. Acceptance checklist
- Visible purposeful 3D depth plus animated transitions, responsive composition, static/reduced-motion fallback.
- 12 selectable palettes, each light/dark, no palette bleed into semantic errors or existing site content.
- Consistent typography, spacing, card/button/form styles and brand identity.
- Logical RTL/LTR, native keyboard, accessible contrast and focus, no layout jank.
- Original source and actual target behavior preserved; verification distinguishes skill validation from actual project integration.

## 8. Responsive and specialist integration
CyrusAsha is the lead design contract. The installed skills described in references/UX-WORKFLOW.md provide targeted UX discovery, mobile layout, design critique, accessibility, animation performance and visual/browser test guidance. Preserve original skill directories and load only pertinent guidance. The responsive.css primitives provide touch targets, wrap-safe controls, safe-area helpers, accessible skip link, table overflow region and reduced-motion/touch behavior. Use only opt-in classes. Follow RESPONSIVE-GATES.md on actual screens; no full conformance claim based only on the preview.
## One appearance control (required)
Reuse the existing sun/moon or appearance button as the only header trigger for a single accessible disclosure, following BidarGeneration. Inside it, group System/Light/Dark and all 12 palette choices; keep motion preference here when relevant. Mode and palette remain independent and persist separately. Do not add parallel palette or mode triggers, including at mobile breakpoints; do not remove unrelated controls such as language. Use a native details/summary or a button with aria-expanded and aria-controls, labelled controls, visible focus and Escape/outside dismissal. Don't use role=menu for a panel of ordinary native form controls. Check 320px RTL/LTR and keyboard reachability. For a portable example see examples/preview.html and assets/theme-picker.css and assets/theme-picker.js (reuse the existing theme controller).
### Pointer tilt and palette spotlight
Opt in on visual cards only: put a direct .ca-depth-card inside a stable [data-ca-tilt="14"] wrapper; load assets/card-tilt.css after 3d.css and defer assets/card-tilt.js. Default portfolio cap 14 degrees total (including diagonals), 16–18 only for isolated featured cards, 4–8 for compact cards, and keep forms/tables flat. Pick the cap by hierarchy, without asking users for numerical settings. Palette light follows the pointer behind text, with no extra header controls. Mouse hover only; motion-off, reduced motion, touch and keyboard avoid pointer transforms. Keep native focus visible, actions clickable, geometry stable and reset on leave/cancel/blur. Test opposite corners, focus, touch and reduced motion.
### Tilt anti-jitter gate (mandatory for layered and flip cards)
Use three layers: a stationary outer pointer sensor (the only measured rect), a dedicated inner tilt surface and, when present, a separate nested flip/reveal scene that owns its own rotateY(180deg), animation and backface visibility. Do not attach a second tilt controller to the face, measure a transformed element or write tilt to the same transform as flip/reveal. Keep a stable touch/click area. Decorative glare, rings and overlays use pointer-events:none. Do not reset on mouseout/child boundaries: reset only on true sensor leave (event.relatedTarget outside its subtree), cancel or blur. When projected surfaces extend beyond the sensor, use a small boundary tolerance or clamp to the stable bounds; never let projected geometry redefine the sensor. Suspend tilt during flips and keyboard focus/press when those states otherwise compete.
Verification: sweep slowly across nested links, overlapping rings, edges/corners and front/back faces; check for unintended class toggles, resets or flicker. Assert actual computed transform and independent 180-degree flip composition, not just CSS variable values. Verify static behavior under touch, prefers-reduced-motion and the existing motion-off control.

## Segmented verification entry
Use [assets/verification-code.css](assets/verification-code.css), defer [assets/verification-code.js](assets/verification-code.js), and see [examples/verification-code.html](examples/verification-code.html). Use one labelled real text input plus decorative slots hidden from assistive tech. Set data-kind to otp or captcha and data-length to 4–8 (default 5). Keep entry LTR with a localized surrounding label and hint. OTP uses numeric input mode, one-time-code autocomplete, whole-code paste and Persian/Arabic digit normalization. For an existing fixed-length user-entered text CAPTCHA, preserve case and follow its server format; the shipped option is ASCII alphanumeric only. Do not use this component on third-party or non-fixed-length challenges. Never retrieve, solve or bypass challenges.
Use palette-aware semantic tokens: filled slots have a thicker secondary-accent border and tinted surface, active slots use the primary-accent outline/glow, and future empty slots use the muted field border and surface. Use actual entered characters and an outline as non-color cues, and check focus contrast against the surface. Filled means **entered**, never **verified**; keep pending, server success and invalid states separate. On server rejection set aria-invalid and associate a localized error with aria-describedby; announce dynamically updated errors through the application's accessible error mechanism. Verification, expiry and limits remain server-authoritative; never log/persist codes or put them in URLs.
**Release gate:** check keyboard Tab/arrows/backspace and single-input announcement, paste and mobile autofill, 4/5/8 slots, Persian/Arabic OTP normalization versus CAPTCHA case preservation, 320px and RTL/LTR, zoom, high contrast, reduced motion, no-JS fallback and distinct server-error state. Never obstruct paste or keyboard focus.
