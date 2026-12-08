# KeyMacro

Bind a key combination to a sequence of key presses, with optional waits.
Built with AutoHotkey v2 for Windows.

## Run

1. Install [AutoHotkey v2](https://www.autohotkey.com/).
2. Double-click `KeyMacro.ahk`. A tray icon appears and the macro list opens.
3. Optional: copy `macros.example.json` to `macros.json` to start with an example.
4. To start with Windows, put a shortcut to `KeyMacro.ahk` in `shell:startup`.

## Using it

- **Add** a macro, click the Hotkey box and press the combo you want.
- Add steps:
  - **Send**: keys in AHK syntax (`{Tab}`, `{Enter}`, `^v`, `{Down 3}`).
  - **Type**: literal text, typed as written.
  - **Wait**: pause in milliseconds.
  - **Repeat**: repeat the previous *Span* steps *Value* more times.
- **Test** waits 3 seconds so you can click into the target field, then runs it.
- Closing the window leaves macros active in the tray.
- **Master switch** at the top of the window (or tray > *Pause all macros*) turns every macro hotkey off or on.
  The setting is remembered between runs.

## Safety

- **Panic key** (default `Ctrl+Alt+Esc`, changeable in Settings) aborts a running macro.
  The tray menu also has *Abort running macro* and *Pause all macros*.
- The macro waits for you to release the trigger keys before sending anything.

## Notes

- Raise the key delay (Settings, or per macro) if the target app drops keystrokes.
- To send keys into apps running as administrator, use tray > *Restart as administrator*.
- Macros are stored in `macros.json` next to the script (ignored by git).
  A corrupt file is saved as `macros.json.bad`.
- The Hotkey box can't capture every key (for example Win combos); pick another combo if needed.

## Layout

```
KeyMacro.ahk     entry point, tray
lib/Store.ahk    load/save macros.json
lib/Json.ahk     small JSON reader/writer
lib/Runner.ahk   step execution, abort, hotkey registration
lib/Gui.ahk      list, editor and settings windows
lib/Util.ahk     helpers
```

## Not in v1

Per-window scoping, variables (`{Date}`, counters) and a key recorder.
