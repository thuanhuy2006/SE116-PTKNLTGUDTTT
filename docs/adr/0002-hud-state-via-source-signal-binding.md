# HUD state via setters and source-signal binding

Status: accepted

The HUD consumes game state only through its eleven public setters and an optional name-based subscription helper (`GameHud.bind_event_source` over the `HudContract` table: seven canonical signal names, arity-checked, idempotent). The four legacy-transport setters (`set_counter`, `set_message`, `show_hint`, `hide_hint`, added with the legacy-extras port) are documented in ADR 0003. A global EventBus autoload was considered — producers emit, the HUD subscribes in `_ready` — and deferred: today every HUD event has exactly one consumer and every source already carries the right signal (`Health.changed`, `DayNight.time_changed`, `WeaponHolder.weapon_changed`), so a bus would add a global name and make "who emits / who listens" unanswerable from a call site, without removing wiring work; introducing one is also a game-wide decision that the HUD should not trigger. The migration path is recorded: if the game adopts a bus for other reasons, `hud.bind_event_source(EventBus)` works unchanged because a bus is just another Object with signals; a full bus-based subscription inside the HUD remains an explicitly deferred decision.

## Consequences

- Wiring is local: `ui/hud/hud_host.gd` is the single file where game → HUD connections are visible.
- HUD test suites bind `RefCounted` stubs; no global state is needed.
- The `HudContract` table is the checklist any future bus must satisfy.