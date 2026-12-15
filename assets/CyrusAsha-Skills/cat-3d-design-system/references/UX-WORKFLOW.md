# Companion skill routing

CyrusAsha is the visual contract and integration lead, not another competing general UI skill. Apply the target's repository rules, security, business behavior and the user's brief first; then DESIGN.md and existing semantic tokens; then specialist advice. Accessibility and functional correctness override decorative motion. Avoid concatenating all skill files into context, duplicating their data or overwriting their original directories.

## Select the smallest useful set

Read the installed companion's SKILL.md when its row applies. Resolve by skill name using the agent's skill loader; if unavailable, look in the same parent directory as this skill (shared .agents/skills or the agent's own skill root). Follow references only as needed. A missing companion is not a blocker: use the bundled responsive gates and record the missing tool. Never install packages, run network-dependent setup, publish or enable telemetry merely to activate a companion.

| Phase / use | Companion skill | What to use; constraints |
|---|---|---|
| Default UI/UX discovery | ui-ux-pro-max | Local searchable UX guidance, styles, RTL-aware product guidance, product/stack research. Query one semantic concern at a time. For new systems use --design-system as advisory (do not persist its generated DESIGN.md over ours). |
| Visual identity and polish | frontend-design, impeccable | One lead for the creative direction; the other as a focused critique, not competing redesign recipes. Use the actual CyrusAsha identity, typography, palette and content. Impeccable's surface modes: Persuade/Experience for portfolio and educational marketing, Operate/Read for dashboards and tables. Use its craft-floor and relevant adapt/polish reference if available; do not require its CLI. |
| Mobile layout | layout-system | Content-driven responsive Grid/Flex, 320px reflow, shrinkable tracks, adaptive sidebars, safe areas and RTL logical properties. Read RESPONSIVE-GATES.md on every web UI change. |
| Visual hierarchy | refactoring-ui (or visual-hierarchy-refactoring) | Refine hierarchy, type and whitespace, avoid generic card repetition. |
| Tokens / consistency | design-system, color-system, typography-system | Audit and map existing tokens; no replacement of palette set, established fonts or source reference files. |
| Implementation quality | frontend-ui-engineering | Real semantics, native affordances, component states and project-native implementation. Detect stack; do not copy React/Next patterns into ASP.NET Razor. |
| Usability | ux-heuristics | Check how real users complete key tasks, visible status/errors, navigation and recovery. Use ux-flow only if specifically simplifying a workflow and its project-independent guidance fits. |
| Inclusive design | accessibility-excellence | WCAG 2.2 AA target with manual keyboard, label/state/contrast validation. Web-only and generic recommendations first; frontend-a11y only for React/Next if the stack fits. |
| 3D, interaction & motion | animate, animation-performance | Plan purposeful motions, under-300ms frequent feedback, transform/opacity, reduced/disabled motion, static touch fallback. For a requested motion review use review-animations if callable; otherwise read relevant standards on demand, not as an automatic model invocation. |
| Visual code review | web-design-guidelines, web-design-reviewer | Review relevant changed files against bundled local guidelines; render live authorized local pages, inspect actual screenshots and fix layout. Avoid network refresh of snapshots. |
| Repeatable verification | playwright-expert, visual-testing, cross-browser-testing | Existing runner only: real browser assertions, phone/tablet/desktop captures, approved visual baselines, browser matrix where available. No cloud uploads of private screenshots. |

Do not blindly invoke app-specific instructions or commands (e.g. design-pass has project-specific fixtures and auth setup). Do not import unrelated frameworks or force preloader/scroll hijacking/WebGL for a business UI.

## Example local searches

From the installed ui-ux-pro-max skill root, using an existing Python runtime:
```bash
python scripts/search.py "mobile responsive touch reflow" --domain ux -n 8
python scripts/search.py "reduced motion hover touch" --domain ux -n 5
python scripts/search.py "focus not obscured" --domain ux
python scripts/search.py "long token wrapping" --domain ux
```
For Persian/Arabic style or product research add --rtl; verify returned compatibility. Don't send proprietary code, personal data, or credentials in external queries. Python command path varies (prefer verified interpreter). These two first searches were executed locally against ux-guidelines.csv; confirmed guidance covers touch-friendly targets/spacing, mobile-first layout, viewport meta, table handling, reduced motion and hover versus tap.

## Execution order
1. Brief, audience, project, current layout and business flows. Identify mobile and desktop content and components before redesign.
2. Select one visual lead and relevant specialists from the table; keep CyrusAsha styling and palette source-of-truth. Choose sensible density (educational/portfolio vs operation).
3. Build using the project's own markup/stack and semantic tokens, then integrate optional responsive.css and 3d.css as appropriate. Keep touch and keyboard equal citizens.
4. Run RESPONSIVE-GATES.md, review changed states, run palette checks and relevant functional tests. Use the local browser check of this skill for the preview itself, not as proof of target coverage.
5. Report scope, matrix, blockers, real versus emulated devices, and observed failures. No claim of exhaustive WCAG or browser conformance without evidence.

## One appearance control (required)
Reuse the existing sun/moon or appearance button as the only header trigger for a single accessible disclosure, following BidarGeneration. Inside it, group System/Light/Dark and all 12 palette choices; keep motion preference here when relevant. Mode and palette remain independent and persist separately. Do not add parallel palette or mode triggers, including at mobile breakpoints; do not remove unrelated controls such as language. Use a native details/summary or a button with aria-expanded and aria-controls, labelled controls, visible focus and Escape/outside dismissal. Don't use role=menu for a panel of ordinary native form controls. Check 320px RTL/LTR and keyboard reachability. For a portable example see examples/preview.html and assets/theme-picker.css and assets/theme-picker.js (reuse the existing theme controller).