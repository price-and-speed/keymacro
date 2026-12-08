#Requires AutoHotkey v2.0
#SingleInstance Force
SendMode "Event"

;@Ahk2Exe-SetVersion 1.0.0
APP_VERSION := "1.0.0"

#Include lib\Util.ahk
#Include lib\Json.ahk
#Include lib\Store.ahk
#Include lib\Runner.ahk
#Include lib\Recorder.ahk
#Include lib\Startup.ahk
#Include lib\Updater.ahk
#Include lib\Gui.ahk

Updater.Cleanup()
Store.Load()
app := MainGui()
SetupTray(app)
Runner.Paused := ToInt(Store.data["paused"], 0) ? true : false
UpdateTray()
Hotkeys.Apply()
app.Show()
if A_IsCompiled && ToInt(Store.data.Get("checkUpdates", 1), 1)
    SetTimer(() => Updater.Check(false), -3000)

SetupTray(app) {
    t := A_TrayMenu
    t.Delete()
    t.Add("Open KeyMacro", (*) => app.Show())
    t.Add("Pause all macros", (*) => app.SetPaused(!Runner.Paused))
    t.Add("Abort running macro", (*) => Runner.AbortNow())
    t.Add("Check for updates", (*) => Updater.Check(true))
    t.Add()
    if !A_IsAdmin
        t.Add("Restart as administrator", (*) => RestartAdmin())
    t.Add("Exit", (*) => ExitApp())
    t.Default := "Open KeyMacro"
    t.ClickCount := 1
    A_IconTip := "KeyMacro"
}

; Keeps the tray menu check mark and tooltip in step with the master switch.
UpdateTray() {
    if Runner.Paused
        A_TrayMenu.Check("Pause all macros")
    else
        A_TrayMenu.Uncheck("Pause all macros")
    A_IconTip := "KeyMacro" (Runner.Paused ? " (paused)" : "")
}

; Needed to send keys into windows that are running as administrator.
RestartAdmin() {
    try {
        if A_IsCompiled
            Run('*RunAs "' A_ScriptFullPath '"')
        else
            Run('*RunAs "' A_AhkPath '" "' A_ScriptFullPath '"')
        ExitApp()
    }
}
