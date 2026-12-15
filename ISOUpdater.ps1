<#
.SYNOPSIS
    Ventoy ISO Updater: inventario, verificación y actualización de los ISOs de una USB Ventoy.
.PARAMETER Reporte
    Sin interfaz: verifica todo en consola y guarda un reporte HTML/CSV en .\reportes
.PARAMETER Unidad
    Raíz de la USB (por defecto, la unidad donde está esta carpeta).
.PARAMETER SinCache
    Ignora la caché web.
.PARAMETER Idioma
    Fuerza un idioma (es, en...) sólo para esta ejecución.
#>
param([switch]$Reporte, [string]$Unidad, [switch]$SinCache, [string]$Idioma)

$ErrorActionPreference = 'Stop'
$AppRoot = $PSScriptRoot
. (Join-Path $AppRoot 'lib\Core.ps1')
Initialize-IsoUpdater -AppRoot $AppRoot -DriveRoot $Unidad
if ($Idioma) { (Get-IsoConfig).Idioma = $Idioma; $script:Lang = $Idioma; $script:Str = @{}
    foreach ($code in @('en', $Idioma) | Select-Object -Unique) { $p = Join-Path $AppRoot "lang\$code.psd1"; if (Test-Path $p) { $d = Import-PowerShellDataFile $p; foreach ($k in $d.Keys) { $script:Str[$k] = $d[$k] } } } }
if ($SinCache) { (Get-IsoConfig).CacheHoras = 0 }

function Export-IsoReport($Items, [string]$Dir) {
    if (-not (Test-Path $Dir)) { New-Item -ItemType Directory $Dir | Out-Null }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmm'
    $csv = Join-Path $Dir "report-$stamp.csv"
    $Items | Select-Object @{n = (T 'col.Estado'); e = { Format-State $_.Estado } }, @{n = (T 'col.Carpeta'); e = { $_.Carpeta } }, @{n = (T 'col.Archivo'); e = { $_.Nombre } },
    @{n = (T 'col.Distro'); e = { $_.Distro } }, @{n = (T 'col.Instalada'); e = { $_.Instalada } }, @{n = (T 'col.Canal'); e = { T "ch.$($_.Canal)" } },
    @{n = (T 'col.Disponible'); e = { $_.Disponible } }, @{n = (T 'col.Soporte'); e = { $_.Soporte } }, @{n = (T 'col.Integridad'); e = { Format-Integrity $_.Integridad } },
    @{n = (T 'col.Nota'); e = { $_.Nota } }, Url, Pagina |
        Export-Csv -LiteralPath $csv -NoTypeInformation -Encoding UTF8
    $colors = @{ 'Actual' = '#c8e6c9'; 'Previo' = '#fff3c4'; 'Obsoleto' = '#ffcdd2'; 'Abandonado' = '#d7ccc8'; 'No identificado' = '#eceff1'; 'Sin verificar' = '#e3f2fd'; 'Error' = '#ffab91'; 'Actualizado' = '#a5d6a7' }
    $enc = { param($s) [Net.WebUtility]::HtmlEncode([string]$s) }
    $rows = foreach ($i in $Items) {
        $c = $colors[$i.Estado]; if (-not $c) { $c = '#fff' }
        $bad = if ($i.Integridad -ne 'OK') { ' style="color:#b71c1c;font-weight:600"' } else { '' }
        "<tr><td style=""background:$c"">$(& $enc (Format-State $i.Estado))</td><td>$(& $enc $i.Carpeta)</td><td$bad>$(& $enc $i.Nombre)</td><td>$(& $enc $i.Distro)</td><td>$(& $enc $i.Instalada)</td><td>$(& $enc $i.Disponible)</td><td>$(& $enc $i.Soporte)</td><td>$(& $enc (Format-Size $i.Tamano))</td><td>$(& $enc $i.Nota)</td></tr>"
    }
    $sum = ($Items | Group-Object Estado | Sort-Object Name | ForEach-Object { "$(Format-State $_.Name): $($_.Count)" }) -join ' &middot; '
    $h = { param($k) & $enc (T $k) }
    $html = @"
<!DOCTYPE html><html lang="$(Get-IsoLanguage)"><head><meta charset="utf-8"><title>$(& $h 'rep.title')</title>
<style>body{font-family:Segoe UI,Arial,sans-serif;margin:24px;color:#222}table{border-collapse:collapse;width:100%;font-size:13px}
th,td{border:1px solid #ddd;padding:5px 8px;text-align:left;vertical-align:top}th{background:#37474f;color:#fff;position:sticky;top:0}
tr:nth-child(even) td:not(:first-child){background:#fafafa}</style></head><body>
<h2>$(& $enc (T 'rep.heading' (Get-IsoDrive)))</h2><p>$(Get-Date -Format 'yyyy-MM-dd HH:mm') &middot; $sum</p>
<table><tr><th>$(& $h 'col.Estado')</th><th>$(& $h 'col.Carpeta')</th><th>$(& $h 'col.Archivo')</th><th>$(& $h 'col.Distro')</th><th>$(& $h 'col.Instalada')</th><th>$(& $h 'col.Disponible')</th><th>$(& $h 'col.Soporte')</th><th>$(& $h 'col.Tamano')</th><th>$(& $h 'col.Nota')</th></tr>
$($rows -join "`n")
</table></body></html>
"@
    $htmlPath = Join-Path $Dir "report-$stamp.html"
    [IO.File]::WriteAllText($htmlPath, $html, (New-Object Text.UTF8Encoding $true))
    @{ Html = $htmlPath; Csv = $csv }
}

if ($Reporte) {
    Write-Host (T 'cli.drive' (Get-IsoDrive)) -ForegroundColor Cyan
    $items = @(Get-IsoInventory)
    Write-Host (T 'cli.found' $items.Count) -ForegroundColor Cyan
    $state = Read-IsoState
    $n = 0
    foreach ($it in $items) {
        $n++
        Write-Progress -Activity (T 'cli.checking') -Status $it.Nombre -PercentComplete (100 * $n / $items.Count)
        if ($state.Canal[$it.Rel]) { $it.Canal = $state.Canal[$it.Rel] }
        try { Invoke-IsoCheck -Item $it -WinCache $state.Windows | Out-Null } catch { $it.Estado = 'Error'; $it.Nota = $_.Exception.Message }
        if ($it.WinInfo -and $it.WinInfo.Key -and [int]$it.WinInfo.Build -gt 0) { $state.Windows[$it.WinInfo.Key] = @{ Build = $it.WinInfo.Build; Ediciones = $it.WinInfo.Ediciones; Idioma = $it.WinInfo.Idioma } }
    }
    Save-IsoState $state
    $items | Format-Table -AutoSize -Wrap @{n = (T 'col.Estado'); e = { Format-State $_.Estado } }, @{n = (T 'col.Archivo'); e = { $_.Nombre } }, @{n = (T 'col.Instalada'); e = { $_.Instalada } }, @{n = (T 'col.Disponible'); e = { $_.Disponible } }, @{n = (T 'col.Soporte'); e = { $_.Soporte } }, @{n = (T 'col.Nota'); e = { if ($_.Nota.Length -gt 90) { $_.Nota.Substring(0, 90) + '…' } else { $_.Nota } } } | Out-String -Width 260 | Write-Host
    $items | Group-Object Estado | Sort-Object Name | ForEach-Object { Write-Host ("{0,-16} {1}" -f (Format-State $_.Name), $_.Count) }
    $v = Get-VentoyInfo
    Write-Host (T 'cli.ventoy' $v.Local $v.Latest)
    $r = Export-IsoReport $items (Join-Path $AppRoot 'reportes')
    Write-Host (T 'cli.report' $r.Html) -ForegroundColor Green
    return
}

. (Join-Path $AppRoot 'lib\Gui.ps1')
Show-IsoUpdaterGui
