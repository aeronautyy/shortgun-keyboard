<#
Builds the self-contained x64 Windows executable and packages it as an
installer. Requires the .NET 8 SDK and Inno Setup 6 or newer.
#>

[CmdletBinding()]
param(
    [ValidateSet("Release", "Debug")]
    [string] $Configuration = "Release"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$project = Join-Path $root "Windows\ShotGunKeyboard.Windows\ShotGunKeyboard.Windows.csproj"
$installer = Join-Path $root "Windows\ShotGunKeyboard.Windows\Installer\ShotGunKeyboard.iss"
$publish = Join-Path $root "Windows\ShotGunKeyboard.Windows\publish\win-x64"

dotnet publish $project -c $Configuration -r win-x64 -o $publish --nologo
if (-not (Test-Path (Join-Path $publish "ShotGunKeyboard.exe"))) {
    throw "Publish did not produce ShotGunKeyboard.exe."
}

$iscc = Get-Command ISCC.exe -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
if (-not $iscc) {
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA "Programs\Inno Setup 6\ISCC.exe"),
        (Join-Path $env:LOCALAPPDATA "Programs\Inno Setup 7\ISCC.exe"),
        (Join-Path $env:ProgramFiles "Inno Setup 6\ISCC.exe"),
        (Join-Path $env:ProgramFiles "Inno Setup 7\ISCC.exe")
    )
    $iscc = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $iscc) {
    throw "Inno Setup is required. Install it with: winget install JRSoftware.InnoSetup"
}

& $iscc /Qp $installer
if ($LASTEXITCODE -ne 0) {
    throw "Inno Setup failed with exit code $LASTEXITCODE."
}
