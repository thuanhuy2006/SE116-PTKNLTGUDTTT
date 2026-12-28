# Foxy Adventure

Foxy Adventure is a 3D action-adventure game built in Godot. This glossary defines the vocabulary used for its user interface.

## Menu structure

**Menu screen**:
A full-screen interface layer that presents a set of choices and receives input independently of the gameplay world.
_Avoid_: UI scene, window

**Title screen**:
The menu screen presented before gameplay, offering New Game, Continue, Settings, and Exit.
_Avoid_: Main menu, start menu

**Menu overlay**:
A menu screen shown over another screen, such as settings or a confirmation, and dismissed back to the screen beneath it.
_Avoid_: popup, dialog, modal window

**Menu notice**:
A short message a menu screen shows when an action cannot proceed or is not available yet.
_Avoid_: toast, flash message, error popup

**Host**:
A scene that instances a UI component and connects its signals to game actions.
_Avoid_: Controller, owner, parent

## World map

**Level tile**:
One cell of the world map that represents a single level.
_Avoid_: level button, map cell, map node

**Level state**:
Whether a level is locked, unlocked, or completed.
_Avoid_: level status, progress flag

## Menu actions and rows

**Primary action**:
The action a menu screen presents as its main choice.
_Avoid_: default action, main action, confirm action

**Secondary action**:
A menu action other than the primary action.
_Avoid_: alternative action, normal action, minor action

**Setting row**:
A labeled control in a settings overlay that shows and changes one setting.
_Avoid_: option row, settings item

**Binding row**:
A labeled control in a keybind overlay that shows one action's assigned key and can wait for a new key.
_Avoid_: key row, shortcut row

## UI components

**UI component**:
A self-contained scene that owns layout and appearance but not content or game flow.
_Avoid_: Widget, control, UI element

**Action button**:
A button that emits one action signal and leaves the meaning of that action to its host.
_Avoid_: Menu button, command button

**Textured action button**:
An action button that can display an optional texture for each interaction state.
_Avoid_: Image button, texture button

**Inert button**:
An action button whose action signal is not connected, so activating it has no effect.
_Avoid_: Disabled button, dead button

**Fallback**:
The built-in appearance a UI component uses when no texture is supplied.
_Avoid_: Default skin, placeholder

**Button aspect**:
The fixed width-to-height ratio shared by the menu action buttons.
_Avoid_: Aspect ratio, button shape

## HUD

**HUD**:
The in-game display layer that shows player status and world state without receiving input: player avatar, the three player gauges, weapon bar, day and night indicator, and boss health bar.
_Avoid_: overlay, GUI, interface

**Counter**:
The single-line HUD readout whose text is composed and pushed by the host, such as the live tally of enemies left in an encounter.
_Avoid_: ticker, status label

**Notification**:
The transient centered HUD message that fades out on its own after a short duration.
_Avoid_: flash message, toast, popup

**Hint**:
The persistent contextual HUD line shown while a condition holds, cleared only by the same text that set it.
_Avoid_: tip, help text, key hints

**Control footer**:
The static HUD line at the bottom-left edge that lists the keyboard and mouse controls.
_Avoid_: key hints, footer hint

**Amber counter**:
Retired from the **HUD** in Ticket 06 (`%Amber` removed from `GameHud`). Collected material counts appear in the inventory book and transient pickup feed pills.
_Avoid_: amber label, score

**Zone readout**:
The contextual HUD readout beneath the day and night indicator that names the active day-night zone and whether time can be switched there.
_Avoid_: time label, zone status

**Gauge**:
A progress readout of a current value against a maximum. The player health bar, ultimate meter, weapon gauge, and boss health bar are gauges.
_Avoid_: bar, meter (as the umbrella term)

**Damage indicator**:
The part of a gauge that keeps a recently lost value visible before draining away.
_Avoid_: ghost bar, damage segment

**Ultimate meter**:
The player gauge showing charge toward the ultimate ability.
_Avoid_: skill charge bar, ultimate bar

**Weapon gauge**:
The player gauge showing the resource that powers the active weapon's abilities.
_Avoid_: weapon mechanic cooldown bar, passive bar

**Frame**:
A decorative border texture drawn over a HUD component, with a transparent opening for the component's inner content.
_Avoid_: bezel, border art

**Aperture**:
The transparent interior opening of a frame, inside which a disc, icon, or gauge is shown.
_Avoid_: hole, cutout, inner box

**Player avatar**:
The circular frame showing the active character, Foxy.
_Avoid_: portrait, icon

**Weapon bar**:
The vertical column of weapon slots at the left edge of the HUD.
_Avoid_: tool bar, hotbar

**Weapon slot**:
A square cell in the weapon bar showing one weapon option.
_Avoid_: weapon icon, weapon button

**Active weapon**:
The weapon the player currently has equipped; the weapon bar highlights its slot.
_Avoid_: selected weapon, displayed weapon

**Day and night indicator**:
The circular instrument showing whether the world is in its day or night state.
_Avoid_: clock, time icon
