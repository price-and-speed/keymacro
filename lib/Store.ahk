#Requires AutoHotkey v2.0

; Loads and saves macros.json (next to the script).
;
; {
;   "keyDelay": 20,            global delay between keys, ms
;   "panicKey": "^!Esc",       aborts a running macro
;   "paused": 0,               master switch (1 = all macros off)
;   "macros": [
;     { "name": "...", "hotkey": "^!1", "enabled": 1, "delay": "",
;       "window": "",          only active in this window ("" = anywhere), e.g. "ahk_exe notepad.exe"
;       "counter": 1,          next value for {{Counter}}
;       "steps": [ { "type": "Send|Type|Wait|Repeat", "value": ..., "span": 1 } ] }
;   ]
; }
class Store {
    static Path := A_ScriptDir "\macros.json"
    static data := Map()

    static Defaults() => Map("keyDelay", 20, "panicKey", "^!Esc", "paused", 0, "macros", [])

    static Load() {
        d := Store.Defaults()
        if FileExist(Store.Path) {
            try {
                loaded := Json.Parse(FileRead(Store.Path, "UTF-8"))
                for k, v in loaded
                    d[k] := v
                for m in d["macros"]
                    Store.Normalise(m)
            } catch as e {
                try FileCopy(Store.Path, Store.Path ".bad", 1)
                MsgBox("Could not read macros.json:`n" e.Message "`n`nA copy was saved as macros.json.bad and a fresh file will be started.", "KeyMacro", 0x30)
                d := Store.Defaults()
            }
        }
        Store.data := d
    }

    static Normalise(m) {
        for k, def in Map("name", "Macro", "hotkey", "", "enabled", 1, "delay", "", "window", "", "counter", 1)
            if !m.Has(k)
                m[k] := def
        if !m.Has("steps")
            m["steps"] := []
        for st in m["steps"] {
            if !st.Has("span")
                st["span"] := 1
        }
    }

    static Save() {
        tmp := Store.Path ".tmp"
        try {
            f := FileOpen(tmp, "w", "UTF-8-RAW")
            f.Write(Json.Dump(Store.data) "`n")
            f.Close()
            FileMove(tmp, Store.Path, 1)
        } catch as e {
            MsgBox("Could not save macros.json:`n" e.Message, "KeyMacro", 0x10)
        }
    }
}
