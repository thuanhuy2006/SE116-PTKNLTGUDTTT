# Foxy Adventure

Foxy Adventure is a 3D action-adventure game built in Godot. This glossary defines the vocabulary used for its user interface.

## Menu structure

**Menu screen**:
A full-screen interface layer that presents a set of choices and receives input independently of the gameplay world.
_Avoid_: UI scene, window

**Main menu**:
The menu screen presented before gameplay, offering New Game, Continue, Settings, and Exit.
_Avoid_: Start menu, title screen

**Host**:
A scene that instances a UI component and connects its signals to game actions.
_Avoid_: Controller, owner, parent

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
The fixed ratio of button width to height shared by every action button in a menu.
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
_Avoid_: tip, help text

**Gauge**:
A progress readout of a current value against a maximum. The player health bar, ultimate meter, weapon gauge, and boss health bar are gauges.
_Avoid_: bar, meter (as the umbrella term)

**Damage indicator**:
The part of a gauge that keeps a recently lost value visible before draining away.
_Avoid_: ghost bar, damage segment

**Player avatar**:
The circular frame showing the active character, Foxy.
_Avoid_: portrait, icon

**Weapon slot**:
A square cell in the weapon bar showing one weapon option.
_Avoid_: weapon icon, weapon button

**Active weapon**:
The weapon the player currently has equipped; the weapon bar highlights its slot.
_Avoid_: selected weapon, displayed weapon

**Day and night indicator**:
The circular instrument showing whether the world is in its day or night state.
_Avoid_: clock, time icon
