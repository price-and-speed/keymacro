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

- **Only in window**: restrict a macro to one app. Click **Pick...**, then click the target window within 3 seconds (it fills in `ahk_exe app.exe`), or type part of a window title. Outside that window the hotkey is not captured, so the key behaves normally.
- **Variables** in Send and Type steps:
  - `{{Date}}` and `{{Time}}`, or with a format: `{{Date:dd/MM/yyyy}}`, `{{Time:HH:mm:ss}}`.
  - `{{Clipboard}}` pastes the clipboard text. Use a **Type** step for it, since Send treats `^ ! + #` as modifiers.
  - `{{Counter}}` is a number that goes up after each run (`{{Counter:4}}` zero-pads to 0001). Set the next value in the editor.
  - `{{Ask:Label}}` asks you for a value each time the macro starts, before it types anything. Cancel aborts the macro.
- **Record...** captures what you type (and pauses of 0.4s or more) into steps. Stop with the panic key. Recording captures everything you type in any window, so don't type passwords.
- **Import/Export** shares macros as a `.json` file. Imported macros whose hotkey is already in use get their hotkey cleared.
- **Settings**: default key delay, panic key and *Start KeyMacro with Windows*.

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
lib/Recorder.ahk key recorder
lib/Startup.ahk  start with Windows
lib/Util.ahk     helpers
```

## Building an exe

`build.ps1` compiles `dist/KeyMacro.exe` (no AutoHotkey needed on the target PC). It needs
[Ahk2Exe](https://github.com/AutoHotkey/Ahk2Exe/releases); pass `-Ahk2Exe <path>` if it is not in a standard location.

## Releases and updates

Install: download `KeyMacro.exe` from the [latest release](https://github.com/price-and-speed/keymacro/releases/latest)
and put it in its own folder (`macros.json` is created next to it). Windows SmartScreen may warn because the exe is unsigned.

The exe checks for a newer release 3 seconds after start (turn this off in Settings), and also from
Settings > *Check now* or the tray menu > *Check for updates*. An update downloads `KeyMacro.exe`, verifies its
SHA-256 against `KeyMacro.exe.sha256` from the same release, swaps it in and restarts. `macros.json` is never touched.
Running from source (`KeyMacro.ahk`) does not self-update; use `git pull`.

To publish a release: `git tag v1.2.0 && git push origin v1.2.0`. The `release` workflow stamps the version,
builds the exe and publishes it. Anyone who can push tags can push code to every install, so protect the repo.
