#Requires AutoHotkey v2.0

; Records what you type into Send/Type/Wait steps.
; Start(), then Stop() (the panic key calls it); read Recorder.steps.
class Recorder {
    static Active := false
    static steps := []
    static buf := ""
    static last := 0
    static stopVK := 0          ; virtual key of the stop (panic) key, not recorded
    static ih := ""
    static MinGap := 400        ; pauses at least this long (ms) become Wait steps

    static Start(stopHotkey := "") {
        Recorder.steps := []
        Recorder.buf := ""
        Recorder.last := 0
        Recorder.stopVK := 0
        try Recorder.stopVK := GetKeyVK(RegExReplace(stopHotkey, "^[~*$<>^!+#]+"))
        ; "I1": ignore keys sent by scripts (so a running macro isn't recorded).
        Recorder.ih := InputHook("VI1")
        Recorder.ih.KeyOpt("{All}", "N")
        Recorder.ih.OnKeyDown := Recorder.OnKey.Bind(Recorder)
        Recorder.Active := true
        Recorder.ih.Start()
    }

    static Stop() {
        if !Recorder.Active
            return
        Recorder.Active := false
        try Recorder.ih.Stop()
        Recorder.Flush()
    }

    static OnKey(ih, vk, sc) {
        name := GetKeyName(Format("vk{:x}sc{:x}", vk, sc))
        low := StrLower(name)
        if name = "" || vk = Recorder.stopVK
            return
        if InStr("|control|lcontrol|rcontrol|shift|lshift|rshift|alt|lalt|ralt|lwin|rwin|", "|" low "|")
            return

        now := A_TickCount
        if Recorder.last && now - Recorder.last >= Recorder.MinGap {
            Recorder.Flush()
            Recorder.steps.Push(Map("type", "Wait", "value", Round((now - Recorder.last) / 50) * 50, "span", 1))
        }
        Recorder.last := now

        ctrl := GetKeyState("Ctrl")
        alt := GetKeyState("Alt")
        shift := GetKeyState("Shift")
        win := GetKeyState("LWin") || GetKeyState("RWin")

        if !ctrl && !alt && !win {
            if low = "space" {
                Recorder.buf .= " "
                return
            }
            if StrLen(name) = 1 && (!shift || IsAlpha(name)) {
                Recorder.buf .= shift ? StrUpper(name) : name
                return
            }
        }
        Recorder.Flush()
        Recorder.AddSend((ctrl ? "^" : "") (alt ? "!" : "") (shift ? "+" : "") (win ? "#" : "") "{" name "}")
    }

    ; Plain typed characters collected so far become one Type step.
    static Flush() {
        if Recorder.buf != "" {
            Recorder.steps.Push(Map("type", "Type", "value", Recorder.buf, "span", 1))
            Recorder.buf := ""
        }
    }

    ; Consecutive key presses share one Send step.
    static AddSend(keys) {
        n := Recorder.steps.Length
        if n && Recorder.steps[n]["type"] = "Send"
            Recorder.steps[n]["value"] .= keys
        else
            Recorder.steps.Push(Map("type", "Send", "value", keys, "span", 1))
    }
}
