#Requires AutoHotkey v2.0

; Self-updater for the compiled exe. Checks the latest GitHub Release, downloads
; KeyMacro.exe, verifies its SHA-256 against the release's KeyMacro.exe.sha256,
; swaps it in (a running exe can be renamed but not overwritten) and restarts.
; macros.json is never touched.
class Updater {
    static Repo := "price-and-speed/keymacro"
    static Busy := false

    static Cleanup() {
        try FileDelete(A_ScriptFullPath ".old")
        try FileDelete(A_ScriptFullPath ".new")
    }

    ; "1.2.0" vs "1.10.0" -> compares numerically per part. Returns 1, 0 or -1.
    static Compare(a, b) {
        pa := StrSplit(LTrim(a, "vV"), "."), pb := StrSplit(LTrim(b, "vV"), ".")
        loop Max(pa.Length, pb.Length) {
            x := A_Index <= pa.Length ? ToInt(pa[A_Index], 0) : 0
            y := A_Index <= pb.Length ? ToInt(pb[A_Index], 0) : 0
            if x != y
                return x > y ? 1 : -1
        }
        return 0
    }

    ; Returns Map(tag, exe, sha) when a newer release exists, "" when up to date.
    ; Throws on network or format problems.
    static Latest() {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.SetTimeouts(5000, 5000, 10000, 10000)
        req.Open("GET", "https://api.github.com/repos/" Updater.Repo "/releases/latest", false)
        req.SetRequestHeader("User-Agent", "KeyMacro-updater")
        req.SetRequestHeader("Accept", "application/vnd.github+json")
        req.Send()
        if req.Status != 200
            throw Error("GitHub answered " req.Status)
        rel := Json.Parse(req.ResponseText)
        tag := rel["tag_name"]
        if Updater.Compare(tag, APP_VERSION) <= 0
            return ""
        exe := "", sha := ""
        prefix := "https://github.com/" Updater.Repo "/releases/download/"
        for a in rel["assets"] {
            url := a["browser_download_url"]
            if SubStr(url, 1, StrLen(prefix)) != prefix
                continue
            if a["name"] = "KeyMacro.exe"
                exe := url
            else if a["name"] = "KeyMacro.exe.sha256"
                sha := url
        }
        if exe = "" || sha = ""
            throw Error("Release " tag " is missing KeyMacro.exe or KeyMacro.exe.sha256")
        return Map("tag", tag, "exe", exe, "sha", sha)
    }

    static HashOf(path) {
        tmp := A_Temp "\keymacro-hash-" A_TickCount ".txt"
        RunWait(A_ComSpec ' /c certutil -hashfile "' path '" SHA256 > "' tmp '"', , "Hide")
        out := FileRead(tmp)
        try FileDelete(tmp)
        for line in StrSplit(out, "`n", "`r") {
            h := StrReplace(Trim(line), " ")
            if RegExMatch(h, "i)^[0-9a-f]{64}$")
                return StrLower(h)
        }
        throw Error("Could not hash the download")
    }

    ; interactive: show messages for "up to date" and errors; silent otherwise.
    static Check(interactive := true) {
        if Updater.Busy
            return
        if !A_IsCompiled {
            if interactive
                MsgBox("Updates only apply to the compiled KeyMacro.exe.`nWhen running from source, use git pull.", "KeyMacro", 0x40)
            return
        }
        Updater.Busy := true
        try {
            try {
                rel := Updater.Latest()
            } catch as e {
                if interactive
                    MsgBox("Could not check for updates:`n" e.Message, "KeyMacro", 0x10)
                return
            }
            if rel = "" {
                if interactive
                    MsgBox("KeyMacro " APP_VERSION " is up to date.", "KeyMacro", 0x40)
                return
            }
            if MsgBox("KeyMacro " rel["tag"] " is available (you have " APP_VERSION ").`n`nUpdate now? KeyMacro will restart. Your macros are kept.", "KeyMacro update", 0x24) != "Yes"
                return
            Updater.Install(rel)
        } finally {
            Updater.Busy := false
        }
    }

    static Install(rel) {
        newPath := A_ScriptFullPath ".new"
        oldPath := A_ScriptFullPath ".old"
        try {
            shaPath := A_Temp "\keymacro-" A_TickCount ".sha256"
            Download(rel["sha"], shaPath)
            expected := ""
            if RegExMatch(FileRead(shaPath), "i)\b([0-9a-f]{64})\b", &m)
                expected := StrLower(m[1])
            try FileDelete(shaPath)
            if expected = ""
                throw Error("Checksum file is not valid")
            try FileDelete(newPath)
            Download(rel["exe"], newPath)
            if Updater.HashOf(newPath) != expected {
                FileDelete(newPath)
                throw Error("Checksum mismatch, update cancelled")
            }
            try FileDelete(oldPath)
            FileMove(A_ScriptFullPath, oldPath, 1)
            try {
                FileMove(newPath, A_ScriptFullPath, 1)
            } catch as e {
                FileMove(oldPath, A_ScriptFullPath, 1)   ; roll back
                throw e
            }
        } catch as e {
            MsgBox("Update failed:`n" e.Message, "KeyMacro", 0x10)
            return
        }
        Run('"' A_ScriptFullPath '"')
        ExitApp()
    }
}
