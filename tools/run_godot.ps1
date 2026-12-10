# Runs Godot with a hard timeout and prints its combined output.
#   tools\run_godot.ps1 -Timeout 60 -- --headless -s res://tests/run_tests.gd
#   tools\run_godot.ps1 -Timeout 60 -- --headless -- --scene=training --bot
# PowerShell consumes the first '--'; anything after a second '--' is passed to
# the game as user arguments (see scripts/autoload/debug_capture.gd).
# Exit code: Godot's exit code, or 124 on timeout.
param(
    [int]$Timeout = 120,
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$GodotArgs
)
. "$PSScriptRoot\godot.ps1"
$out = Join-Path $env:TEMP ("godot_out_{0}.txt" -f $PID)
$err = Join-Path $env:TEMP ("godot_err_{0}.txt" -f $PID)
$argList = @('--path', ('"{0}"' -f $ProjectDir)) + @($GodotArgs)
$p = Start-Process -FilePath $Godot -ArgumentList $argList -RedirectStandardOutput $out -RedirectStandardError $err -NoNewWindow -PassThru
$code = 0
if (-not $p.WaitForExit($Timeout * 1000)) {
    $p.Kill()
    $code = 124
    Write-Output "[run_godot] TIMEOUT after $Timeout s"
} else {
    $p.WaitForExit()
    $code = $p.ExitCode
}
Get-Content $out, $err -ErrorAction SilentlyContinue
Remove-Item $out, $err -ErrorAction SilentlyContinue
exit $code
