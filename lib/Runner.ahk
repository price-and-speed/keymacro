#Requires AutoHotkey v2.0

; Executes macros and owns the abort / pause state.
class Runner {
    static Running := false
    static Counting := false   ; true during the Test countdown
    static Abort := false
    static Paused := false

    ; Expand Repeat steps into a flat list of Send/Type/Wait steps.
    static Flatten(steps) {
        out := []
        for st in steps {
            if st["type"] = "Repeat" {
                n := ToInt(st["value"], 0)
                span := Min(ToInt(st["span"], 1), out.Length)
                if n < 1 || span < 1
                    continue
                tail := []
                first := out.Length - span + 1
                loop span
                    tail.Push(out[first + A_Index - 1])
                loop n {
                    for t in tail
                        out.Push(t)
                    if out.Length > 100000
                        throw Error("Macro expands to more than 100,000 steps.")
                }
            } else
                out.Push(st)
        }
        return out
    }

    ; Run a macro Map. hk is the hotkey that fired it ("" for Test).
    static Run(m, hk := "") {
        if Runner.Running
            return
        Runner.Running := true
        Runner.Abort := false
        try {
            if hk != ""
                Runner.WaitRelease(hk)
            d := ToInt(m.Get("delay", ""), ToInt(Store.data["keyDelay"], 20))
            SetKeyDelay(d, d)
            for st in Runner.Flatten(m["steps"]) {
                if Runner.Abort
                    break
                switch st["type"] {
                    case "Send": SendEvent(st["value"])
                    case "Type": SendText(st["value"])
                    case "Wait": Runner.Sleep(ToInt(st["value"], 0))
                }
            }
        } catch as e {
            MsgBox("Macro '" m["name"] "' failed:`n" e.Message, "KeyMacro", 0x10)
        } finally {
            Runner.Running := false
            Runner.Abort := false
        }
    }

    ; Sleep in short slices so the panic key takes effect quickly.
    static Sleep(ms) {
        end := A_TickCount + ms
        while !Runner.Abort && (left := end - A_TickCount) > 0
            Sleep(Min(left, 25))
    }

    ; Wait until the keys that triggered the hotkey are released, otherwise
    ; held modifiers would combine with the keys the macro sends.
    static WaitRelease(hk) {
        key := RegExReplace(hk, "^[~*$<>^!+#]+")
        for k in ["Ctrl", "Alt", "Shift", "LWin", "RWin"]
            try KeyWait(k, "T3")
        if key != ""
            try KeyWait(key, "T3")
    }

    static AbortNow() {
        Runner.Abort := true
        if Runner.Running || Runner.Counting {
            ToolTip("KeyMacro: aborted")
            SetTimer(() => ToolTip(), -1500)
        }
    }
}

; Registers the macro hotkeys and the panic key.
class Hotkeys {
    static active := []
    static panic := ""

    ; (Re)register everything from Store.data. Shows a message for any
    ; hotkey Windows or AutoHotkey rejects.
    static Apply() {
        for hk in Hotkeys.active
            try Hotkey(hk, "Off")
        Hotkeys.active := []
        errs := ""
        for m in Store.data["macros"] {
            if !m["enabled"] || m["hotkey"] = ""
                continue
            hk := "$" m["hotkey"]
            try {
                Hotkey(hk, Hotkeys.Fire.Bind(Hotkeys, m), "On")
                Hotkeys.active.Push(hk)
            } catch as e
                errs .= "`n" m["name"] " (" HotkeyText(m["hotkey"]) "): " e.Message
        }
        Hotkeys.ApplyPanic()
        if errs != ""
            MsgBox("Some hotkeys could not be registered:`n" errs, "KeyMacro", 0x30)
    }

    static ApplyPanic() {
        if Hotkeys.panic != ""
            try Hotkey(Hotkeys.panic, "Off")
        k := Store.data["panicKey"]
        if k = ""
            k := "^!Esc"
        try {
            Hotkey("$" k, (*) => Runner.AbortNow(), "On")
            Hotkeys.panic := "$" k
        } catch
            MsgBox("The panic key '" k "' is not valid.", "KeyMacro", 0x30)
    }

    static Fire(m, hk) {
        if Runner.Paused
            return
        Runner.Run(m, hk)
    }
}
