# dvisiotui

A Turbo Vision flavoured text-UI library for D. Pure D (POSIX termios + ANSI/xterm), no dependencies.

* Dialogs with labels, text input, checkboxes, radio groups, list boxes, text areas, progress bars, buttons, hot keys (`"~O~K"` markup, Alt+letter)
* **Pull, not callbacks**: widgets are bound to *models* (`TextModel`, `BoolModel`, `ChoiceModel`, `ListModel`, `ProgressModel`, `ActionModel`). Every change bumps `model.version_`; the application polls events and compares versions (`watch(model).changed()`).
* One **event queue**: `app.poll(ev)` returns key/mouse/resize/timer events plus `activated` (button, list item, menu item, status item) and `dialogClosed`.
* **Automatic layout**: `vbox`/`hbox`/`Grid`/`Spacer` with weights, dialogs size themselves and centre.
* Windows are **tiled panes** (`Pane`, `Split` – drag the seam with the mouse); only one **modal `Dialog`** at a time (with shadow). Drop-down menus are drawn as a transient overlay.
* Keyboard and mouse everywhere (click, double click, drag select, wheel, scroll bars, hot keys, Tab/arrows, F10 menu).
* **Themes**: `turboVision()` (default), `turboVisionAscii()` (7-bit frames), `monochrome()`, plus RGB themes `midnight()`, `gruvboxDark()`, `catppuccinMocha()`, `nord()`, `solarizedLight()`, `amberCrt()`; build your own `Theme` struct (styles + glyph sets).
* **Optional JSON UI**: describe desktops, dialogs, layouts, widgets, models, and symbolic IDs in JSON (`parseUi` / `loadUiFile`), wire models by name, and preview live with `ui_preview`.

```d
import dvisiotui;

void main() {
    auto app = new App;                 // enters raw/alt-screen/mouse mode
    scope (exit) app.close();

    auto name = new TextModel("Ada");
    auto loud = new BoolModel;
    auto input = new TextInput(name);
    auto grid = new Grid(2);
    grid.add(new Label("~N~ame:", input)); grid.add(input);
    grid.add(new Label(""));               grid.add(new Checkbox("~L~oud", loud));
    auto dlg = new Dialog("Hello", grid);
    dlg.addButton("~O~K", Id.ok, true);
    dlg.addButton("~C~ancel", Id.cancel);

    if (app.runModal(dlg) == Id.ok)
        app.messageBox("Result", name.text ~ (loud.value ? "!" : "."));
}
```

For non-blocking use, own the loop:

```d
Event ev;
while (app.poll(ev, 50 /*ms, optional: yields Event.Type.timer*/)) {
    if (ev.type == Event.Type.activated && ev.id == myButtonId) { ... }
    if (watcher.changed()) { ... read the model ... }
}
```

## Build / run

    dub test --compiler=ldc2 --config=library
    dub run  --compiler=ldc2 --config=hello_dialog   # form dialog with every control
    dub run  --compiler=ldc2 --config=checkboxes     # tiled panes, models pulled each frame
    dub run  --compiler=ldc2 --config=progress       # timer driven progress bar
    dub run  --compiler=ldc2 --config=file_dialog    # fileDialog() open/save
    dub run  --compiler=ldc2 --config=editor -- file # menu, status bar, text area, find
    dub run  --compiler=ldc2 --config=theme_switcher # runtime theme change incl. ASCII
    dub run  --compiler=ldc2 --config=json_app       # UI loaded from JSON + wired models
    dub run  --compiler=ldc2 --config=ui_preview -- examples/json_app.json # live JSON UI previewer

## Layout of the source

| module | contents |
| --- | --- |
| `dvisiotui.screen`, `color`, `geometry` | cell buffer, clipping `Canvas`, diff `Flusher`, styles |
| `dvisiotui.backend` | `Backend` interface, `AnsiBackend` (termios), `TestBackend` |
| `dvisiotui.input` | key/mouse events, escape-sequence parser, `EventQueue` |
| `dvisiotui.model.models` | versioned models |
| `dvisiotui.theme` | `Theme`, glyph sets, built-in themes |
| `dvisiotui.ui` | `Widget`, layout, `Pane`/`Dialog`/`Split`, `Desktop`, widgets |
| `dvisiotui.app`, `dvisiotui.dialogs` | `App` (loop, `runModal`, `messageBox`, `inputBox`), `fileDialog` |

Keys: Tab/Shift-Tab (or F6) and arrows move focus; Enter = default button; Esc cancels a dialog; Alt+letter activates a control; F10 opens the menu; Ctrl-C copies a selection, otherwise quits.

Limits: POSIX terminals only (Linux/macOS); wide-character support is basic; no undo in `TextArea`.
