[CmdletBinding()]
param(
    [string]$InstallerScript = (Join-Path $PSScriptRoot '..\Windows\ShotGunKeyboard.Windows\Installer\ShotGunKeyboard.iss')
)

$ErrorActionPreference = 'Stop'
$content = Get-Content -LiteralPath $InstallerScript -Raw

$requirements = @(
    @{ Name = 'installer-managed Apps & features registration'; Pattern = '(?m)^CreateUninstallRegKey=no\s*$' },
    @{ Name = 'uninstaller payload'; Pattern = '(?m)^Uninstallable=yes\s*$' },
    @{ Name = 'stable per-user uninstall key'; Pattern = 'Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\ShotGunKeyboard' },
    @{ Name = 'uninstall command registration'; Pattern = 'ValueName: "UninstallString"' },
    @{ Name = 'Start-menu app shortcut'; Pattern = 'Name: "\{autoprograms\}\\\{#MyAppName\}\\\{#MyAppName\}"' },
    @{ Name = 'Start-menu uninstall shortcut'; Pattern = 'Name: "\{autoprograms\}\\\{#MyAppName\}\\Uninstall \{#MyAppName\}"' },
    @{ Name = 'orphan executable cleanup'; Pattern = 'Name: "\{app\}\\\{#MyAppExeName\}"' }
)

$missing = $requirements | Where-Object { $content -notmatch $_.Pattern } | ForEach-Object Name
if ($missing) {
    throw "Windows installer regression: missing $($missing -join ', ')."
}

Write-Host 'PASS  Windows installer includes discoverability and uninstall safeguards.'
