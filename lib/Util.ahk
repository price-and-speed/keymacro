#Requires AutoHotkey v2.0

; Recursively copy Maps and Arrays (scalars are returned as-is).
DeepCopy(v) {
    if v is Map {
        c := Map()
        for k, x in v
            c[k] := DeepCopy(x)
        return c
    }
    if v is Array {
        c := []
        for x in v
            c.Push(DeepCopy(x))
        return c
    }
    return v
}

; Integer(v) when v is a whole number, otherwise the default.
ToInt(v, def := 0) => IsInteger(v) ? Integer(v) : def

; "^!a" -> "Ctrl+Alt+A"
HotkeyText(hk) {
    if hk = ""
        return "(none)"
    out := ""
    while (c := SubStr(hk, 1, 1)) != "" && InStr("^!+#", c) {
        out .= (c = "^" ? "Ctrl" : c = "!" ? "Alt" : c = "+" ? "Shift" : "Win") "+"
        hk := SubStr(hk, 2)
    }
    return out (StrLen(hk) = 1 ? StrUpper(hk) : hk)
}
