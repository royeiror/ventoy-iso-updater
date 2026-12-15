# =====================================================================
#  Ventoy ISO Updater - motor (sin interfaz)
#  Compatible con Windows PowerShell 5.1
# =====================================================================
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls13 }
catch { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 }

$script:UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) VentoyIsoUpdater/1.1'
$script:Mem = @{}
$script:Str = @{}
$script:Lang = 'en'

function Initialize-IsoUpdater {
    param([Parameter(Mandatory)][string]$AppRoot, [string]$DriveRoot)
    $script:App = $AppRoot
    $script:Cfg = Import-PowerShellDataFile (Join-Path $AppRoot 'config.psd1')
    $script:Catalog = @((Import-PowerShellDataFile (Join-Path $AppRoot 'catalogo.psd1')).Distros)
    if (-not $DriveRoot) { $DriveRoot = [IO.Path]::GetPathRoot($AppRoot) }
    if (-not $DriveRoot.EndsWith('\')) { $DriveRoot += '\' }
    $script:Drive = $DriveRoot
    $script:CacheDir = Join-Path $AppRoot 'cache'
    if (-not (Test-Path $script:CacheDir)) { New-Item -ItemType Directory $script:CacheDir | Out-Null }
    $script:StatePath = Join-Path $AppRoot 'estado.json'
    $script:LinksPath = Join-Path $AppRoot 'enlaces.json'
    $script:Today = (Get-Date).Date
    Initialize-IsoLanguage
}

# ---------------------------------------------------------------- idioma
function Get-IsoLanguages {
    # Lista de idiomas disponibles: código -> nombre visible
    $r = [ordered]@{}
    foreach ($f in Get-ChildItem (Join-Path $script:App 'lang') -Filter *.psd1 -ErrorAction SilentlyContinue | Sort-Object Name) {
        try { $d = Import-PowerShellDataFile $f.FullName; $r[$f.BaseName] = $d['_Nombre'] } catch { }
    }
    $r
}

function Resolve-IsoLanguage {
    # Orden: elección guardada en estado.json > config.psd1 (Idioma) > idioma de Windows > inglés
    $want = $null
    if (Test-Path $script:StatePath) {
        try { $want = ([IO.File]::ReadAllText($script:StatePath) | ConvertFrom-Json).Idioma } catch { }
    }
    if (-not $want -or $want -eq 'auto') { $want = $script:Cfg.Idioma }
    $avail = Get-IsoLanguages
    if (-not $want -or $want -eq 'auto') {
        $ui = Get-UICulture
        if ($avail.Contains($ui.Name)) { $want = $ui.Name } else { $want = $ui.TwoLetterISOLanguageName }
    }
    if (-not $avail.Contains($want)) { $want = 'en' }
    $want
}

function Initialize-IsoLanguage {
    $script:Lang = Resolve-IsoLanguage
    $script:Str = @{}
    foreach ($code in @('en', $script:Lang) | Select-Object -Unique) {
        $p = Join-Path $script:App "lang\$code.psd1"
        if (Test-Path $p) { $d = Import-PowerShellDataFile $p; foreach ($k in $d.Keys) { $script:Str[$k] = $d[$k] } }
    }
}

function Get-IsoLanguage { $script:Lang }

# Traduce una clave; argumentos extra se insertan en {0}, {1}...
function T {
    param([string]$Key)
    $s = $script:Str[$Key]
    if ($null -eq $s) { $s = $Key }
    if ($args.Count) { try { return ($s -f $args) } catch { return $s } }
    $s
}

# Texto del catálogo: cadena simple o @{ es = '...'; en = '...' }
function Get-Loc($v) {
    if ($v -is [hashtable]) {
        foreach ($k in @($script:Lang, ($script:Lang -split '-')[0], 'en', 'es')) { if ($v.ContainsKey($k)) { return $v[$k] } }
        return @($v.Values)[0]
    }
    $v
}

function Format-State([string]$Code) { if ($Code) { T "st.$Code" } else { '' } }

function Format-Integrity([string]$Code) {
    if (-not $Code) { return '' }
    if ($Code -like 'incomplete:*') { return (T 'int.incomplete' ($Code.Split(':')[1])) }
    T "int.$Code"
}

function Get-IsoConfig { $script:Cfg }
function Get-IsoDrive { $script:Drive }

# ---------------------------------------------------------------- estado persistente
function Read-IsoState {
    $s = @{ Canal = @{}; Accion = @{}; Windows = @{}; Idioma = 'auto' }
    if (Test-Path $script:StatePath) {
        try {
            $j = [IO.File]::ReadAllText($script:StatePath) | ConvertFrom-Json
            foreach ($k in 'Canal', 'Accion', 'Windows') {
                if ($j.$k) { foreach ($p in $j.$k.PSObject.Properties) { $s[$k][$p.Name] = $p.Value } }
            }
            if ($j.Idioma) { $s.Idioma = [string]$j.Idioma }
            if ($j.Descargas) { $s.Descargas = [int]$j.Descargas }
        } catch { }
    }
    $s
}
function Save-IsoState($State) {
    $json = $State | ConvertTo-Json -Depth 6
    [IO.File]::WriteAllText($script:StatePath, $json, (New-Object Text.UTF8Encoding $false))
}

# ---------------------------------------------------------------- enlaces manuales
#  enlaces.json: { "<nombre de archivo>": { Url, Distro, Version, VersionInstalada, Sha256, Pagina } }
function Read-ManualLinks {
    $h = @{}
    if (Test-Path $script:LinksPath) {
        try {
            $j = [IO.File]::ReadAllText($script:LinksPath) | ConvertFrom-Json
            foreach ($p in $j.PSObject.Properties) {
                $e = @{}; foreach ($q in $p.Value.PSObject.Properties) { $e[$q.Name] = [string]$q.Value }
                $h[$p.Name] = $e
            }
        } catch { }
    }
    $h
}
function Save-ManualLinks([hashtable]$Links) {
    $o = [ordered]@{}
    foreach ($k in ($Links.Keys | Sort-Object)) {
        $e = [ordered]@{}; foreach ($q in ($Links[$k].Keys | Sort-Object)) { if ($Links[$k][$q]) { $e[$q] = $Links[$k][$q] } }
        $o[$k] = $e
    }
    [IO.File]::WriteAllText($script:LinksPath, ($o | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding $false))
}
function Get-ManualLink([string]$Name) {
    $l = Read-ManualLinks
    if ($l.ContainsKey($Name)) { $l[$Name] } else { $null }
}
function Set-ManualLink([string]$Name, $Entry) {
    $l = Read-ManualLinks
    if ($Entry -and $Entry.Url) { $l[$Name] = $Entry } else { [void]$l.Remove($Name) }
    Save-ManualLinks $l
}
function Move-ManualLink([string]$OldName, [string]$NewName) {
    $l = Read-ManualLinks
    if ($l.ContainsKey($OldName) -and $OldName -ne $NewName) {
        $l[$NewName] = $l[$OldName]; [void]$l.Remove($OldName)
        if ($l[$NewName].VersionInstalada -and $l[$NewName].Version) { $l[$NewName].VersionInstalada = $l[$NewName].Version }
        Save-ManualLinks $l
    }
}

# ---------------------------------------------------------------- web
function Get-Web {
    param([Parameter(Mandatory)][string]$Url, [int]$TtlHours = -1, [switch]$Json)
    if ($TtlHours -lt 0) { $TtlHours = [int]$script:Cfg.CacheHoras }
    $sha = [Security.Cryptography.SHA1]::Create()
    $key = -join ($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Url)) | ForEach-Object { $_.ToString('x2') })
    $f = Join-Path $script:CacheDir "$key.txt"
    $c = $null
    if ($script:Mem.ContainsKey($Url)) { $c = $script:Mem[$Url] }
    elseif ($TtlHours -gt 0 -and (Test-Path $f) -and ((Get-Date) - (Get-Item $f).LastWriteTime).TotalHours -lt $TtlHours) {
        $c = [IO.File]::ReadAllText($f)
    } else {
        try {
            $r = Invoke-WebRequest -Uri $Url -UserAgent $script:UA -UseBasicParsing -TimeoutSec 40
            $c = $r.Content
            if ($c -is [byte[]]) { $c = [Text.Encoding]::UTF8.GetString($c) }
            try { [IO.File]::WriteAllText($f, $c, [Text.Encoding]::UTF8) } catch { }
        } catch {
            if (Test-Path $f) { $c = [IO.File]::ReadAllText($f) }   # caché vieja antes que nada
            else { throw (T 'err.fetch' $Url $_.Exception.Message) }
        }
    }
    $script:Mem[$Url] = $c
    if ($Json) { return ($c | ConvertFrom-Json) }
    $c
}

# Metadatos de una URL sin descargarla: tamaño, fecha, tipo y nombre de archivo.
function Get-WebHead([string]$Url) {
    $resp = $null
    foreach ($method in 'HEAD', 'GET') {
        try {
            $req = [Net.HttpWebRequest]::Create($Url)
            $req.Method = $method; $req.UserAgent = $script:UA; $req.AllowAutoRedirect = $true; $req.Timeout = 30000
            if ($method -eq 'GET') { $req.AddRange(0, 0) }
            $resp = $req.GetResponse()
            break
        } catch { if ($method -eq 'GET') { throw } }
    }
    try {
        $size = $resp.ContentLength
        $cr = $resp.Headers['Content-Range']
        if ($cr -and $cr -match '/(\d+)$') { $size = [int64]$Matches[1] }
        $name = $null
        $cd = $resp.Headers['Content-Disposition']
        if ($cd -and $cd -match 'filename\*?=(?:UTF-8'''')?"?([^";]+)"?') { $name = [Uri]::UnescapeDataString($Matches[1]) }
        if (-not $name) { $name = [Uri]::UnescapeDataString([IO.Path]::GetFileName($resp.ResponseUri.AbsolutePath)) }
        $lm = $null
        if ($resp.Headers['Last-Modified']) { $lm = $resp.LastModified }
        @{ Size = $size; Date = $lm; Url = $resp.ResponseUri.AbsoluteUri; Type = [string]$resp.ContentType; FileName = $name }
    } finally { $resp.Close() }
}

# ---------------------------------------------------------------- utilidades
function Expand-Tpl {
    param([string]$Text, [hashtable]$Vars, [switch]$Regex)
    if (-not $Text) { return $Text }
    $ev = [Text.RegularExpressions.MatchEvaluator] {
        param($m)
        $k = $m.Groups[1].Value
        if ($Vars.ContainsKey($k)) {
            $val = [string]$Vars[$k]
            if ($Regex) { [regex]::Escape($val) } else { $val }
        } else { $m.Value }
    }
    [regex]::Replace($Text, '\{([A-Za-z_]\w*)\}', $ev)
}

function Get-VerTokens([string]$v) { , @([regex]::Matches([string]$v, '\d+') | ForEach-Object { [int64]$_.Value }) }

function Compare-Ver([string]$a, [string]$b) {
    $x = Get-VerTokens $a; $y = Get-VerTokens $b
    $n = [math]::Max($x.Count, $y.Count)
    for ($i = 0; $i -lt $n; $i++) {
        $p = if ($i -lt $x.Count) { $x[$i] } else { 0 }
        $q = if ($i -lt $y.Count) { $y[$i] } else { 0 }
        if ($p -lt $q) { return -1 }
        if ($p -gt $q) { return 1 }
    }
    0
}

function ConvertTo-Date($v) {
    if ($null -eq $v -or $v -is [bool]) { return $null }
    if ($v -is [datetime]) { return $v }
    $s = [string]$v
    $m = [regex]::Match($s, '(?<y>(?:19|20)\d\d)[-._]?(?<m>[01]\d)[-._]?(?<d>[0-3]\d)')
    if ($m.Success) {
        try { return Get-Date -Year $m.Groups['y'].Value -Month $m.Groups['m'].Value -Day $m.Groups['d'].Value -Hour 0 -Minute 0 -Second 0 } catch { }
    }
    $m = [regex]::Match($s, '(?<d>\d{1,2})\s+(?<m>[A-Za-z]{3})\w*\s+(?<y>\d{4})')
    if ($m.Success) {
        $mi = [array]::IndexOf(@('jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'), $m.Groups['m'].Value.ToLower())
        if ($mi -ge 0) { return Get-Date -Year $m.Groups['y'].Value -Month ($mi + 1) -Day $m.Groups['d'].Value -Hour 0 -Minute 0 -Second 0 }
    }
    $d = [datetime]::MinValue
    if ([datetime]::TryParse($s, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal, [ref]$d)) { return $d }
    $null
}

function Get-RegexVars([regex]$Rx, $Match, [hashtable]$Base) {
    $v = if ($Base) { $Base.Clone() } else { @{} }
    foreach ($gn in $Rx.GetGroupNames()) {
        if ($gn -notmatch '^\d+$' -and $Match.Groups[$gn].Success) { $v[$gn] = $Match.Groups[$gn].Value }
    }
    $v
}

function Format-Size([double]$b) {
    if ($b -ge 1GB) { '{0:N2} GB' -f ($b / 1GB) } elseif ($b -ge 1MB) { '{0:N0} MB' -f ($b / 1MB) } else { '{0:N0} KB' -f ($b / 1KB) }
}

# ---------------------------------------------------------------- inventario
# Devuelve un código: OK, empty, corrupt, noiso, incomplete:NN, noboot, ioerror, unreadable
function Test-ImageIntegrity([string]$Path, [int64]$Len) {
    if ($Len -lt 64KB) { return 'empty' }
    $fs = $null
    try {
        $fs = [IO.File]::Open($Path, 'Open', 'Read', 'ReadWrite')
        $br = New-Object IO.BinaryReader($fs)
        if ([IO.Path]::GetExtension($Path) -ieq '.iso') {
            if ($Len -lt 0x8100) { return 'corrupt' }
            $fs.Position = 0x8001
            $sig = [Text.Encoding]::ASCII.GetString($br.ReadBytes(5))
            if ($sig -eq 'CD001') {
                $fs.Position = 0x8050
                $blocks = $br.ReadUInt32()
                $fs.Position = 0x8080
                $bsize = $br.ReadUInt16()
                if ($bsize -eq 0) { $bsize = 2048 }
                $need = [int64]$blocks * $bsize
                if ($need -gt ($Len + 1MB)) { return ('incomplete:{0:N0}' -f (100 * $Len / $need)) }
                return 'OK'
            }
            if ($sig -in 'BEA01', 'NSR02', 'NSR03') { return 'OK' }
            $fs.Position = 510
            $b = $br.ReadBytes(2)
            if ($b[0] -eq 0x55 -and $b[1] -eq 0xAA) { return 'OK' }
            return 'noiso'
        } else {
            $fs.Position = 510
            $b = $br.ReadBytes(2)
            if ($b[0] -eq 0x55 -and $b[1] -eq 0xAA) { return 'OK' }
            return 'noboot'
        }
    } catch {
        $msg = if ($_.Exception.InnerException) { $_.Exception.InnerException.Message } else { $_.Exception.Message }
        if ($msg -match 'corrupt|unreadable|dañad|ilegible|CRC|I/O') { return 'ioerror' }
        return 'unreadable'
    }
    finally { if ($fs) { $fs.Dispose() } }
}

function Find-CatalogEntry([string]$Name) {
    foreach ($e in $script:Catalog) {
        foreach ($re in @($e.Match)) {
            $rx = [regex]::new($re, 'IgnoreCase')
            $m = $rx.Match($Name)
            if ($m.Success) { return @{ Entry = $e; Vars = (Get-RegexVars $rx $m $null) } }
        }
    }
    $null
}

function Get-CatalogEntryById([string]$Id) { $script:Catalog | Where-Object { $_.Id -eq $Id } | Select-Object -First 1 }

function Get-LocalVersion($Entry, [hashtable]$Vars) {
    if ($Entry.Tipo -eq 'windows') {
        if ($Vars.ltsc) { return "$($Vars.maj) LTSC $($Vars.ltsc)" }
        if ($Vars.rel) { return "$($Vars.maj) $($Vars.rel.ToUpper())" }
        return "$($Vars.maj)"
    }
    $tpl = if ($Entry.Ver) { $Entry.Ver } else { '{v}' }
    $v = Expand-Tpl $tpl $Vars
    if ($v -match '\{') { return $null }
    $v
}

function Test-Excluded([string]$Rel) {
    foreach ($p in @($script:Cfg.Excluir)) { if ($Rel -like $p) { return $true } }
    $appRel = $script:App.Substring([math]::Min($script:Drive.Length, $script:App.Length))
    if ($appRel -and $Rel -ieq $appRel) { return $true }
    $false
}

function New-IsoItem([IO.FileInfo]$File, $Links) {
    $rel = $File.FullName.Substring($script:Drive.Length)
    $o = [pscustomobject]@{
        Rel = $rel; Path = $File.FullName; Carpeta = (Split-Path $rel -Parent); Nombre = $File.Name
        Tamano = $File.Length; Fecha = $File.LastWriteTime
        Integridad = (Test-ImageIntegrity $File.FullName $File.Length)
        EntryId = $null; Distro = ''; Instalada = ''; Vars = @{}; Canales = @('ultima'); Canal = 'ultima'
        Estado = 'Sin verificar'; Disponible = ''; FechaDisponible = $null; Soporte = ''; Nota = ''
        Url = $null; GuardarComo = $null; TamanoRemoto = $null; Sha = $null; ShaAlgo = $null; ShaUrl = $null
        Pagina = $null; DwUrl = $null; Descargable = $false; WinInfo = $null; Manual = $false
    }
    $hit = Find-CatalogEntry $File.Name
    if ($hit) {
        $o.EntryId = $hit.Entry.Id; $o.Distro = Get-Loc $hit.Entry.Nombre; $o.Vars = $hit.Vars
        $lv = Get-LocalVersion $hit.Entry $hit.Vars
        $o.Instalada = if ($lv) { $lv } else { T 'ver.bydate' $File.LastWriteTime.ToString('yyyy-MM-dd') }
        if ($hit.Entry.Canales) { $o.Canales = @($hit.Entry.Canales) }
        $o.Pagina = $hit.Entry.Pagina
        if ($hit.Entry.Dw) { $o.DwUrl = "https://distrowatch.com/table.php?distribution=$($hit.Entry.Dw)" }
    } else {
        $o.Estado = 'No identificado'
        $o.Nota = T 'note.notincatalog'
        $o.Instalada = T 'ver.bydate' $File.LastWriteTime.ToString('yyyy-MM-dd')
    }
    $man = if ($Links -and $Links.ContainsKey($File.Name)) { $Links[$File.Name] } else { $null }
    if ($man) {
        $o.Manual = $true
        if ($man.Distro -and -not $hit) { $o.Distro = $man.Distro }
        if ($man.VersionInstalada -and -not $hit) { $o.Instalada = $man.VersionInstalada }
        if ($man.Pagina) { $o.Pagina = $man.Pagina }
        if (-not $hit) { $o.Estado = 'Sin verificar'; $o.Nota = T 'note.manuallink' }
    }
    $o
}

function Get-IsoInventory {
    $exts = @($script:Cfg.Extensiones | ForEach-Object { $_.ToLower() })
    $links = Read-ManualLinks
    $list = New-Object System.Collections.Generic.List[object]
    $roots = if (@($script:Cfg.Carpetas).Count) { @($script:Cfg.Carpetas | ForEach-Object { Join-Path $script:Drive $_ }) } else { @($script:Drive) }
    $stack = New-Object System.Collections.Stack
    foreach ($r in $roots) { if (Test-Path $r) { $stack.Push($r) } }
    while ($stack.Count) {
        $dir = $stack.Pop()
        foreach ($i in @(Get-ChildItem -LiteralPath $dir -ErrorAction SilentlyContinue)) {
            $rel = $i.FullName.Substring($script:Drive.Length)
            if ($i.PSIsContainer) {
                if (-not (Test-Excluded $rel) -and -not ($i.Attributes -band [IO.FileAttributes]::System)) { $stack.Push($i.FullName) }
                continue
            }
            if ($exts -notcontains $i.Extension.ToLower()) { continue }
            $list.Add((New-IsoItem $i $links))
        }
    }
    $list | Sort-Object Carpeta, Nombre
}

# ---------------------------------------------------------------- DistroWatch / endoflife.date
function Get-DwInfo([string]$Slug) {
    $k = "dw:$Slug"
    if ($script:Mem.ContainsKey($k)) { return $script:Mem[$k] }
    $h = Get-Web "https://distrowatch.com/table.php?distribution=$Slug" -TtlHours 24
    $info = @{ Status = $null; Versions = @(); Url = "https://distrowatch.com/table.php?distribution=$Slug" }
    $m = [regex]::Match($h, 'Status:</b>\s*<font[^>]*>\s*([\w ]+)')
    if ($m.Success) { $info.Status = $m.Groups[1].Value.Trim() }
    $i = $h.IndexOf('Feature</th>')
    if ($i -ge 0) {
        $end = $h.IndexOf('</tr>', $i)
        $vs = @([regex]::Matches($h.Substring($i, $end - $i), '<td class="TablesInvert">([^<]*)') | ForEach-Object { $_.Groups[1].Value.Trim() })
        $j = $h.IndexOf('Release Date</th>', $i)
        $ds = @()
        if ($j -ge 0) {
            $end2 = $h.IndexOf('</tr>', $j)
            $ds = @([regex]::Matches($h.Substring($j, $end2 - $j), '<td class="Date">([^<]*)') | ForEach-Object { $_.Groups[1].Value.Trim() })
        }
        $info.Versions = @(for ($n = 0; $n -lt $vs.Count; $n++) {
                @{ v = $vs[$n]; Date = $(if ($n -lt $ds.Count) { ConvertTo-Date $ds[$n] } else { $null }) }
            })
    }
    $script:Mem[$k] = $info
    $info
}

function Get-Eol([string]$Product) {
    $k = "eol:$Product"
    if ($script:Mem.ContainsKey($k)) { return $script:Mem[$k] }
    $d = @(Get-Web "https://endoflife.date/api/$Product.json" -Json)
    $script:Mem[$k] = $d
    $d
}

function Find-EolCycle($Cycles, [string]$Ver) {
    $best = $null
    foreach ($c in $Cycles) {
        $cy = [string]$c.cycle
        if ($Ver -eq $cy -or $Ver.StartsWith("$cy.") -or $Ver.StartsWith("$cy-")) {
            if (-not $best -or $cy.Length -gt ([string]$best.cycle).Length) { $best = $c }
        }
    }
    $best
}

function Test-EolPassed($Cycle) {
    if ($null -eq $Cycle) { return $null }
    if ($Cycle.eol -is [bool]) { return $Cycle.eol }
    $d = ConvertTo-Date $Cycle.eol
    if ($d) { return ($d -lt $script:Today) }
    $null
}

function Format-Eol($Cycle) {
    if ($null -eq $Cycle) { return '' }
    if ($Cycle.eol -is [bool]) { if ($Cycle.eol) { return (T 'eol.none') } else { return (T 'eol.active') } }
    $d = ConvertTo-Date $Cycle.eol
    if ($d) { return $d.ToString('yyyy-MM-dd') }
    ''
}

function Test-Track($Entry, [string]$Track, [string]$Ver) {
    if ($Track -ne 'lts' -or -not $Entry.Eol) { return $true }
    $c = Find-EolCycle (Get-Eol $Entry.Eol) $Ver
    [bool]($c -and $c.lts)
}

# ---------------------------------------------------------------- resolutores de "última versión"
function Select-MaxVer($Cands, $Entry) {
    $best = $null; $bestV = $null
    foreach ($c in $Cands) {
        $tpl = if ($Entry.Ver) { $Entry.Ver } else { '{v}' }
        $cv = Expand-Tpl $tpl $c
        if ($cv -match '\{') { if (-not $best) { $best = $c }; continue }
        if (-not $best -or ($null -ne $bestV -and (Compare-Ver $cv $bestV) -gt 0)) { $best = $c; $bestV = $cv }
    }
    $best
}

function Resolve-Scrape($Entry, $Src, [hashtable]$Vars, [string]$Track) {
    $v = $Vars.Clone(); $url = $null
    foreach ($step in @($Src.Pasos)) {
        $url = Expand-Tpl $step.Url $v
        $html = Get-Web $url
        $rx = [regex]::new((Expand-Tpl $step.Re $v -Regex), 'IgnoreCase')
        $cands = @(foreach ($m in $rx.Matches($html)) { Get-RegexVars $rx $m $v })
        if ($cands.Count -eq 0) { throw (T 'err.nomatch' $url) }
        $hasV = @($rx.GetGroupNames()) -contains 'v'
        if ($hasV) { $cands = @($cands | Where-Object { Test-Track $Entry $Track $_.v }) }
        if ($cands.Count -eq 0) { throw (T 'err.notrack' $Track $url) }
        $v = Select-MaxVer $cands $Entry
    }
    $r = @{ Vars = $v }
    if ($Src.Descarga) { $r.Url = Expand-Tpl $Src.Descarga $v }
    elseif ($v.file) { $r.Url = ([Uri]::new([Uri]$url, $v.file)).AbsoluteUri }
    if ($r.Url) {
        $r.FileName = if ($Src.GuardarComo) { Expand-Tpl $Src.GuardarComo $v } else { [IO.Path]::GetFileName(([Uri]$r.Url).AbsolutePath) }
        if ($Src.Hash) { $r.ShaUrl = ([Uri]::new([Uri]$url, (Expand-Tpl $Src.Hash $v))).AbsoluteUri; $r.ShaAlgo = 'SHA256' }
    }
    $r
}

function Resolve-SourceForge($Entry, $Src, [hashtable]$Vars, [string]$Track) {
    $u = "https://sourceforge.net/projects/$($Src.Proyecto)/rss"
    if ($Src.Ruta) { $u += "?path=$($Src.Ruta)" }
    $x = [xml](Get-Web $u)
    $rx = [regex]::new('^(?:' + (Expand-Tpl $Src.Re $Vars -Regex) + ')$', 'IgnoreCase')
    $cands = @()
    foreach ($it in $x.SelectNodes('//item')) {
        $title = $it.SelectSingleNode('title').InnerText
        $fn = ($title -split '/')[-1]
        $m = $rx.Match($fn)
        if (-not $m.Success) { continue }
        $v = Get-RegexVars $rx $m $Vars
        if ($v.ContainsKey('v') -and -not (Test-Track $Entry $Track $v.v)) { continue }
        $v.__url = $it.SelectSingleNode('link').InnerText
        $v.__date = ConvertTo-Date ($it.SelectSingleNode('pubDate').InnerText -replace '^\w+,\s*', '')
        $mc = $it.GetElementsByTagName('media:content') | Select-Object -First 1
        if ($mc) { $v.__size = [int64]$mc.GetAttribute('filesize') }
        $mh = $it.GetElementsByTagName('media:hash') | Select-Object -First 1
        if ($mh) { $v.__hash = $mh.InnerText; $v.__algo = $mh.GetAttribute('algo').ToUpper() }
        $v.__file = $fn
        $cands += , $v
    }
    if ($cands.Count -eq 0) { throw (T 'err.nomatch' "SourceForge ($($Src.Proyecto))") }
    if ($Src.PorFecha) { $best = $cands | Sort-Object { $_.__date } -Descending | Select-Object -First 1 }
    else { $best = Select-MaxVer $cands $Entry }
    @{ Vars = $best; Url = $best.__url; FileName = $best.__file; Date = $best.__date; Size = $best.__size; Sha = $best.__hash; ShaAlgo = $best.__algo }
}

function Resolve-GitHub($Entry, $Src, [hashtable]$Vars, [string]$Track) {
    $rel = Get-Web "https://api.github.com/repos/$($Src.Repo)/releases/latest" -Json
    $tagRe = if ($Src.Tag) { $Src.Tag } else { '^v?(?<v>[\d.]+.*)$' }
    $trx = [regex]::new($tagRe, 'IgnoreCase')
    $tm = $trx.Match([string]$rel.tag_name)
    $v = if ($tm.Success) { Get-RegexVars $trx $tm $Vars } else { $Vars.Clone() }
    $r = @{ Vars = $v; Date = (ConvertTo-Date $rel.published_at) }
    if ($Src.Asset) {
        $arx = [regex]::new('^(?:' + (Expand-Tpl $Src.Asset $Vars -Regex) + ')$', 'IgnoreCase')
        $best = $null; $bestScore = -1
        foreach ($a in @($rel.assets)) {
            $m = $arx.Match([string]$a.name)
            if (-not $m.Success) { continue }
            $av = Get-RegexVars $arx $m $v
            $score = 0
            foreach ($p in @($Src.Preferir)) { if ($p -and $Vars[$p] -and $av[$p] -eq $Vars[$p]) { $score++ } }
            if ($score -gt $bestScore) { $best = @{ a = $a; v = $av }; $bestScore = $score }
        }
        if ($best) {
            $r.Vars = $best.v; $r.Url = $best.a.browser_download_url; $r.FileName = $best.a.name; $r.Size = [int64]$best.a.size
            if ($best.a.digest -and ([string]$best.a.digest).StartsWith('sha256:')) { $r.Sha = ([string]$best.a.digest).Substring(7); $r.ShaAlgo = 'SHA256' }
        }
    }
    $r
}

function Resolve-Fedora($Entry, $Src, [hashtable]$Vars, [string]$Track) {
    $all = Get-Web 'https://fedoraproject.org/releases.json' -Json
    $kind = [regex]::Escape($Vars.kind)
    $rx = [regex]::new("^Fedora-$kind-(?:x86_64-)?(?<v>\d+)-(?<build>[\d.]+)(?:\.x86_64)?\.iso$", 'IgnoreCase')
    $cands = @()
    foreach ($it in @($all)) {
        if ($it.arch -ne 'x86_64') { continue }
        $fn = ([string]$it.link -split '/')[-1]
        $m = $rx.Match($fn)
        if (-not $m.Success) { continue }
        $v = Get-RegexVars $rx $m $Vars
        $v.__url = $it.link; $v.__sha = $it.sha256; $v.__size = $it.size; $v.__file = $fn
        $cands += , $v
    }
    if ($cands.Count -eq 0) { throw (T 'err.nomatch' 'fedoraproject.org/releases.json') }
    $best = $cands[0]
    foreach ($c in $cands) { if ((Compare-Ver "$($c.v).$($c.build)" "$($best.v).$($best.build)") -gt 0) { $best = $c } }
    @{ Vars = $best; Url = $best.__url; FileName = $best.__file; Sha = $best.__sha; ShaAlgo = 'SHA256'; Size = [int64]$best.__size }
}

function Resolve-PopOS($Entry, $Src, [hashtable]$Vars, [string]$Track) {
    $cycles = @(Get-Eol 'pop-os' | Where-Object { -not (Test-EolPassed $_) } | ForEach-Object { [string]$_.cycle })
    $cycles = @($cycles | Sort-Object { [version]($_ + '.0') } -Descending)
    foreach ($c in $cycles) {
        try {
            $j = Get-Web "https://api.pop-os.org/builds/$c/$($Vars.gpu)" -Json
            if ($j.url) {
                $v = $Vars.Clone(); $v.v = [string]$j.version; $v.build = [string]$j.build
                return @{ Vars = $v; Url = $j.url; FileName = ([string]$j.url -split '/')[-1]; Sha = $j.sha_sum; ShaAlgo = 'SHA256'; Size = [int64]$j.size }
            }
        } catch { }
    }
    throw (T 'err.noresponse' 'api.pop-os.org')
}

function Resolve-FCOS($Entry, $Src, [hashtable]$Vars, [string]$Track) {
    $j = Get-Web 'https://builds.coreos.fedoraproject.org/streams/stable.json' -Json
    $m = $j.architectures.x86_64.artifacts.metal
    $iso = $m.formats.iso.disk
    $v = $Vars.Clone(); $v.v = [string]$m.release
    @{ Vars = $v; Url = $iso.location; FileName = ([string]$iso.location -split '/')[-1]; Sha = $iso.sha256; ShaAlgo = 'SHA256' }
}

function Resolve-Static($Entry, $Src, [hashtable]$Vars, [string]$Track) {
    $url = Expand-Tpl $Src.Url $Vars
    $h = Get-WebHead $url
    $v = $Vars.Clone(); if ($h.Date) { $v.v = $h.Date.ToString('yyyy.MM.dd') }
    @{ Vars = $v; Url = $url; FileName = $(if ($Src.GuardarComo) { Expand-Tpl $Src.GuardarComo $Vars } else { ($url -split '/')[-1] }); Date = $h.Date; Size = $h.Size }
}

function Resolve-EolOnly($Entry, $Src, [hashtable]$Vars, [string]$Track) {
    $cy = @(Get-Eol $Entry.Eol | Where-Object { -not (Test-EolPassed $_) -and (($Track -ne 'lts') -or $_.lts) })
    if (-not $cy) { throw (T 'err.nocycles') }
    $best = $null
    foreach ($c in $cy) { $lv = if ($c.latest) { [string]$c.latest } else { [string]$c.cycle }; if (-not $best -or (Compare-Ver $lv $best) -gt 0) { $best = $lv } }
    $v = $Vars.Clone(); $v.v = $best
    @{ Vars = $v; Date = $null }
}

function Resolve-FromDw($Entry, [hashtable]$Vars, [string]$Track, $Dw) {
    $f = if ($Entry.DwFiltro) { $Entry.DwFiltro } else { '^[\d][\w.\-]*$' }
    foreach ($x in @($Dw.Versions)) {
        $vv = ($x.v -replace '\s+LTS$', '')
        if ($vv -notmatch $f) { continue }
        if (-not (Test-Track $Entry $Track $vv)) { continue }
        $v = $Vars.Clone(); $v.v = $vv
        return @{ Vars = $v; Date = $x.Date; FromDw = $true }
    }
    $null
}

# ---------------------------------------------------------------- Windows
function Get-WindowsIsoInfo([string]$IsoPath) {
    $img = $null
    try {
        $img = Mount-DiskImage -ImagePath $IsoPath -PassThru -ErrorAction Stop
        Start-Sleep -Milliseconds 400
        $dl = ($img | Get-Volume).DriveLetter
        $wim = @("${dl}:\sources\install.wim", "${dl}:\sources\install.esd") | Where-Object { Test-Path $_ } | Select-Object -First 1
        if (-not $wim) { return $null }
        $fs = [IO.File]::OpenRead($wim)
        try {
            $br = New-Object IO.BinaryReader($fs)
            $fs.Position = 0x48
            $b = $br.ReadBytes(24)
            $size = [BitConverter]::ToUInt64([byte[]]($b[0..6] + [byte]0), 0)
            $off = [BitConverter]::ToUInt64($b, 8)
            $fs.Position = $off
            $xml = [xml]([Text.Encoding]::Unicode.GetString($br.ReadBytes([int]$size)).TrimStart([char]0xFEFF))
        } finally { $fs.Dispose() }
        $imgs = @($xml.WIM.IMAGE)
        $build = [int]$imgs[0].WINDOWS.VERSION.BUILD
        $eds = @($imgs | ForEach-Object { [string]$_.WINDOWS.EDITIONID })
        @{ Build = $build; Ediciones = ($eds -join ','); Idioma = [string]$imgs[0].WINDOWS.LANGUAGES.DEFAULT }
    } catch { $null }
    finally { if ($img) { try { Dismount-DiskImage -ImagePath $IsoPath | Out-Null } catch { } } }
}

function Invoke-WindowsCheck($Item, $Entry, [string]$Track, $WinCache) {
    $v = $Item.Vars
    $maj = [string]$v.maj; $rel = if ($v.rel) { ([string]$v.rel).ToLower() } else { $null }
    $ed = if ($v.kind -eq 'business') { 'e' } else { 'w' }
    $cycles = @(Get-Eol 'windows')
    $info = $null
    if (-not $rel -and -not $v.ltsc -and $script:Cfg.InspeccionarWindows) {
        $key = '{0}|{1}|{2}' -f $Item.Rel, $Item.Tamano, ([datetime]$Item.Fecha).Ticks
        if ($WinCache -and $WinCache.ContainsKey($key) -and [int]$WinCache[$key].Build -gt 0) {
            $c0 = $WinCache[$key]
            $info = @{ Build = [int]$c0.Build; Ediciones = [string]$c0.Ediciones; Idioma = [string]$c0.Idioma; Key = $key }
        } else { $info = Get-WindowsIsoInfo $Item.Path; if ($info) { $info.Key = $key } }
        if ($info) {
            $Item.WinInfo = $info
            $build = [int]$info.Build
            $maj = if ($build -ge 22000) { '11' } else { '10' }
            $c = $cycles | Where-Object { ([string]$_.latest) -like "10.0.$build*" -and -not $_.lts } | Select-Object -Last 1
            if ($c) { $rel = ([string]$c.cycle -split '-')[1] }
            if ($info.Ediciones -notmatch 'Core' -and $info.Ediciones -match 'Enterprise') { $ed = 'e' }
            $Item.Instalada = "$maj $(if ($rel) { $rel.ToUpper() } else { "build $build" })"
        }
    }
    $Item.Instalada = if ($v.ltsc) { "$maj LTSC $($v.ltsc)" } elseif ($rel) { "$maj $($rel.ToUpper())" } else { $Item.Instalada }

    $local = $null
    if ($v.ltsc) {
        $ltscRel = @{ '2015' = '1507'; '2016' = '1607'; '2019' = '1809'; '2021' = '21h2'; '2024' = '24h2' }[[string]$v.ltsc]
        $kind = if ($v.iot) { 'iot-lts' } else { 'e-lts' }
        $local = $cycles | Where-Object { $_.cycle -eq "$maj-$ltscRel-$kind" } | Select-Object -First 1
        $Track = 'ltsc'
    } elseif ($rel) {
        $local = $cycles | Where-Object { $_.cycle -eq "$maj-$rel-$ed" } | Select-Object -First 1
        if (-not $local) { $local = $cycles | Where-Object { $_.cycle -eq "$maj-$rel" } | Select-Object -First 1 }
    }

    if ($Track -eq 'ltsc') {
        $latest = $cycles | Where-Object { $_.cycle -match '^11-\w+-e-lts$' } | Select-Object -First 1
        $Item.Pagina = 'https://www.microsoft.com/evalcenter/download-windows-11-iot-enterprise-ltsc-eval'
    } else {
        $latest = $cycles | Where-Object { $_.cycle -match "^11-\w+-$ed$" -and $_.cycle -notmatch '26h1' } | Select-Object -First 1
        $Item.Pagina = if ($ed -eq 'e') { 'https://www.microsoft.com/evalcenter/evaluate-windows-11-enterprise' } else { 'https://www.microsoft.com/software-download/windows11' }
    }
    if ($latest) {
        $p = ([string]$latest.cycle -split '-')
        $Item.Disponible = "$($p[0]) $($p[1].ToUpper())" + $(if ($latest.cycle -match 'lts') { ' LTSC' } else { '' })
    }
    $Item.Soporte = Format-Eol $local
    if (-not $local) { $Item.Estado = 'Sin verificar'; $Item.Nota = T 'win.unknown'; return }
    $passed = Test-EolPassed $local
    if ($latest -and $local.cycle -eq $latest.cycle) { $Item.Estado = 'Actual' }
    elseif ($passed) { $Item.Estado = 'Obsoleto' }
    else { $Item.Estado = 'Previo' }
    $notes = @()
    if ($maj -eq '10' -and $passed) { $notes += T 'win.10eol' }
    if ($info) { $notes += T 'win.readfromiso' $info.Build $info.Idioma }
    $notes += T 'win.manual'
    $Item.Nota = $notes -join ' · '
}

# ---------------------------------------------------------------- enlace manual
function Invoke-ManualCheck($Item, $Man, [bool]$Catalogued, $Notes) {
    $Item.Url = $Man.Url
    $Item.Descargable = $true
    if ($Man.Sha256) { $Item.Sha = $Man.Sha256.Trim(); $Item.ShaAlgo = 'SHA256'; $Item.ShaUrl = $null } elseif (-not $Catalogued) { $Item.Sha = $null; $Item.ShaUrl = $null }
    if ($Man.Pagina) { $Item.Pagina = $Man.Pagina }
    $h = $null
    try { $h = Get-WebHead $Man.Url } catch { $Notes.Add((T 'man.unreachable' $_.Exception.Message)) }
    $Item.GuardarComo = if ($Man.GuardarComo) { $Man.GuardarComo } elseif ($h -and $h.FileName -match '\.(iso|img|zip|xz|gz)$') { $h.FileName } else { $Item.Nombre }
    if ($h) {
        if ($h.Size -gt 0) { $Item.TamanoRemoto = $h.Size }
        if ($h.Type -match 'text/html') { $Notes.Add((T 'man.ishtml')); $Item.Descargable = $false }
    }
    $Notes.Add((T 'man.using'))
    if ($Catalogued) {
        if ($Man.Version -and -not $Item.Disponible) { $Item.Disponible = $Man.Version }
        return
    }
    # ISO no catalogado: estado por versión (si la diste) o por fecha del servidor
    if ($Man.Distro) { $Item.Distro = $Man.Distro }
    $inst = if ($Man.VersionInstalada) { $Man.VersionInstalada } else { $null }
    if ($Man.Version -and $inst) {
        $Item.Instalada = $inst; $Item.Disponible = $Man.Version
        $Item.Estado = if ((Compare-Ver $inst $Man.Version) -ge 0) { 'Actual' } else { 'Previo' }
        $Notes.Add((T 'man.byversion'))
    } elseif ($h -and $h.Date) {
        $Item.Disponible = ([datetime]$h.Date).ToString('yyyy-MM-dd')
        $Item.FechaDisponible = $h.Date
        $gap = (([datetime]$h.Date).Date - ([datetime]$Item.Fecha).Date).TotalDays
        if ($gap -le 1) { $Item.Estado = 'Actual' } elseif ($gap -le $script:Cfg.DiasRolling) { $Item.Estado = 'Previo' } else { $Item.Estado = 'Obsoleto' }
        if ($Man.Version) { $Item.Disponible = "$($Man.Version) ($($Item.Disponible))" }
        $Notes.Add((T 'note.bydate'))
    } else {
        if ($Man.Version) { $Item.Disponible = $Man.Version }
        $Item.Estado = 'Sin verificar'
        $Notes.Add((T 'man.nodate'))
    }
}

# ---------------------------------------------------------------- verificación de un ISO
function Invoke-IsoCheck {
    param($Item, $WinCache)
    $Item.Nota = ''
    $notes = New-Object System.Collections.Generic.List[string]
    $man = Get-ManualLink $Item.Nombre
    if ($Item.Integridad -ne 'OK') { $notes.Add((T 'note.file' (Format-Integrity $Item.Integridad).ToUpper())) }

    if (-not $Item.EntryId) {
        if ($man) { Invoke-ManualCheck $Item $man $false $notes; $Item.Nota = ($notes | Select-Object -Unique) -join ' · '; return $Item }
        $Item.Estado = 'No identificado'; $notes.Add((T 'note.notincatalog')); $Item.Nota = $notes -join ' · '; return $Item
    }
    $e = Get-CatalogEntryById $Item.EntryId
    $vars = @{}
    if ($Item.Vars) {
        if ($Item.Vars -is [hashtable]) { $vars = $Item.Vars.Clone() }
        else { foreach ($p in $Item.Vars.PSObject.Properties) { $vars[$p.Name] = $p.Value } }
    }
    $Item.Vars = $vars
    $track = if ($Item.Canal) { [string]$Item.Canal } else { 'ultima' }
    if ($e.Nota) { $notes.Add((Get-Loc $e.Nota)) }

    if ($e.Tipo -eq 'windows') {
        Invoke-WindowsCheck $Item $e $track $WinCache
        if ($man) { $n2 = New-Object System.Collections.Generic.List[string]; Invoke-ManualCheck $Item $man $true $n2; $Item.Nota = (@($Item.Nota) + $n2) -join ' · ' }
        return $Item
    }

    $localVer = Get-LocalVersion $e $vars
    $localDate = if ($localVer) { ConvertTo-Date $localVer } else { $null }
    if (-not $localDate -and $e.Rolling) { $localDate = ([datetime]$Item.Fecha).Date }

    $dw = $null
    if ($e.Dw) { try { $dw = Get-DwInfo $e.Dw } catch { $notes.Add((T 'err.noresponse' 'DistroWatch')) } }

    $res = $null
    if ($e.Fuente) {
        try {
            switch ($e.Fuente.Tipo) {
                'scrape' { $res = Resolve-Scrape $e $e.Fuente $vars $track }
                'sourceforge' { $res = Resolve-SourceForge $e $e.Fuente $vars $track }
                'github' { $res = Resolve-GitHub $e $e.Fuente $vars $track }
                'fedora' { $res = Resolve-Fedora $e $e.Fuente $vars $track }
                'popos' { $res = Resolve-PopOS $e $e.Fuente $vars $track }
                'fcos' { $res = Resolve-FCOS $e $e.Fuente $vars $track }
                'static' { $res = Resolve-Static $e $e.Fuente $vars $track }
                'eol' { $res = Resolve-EolOnly $e $e.Fuente $vars $track }
            }
        } catch { $notes.Add((T 'note.sourceerr' $_.Exception.Message)) }
    }
    if (-not $res -and $dw) { $res = Resolve-FromDw $e $vars $track $dw }

    $latestVer = $null
    if ($res) {
        $tpl = if ($e.Ver) { $e.Ver } else { '{v}' }
        $latestVer = Expand-Tpl $tpl $res.Vars
        if ($latestVer -match '\{') { $latestVer = $null }
        $Item.Disponible = if ($latestVer) { $latestVer } else { '' }
        if ($res.Date) { $Item.FechaDisponible = $res.Date }
        if ($res.Url -and -not $e.Comercial) {
            $Item.Url = $res.Url; $Item.GuardarComo = $res.FileName; $Item.TamanoRemoto = $res.Size
            $Item.Sha = $res.Sha; $Item.ShaAlgo = $res.ShaAlgo; $Item.ShaUrl = $res.ShaUrl
            $Item.Descargable = $true
        }
        if (-not $Item.FechaDisponible -and $dw -and $latestVer) {
            $hit = $dw.Versions | Where-Object { ($_.v -replace '\s+LTS$', '') -eq $latestVer } | Select-Object -First 1
            if ($hit) { $Item.FechaDisponible = $hit.Date }
        }
    }

    $cyc = $null
    if ($e.Eol -and $localVer) {
        try {
            $cycles = Get-Eol $e.Eol
            $lookup = $localVer
            if ($e.Id -eq 'fcos') { $lookup = ($localVer -split '\.')[0] }
            $cyc = Find-EolCycle $cycles $lookup
            if ($cyc) { $Item.Soporte = Format-Eol $cyc }
            if ($cyc -and $cyc.lts) { $notes.Add((T 'note.lts')) }
            if ($cyc -and (Test-EolPassed $cyc) -and $cyc.extendedSupport -and -not ($cyc.extendedSupport -is [bool])) {
                $ext = ConvertTo-Date $cyc.extendedSupport
                if ($ext -and $ext -gt $script:Today) { $notes.Add((T 'note.extended' $ext.ToString('yyyy-MM-dd'))) }
            }
        } catch { $notes.Add((T 'err.noresponse' 'endoflife.date')) }
    }

    $estado = 'Sin verificar'
    $dwDead = $dw -and $dw.Status -and $dw.Status -notmatch 'Active'
    if ($dwDead) {
        $recent = @($dw.Versions | Where-Object { $_.Date -and ($script:Today - $_.Date).TotalDays -lt 365 }).Count -gt 0
        $supported = $cyc -and -not (Test-EolPassed $cyc)
        if ($recent -or $supported) { $dwDead = $false; $notes.Add((T 'note.dwbutalive' $dw.Status)) }
    }
    if ($e.Abandonado) { $estado = 'Abandonado'; $notes.Insert(0, (Get-Loc $e.Abandonado)) }
    elseif ($dwDead) { $estado = 'Abandonado'; $notes.Insert(0, (T 'note.dwdead' $dw.Status)) }
    elseif ($e.SinSoporte) { $estado = 'Obsoleto'; $notes.Insert(0, (Get-Loc $e.SinSoporte)) }
    elseif ($e.Fuente.PorFecha -or ($e.Fuente.Tipo -eq 'static')) {
        if ($res -and $res.Date) {
            $Item.Disponible = ([datetime]$res.Date).ToString('yyyy-MM-dd')
            $Item.Instalada = ([datetime]$Item.Fecha).ToString('yyyy-MM-dd')
            $gap = (([datetime]$res.Date).Date - ([datetime]$Item.Fecha).Date).TotalDays
            if ($gap -le 1) { $estado = 'Actual' } elseif ($gap -le $script:Cfg.DiasRolling) { $estado = 'Previo' } else { $estado = 'Obsoleto' }
            $notes.Add((T 'note.bydate'))
        }
    } elseif ($latestVer -and $localVer) {
        if ((Compare-Ver $localVer $latestVer) -ge 0) { $estado = 'Actual' }
        elseif ($e.Rolling) {
            $age = if ($localDate) { ($script:Today - $localDate).TotalDays } else { 9999 }
            $estado = if ($age -le $script:Cfg.DiasRolling) { 'Previo' } else { 'Obsoleto' }
            $notes.Add((T 'note.rolling' ([int]$age)))
        } elseif ($cyc) {
            $estado = if (Test-EolPassed $cyc) { 'Obsoleto' } else { 'Previo' }
        } else {
            $lm = (Get-VerTokens $localVer)[0]; $rm = (Get-VerTokens $latestVer)[0]
            $fileAge = ($script:Today - ([datetime]$Item.Fecha).Date).TotalDays
            $maxAge = if ($script:Cfg.DiasPrevio) { [int]$script:Cfg.DiasPrevio } else { 730 }
            $estado = if ($lm -eq $rm -and $fileAge -le $maxAge) { 'Previo' } else { 'Obsoleto' }
            $notes.Add((T 'note.estimated'))
        }
    } elseif ($e.Rolling -and $localDate) {
        $age = ($script:Today - $localDate).TotalDays
        $estado = if ($age -le $script:Cfg.DiasRolling) { 'Previo' } else { 'Obsoleto' }
        $notes.Add((T 'note.byage' ([int]$age)))
    } elseif ($e.Comercial) {
        $notes.Add((T 'note.commercial'))
    }

    $stillSupported = $cyc -and -not (Test-EolPassed $cyc)
    if ($estado -notin 'Abandonado' -and $Item.FechaDisponible -and -not $e.Rolling -and -not $stillSupported) {
        $years = ($script:Today - [datetime]$Item.FechaDisponible).TotalDays / 365
        if ($years -gt $script:Cfg.AniosAbandono) {
            $estado = 'Abandonado'
            $notes.Insert(0, (T 'note.inactive' ([datetime]$Item.FechaDisponible).ToString('yyyy-MM')))
        }
    }

    if ($man) { Invoke-ManualCheck $Item $man $true $notes }
    if (-not $Item.Descargable -and $estado -in 'Previo', 'Obsoleto' -and $Item.Pagina) { $notes.Add((T 'note.manualdl')) }
    if ($Item.Url -and $Item.Url -match '\.(xz|zip|gz)$') { $notes.Add((T 'note.compressed')) }
    $Item.Estado = $estado
    $Item.Nota = ($notes | Select-Object -Unique) -join ' · '
    $Item
}

# ---------------------------------------------------------------- Ventoy
function Get-VentoyInfo {
    $local = Get-ChildItem -LiteralPath $script:Drive -Directory -Filter 'ventoy-*' -ErrorAction SilentlyContinue |
        ForEach-Object { $_.Name -replace '^ventoy-', '' } | Where-Object { $_ -match '^\d+(\.\d+)+$' } |
        Sort-Object { [version]$_ } -Descending | Select-Object -First 1
    $latest = $null
    try { $latest = ([string](Get-Web 'https://api.github.com/repos/ventoy/Ventoy/releases/latest' -Json).tag_name) -replace '^v', '' } catch { }
    @{ Local = $local; Latest = $latest }
}

# ---------------------------------------------------------------- acciones sobre archivos
function Get-ExpectedHash($Item) {
    if ($Item.Sha) { return @{ Hash = ([string]$Item.Sha).ToLower(); Algo = $(if ($Item.ShaAlgo) { $Item.ShaAlgo } else { 'SHA256' }) } }
    if ($Item.ShaUrl) {
        $txt = Get-Web $Item.ShaUrl -TtlHours 0
        $name = [IO.Path]::GetFileName(([Uri]$Item.Url).AbsolutePath)
        foreach ($line in ($txt -split "`n")) {
            $m = [regex]::Match($line, '^\s*([0-9a-fA-F]{64})\s+\*?\.?/?(\S+)\s*$')
            if ($m.Success -and $m.Groups[2].Value -eq $name) { return @{ Hash = $m.Groups[1].Value.ToLower(); Algo = 'SHA256' } }
        }
    }
    $null
}

# Borra un archivo. Por defecto según config (Papelera/Permanente); -Permanent fuerza el borrado definitivo.
function Remove-ToRecycle([string]$Path, [switch]$Permanent) {
    if ($Permanent -or $script:Cfg.Borrado -eq 'Permanente') { Remove-Item -LiteralPath $Path -Force; return (T 'file.deleted') }
    try {
        Add-Type -AssemblyName Microsoft.VisualBasic
        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($Path, 'OnlyErrorDialogs', 'SendToRecycleBin')
        T 'file.recycled'
    } catch {
        throw (T 'err.recycle' $_.Exception.Message)
    }
}

function Move-ToArchive([string]$Path) {
    $archRoot = Join-Path $script:Drive $script:Cfg.CarpetaArchivo
    if (-not (Test-Path $archRoot)) { New-Item -ItemType Directory $archRoot -Force | Out-Null }
    $ign = Join-Path $archRoot '.ventoyignore'
    if (-not (Test-Path $ign)) { [IO.File]::WriteAllText($ign, '') }
    $rel = $Path.Substring($script:Drive.Length)
    $relDir = Split-Path $rel -Parent
    if ($relDir -like 'ISOs*') { $relDir = $relDir.Substring([math]::Min(5, $relDir.Length)) }
    $dest = Join-Path $archRoot $relDir
    if (-not (Test-Path $dest)) { New-Item -ItemType Directory $dest -Force | Out-Null }
    $target = Join-Path $dest ([IO.Path]::GetFileName($Path))
    if (Test-Path $target) {
        $target = Join-Path $dest ('{0}_{1:yyyyMMdd-HHmm}{2}' -f [IO.Path]::GetFileNameWithoutExtension($Path), (Get-Date), [IO.Path]::GetExtension($Path))
    }
    Move-Item -LiteralPath $Path -Destination $target
    $target
}

# Cuenta referencias a un archivo en ventoy.json; si se da NewPath, las reemplaza (con respaldo).
function Update-VentoyJsonPath([string]$OldPath, [string]$NewPath) {
    $vj = Join-Path $script:Drive 'ventoy\ventoy.json'
    if (-not (Test-Path $vj)) { return 0 }
    $old = '/' + ($OldPath.Substring($script:Drive.Length) -replace '\\', '/')
    $new = if ($NewPath) { '/' + ($NewPath.Substring($script:Drive.Length) -replace '\\', '/') } else { $null }
    $txt = [IO.File]::ReadAllText($vj)
    $needle = '"' + $old + '"'
    $count = ([regex]::Matches($txt, [regex]::Escape($needle))).Count
    if ($count -eq 0 -or -not $new) { return $count }
    Copy-Item -LiteralPath $vj -Destination ('{0}.bak-{1:yyyyMMdd-HHmmss}' -f $vj, (Get-Date))
    $txt = $txt.Replace($needle, '"' + $new + '"')
    [IO.File]::WriteAllText($vj, $txt, (New-Object Text.UTF8Encoding $false))
    $count
}

# Quita una imagen sin descargar reemplazo. Modo: 'Archivar', 'Papelera' o 'Permanente'.
function Remove-IsoImage {
    param([string]$Path, [ValidateSet('Archivar', 'Papelera', 'Permanente')][string]$Modo)
    $refs = Update-VentoyJsonPath $Path $null
    $msg = switch ($Modo) {
        'Archivar' { T 'file.archived' ((Move-ToArchive $Path).Substring($script:Drive.Length)) }
        'Papelera' {
            Add-Type -AssemblyName Microsoft.VisualBasic
            try { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($Path, 'OnlyErrorDialogs', 'SendToRecycleBin') } catch { throw (T 'err.recycle' $_.Exception.Message) }
            T 'file.recycled'
        }
        'Permanente' { Remove-Item -LiteralPath $Path -Force; T 'file.deleted' }
    }
    if ($refs -gt 0) { $msg += ' · ' + (T 'file.refsleft' $refs) }
    $msg
}

function Find-SevenZip {
    foreach ($p in @("$env:ProgramFiles\7-Zip\7z.exe", "${env:ProgramFiles(x86)}\7-Zip\7z.exe")) { if ($p -and (Test-Path $p)) { return $p } }
    $c = Get-Command 7z.exe -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    $null
}

# Aplica la acción elegida una vez que la descarga (.part) está verificada.
function Complete-IsoUpdate {
    param([string]$OldPath, [string]$PartPath, [string]$FinalPath, [string]$Accion)
    $log = New-Object System.Collections.Generic.List[string]
    $sameName = ($OldPath -ieq $FinalPath)

    if ($PartPath -match '\.(xz|gz|zip)\.part$') {
        $arch = $PartPath -replace '\.part$', ''
        Move-Item -LiteralPath $PartPath -Destination $arch -Force
        $outDir = Split-Path $arch -Parent
        if ($arch -match '\.zip$') {
            Expand-Archive -LiteralPath $arch -DestinationPath $outDir -Force
            Remove-Item -LiteralPath $arch
            $log.Add((T 'upd.unzipped'))
            return @{ Final = $outDir; Log = $log }
        }
        $sz = Find-SevenZip
        if (-not $sz) { $log.Add((T 'upd.stillcompressed' $arch)); return @{ Final = $arch; Log = $log } }
        & $sz e -y "-o$outDir" $arch | Out-Null
        if ($LASTEXITCODE -ne 0) { throw (T 'err.7zip' $arch) }
        Remove-Item -LiteralPath $arch
        $PartPath = $null
        $log.Add((T 'upd.extracted'))
    }

    if (Test-Path -LiteralPath $OldPath) {
        switch ($Accion) {
            'Reemplazar' { $log.Add((T 'upd.old' (Remove-ToRecycle $OldPath))) }
            'Archivar anterior' { $t = Move-ToArchive $OldPath; $log.Add((T 'upd.oldarchived' $t.Substring($script:Drive.Length))) }
            default {
                if ($sameName -and $PartPath) {
                    $ren = Join-Path (Split-Path $OldPath -Parent) ('{0}_old-{1:yyyyMMdd}{2}' -f [IO.Path]::GetFileNameWithoutExtension($OldPath), (Get-Item -LiteralPath $OldPath).LastWriteTime, [IO.Path]::GetExtension($OldPath))
                    Move-Item -LiteralPath $OldPath -Destination $ren
                    $log.Add((T 'upd.oldrenamed' ([IO.Path]::GetFileName($ren))))
                } else { $log.Add((T 'upd.keptboth')) }
            }
        }
    }

    if ($PartPath) {
        if (Test-Path -LiteralPath $FinalPath) { throw (T 'err.exists' $FinalPath) }
        Move-Item -LiteralPath $PartPath -Destination $FinalPath
    }

    if ($Accion -ne 'Mantener ambas' -and -not $sameName) {
        $n = Update-VentoyJsonPath $OldPath $FinalPath
        if ($n -gt 0) { $log.Add((T 'upd.ventoyjson' $n)) }
    }
    # el enlace manual sigue al archivo nuevo
    try { Move-ManualLink ([IO.Path]::GetFileName($OldPath)) ([IO.Path]::GetFileName($FinalPath)) } catch { }
    @{ Final = $FinalPath; Log = $log }
}

# Trabajo de descarga (se ejecuta dentro de Start-Job). Emite objetos de progreso.
$script:DownloadJob = {
    param($AppRoot, $Drive, $Item, $PartPath)
    . (Join-Path $AppRoot 'lib\Core.ps1')
    Initialize-IsoUpdater -AppRoot $AppRoot -DriveRoot $Drive
    $total = [int64]0
    if ($Item.TamanoRemoto) { $total = [int64]$Item.TamanoRemoto }
    if ($total -le 0) { try { $h = Get-WebHead $Item.Url; $total = [int64]$h.Size } catch { } }
    [pscustomobject]@{ Tipo = 'total'; Total = $total }
    $cargs = @('-L', '--fail', '--silent', '--show-error', '--retry', '5', '--retry-delay', '5', '--ssl-revoke-best-effort', '-C', '-', '-o', "`"$PartPath`"", "`"$($Item.Url)`"")
    $p = Start-Process -FilePath 'curl.exe' -ArgumentList $cargs -PassThru -NoNewWindow -RedirectStandardError "$PartPath.log"
    $null = $p.Handle
    [pscustomobject]@{ Tipo = 'pid'; Pid = $p.Id }
    $p.WaitForExit()
    if ($p.ExitCode -ne 0) {
        $err = if (Test-Path "$PartPath.log") { (Get-Content "$PartPath.log" -Raw) } else { '' }
        [pscustomobject]@{ Tipo = 'error'; Mensaje = (T 'dl.curlerr' $p.ExitCode $err).Trim() }
        return
    }
    Remove-Item "$PartPath.log" -ErrorAction SilentlyContinue
    $exp = $null
    try { $exp = Get-ExpectedHash $Item } catch { }
    if ($exp) {
        [pscustomobject]@{ Tipo = 'fase'; Fase = (T 'dl.verifying' $exp.Algo) }
        $got = (Get-FileHash -LiteralPath $PartPath -Algorithm $exp.Algo).Hash.ToLower()
        if ($got -ne $exp.Hash) {
            Remove-Item -LiteralPath $PartPath -Force -ErrorAction SilentlyContinue
            [pscustomobject]@{ Tipo = 'error'; Mensaje = (T 'dl.badhash' $exp.Hash $got) }
            return
        }
        [pscustomobject]@{ Tipo = 'ok'; Verificado = (T 'dl.verified' $exp.Algo) }
    } else {
        [pscustomobject]@{ Tipo = 'ok'; Verificado = (T 'dl.nohash') }
    }
}
function Get-DownloadJobScript { $script:DownloadJob }

# Trabajo de verificación en línea (lote de ISOs).
$script:CheckJob = {
    param($AppRoot, $Drive, $Items, $WinCache, [bool]$NoCache)
    . (Join-Path $AppRoot 'lib\Core.ps1')
    Initialize-IsoUpdater -AppRoot $AppRoot -DriveRoot $Drive
    if ($NoCache) { $script:Cfg.CacheHoras = 0 }
    $wc = @{}
    if ($WinCache) { foreach ($k in $WinCache.Keys) { $wc[$k] = $WinCache[$k] } }
    foreach ($it in $Items) {
        try { Invoke-IsoCheck -Item $it -WinCache $wc | Out-Null }
        catch { $it.Estado = 'Error'; $it.Nota = $_.Exception.Message }
        $it
    }
}
function Get-CheckJobScript { $script:CheckJob }
