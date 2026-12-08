#Requires AutoHotkey v2.0

; ---------------------------------------------------------------- main window
class MainGui {
    __New() {
        g := this.g := Gui(, "KeyMacro")
        g.SetFont("s10", "Segoe UI")
        this.status := g.Add("Text", "w420 Section +0x200 h30", "")
        this.status.SetFont("s12 bold")
        this.master := g.Add("Button", "ys w190 h30", "")
        this.master.OnEvent("Click", (*) => this.SetPaused(!Runner.Paused))
        this.lv := g.Add("ListView", "xm w620 r12 Grid -Multi NoSort", ["Name", "Hotkey", "On", "Steps"])
        this.lv.OnEvent("DoubleClick", (*) => this.EditSelected())
        g.Add("Button", "xm Section w95", "Add").OnEvent("Click", (*) => this.AddNew())
        g.Add("Button", "ys w95", "Edit").OnEvent("Click", (*) => this.EditSelected())
        g.Add("Button", "ys w95", "Duplicate").OnEvent("Click", (*) => this.Duplicate())
        g.Add("Button", "ys w95", "On / Off").OnEvent("Click", (*) => this.Toggle())
        g.Add("Button", "ys w95", "Delete").OnEvent("Click", (*) => this.Delete())
        g.Add("Button", "ys w95", "Settings").OnEvent("Click", (*) => SettingsGui(this))
        g.Add("Text", "xm w620 cGray", "Closing this window keeps macros running in the tray. Panic key stops a running macro.")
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
            this.lv.Add("", m["name"], HotkeyText(m["hotkey"]), m["enabled"] ? "Yes" : "No", m["steps"].Length)
        this.lv.ModifyCol()
        this.lv.ModifyCol(1, 220)
    }

    Selected() => this.lv.GetNext(0)

    AddNew() {
        EditorGui(this, Map("name", "New macro", "hotkey", "", "enabled", 1, "delay", "", "steps", []), 0)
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

        g.Add("Text", "Section w100", "Name")
        this.name := g.Add("Edit", "ys w320", macro["name"])
        g.Add("Text", "xm Section w100", "Hotkey")
        this.hk := g.Add("Hotkey", "ys w320")
        try this.hk.Value := macro["hotkey"]
        g.Add("Text", "xm Section w100", "Key delay (ms)")
        this.delay := g.Add("Edit", "ys w80 Number", macro["delay"])
        g.Add("Text", "ys", "blank = global default (" Store.data["keyDelay"] " ms)")
        this.on := g.Add("Checkbox", "xm", "Enabled")
        this.on.Value := macro["enabled"] ? 1 : 0

        g.Add("Text", "xm", "Steps (run top to bottom)")
        this.lv := g.Add("ListView", "xm w620 r9 Grid -Multi NoSort", ["#", "Type", "Value", "Span"])
        this.lv.OnEvent("ItemSelect", (lv, row, sel) => sel && !this.busy && this.LoadRow(row))

        g.Add("Text", "xm Section w50", "Type")
        this.type := g.Add("DropDownList", "ys w90 Choose1", ["Send", "Type", "Wait", "Repeat"])
        this.type.OnEvent("Change", (*) => this.Hint())
        g.Add("Text", "ys", "Value")
        this.val := g.Add("Edit", "ys w260")
        g.Add("Text", "ys", "Span")
        this.span := g.Add("Edit", "ys w50 Number", "1")
        this.hint := g.Add("Text", "xm w620 cGray", "")

        g.Add("Button", "xm Section w115", "Add step").OnEvent("Click", (*) => this.AddStep())
        g.Add("Button", "ys w115", "Update selected").OnEvent("Click", (*) => this.UpdateStep())
        g.Add("Button", "ys w115", "Delete step").OnEvent("Click", (*) => this.DeleteStep())
        g.Add("Button", "ys w60", "Up").OnEvent("Click", (*) => this.Move(-1))
        g.Add("Button", "ys w60", "Down").OnEvent("Click", (*) => this.Move(1))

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
        this.span.Enabled := (t = "Repeat")
        this.hint.Value := t = "Send" ? "Keys in AutoHotkey syntax, e.g. {Tab}  {Enter}  ^v (Ctrl+V)  +{F10}  {Down 3}"
            : t = "Type" ? "Literal text, typed exactly as written (no special key syntax)"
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
        this.lv.ModifyCol(3, 380)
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
        d["delay"] := this.delay.Value = "" ? "" : Integer(this.delay.Value)
        d["enabled"] := this.on.Value
        return d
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
                if i != this.idx && o["enabled"] && o["hotkey"] = d["hotkey"] {
                    if MsgBox("'" o["name"] "' already uses " HotkeyText(d["hotkey"]) ".`nSave anyway? (only one of them will fire)", "KeyMacro", 0x34) != "Yes"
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
        g.Add("Text", "xm w400 cGray", "Pick a combo you won't type by accident. Raise the delay if the target app drops keys.")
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
        if this.panic.Value != ""
            Store.data["panicKey"] := this.panic.Value
        owner := this.owner
        this.Close()
        owner.Changed()
    }
}
