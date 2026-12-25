# Tries the program the way a person uses it: checks, pictures, install, start, update, remove.
# It installs Gimbal for the person who runs it and takes it away again. Meant for a test computer.
$ErrorActionPreference = "Stop"
$exe = (Resolve-Path "bin/Release/net48/Gimbal.exe").Path
$bad = 0
function Say($ok, $what) { if ($ok) { "  ok      $what" } else { "  FAILED  $what"; $script:bad++ } }
function Run($file, $words, $seconds = 120) {
    $p = Start-Process $file -ArgumentList $words -PassThru
    if (-not $p.WaitForExit($seconds * 1000)) { $p.Kill(); return -99 }
    return $p.ExitCode
}

$code = Run $exe "--check checks.txt"
Get-Content checks.txt
Say ($code -eq 0) "the checks pass ($code)"

$code = Run $exe "--pictures pictures" 180
if (Test-Path pictures/trouble.txt) { Get-Content pictures/trouble.txt }
Say ($code -eq 0 -and (Get-ChildItem pictures/*.png).Count -gt 10) "every screen can be drawn ($code)"

$place = Join-Path $env:LOCALAPPDATA "Programs\Gimbal\Gimbal.exe"
$log = Join-Path $env:LOCALAPPDATA "Gimbal\gimbal.log"
$code = Run $exe "--install"
Start-Sleep 6
Say ($code -eq 0 -and (Test-Path $place)) "installs without an administrator"
Say (Test-Path (Join-Path ([Environment]::GetFolderPath("Programs")) "Gimbal.lnk")) "is in the Start menu"
Say ((Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Gimbal").DisplayName -eq "Gimbal") "is in the list of installed apps"
$run = @(Get-Process Gimbal -ErrorAction SilentlyContinue)
Say ($run.Count -eq 1) "is running ($($run.Count))"

# Everything on at once, then see what it costs.
Get-Process Gimbal -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep 1
New-Item -ItemType Directory -Force (Join-Path $env:LOCALAPPDATA "Gimbal") | Out-Null
$all = "trackpad", "dock", "notch", "widgets", "windows", "clipboard", "wallpapers", "colors"
@{ Welcomed = $true; Added = $all; On = $all } | ConvertTo-Json | Set-Content (Join-Path $env:LOCALAPPDATA "Gimbal\config.json")
Start-Process $place -ArgumentList "--quiet"
Start-Sleep 25
$p = Get-Process Gimbal -ErrorAction SilentlyContinue | Select-Object -First 1
Say ($null -ne $p) "stays open with every app on"
if ($p) {
    $before = $p.TotalProcessorTime.TotalSeconds; Start-Sleep 10; $p.Refresh()
    $use = [math]::Round(($p.TotalProcessorTime.TotalSeconds - $before) * 10, 2)
    "  uses {0} MB and {1}% of one processor core" -f [math]::Round($p.WorkingSet64 / 1MB), $use
    Say ($use -lt 8) "uses little while nothing happens"
}
# A picture of the desktop with everything on it. The Dock hides below other windows, so they go away first.
(New-Object -ComObject Shell.Application).MinimizeAll()
Start-Sleep 3
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$shot = New-Object System.Drawing.Bitmap $b.Width, $b.Height
$g = [System.Drawing.Graphics]::FromImage($shot)
try { $g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size); $shot.Save((Join-Path (Get-Location) "pictures\desktop.png")) } catch { "  no picture of the desktop: $_" }

# What each app costs on its own.
foreach ($one in $all) {
    Get-Process Gimbal -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep 1
    @{ Welcomed = $true; Added = @($one); On = @($one) } | ConvertTo-Json | Set-Content (Join-Path $env:LOCALAPPDATA "Gimbal\config.json")
    Start-Process $place -ArgumentList "--quiet"
    Start-Sleep 7
    $p = Get-Process Gimbal -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $p) { Say $false "$one on its own stays open"; continue }
    $before = $p.TotalProcessorTime.TotalSeconds; Start-Sleep 4; $p.Refresh()
    "  {0}: {1}% of one processor core" -f $one, [math]::Round(($p.TotalProcessorTime.TotalSeconds - $before) * 25, 2)
}

# An update: the same program, started the way the updater starts it.
$copy = Join-Path $env:TEMP "GimbalNew.exe"
Copy-Item $exe $copy -Force
$code = Run $copy "--update" 90
Start-Sleep 2
Say ($code -eq 0 -and @(Get-Process Gimbal -ErrorAction SilentlyContinue).Count -eq 1) "an update swaps the program and starts it ($code)"

$code = Run $place "--uninstall --silent"
Start-Sleep 8
Say ($code -eq 0 -and -not (Test-Path $place) -and -not (Test-Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Gimbal")) "removes itself completely ($code)"
$taskbar = Add-Type -PassThru -Name Bar -Namespace Look -MemberDefinition '[DllImport("user32")] public static extern IntPtr FindWindow(string c, string n); [DllImport("user32")] public static extern bool IsWindowVisible(IntPtr w);'
$bar = $taskbar::FindWindow("Shell_TrayWnd", $null)
if ($bar -ne [IntPtr]::Zero) { Say ($taskbar::IsWindowVisible($bar)) "the taskbar is still there" }
if (Test-Path $log) { "-- log"; Get-Content $log }
"$bad failed"
exit $bad
