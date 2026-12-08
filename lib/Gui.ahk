#Requires AutoHotkey v2.0

; ---------------------------------------------------------------- main window
class MainGui {
    __New() {
        g := this.g := Gui(, "KeyMacro " APP_VERSION)
        g.SetFont("s10", "Segoe UI")
        this.status := g.Add("Text", "w520 Section +0x200 h30", "")
        this.status.SetFont("s12 bold")
        this.master := g.Add("Button", "ys w190 h30", "")
        this.master.OnEvent("Click", (*) => this.SetPaused(!Runner.Paused))
        this.lv := g.Add("ListView", "xm w730 r12 Grid -Multi NoSort", ["Name", "Hotkey", "Window", "On", "Steps"])
        this.lv.OnEvent("DoubleClick", (*) => this.EditSelected())
        g.Add("Button", "xm Section w100", "Add").OnEvent("Click", (*) => this.AddNew())
        g.Add("Button", "ys w100", "Edit").OnEvent("Click", (*) => this.EditSelected())
        g.Add("Button", "ys w100", "Duplicate").OnEvent("Click", (*) => this.Duplicate())
        g.Add("Button", "ys w100", "On / Off").OnEvent("Click", (*) => this.Toggle())
        g.Add("Button", "ys w100", "Delete").OnEvent("Click", (*) => this.Delete())
        g.Add("Button", "ys w100", "Import/Export").OnEvent("Click", (*) => this.ImportExport())
        g.Add("Button", "ys w100", "Settings").OnEvent("Click", (*) => SettingsGui(this))
        g.Add("Text", "xm w730 cGray", "Closing this window keeps macros running in the tray. The panic key stops a running macro.")
        g.OnEvent("Close", (*) => g.Hide())
    }

    Show() {
        this.Refresh()
        this.UpdateMaster()
        this.g.Show()
    }

    ; Master switch: when off, no macro hotkey fires (the panic key still works).
    SetPaused(paused) {
        Runner.Paused := paused
        Store.data["paused"] := paused ? 1 : 0
        Store.Save()
        this.UpdateMaster()
        UpdateTray()
    }

    UpdateMaster() {
        on := !Runner.Paused
        this.status.Value := on ? "Macros are ON" : "Macros are OFF"
        this.status.SetFont(on ? "cGreen" : "cRed")
        this.master.Text := on ? "Turn OFF" : "Turn ON"
    }

    Refresh() {
        this.lv.Delete()
        for m in Store.data["macros"]
            this.lv.Add("", m["name"], HotkeyText(m["hotkey"]), m["window"] = "" ? "Any" : m["window"], m["enabled"] ? "Yes" : "No", m["steps"].Length)
        this.lv.ModifyCol()
        this.lv.ModifyCol(1, 220)
        this.lv.ModifyCol(3, 170)
    }

    Selected() => this.lv.GetNext(0)

    AddNew() {
        EditorGui(this, Map("name", "New macro", "hotkey", "", "enabled", 1, "delay", "", "window", "", "counter", 1, "steps", []), 0)
    }

    EditSelected() {
        row := this.Selected()
        if row
            EditorGui(this, DeepCopy(Store.data["macros"][row]), row)
    }

    Duplicate() {
        row := this.Selected()
        if !row
            return
        c := DeepCopy(Store.data["macros"][row])
        c["name"] .= " (copy)"
        c["hotkey"] := ""        ; avoid a duplicate hotkey
        Store.data["macros"].InsertAt(row + 1, c)
        this.Changed()
    }

    Toggle() {
        row := this.Selected()
        if !row
            return
        m := Store.data["macros"][row]
        m["enabled"] := m["enabled"] ? 0 : 1
        this.Changed()
    }

    Delete() {
        row := this.Selected()
        if !row
            return
        m := Store.data["macros"][row]
        if MsgBox("Delete '" m["name"] "'?", "KeyMacro", 0x24) != "Yes"
            return
        Store.data["macros"].RemoveAt(row)
        this.Changed()
    }

    Commit(d, idx) {
        if idx
            Store.data["macros"][idx] := d
        else
            Store.data["macros"].Push(d)
        this.Changed()
    }

    Changed() {
        Store.Save()
        Hotkeys.Apply()
        this.Refresh()
    }

    ; ------------------------------------------------------ import / export
    ImportExport() {
        mn := Menu()
        mn.Add("Import macros...", (*) => this.Import())
        mn.Add("Export selected macro...", (*) => this.Export(false))
        mn.Add("Export all macros...", (*) => this.Export(true))
        mn.Show()
    }

    Export(all) {
        list := []
        if all {
            for m in Store.data["macros"]
                list.Push(DeepCopy(m))
        } else {
            row := this.Selected()
            if !row {
                MsgBox("Select a macro in the list first.", "KeyMacro", 0x30)
                return
            }
            list.Push(DeepCopy(Store.data["macros"][row]))
        }
        if !list.Length {
            MsgBox("There are no macros to export.", "KeyMacro", 0x30)
            return
        }
        f := FileSelect("S16", "macros-export.json", "Export macros", "JSON (*.json)")
        if f = ""
            return
        if !RegExMatch(f, "i)\.json$")
            f .= ".json"
        try {
            fo := FileOpen(f, "w", "UTF-8-RAW")
            fo.Write(Json.Dump(Map("macros", list)) "`n")
            fo.Close()
            MsgBox("Exported " list.Length " macro(s) to:`n" f, "KeyMacro", 0x40)
        } catch as e
            MsgBox("Export failed:`n" e.Message, "KeyMacro", 0x10)
    }

    Import() {
        f := FileSelect(3, , "Import macros", "JSON (*.json)")
        if f = ""
            return
        added := 0
        skipped := 0
        cleared := 0
        try {
            data := Json.Parse(FileRead(f, "UTF-8"))
            items := data is Map ? (data.Has("macros") ? data["macros"] : [data]) : data
            if !(items is Array)
                throw Error("This is not a KeyMacro export.")
            for m in items {
                if !MainGui.ValidMacro(m) {
                    skipped++
                    continue
                }
                Store.Normalise(m)
                m["name"] := String(m["name"])
                for o in Store.data["macros"] {
                    if o["enabled"] && m["hotkey"] != "" && o["hotkey"] = m["hotkey"] && o["window"] = m["window"] {
                        m["hotkey"] := ""    ; keep the existing macro's hotkey
                        cleared++
                        break
                    }
                }
                Store.data["macros"].Push(m)
                added++
            }
        } catch as e {
            MsgBox("Import failed:`n" e.Message, "KeyMacro", 0x10)
            return
        }
        this.Changed()
        msg := "Imported " added " macro(s)."
        if cleared
            msg .= "`n" cleared " had a hotkey already in use, so their hotkey was cleared - set a new one."
        if skipped
            msg .= "`n" skipped " item(s) were not valid macros and were skipped."
        MsgBox(msg, "KeyMacro", 0x40)
    }

    static ValidMacro(m) {
        if !(m is Map) || !m.Has("steps") || !(m["steps"] is Array)
            return false
        for st in m["steps"] {
            if !(st is Map) || !st.Has("type") || !st.Has("value")
                return false
            if !InStr("|Send|Type|Wait|Repeat|", "|" st["type"] "|")
                return false
        }
        return true
    }
}

; -------------------------------------------------------------- macro editor
class EditorGui {
    busy := false

    __New(owner, macro, idx) {
        this.owner := owner
        this.m := macro
        this.idx := idx
        owner.g.Opt("+Disabled")
        g := this.g := Gui("+Owner" owner.g.Hwnd, idx ? "Edit macro" : "New macro")
        g.SetFont("s10", "Segoe UI")

        g.Add("Text", "Section w110", "Name")
        this.name := g.Add("Edit", "ys w330", macro["name"])
        g.Add("Text", "xm Section w110", "Hotkey")
        this.hk := g.Add("Hotkey", "ys w330")
        try this.hk.Value := macro["hotkey"]
        g.Add("Text", "xm Section w110", "Only in window")
        this.win := g.Add("Edit", "ys w250", macro["window"])
        g.Add("Button", "ys w75", "Pick...").OnEvent("Click", (*) => this.PickWindow())
        g.Add("Text", "xm Section w110", "Key delay (ms)")
        this.delay := g.Add("Edit", "ys w80 Number", macro["delay"])
        g.Add("Text", "ys cGray", "blank = global default (" Store.data["keyDelay"] " ms)")
        g.Add("Text", "xm Section w110", "Counter next")
        this.counter := g.Add("Edit", "ys w80 Number", macro["counter"])
        g.Add("Text", "ys cGray", "value used by {{Counter}} (goes up after each run)")
        this.on := g.Add("Checkbox", "xm", "Enabled")
        this.on.Value := macro["enabled"] ? 1 : 0

        g.Add("Text", "xm", "Steps (run top to bottom)")
        this.lv := g.Add("ListView", "xm w640 r9 Grid -Multi NoSort", ["#", "Type", "Value", "Span"])
        this.lv.OnEvent("ItemSelect", (lv, row, sel) => sel && !this.busy && this.LoadRow(row))

        g.Add("Text", "xm Section w50", "Type")
        this.type := g.Add("DropDownList", "ys w90 Choose1", ["Send", "Type", "Wait", "Repeat"])
        this.type.OnEvent("Change", (*) => this.Hint())
        g.Add("Text", "ys", "Value")
        this.val := g.Add("Edit", "ys w280")
        g.Add("Text", "ys", "Span")
        this.span := g.Add("Edit", "ys w50 Number", "1")
        this.hint := g.Add("Text", "xm w640 r2 cGray", "")

        g.Add("Button", "xm Section w115", "Add step").OnEvent("Click", (*) => this.AddStep())
        g.Add("Button", "ys w115", "Update selected").OnEvent("Click", (*) => this.UpdateStep())
        g.Add("Button", "ys w115", "Delete step").OnEvent("Click", (*) => this.DeleteStep())
        g.Add("Button", "ys w60", "Up").OnEvent("Click", (*) => this.Move(-1))
        g.Add("Button", "ys w60", "Down").OnEvent("Click", (*) => this.Move(1))
        g.Add("Button", "ys w115", "Record...").OnEvent("Click", (*) => this.Record())

        g.Add("Button", "xm Section w115", "Test (3s delay)").OnEvent("Click", (*) => this.Test())
        g.Add("Button", "ys w115 Default", "Save").OnEvent("Click", (*) => this.Save())
        g.Add("Button", "ys w115", "Cancel").OnEvent("Click", (*) => this.Close())
        g.OnEvent("Close", (*) => this.Close())
        g.OnEvent("Escape", (*) => this.Close())

        this.Hint()
        this.Render()
        g.Show()
    }

    Close() {
        this.owner.g.Opt("-Disabled")
        this.g.Destroy()
        this.owner.g.Show()
    }

    Hint() {
        t := this.type.Text
        vars := "`nVariables: {{Date}} {{Time}} {{Clipboard}} {{Counter}} {{Ask:Label}}"
        this.span.Enabled := (t = "Repeat")
        this.hint.Value := t = "Send" ? "Keys in AutoHotkey syntax: {Tab} {Enter} ^v (Ctrl+V) +{F10} {Down 3}" vars
            : t = "Type" ? "Literal text, typed exactly as written (no special key syntax)" vars
            : t = "Wait" ? "Pause in milliseconds, e.g. 500"
            : "Value = how many extra times to repeat. Span = how many steps above to repeat."
    }

    Render(sel := 0) {
        this.busy := true
        this.lv.Delete()
        for i, st in this.m["steps"]
            this.lv.Add("", i, st["type"], st["value"], st["type"] = "Repeat" ? st["span"] : "")
        this.lv.ModifyCol(1, 40)
        this.lv.ModifyCol(2, 70)
        this.lv.ModifyCol(3, 400)
        this.busy := false
        if sel && sel <= this.m["steps"].Length
            this.lv.Modify(sel, "Select Focus Vis")
    }

    LoadRow(row) {
        st := this.m["steps"][row]
        this.type.Choose(st["type"])
        this.val.Value := st["value"]
        this.span.Value := st["span"]
        this.Hint()
    }

    ; Build a step Map from the entry fields, or return "" after a message.
    ReadStep() {
        t := this.type.Text
        v := this.val.Value
        span := 1
        if t = "Wait" || t = "Repeat" {
            v := Trim(v)
            if !IsInteger(v) || Integer(v) < 0 {
                MsgBox("Value must be a whole number.", "KeyMacro", 0x30)
                return ""
            }
            v := Integer(v)
        } else if v = "" {
            MsgBox("Enter a value.", "KeyMacro", 0x30)
            return ""
        }
        if t = "Repeat" {
            s := Trim(this.span.Value)
            if !IsInteger(s) || Integer(s) < 1 {
                MsgBox("Span must be 1 or more.", "KeyMacro", 0x30)
                return ""
            }
            span := Integer(s)
        }
        return Map("type", t, "value", v, "span", span)
    }

    AddStep() {
        if !(s := this.ReadStep())
            return
        this.m["steps"].Push(s)
        this.Render(this.m["steps"].Length)
    }

    UpdateStep() {
        row := this.lv.GetNext(0)
        if !row {
            MsgBox("Select a step in the list first.", "KeyMacro", 0x30)
            return
        }
        if !(s := this.ReadStep())
            return
        this.m["steps"][row] := s
        this.Render(row)
    }

    DeleteStep() {
        row := this.lv.GetNext(0)
        if !row
            return
        this.m["steps"].RemoveAt(row)
        this.Render(Min(row, this.m["steps"].Length))
    }

    Move(dir) {
        row := this.lv.GetNext(0)
        to := row + dir
        steps := this.m["steps"]
        if !row || to < 1 || to > steps.Length
            return
        tmp := steps[row]
        steps[row] := steps[to]
        steps[to] := tmp
        this.Render(to)
    }

    ; Current dialog contents as a macro Map (not validated).
    Collect() {
        d := DeepCopy(this.m)
        d["name"] := Trim(this.name.Value)
        d["hotkey"] := this.hk.Value
        d["window"] := Trim(this.win.Value)
        d["delay"] := this.delay.Value = "" ? "" : Integer(this.delay.Value)
        d["counter"] := ToInt(this.counter.Value, 1)
        d["enabled"] := this.on.Value
        return d
    }

    ; Fill "Only in window" from whichever window you click within 3 seconds.
    PickWindow() {
        this.g.Hide()
        loop 3 {
            ToolTip("Click the window this macro is for... " (4 - A_Index))
            Sleep(1000)
        }
        ToolTip()
        try {
            proc := WinGetProcessName("A")
            if proc != "" && proc != A_AhkPath && !(A_IsCompiled && proc = A_ScriptName)
                this.win.Value := "ahk_exe " proc
        }
        this.g.Show()
    }

    ; Capture typing into steps until the panic key is pressed.
    Record() {
        if MsgBox("Recording captures everything you type, in any window, until you press " HotkeyText(Store.data["panicKey"]) ".`n`nDon't type passwords while recording. Start?", "KeyMacro", 0x24) != "Yes"
            return
        this.g.Hide()
        Recorder.Start(Store.data["panicKey"])
        ToolTip("KeyMacro: recording...  press " HotkeyText(Store.data["panicKey"]) " to stop")
        while Recorder.Active
            Sleep(50)
        ToolTip()
        for s in Recorder.steps
            this.m["steps"].Push(s)
        this.Render(this.m["steps"].Length)
        this.g.Show()
    }

    Test() {
        d := this.Collect()
        if d["steps"].Length = 0 {
            MsgBox("Add at least one step first.", "KeyMacro", 0x30)
            return
        }
        if Runner.Running
            return
        this.g.Hide()
        Runner.Abort := false
        Runner.Counting := true
        loop 3 {
            if Runner.Abort
                break
            ToolTip("Testing '" d["name"] "' in " (4 - A_Index) "...  click into the target field now")
            Runner.Sleep(1000)
        }
        ToolTip()
        Runner.Counting := false
        if !Runner.Abort
            Runner.Run(d)
        this.g.Show()
    }

    Save() {
        d := this.Collect()
        if d["name"] = "" {
            MsgBox("Give the macro a name.", "KeyMacro", 0x30)
            return
        }
        if d["steps"].Length = 0 {
            MsgBox("Add at least one step.", "KeyMacro", 0x30)
            return
        }
        if d["enabled"] && d["hotkey"] != "" {
            for i, o in Store.data["macros"] {
                if i != this.idx && o["enabled"] && o["hotkey"] = d["hotkey"] && o["window"] = d["window"] {
                    if MsgBox("'" o["name"] "' already uses " HotkeyText(d["hotkey"]) " in the same window.`nSave anyway? (only one of them will fire)", "KeyMacro", 0x34) != "Yes"
                        return
                    break
                }
            }
        }
        owner := this.owner
        this.Close()
        owner.Commit(d, this.idx)
    }
}

; ------------------------------------------------------------------ settings
class SettingsGui {
    __New(owner) {
        this.owner := owner
        owner.g.Opt("+Disabled")
        g := this.g := Gui("+Owner" owner.g.Hwnd, "Settings")
        g.SetFont("s10", "Segoe UI")
        g.Add("Text", "Section w200", "Default key delay (ms)")
        this.delay := g.Add("Edit", "ys w80 Number", Store.data["keyDelay"])
        g.Add("Text", "xm Section w200", "Panic key (aborts a macro)")
        this.panic := g.Add("Hotkey", "ys w180")
        try this.panic.Value := Store.data["panicKey"]
        this.startup := g.Add("Checkbox", "xm", "Start KeyMacro with Windows")
        this.startup.Value := Startup.Enabled() ? 1 : 0
        this.upd := g.Add("Checkbox", "xm Section", "Check for updates on start")
        this.upd.Value := ToInt(Store.data.Get("checkUpdates", 1), 1)
        g.Add("Button", "ys w120", "Check now").OnEvent("Click", (*) => Updater.Check(true))
        g.Add("Text", "xm w400 cGray", "Pick a panic combo you won't type by accident. Raise the delay if the target app drops keys.")
        g.Add("Button", "xm Section w100 Default", "Save").OnEvent("Click", (*) => this.Save())
        g.Add("Button", "ys w100", "Cancel").OnEvent("Click", (*) => this.Close())
        g.OnEvent("Close", (*) => this.Close())
        g.OnEvent("Escape", (*) => this.Close())
        g.Show()
    }

    Close() {
        this.owner.g.Opt("-Disabled")
        this.g.Destroy()
        this.owner.g.Show()
    }

    Save() {
        Store.data["keyDelay"] := ToInt(this.delay.Value, 20)
        Store.data["checkUpdates"] := this.upd.Value ? 1 : 0
        if this.panic.Value != ""
            Store.data["panicKey"] := this.panic.Value
        if (this.startup.Value ? true : false) != Startup.Enabled()
            Startup.Set(this.startup.Value)
        owner := this.owner
        this.Close()
        owner.Changed()
    }
}
