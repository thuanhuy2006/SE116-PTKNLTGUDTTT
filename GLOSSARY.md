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
