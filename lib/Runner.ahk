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

    ; Run a macro Map. hk is the hotkey that fired it ("" for Test, which
    ; also leaves the {{Counter}} alone).
    static Run(m, hk := "") {
        if Runner.Running
            return
        Runner.Running := true
        Runner.Abort := false
        try {
            steps := Runner.Flatten(m["steps"])
            ctx := Map("ask", Map(), "counter", ToInt(m.Get("counter", 1), 1), "usedCounter", false)
            if !Runner.Prompts(steps, m["name"], ctx)
                return
            if hk != ""
                Runner.WaitRelease(hk)
            d := ToInt(m.Get("delay", ""), ToInt(Store.data["keyDelay"], 20))
            SetKeyDelay(d, d)
            for st in steps {
                if Runner.Abort
                    break
                switch st["type"] {
                    case "Send": SendEvent(Runner.Expand(st["value"], ctx))
                    case "Type": SendText(Runner.Expand(st["value"], ctx))
                    case "Wait": Runner.Sleep(ToInt(st["value"], 0))
                }
            }
            if hk != "" && ctx["usedCounter"] && !Runner.Abort {
                m["counter"] := ctx["counter"] + 1
                Store.Save()
            }
        } catch as e {
            MsgBox("Macro '" m["name"] "' failed:`n" e.Message, "KeyMacro", 0x10)
        } finally {
            Runner.Running := false
            Runner.Abort := false
        }
    }

    ; ---------------------------------------------------------- variables
    ; {{Date}} {{Date:dd/MM/yyyy}} {{Time}} {{Time:HH:mm:ss}} {{Clipboard}}
    ; {{Counter}} {{Counter:3}} (zero padded) {{Ask:Label}}
    ; Unknown {{names}} are left as written.
    static Expand(text, ctx) {
        text := String(text)
        out := ""
        pos := 1
        while RegExMatch(text, "\{\{(\w+)(?::([^}]*))?\}\}", &mt, pos) {
            out .= SubStr(text, pos, mt.Pos - pos) Runner.VarValue(mt[1], mt[2], ctx, mt[0])
            pos := mt.Pos + mt.Len
        }
        return out SubStr(text, pos)
    }

    static VarValue(name, arg, ctx, raw) {
        switch StrLower(name) {
            case "date": return FormatTime(A_Now, arg != "" ? arg : "yyyy-MM-dd")
            case "time": return FormatTime(A_Now, arg != "" ? arg : "HH:mm")
            case "clipboard": return A_Clipboard
            case "counter":
                ctx["usedCounter"] := true
                w := ToInt(arg, 0)
                return w > 0 ? Format("{:0" w "d}", ctx["counter"]) : String(ctx["counter"])
            case "ask": return ctx["ask"].Get(arg != "" ? arg : "Value", "")
            default: return raw
        }
    }

    ; Ask every {{Ask:Label}} once, before the macro starts typing.
    ; Returns false if the user cancels.
    static Prompts(steps, title, ctx) {
        for st in steps {
            if st["type"] = "Wait"
                continue
            p := 1
            while RegExMatch(String(st["value"]), "i)\{\{ask(?::([^}]*))?\}\}", &mt, p) {
                label := mt[1] != "" ? mt[1] : "Value"
                if !ctx["ask"].Has(label) {
                    r := InputBox(label, title)
                    if r.Result != "OK"
                        return false
                    ctx["ask"][label] := r.Value
                }
                p := mt.Pos + mt.Len
            }
        }
        return true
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
        if Recorder.Active {
            Recorder.Stop()
            return
        }
        Runner.Abort := true
        if Runner.Running || Runner.Counting {
            ToolTip("KeyMacro: aborted")
            SetTimer(() => ToolTip(), -1500)
        }
    }
}

; Registers the macro hotkeys and the panic key.
class Hotkeys {
    static active := []     ; [hotkey, HotIf callback] pairs
    static panic := ""

    ; (Re)register everything from Store.data. Each hotkey is only live when
    ; the master switch is on and (if set) the macro's window is active, so
    ; otherwise the key passes through to the app untouched.
    static Apply() {
        for e in Hotkeys.active {
            try {
                HotIf(e[2])
                Hotkey(e[1], "Off")
            }
        }
        HotIf()
        Hotkeys.active := []
        errs := ""
        for m in Store.data["macros"] {
            if !m["enabled"] || m["hotkey"] = ""
                continue
            hk := "$" m["hotkey"]
            cond := Hotkeys.Cond.Bind(Hotkeys, m["window"])
            try {
                HotIf(cond)
                Hotkey(hk, Hotkeys.Fire.Bind(Hotkeys, m), "On")
                Hotkeys.active.Push([hk, cond])
            } catch as e
                errs .= "`n" m["name"] " (" HotkeyText(m["hotkey"]) "): " e.Message
            HotIf()
        }
        Hotkeys.ApplyPanic()
        if errs != ""
            MsgBox("Some hotkeys could not be registered:`n" errs, "KeyMacro", 0x30)
    }

    static ApplyPanic() {
        HotIf()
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

    static Cond(win, *) => !Runner.Paused && (win = "" || WinActive(win))

    static Fire(m, hk, *) {
        Runner.Run(m, hk)
    }
}
