<#
.SYNOPSIS
    Lädt die Einstellungen aus der .env im Repo-Root als Umgebungsvariablen der aktuellen PowerShell-Sitzung.

.DESCRIPTION
    Format: NAME=Wert, ein Eintrag je Zeile. Leerzeilen und Zeilen mit # am Anfang werden ignoriert.
    Werte dürfen in einfachen oder doppelten Anführungszeichen stehen; sie werden unverändert übernommen
    (kein Ersetzen von $ oder \). Terraform liest TF_VAR_<Name> selbst, daher gibt es keine terraform.tfvars.
    Bereits gesetzte Umgebungsvariablen haben Vorrang und werden nicht überschrieben. Einträge mit leerem Wert
    werden übersprungen.

    Das Aufbau-Skript ruft dieses Skript selbst auf. Für ein manuelles terraform in derselben Sitzung:
        .\host\Import-Env.ps1
#>
[CmdletBinding()]
param(
    [string]$Path = (Join-Path (Split-Path -Parent $PSScriptRoot) '.env')
)

$ErrorActionPreference = 'Stop'
if (-not (Test-Path $Path)) { throw ".env fehlt: $Path (Vorlage: .env.example)" }

$loaded = 0
foreach ($line in Get-Content -LiteralPath $Path) {
    $trimmed = $line.Trim()
    if ($trimmed -eq '' -or $trimmed.StartsWith('#')) { continue }
    $separator = $trimmed.IndexOf('=')
    if ($separator -lt 1) { throw "Ungültige Zeile in ${Path}: $trimmed" }

    $name = $trimmed.Substring(0, $separator).Trim() -replace '^export\s+', ''
    $value = $trimmed.Substring($separator + 1).Trim()
    if ($value.Length -ge 2 -and (($value.StartsWith("'") -and $value.EndsWith("'")) -or ($value.StartsWith('"') -and $value.EndsWith('"')))) {
        $value = $value.Substring(1, $value.Length - 2)
    }
    if ($value -eq '') { continue }
    if (Test-Path "Env:$name") { continue }

    Set-Item -Path "Env:$name" -Value $value
    $loaded++
}
Write-Host ".env geladen: $loaded Variable(n) gesetzt ($Path)"
