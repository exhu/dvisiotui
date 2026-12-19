# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

D library (dub, no dependencies). The README uses `ldc2`:

    dub test --compiler=ldc2 --config=library            # all unittests (incl. source/dvisiotui/tests.d)
    dub run  --compiler=ldc2 --config=<example>          # hello_dialog | checkboxes | progress | file_dialog | editor | theme_switcher | json_app
    dub run  --compiler=ldc2 --config=ui_preview -- [f]  # interactive JSON UI previewer

Each `examples/*.d` is its own dub `configuration` (own `mainSourceFile`); a new example needs a new configuration in `dub.sdl` and, since dub drops the binary in the repo root, an entry in `.gitignore`. Examples need a real TTY (raw mode, alt screen, mouse).

There is no linter config.

## Architecture

Turbo Vision-style TUI in pure D (POSIX termios + ANSI). Key design points that span modules:

- **Pull, not callbacks.** Widgets bind to versioned *models* (`model/models.d`: `TextModel`, `BoolModel`, `ChoiceModel`, `ListModel`, `ProgressModel`, `ActionModel`). Every mutation bumps `version_`; applications compare versions (`watch(model).changed()`) instead of registering handlers. Don't add callback APIs.
- **Single event queue.** `App.poll(ev, timeoutMs)` is the one source of key/mouse/resize/timer events and the synthetic `activated` (button/list item/menu/status item) and `dialogClosed` events. Widgets emit via `Context.activate(id)` / `Context.closeDialog(result)` (`ui/widget.d`), which post to the queue.
- **Rendering pipeline:** widgets draw into a clipping `Canvas` over a cell buffer (`screen.d`); a diffing `Flusher` emits only changed cells through a `Backend` (`backend/`): `AnsiBackend` for real terminals, `TestBackend` for headless tests.
- **UI structure** (`ui/`): `Widget` base + shared `Context` (theme, queue, focus, clipboard, cursor request); automatic layout (`layout.d`: `vbox`/`hbox`/`Grid`/`Spacer` with weights); windows are tiled `Pane`/`Split` under a `Desktop`, with at most one modal `Dialog` (shadowed) at a time; menu drop-downs are a transient overlay. Concrete controls are in `ui/widgets/`.
- **Themes** (`theme/`): a `Theme` struct of styles + glyph sets (`frames.d`); built-ins in `builtin.d` (`turboVision`, `turboVisionAscii`, `monochrome`, `midnight`). Widgets read styles/glyphs from the theme via `Context`; no hard-coded colors.
- `app.d` holds `App` (loop, `runModal`, `messageBox`, `inputBox`); `dialogs.d` holds `fileDialog`. `package.d` re-exports everything, so examples/tests just `import dvisiotui;`.

Code style: default D style (Allman braces, as `dfmt` produces) with two exceptions: indent is 2 spaces (no tabs) and lines are at most 80 columns. Configured in `.editorconfig`. Modules start with `@safe:`.

`dfmt` alone doesn't reliably enforce the 80-column limit, so after formatting check for stragglers and wrap them by hand (don't re-run `dfmt` afterwards; it re-joins hand-wrapped lines):

    dfmt -i --max_line_length=80 --soft_max_line_length=70 $(git ls-files '*.d')
    grep -rn '.\{81,\}' source examples

## Testing

Unit tests are inline `unittest` blocks plus `source/dvisiotui/tests.d` (guarded by `version (unittest)`), which drives a full `App` over `TestBackend` headlessly: build a dialog, inject events, `pump` the queue, and assert on `canvas.rowText(y)` and model state. Follow that pattern for UI behaviour.
