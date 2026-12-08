#Requires AutoHotkey v2.0

; "Start with Windows" via a shortcut in the user's Startup folder.
class Startup {
    static Link := A_Startup "\KeyMacro.lnk"

    static Enabled() => FileExist(Startup.Link) ? true : false

    static Set(on) {
        try {
            if on {
                if A_IsCompiled
                    FileCreateShortcut(A_ScriptFullPath, Startup.Link, A_ScriptDir)
                else
                    FileCreateShortcut(A_AhkPath, Startup.Link, A_ScriptDir, '"' A_ScriptFullPath '"')
            } else if FileExist(Startup.Link)
                FileDelete(Startup.Link)
        } catch as e
            MsgBox("Could not change the startup setting:`n" e.Message, "KeyMacro", 0x10)
    }
}
