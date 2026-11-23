# HUD sizing by viewport-height ratio

Status: accepted

The HUD spec sizes elements against a hardcoded 1920x1080 reference (`min(viewport_width / 1920, viewport_height / 1080)`, e.g. "64x64 pixels at 1080p"). Under this project's canvas (`canvas_items` stretch, `expand` aspect, 1152x648 base) that formula evaluates to a constant 0.6 - 1152/1920 = 648/1080 - so it never reacts to the display; it is an authoring convention, not behavior. Decision: all HUD sizes are ratios of the viewport height, recomputed on every resize; no reference resolution appears anywhere in code, and the spec's 1080p numbers survive as conversion notes (`ratio = value / 1080`). The rejected alternative was fixed canvas units, which shrink the HUD relative to the screen on canvases taller than 16:9 (the avatar renders at 8.3% of screen height on a 4:3 window instead of 11.1%); ratios keep the relative size on every aspect and match the precedent in the retired prototype's ratio-based action column. The title screen uses its own fixed column (ADR 0006).

## Consequences

- Physical scaling continues to come from the project's stretch transform; ratios only decide canvas-unit sizes.
- Widgets receive canvas units from their owners and derive internal text and border metrics from their own size; only `GameHud` reads the viewport.
- Scene preview values stay authored at the spec's 1080p numbers; runtime recomputes them (0.6x in canvas units at the 16:9 base window, 1:1 at a 1080p display).
- In the editor, a component opened standalone seeds its height from `display/window/size/viewport_height`; that seed is preview-only and is never read at runtime.
