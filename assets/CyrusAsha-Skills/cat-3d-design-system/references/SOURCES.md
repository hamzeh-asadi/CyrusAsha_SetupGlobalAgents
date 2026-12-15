# Source inventory and interoperability

## Exact local references (copied 2026-12-14)
- `resume/`: HamzehResumeProject/Src/Presentation/HR.Mvc/wwwroot/css/design-system/{tokens,themes,components,motion,scene3d}.css. The standalone resume DESIGN.md did not exist in the checked project/parent directories; DESIGN.md was reconstructed from these actual source files and the design observed on the live site. No personal data or media included.
- `bidar/`: BidarGenerationProject/Src/Presentation/BG.Mvc/wwwroot/design-system/{themes,tokens}.css and wwwroot/js/theme.js. The six source palette names are indigo, teal, amber, rose, emerald and slate, each with two data-mode selectors. The original BG CSS contains base surfaces plus Bootstrap/Geeks bridge; `assets/palettes.css` extracts only the 12 accent blocks, replaces the --ds- prefix with --ca-, and adds a derived --ca-solid-end. A validation script checks that source properties/values were not altered.
- Retain the reference source files for study; do not blindly apply domain-specific CSS/JS, nor write over any project file from this skill. Avoid copying proprietary fonts or libraries.

## Researched color guidance and extended palette origin
- [Radix Colors: composing a palette](https://www.radix-ui.com/colors/docs/palette-composition/composing-a-palette) — separate neutral, semantic and accent scales and support mode-specific pairing.
- [Radix Colors: understanding the scale](https://www.radix-ui.com/colors/docs/palette-composition/understanding-the-scale) — use suitable steps for surfaces/text and choose foreground based on contrast rather than a fixed assumption.
- [Tailwind CSS v3 color palette](https://v3.tailwindcss.com/docs/customizing-colors) — useful standardized hex families, used as inspiration and selected swatches for the six original CyrusAsha extensions.
- [Adobe color harmony guide](https://www.adobe.com/uk/creativecloud/design/discover/color-palette.html) — analogous/complementary and split-complementary relationships inform the custom pairings.

The new palettes are **curated CyrusAsha combinations**, not separate official palettes from those sources. The pairing/selection, gradients, alpha and lighting are local design decisions. All contrast assertions are independently measured only for specified base surface/foreground pairs and solid/gradient stops. Do not infer that all component overlays and all intermediate values are certified WCAG compliant.

## Use existing CSS namespaces
| App | Existing accent namespace | Strategy |
|---|---|---|
| HamzehResume | --hr-* | assets/adapter-hr.css; preserve HR tokens/surfaces/geometry; review hardcoded effects. |
| BidarGeneration | --ds-*, --gk-* | assets/adapter-bg.css; loaded after BG theme source; keep mode/Geeks bridges and use their existing theme engine after extending its palette list and pickers. |
| DCC | Inspect actual project first | Map --ca-* to the project's existing semantic variables/selectors; keep theme and document controls. |
| New / other | --ca-* | base.css, palettes.css, 3d.css, optional theme-controller.js. |

Source snapshots are reference assets, not dependencies. The example imports only the portable CSS/JS. No network connection is needed to preview. 
