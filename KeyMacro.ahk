#Requires AutoHotkey v2.0
#SingleInstance Force
SendMode "Event"

#Include lib\Util.ahk
#Include lib\Json.ahk
#Include lib\Store.ahk
#Include lib\Runner.ahk
#Include lib\Gui.ahk

Store.Load()
app := MainGui()
SetupTray(app)
Hotkeys.Apply()
app.Show()

SetupTray(app) {
    t := A_TrayMenu
    t.Delete()
    t.Add("Open KeyMacro", (*) => app.Show())
    t.Add("Pause all macros", (name, *) => TogglePause(name))
    t.Add("Abort running macro", (*) => Runner.AbortNow())
    t.Add()
    if !A_IsAdmin
        t.Add("Restart as administrator", (*) => RestartAdmin())
    t.Add("Exit", (*) => ExitApp())
    t.Default := "Open KeyMacro"
    t.ClickCount := 1
    A_IconTip := "KeyMacro"
}

TogglePause(name) {
    Runner.Paused := !Runner.Paused
    A_TrayMenu.ToggleCheck(name)
    A_IconTip := "KeyMacro" (Runner.Paused ? " (paused)" : "")
}

; Needed to send keys into windows that are running as administrator.
RestartAdmin() {
    try {
        Run('*RunAs "' A_AhkPath '" "' A_ScriptFullPath '"')
        ExitApp()
    }
}
