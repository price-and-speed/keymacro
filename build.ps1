# Compiles KeyMacro.ahk to dist\KeyMacro.exe so it runs without AutoHotkey installed.
#
# Needs Ahk2Exe (the AutoHotkey compiler). If it is missing, either install it
# from https://github.com/AutoHotkey/Ahk2Exe/releases or pass -Ahk2Exe <path>.
param(
    [string]$Ahk2Exe = "",
    [string]$Base = ""
)

$root = $PSScriptRoot

if (-not $Ahk2Exe) {
    $candidates = @(
        "$env:LOCALAPPDATA\Programs\AutoHotkey\Compiler\Ahk2Exe.exe",
        "$env:ProgramFiles\AutoHotkey\Compiler\Ahk2Exe.exe",
        "$env:ProgramFiles\AutoHotkey\v2\Compiler\Ahk2Exe.exe"
    )
    $Ahk2Exe = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $Ahk2Exe) {
        $cmd = Get-Command Ahk2Exe.exe -ErrorAction SilentlyContinue
        if ($cmd) { $Ahk2Exe = $cmd.Source }
    }
}
if (-not $Ahk2Exe -or -not (Test-Path $Ahk2Exe)) {
    Write-Error "Ahk2Exe.exe not found. Install it from https://github.com/AutoHotkey/Ahk2Exe/releases or pass -Ahk2Exe <path>."
    exit 1
}

if (-not $Base) {
    $Base = "$env:ProgramFiles\AutoHotkey\v2\AutoHotkey64.exe"
}
if (-not (Test-Path $Base)) {
    Write-Error "AutoHotkey v2 runtime not found at $Base (pass -Base <path to AutoHotkey64.exe>)."
    exit 1
}

New-Item -ItemType Directory -Force "$root\dist" | Out-Null
$p = Start-Process $Ahk2Exe -ArgumentList "/in", "`"$root\KeyMacro.ahk`"", "/out", "`"$root\dist\KeyMacro.exe`"", "/base", "`"$Base`"" -Wait -PassThru
if ($p.ExitCode -ne 0 -or -not (Test-Path "$root\dist\KeyMacro.exe")) {
    Write-Error "Compile failed (exit $($p.ExitCode))."
    exit 1
}
Write-Host "Built $root\dist\KeyMacro.exe"
Write-Host "Keep macros.json next to the exe; it is created on first save."
