# Legacy HUD messages delivered through a group bridge

Status: accepted

Sixteen gameplay call sites (day/night zone, arena encounters, pickups, puzzle stones, enemy barks, level completion) address the HUD via `get_tree().call_group("hud", "flash_message"/"show_hint"/"hide_hint", ...)`, but the new HUD is a passive consumer that must not join groups or know about gameplay (ADR 0002, plan Rule 1). Decided: `ui/hud/hud_host.gd` — already the single game-side, passivity-exempt file — joins the `"hud"` group, implements the three legacy methods with their exact signatures (including `flash_message`'s `seconds := 2.5` default and `hide_hint`'s owner-match semantics), and forwards into new passive display setters (`set_message`, `show_hint`, `hide_hint`) plus a host-composed counter string. Migrating all sixteen call sites to signals was rejected as the ADR 0002 EventBus migration path — a separate, game-wide decision the HUD swap should not trigger.

## Consequences

- The `"hud"` group name is a legacy transport, not an architecture: new gameplay code should prefer direct source signals; the bridge exists so existing decoupled call sites keep working unchanged.
- Any host for a level whose gameplay still uses `call_group("hud", ...)` must carry this bridge; a HUD without message/hint surfaces simply ignores the forwarded calls (missing methods would error, so the host and HUD land together).
- The passivity acceptance scan keeps exactly one exempt file (`hud_host.gd`); the bridge must not grow into a second game-side file.
