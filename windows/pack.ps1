# Puts the program and the small list for auto update in dist.
$ErrorActionPreference = "Stop"
$exe = "bin/Release/net48/Gimbal.exe"
$version = ([xml](Get-Content Gimbal.csproj)).Project.PropertyGroup.Version | Where-Object { $_ } | Select-Object -First 1
New-Item -ItemType Directory -Force dist | Out-Null
$out = "dist/Gimbal-$version-Windows.exe"
Copy-Item $exe $out -Force
$sum = (Get-FileHash $out -Algorithm SHA256).Hash.ToLower()
$notes = ("$env:NOTES" -split "`n")[0].Trim()
[IO.File]::WriteAllText("$PWD/dist/update-windows.txt", "version=$version`nsha256=$sum`nnotes=$notes`n")
Get-Content dist/update-windows.txt
