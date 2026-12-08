#Requires AutoHotkey v2.0

; Minimal JSON reader/writer. Objects -> Map, arrays -> Array,
; true/false -> 1/0, null -> "".
class Json {
    static Dump(v, ind := "") {
        nl := "`n"
        ni := ind "  "
        if v is Map {
            if v.Count = 0
                return "{}"
            out := "{" nl
            first := true
            for k, val in v {
                out .= (first ? "" : "," nl) ni Json.Quote(k) ": " Json.Dump(val, ni)
                first := false
            }
            return out nl ind "}"
        }
        if v is Array {
            if v.Length = 0
                return "[]"
            out := "[" nl
            first := true
            for val in v {
                out .= (first ? "" : "," nl) ni Json.Dump(val, ni)
                first := false
            }
            return out nl ind "]"
        }
        if v is Integer || v is Float
            return String(v)
        return Json.Quote(String(v))
    }

    static Quote(s) {
        s := StrReplace(s, "\", "\\")
        s := StrReplace(s, '"', '\"')
        s := StrReplace(s, "`n", "\n")
        s := StrReplace(s, "`r", "\r")
        s := StrReplace(s, "`t", "\t")
        return '"' s '"'
    }

    static Parse(src) {
        p := JsonParser(src)
        v := p.Value()
        p.Ws()
        if p.pos <= StrLen(src)
            throw Error("Unexpected data at position " p.pos)
        return v
    }
}

class JsonParser {
    __New(src) {
        this.s := src
        this.pos := 1
    }

    Peek() => SubStr(this.s, this.pos, 1)

    Ws() {
        while this.pos <= StrLen(this.s) && InStr(" `t`r`n", this.Peek())
            this.pos++
    }

    Value() {
        this.Ws()
        c := this.Peek()
        if c = ""
            throw Error("Unexpected end of file")
        if c = "{"
            return this.Obj()
        if c = "["
            return this.Arr()
        if c = '"'
            return this.Str()
        if SubStr(this.s, this.pos, 4) = "true" {
            this.pos += 4
            return 1
        }
        if SubStr(this.s, this.pos, 5) = "false" {
            this.pos += 5
            return 0
        }
        if SubStr(this.s, this.pos, 4) = "null" {
            this.pos += 4
            return ""
        }
        return this.Num()
    }

    Obj() {
        m := Map()
        this.pos++
        this.Ws()
        if this.Peek() = "}" {
            this.pos++
            return m
        }
        loop {
            this.Ws()
            k := this.Str()
            this.Ws()
            if this.Peek() != ":"
                throw Error("Expected ':' at position " this.pos)
            this.pos++
            m[k] := this.Value()
            this.Ws()
            c := this.Peek()
            this.pos++
            if c = "}"
                return m
            if c != ","
                throw Error("Expected ',' or '}' at position " (this.pos - 1))
        }
    }

    Arr() {
        a := []
        this.pos++
        this.Ws()
        if this.Peek() = "]" {
            this.pos++
            return a
        }
        loop {
            a.Push(this.Value())
            this.Ws()
            c := this.Peek()
            this.pos++
            if c = "]"
                return a
            if c != ","
                throw Error("Expected ',' or ']' at position " (this.pos - 1))
        }
    }

    Str() {
        if this.Peek() != '"'
            throw Error("Expected string at position " this.pos)
        this.pos++
        out := ""
        loop {
            c := this.Peek()
            if c = ""
                throw Error("Unterminated string")
            this.pos++
            if c = '"'
                return out
            if c = "\" {
                e := this.Peek()
                this.pos++
                switch e {
                    case "n": out .= "`n"
                    case "r": out .= "`r"
                    case "t": out .= "`t"
                    case "u":
                        out .= Chr(Integer("0x" SubStr(this.s, this.pos, 4)))
                        this.pos += 4
                    default: out .= e
                }
            } else
                out .= c
        }
    }

    Num() {
        start := this.pos
        while this.pos <= StrLen(this.s) && InStr("+-0123456789.eE", this.Peek())
            this.pos++
        t := SubStr(this.s, start, this.pos - start)
        if t = ""
            throw Error("Unexpected character at position " start)
        return t + 0
    }
}
