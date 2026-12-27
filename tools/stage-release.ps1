<#
    Stages the release folder for a version: installer, portable ZIP, SHA256SUMS.txt.
    Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\stage-release.ps1
    Requires installer\out\VulcansLivingWP_Setup.exe (compile installer\setup.iss first).
#>
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$version = ([xml](Get-Content (Join-Path $root 'version.props'))).Project.PropertyGroup.VulcanVersion
if (-not $version) { throw 'VulcanVersion missing in version.props.' }

$exe = 'src\FluxWall\bin\Release\net48\VulcansLivingWP.exe'
$setup = 'installer\out\VulcansLivingWP_Setup.exe'
foreach ($f in @($exe, $setup)) { if (-not (Test-Path $f)) { throw "Missing $f - build first." } }

$exeVersion = (Get-Item $exe).VersionInfo.FileVersion.Trim()
$setupVersion = (Get-Item $setup).VersionInfo.FileVersion.Trim()
if ($exeVersion -ne "$version.0") { throw "Exe version $exeVersion does not match $version.0." }
if ($setupVersion -ne "$version.0") { throw "Setup version $setupVersion does not match $version.0." }

$release = Join-Path $root 'release'
New-Item -Path $release -ItemType Directory -Force | Out-Null

$portableName = "VulcansLivingWP_${version}_Portable_win-x64.zip"
$stage = Join-Path $root 'tmp\portable-stage\VulcansLivingWP'
if (Test-Path (Split-Path -Parent $stage)) { Remove-Item (Split-Path -Parent $stage) -Recurse -Force }
New-Item -Path $stage -ItemType Directory -Force | Out-Null
Copy-Item $exe (Join-Path $stage 'VulcansLivingWP.exe')
Copy-Item "$exe.config" (Join-Path $stage 'VulcansLivingWP.exe.config')
Copy-Item 'installer\app.ico' (Join-Path $stage 'app.ico')
Copy-Item 'README.md' (Join-Path $stage 'README.md')
$portable = Join-Path $release $portableName
if (Test-Path $portable) { Remove-Item $portable -Force }
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
# Entry names use forward slashes, as the ZIP specification requires.
$zip = [System.IO.Compression.ZipFile]::Open($portable, 'Create')
try {
    foreach ($f in Get-ChildItem $stage -File) {
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f.FullName, "VulcansLivingWP/$($f.Name)", 'Optimal') | Out-Null
    }
}
finally { $zip.Dispose() }

Copy-Item $setup (Join-Path $release 'VulcansLivingWP_Setup.exe') -Force

$lines = @()
foreach ($name in @('VulcansLivingWP_Setup.exe', $portableName)) {
    $h = (Get-FileHash (Join-Path $release $name) -Algorithm SHA256).Hash.ToLowerInvariant()
    $lines += "$h  $name"
}
# LF endings: sha256sum -c and the PowerShell examples both accept them.
[System.IO.File]::WriteAllText((Join-Path $release 'SHA256SUMS.txt'), (($lines -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))

Get-ChildItem $release | Where-Object { $_.Name -ne 'README.md' } | ForEach-Object {
    Write-Output ("{0}  {1:N0} bytes" -f $_.Name, $_.Length)
}
Get-Content (Join-Path $release 'SHA256SUMS.txt')
