# =====================================================================
#  Ventoy ISO Updater - interfaz (WinForms)
# =====================================================================
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

$script:StateCodes = @('Actual', 'Previo', 'Obsoleto', 'Abandonado', 'Sin verificar', 'No identificado', 'Error', 'Verificando…', 'Actualizado')
$script:ActionCodes = @('Archivar anterior', 'Reemplazar', 'Mantener ambas')
$script:Colores = @{
    'Actual' = [Drawing.Color]::FromArgb(200, 230, 201); 'Previo' = [Drawing.Color]::FromArgb(255, 243, 196)
    'Obsoleto' = [Drawing.Color]::FromArgb(255, 205, 210); 'Abandonado' = [Drawing.Color]::FromArgb(215, 204, 200)
    'No identificado' = [Drawing.Color]::FromArgb(236, 239, 241); 'Sin verificar' = [Drawing.Color]::FromArgb(227, 242, 253)
    'Error' = [Drawing.Color]::FromArgb(255, 171, 145); 'Verificando…' = [Drawing.Color]::FromArgb(245, 245, 245)
    'Actualizado' = [Drawing.Color]::FromArgb(165, 214, 167)
}
$script:ResultFields = 'Estado', 'Instalada', 'Disponible', 'FechaDisponible', 'Soporte', 'Nota', 'Url', 'GuardarComo', 'TamanoRemoto', 'Sha', 'ShaAlgo', 'ShaUrl', 'Pagina', 'DwUrl', 'Descargable', 'WinInfo', 'Distro', 'Manual'

function Get-ActionLabel([string]$Code) { T "act.$Code" }
function Get-ActionCode([string]$Label) { foreach ($c in $script:ActionCodes) { if ((T "act.$c") -eq $Label) { return $c } }; $script:ActionCodes[0] }
function Get-ChannelCode([string]$Label) { foreach ($c in 'ultima', 'lts', 'ltsc') { if ((T "ch.$c") -eq $Label) { return $c } }; $null }

function Write-UiLog([string]$Msg) {
    $line = '{0:HH:mm:ss}  {1}' -f (Get-Date), $Msg
    $script:LogBox.AppendText($line + [Environment]::NewLine)
    try { Add-Content -LiteralPath (Join-Path $script:App 'registro.log') -Value ('{0:yyyy-MM-dd} {1}' -f (Get-Date), $line) -Encoding UTF8 } catch { }
}

function Show-Msg([string]$Text, [string]$Title = 'Ventoy ISO Updater', [string]$Buttons = 'OK', [string]$Icon = 'Information') {
    [Windows.Forms.MessageBox]::Show($Text, $Title, $Buttons, $Icon)
}

function Set-GridRow($Row, $It) {
    $Row.Tag = $It
    $Row.Cells['Estado'].Value = Format-State $It.Estado
    $Row.Cells['Carpeta'].Value = $It.Carpeta
    $Row.Cells['Archivo'].Value = $(if ($It.Manual) { "[URL] $($It.Nombre)" } else { $It.Nombre })
    $Row.Cells['Integridad'].Value = Format-Integrity $It.Integridad
    $Row.Cells['Tamano'].Value = (Format-Size $It.Tamano)
    $Row.Cells['Distro'].Value = $It.Distro
    $Row.Cells['Instalada'].Value = $It.Instalada
    $Row.Cells['Disponible'].Value = $It.Disponible
    $Row.Cells['Soporte'].Value = $It.Soporte
    $Row.Cells['Nota'].Value = $It.Nota
    $cc = $Row.Cells['Canal']
    $cc.Items.Clear()
    foreach ($c in @($It.Canales)) { [void]$cc.Items.Add((T "ch.$c")) }
    $cc.Value = T "ch.$([string]$It.Canal)"
    $cc.ReadOnly = (@($It.Canales).Count -lt 2)
    $color = $script:Colores[$It.Estado]
    if (-not $color) { $color = [Drawing.Color]::White }
    $Row.Cells['Estado'].Style.BackColor = $color
    $ok = ($It.Integridad -eq 'OK')
    $Row.Cells['Integridad'].Style.ForeColor = if ($ok) { [Drawing.Color]::DarkGreen } else { [Drawing.Color]::DarkRed }
    $Row.Cells['Archivo'].Style.ForeColor = if ($ok) { [Drawing.Color]::Black } else { [Drawing.Color]::DarkRed }
    $Row.Cells['Disponible'].Style.Font = if ($It.Descargable) { $script:BoldFont } else { $null }
}

function Update-Summary {
    $g = $script:Items | Group-Object Estado | Sort-Object Name | ForEach-Object { "$(Format-State $_.Name): $($_.Count)" }
    $bad = @($script:Items | Where-Object { $_.Integridad -ne 'OK' }).Count
    $txt = (T 'gui.images' $script:Items.Count) + ' · ' + ($g -join ' · ')
    if ($bad) { $txt += ' · ' + (T 'gui.damaged' $bad) }
    if ($script:VentoyInfo -and $script:VentoyInfo.Latest) {
        $txt += ' · ' + (T 'gui.ventoylatest' $script:VentoyInfo.Latest)
        if ($script:VentoyInfo.Local -and (Compare-Ver $script:VentoyInfo.Local $script:VentoyInfo.Latest) -lt 0) { $txt += ' ' + (T 'gui.ventoyold' $script:VentoyInfo.Local) }
    }
    $script:SummaryLabel.Text = $txt
}

function Apply-Filter {
    $f = $script:FilterCodes[$script:FilterBox.SelectedIndex]
    $script:Grid.CurrentCell = $null
    foreach ($r in $script:Grid.Rows) {
        $it = $r.Tag
        $show = switch ($f) {
            'all' { $true }
            'attention' { $it.Estado -in 'Previo', 'Obsoleto', 'Abandonado', 'Error' -or $it.Integridad -ne 'OK' }
            'damaged' { $it.Integridad -ne 'OK' }
            'manual' { [bool]$it.Manual }
            default { $it.Estado -eq $f }
        }
        $r.Visible = [bool]$show
    }
}

function Test-Busy {
    if ($script:CheckJobs.Count -or $script:Active.Count) { [void](Show-Msg (T 'gui.busy')); return $true }
    $false
}

function Add-GridItem($It) {
    $i = $script:Grid.Rows.Add()
    $row = $script:Grid.Rows[$i]
    $code = if ($script:State.Accion[$It.Rel]) { $script:State.Accion[$It.Rel] } else { (Get-IsoConfig).AccionPorDefecto }
    $row.Cells['Accion'].Value = Get-ActionLabel $code
    Set-GridRow $row $It
    $row
}

function Invoke-Scan {
    if (Test-Busy) { return }
    $script:Form.Cursor = 'WaitCursor'
    try {
        $script:Grid.Rows.Clear(); $script:Items.Clear()
        Write-UiLog (T 'log.scanning' (Get-IsoDrive))
        foreach ($it in @(Get-IsoInventory)) {
            if ($script:State.Canal[$it.Rel] -and @($it.Canales) -contains $script:State.Canal[$it.Rel]) { $it.Canal = $script:State.Canal[$it.Rel] }
            [void]$script:Items.Add($it)
            [void](Add-GridItem $it)
        }
        Write-UiLog (T 'log.found' $script:Items.Count)
        Update-Summary; Apply-Filter
    } finally { $script:Form.Cursor = 'Default' }
}

function Start-CheckJobs($Items, [bool]$NoCache) {
    $Items = @($Items)
    if (-not $Items.Count) { return }
    $n = [math]::Max(1, [int](Get-IsoConfig).VerificacionesParalelas)
    $groups = @($Items | Group-Object { if ($_.EntryId) { $_.EntryId } else { $_.Rel } })
    $batches = @(for ($k = 0; $k -lt $n; $k++) { , (New-Object System.Collections.ArrayList) })
    $k = 0
    foreach ($g in ($groups | Sort-Object Count -Descending)) { foreach ($x in $g.Group) { [void]$batches[$k % $n].Add($x) }; $k++ }
    foreach ($it in $Items) {
        $it.Estado = 'Verificando…'
        $row = Get-RowFor $it
        if ($row) { Set-GridRow $row $it }
    }
    if ($NoCache) { Get-ChildItem (Join-Path $script:App 'cache') -File -ErrorAction SilentlyContinue | Remove-Item -ErrorAction SilentlyContinue }
    foreach ($b in $batches) {
        if (-not $b.Count) { continue }
        $j = Start-Job -ScriptBlock (Get-CheckJobScript) -ArgumentList $script:App, (Get-IsoDrive), @($b), $script:State.Windows, $NoCache
        [void]$script:CheckJobs.Add($j)
    }
    $script:CheckTotal += $Items.Count
    $script:Progress.Maximum = [math]::Max(1, $script:CheckTotal)
    $script:Progress.Visible = $true
    $script:StatusLabel.Text = T 'gui.checking' $Items.Count
}

function Receive-CheckResult($R) {
    $it = $script:Items | Where-Object { $_.Rel -eq $R.Rel } | Select-Object -First 1
    if (-not $it) { return }
    foreach ($f in $script:ResultFields) { $it.$f = $R.$f }
    if ($R.WinInfo -and $R.WinInfo.Key -and [int]$R.WinInfo.Build -gt 0) {
        $h = @{ Build = [int]$R.WinInfo.Build; Ediciones = [string]$R.WinInfo.Ediciones; Idioma = [string]$R.WinInfo.Idioma }
        $script:State.Windows[$R.WinInfo.Key] = $h; $script:StateDirty = $true
    }
    $row = Get-RowFor $it
    if ($row) { Set-GridRow $row $it }
    $script:CheckDone++
    $script:Progress.Value = [math]::Min($script:Progress.Maximum, $script:CheckDone)
}

function Start-Recheck($Items, [bool]$NoCache) {
    if (-not $script:CheckJobs.Count) { $script:CheckTotal = 0; $script:CheckDone = 0 }
    Start-CheckJobs $Items $NoCache
}

function Get-CheckedItems { @($script:Grid.Rows | Where-Object { $_.Cells['Sel'].Value -eq $true } | ForEach-Object { $_.Tag }) }
function Get-TargetItems { $c = Get-CheckedItems; if ($c.Count) { $c } else { @(Get-CurrentItem | Where-Object { $_ }) } }
function Get-CurrentItem { if ($script:Grid.CurrentRow) { $script:Grid.CurrentRow.Tag } else { $null } }
function Get-RowFor($It) { $script:Grid.Rows | Where-Object { $_.Tag -eq $It } | Select-Object -First 1 }
function Remove-GridItem($It) { $r = Get-RowFor $It; if ($r) { $script:Grid.Rows.Remove($r) }; [void]$script:Items.Remove($It) }

# ---------------------------------------------------------------- quitar sin descargar
function Show-RemoveDialog($Items) {
    $f = New-Object Windows.Forms.Form
    $f.Text = T 'rm.title'; $f.StartPosition = 'CenterParent'; $f.Size = New-Object Drawing.Size(640, 460)
    $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false; $f.Font = $script:Form.Font
    $total = [int64](($Items | Measure-Object Tamano -Sum).Sum)
    $lbl = New-Object Windows.Forms.Label
    $lbl.Text = T 'rm.intro' $Items.Count (Format-Size $total); $lbl.SetBounds(12, 10, 600, 20)
    $lst = New-Object Windows.Forms.ListBox
    $lst.SetBounds(12, 34, 600, 190)
    foreach ($it in $Items) { [void]$lst.Items.Add("$($it.Rel)   ($(Format-Size $it.Tamano) · $(Format-State $it.Estado))") }
    $r1 = New-Object Windows.Forms.RadioButton; $r1.Text = T 'rm.archive'; $r1.SetBounds(12, 234, 600, 22); $r1.Checked = $true
    $r2 = New-Object Windows.Forms.RadioButton; $r2.Text = T 'rm.recycle'; $r2.SetBounds(12, 260, 600, 22)
    $r3 = New-Object Windows.Forms.RadioButton; $r3.Text = T 'rm.permanent'; $r3.SetBounds(12, 286, 600, 22); $r3.ForeColor = [Drawing.Color]::DarkRed
    $hint = New-Object Windows.Forms.Label; $hint.SetBounds(30, 312, 580, 56); $hint.ForeColor = [Drawing.Color]::DimGray
    $setHint = { $hint.Text = if ($r1.Checked) { T 'rm.hint.archive' (Get-IsoConfig).CarpetaArchivo } elseif ($r2.Checked) { T 'rm.hint.recycle' } else { T 'rm.hint.permanent' } }
    $r1.Add_CheckedChanged($setHint); $r2.Add_CheckedChanged($setHint); $r3.Add_CheckedChanged($setHint); & $setHint
    $ok = New-Object Windows.Forms.Button; $ok.Text = T 'rm.ok'; $ok.SetBounds(400, 378, 110, 30); $ok.DialogResult = 'OK'
    $cancel = New-Object Windows.Forms.Button; $cancel.Text = T 'gui.cancel'; $cancel.SetBounds(516, 378, 96, 30); $cancel.DialogResult = 'Cancel'
    $f.AcceptButton = $ok; $f.CancelButton = $cancel
    $f.Controls.AddRange(@($lbl, $lst, $r1, $r2, $r3, $hint, $ok, $cancel))
    if ($f.ShowDialog($script:Form) -ne 'OK') { return $null }
    $mode = if ($r1.Checked) { 'Archivar' } elseif ($r2.Checked) { 'Papelera' } else { 'Permanente' }
    if ($mode -eq 'Permanente') {
        if ((Show-Msg (T 'rm.confirmperm' $Items.Count (Format-Size $total)) (T 'rm.title') 'YesNo' 'Warning') -ne 'Yes') { return $null }
    }
    $mode
}

function Invoke-RemoveItems($Items) {
    $Items = @($Items | Where-Object { $_ })
    if (-not $Items.Count) { [void](Show-Msg (T 'gui.selectfirst')); return }
    if (@($Items | Where-Object { $it = $_; $script:Active | Where-Object { $_.Item -eq $it } }).Count) { [void](Show-Msg (T 'rm.downloading')); return }
    $mode = Show-RemoveDialog $Items
    if (-not $mode) { return }
    foreach ($it in $Items) {
        try {
            $m = Remove-IsoImage -Path $it.Path -Modo $mode
            Write-UiLog "$($it.Nombre): $m"
            Remove-GridItem $it
        } catch { Write-UiLog (T 'log.error' $it.Nombre $_.Exception.Message) }
    }
    Update-Summary
}

# ---------------------------------------------------------------- enlace manual
function Show-ManualLinkDialog($It) {
    if (-not $It) { [void](Show-Msg (T 'gui.selectrow')); return }
    $cur = Get-ManualLink $It.Nombre
    if (-not $cur) { $cur = @{} }
    $f = New-Object Windows.Forms.Form
    $f.Text = T 'ml.title' $It.Nombre; $f.StartPosition = 'CenterParent'; $f.Size = New-Object Drawing.Size(700, 430)
    $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false; $f.Font = $script:Form.Font
    $intro = New-Object Windows.Forms.Label; $intro.SetBounds(12, 10, 660, 36)
    $intro.Text = if ($It.EntryId) { T 'ml.intro.known' $It.Distro } else { T 'ml.intro.unknown' }
    $f.Controls.Add($intro)
    $fields = [ordered]@{ Url = 'ml.url'; Distro = 'ml.distro'; Version = 'ml.version'; VersionInstalada = 'ml.installed'; Sha256 = 'ml.sha'; Pagina = 'ml.page'; GuardarComo = 'ml.saveas' }
    $boxes = @{}
    $y = 52
    foreach ($k in $fields.Keys) {
        $l = New-Object Windows.Forms.Label; $l.Text = T $fields[$k]; $l.SetBounds(12, $y + 3, 170, 20)
        $tb = New-Object Windows.Forms.TextBox; $tb.SetBounds(186, $y, 486, 22); $tb.Text = [string]$cur[$k]
        if ($k -eq 'Distro' -and -not $cur[$k] -and $It.Distro) { $tb.Text = $It.Distro }
        if ($k -eq 'VersionInstalada' -and -not $cur[$k] -and $It.EntryId) { $tb.Enabled = $false; $tb.Text = $It.Instalada }
        $f.Controls.AddRange(@($l, $tb)); $boxes[$k] = $tb
        $y += 30
    }
    $res = New-Object Windows.Forms.Label; $res.SetBounds(12, $y + 4, 660, 40); $res.ForeColor = [Drawing.Color]::DimGray
    $res.Text = T 'ml.hint'
    $f.Controls.Add($res)
    $by = $y + 50
    $test = New-Object Windows.Forms.Button; $test.Text = T 'ml.test'; $test.SetBounds(12, $by, 130, 30)
    $test.Add_Click({
            $u = $boxes['Url'].Text.Trim()
            if (-not $u) { $res.Text = T 'ml.nourl'; $res.ForeColor = [Drawing.Color]::DarkRed; return }
            $f.Cursor = 'WaitCursor'
            try {
                $h = Get-WebHead $u
                $isHtml = ($h.Type -match 'text/html')
                $res.ForeColor = if ($isHtml) { [Drawing.Color]::DarkOrange } else { [Drawing.Color]::DarkGreen }
                $d = if ($h.Date) { ([datetime]$h.Date).ToString('yyyy-MM-dd') } else { '?' }
                $sz = if ($h.Size -gt 0) { Format-Size $h.Size } else { '?' }
                $res.Text = (T 'ml.testok' $h.FileName $sz $d $h.Type) + $(if ($isHtml) { "`n" + (T 'man.ishtml') } else { '' })
                if (-not $boxes['GuardarComo'].Text -and $h.FileName -match '\.(iso|img)$') { $boxes['GuardarComo'].Text = $h.FileName }
            } catch { $res.ForeColor = [Drawing.Color]::DarkRed; $res.Text = T 'man.unreachable' $_.Exception.Message }
            finally { $f.Cursor = 'Default' }
        })
    $save = New-Object Windows.Forms.Button; $save.Text = T 'gui.save'; $save.SetBounds(372, $by, 96, 30); $save.DialogResult = 'OK'
    $del = New-Object Windows.Forms.Button; $del.Text = T 'ml.remove'; $del.SetBounds(474, $by, 96, 30); $del.DialogResult = 'Abort'; $del.Enabled = [bool]$cur.Url
    $cancel = New-Object Windows.Forms.Button; $cancel.Text = T 'gui.cancel'; $cancel.SetBounds(576, $by, 96, 30); $cancel.DialogResult = 'Cancel'
    $f.Controls.AddRange(@($test, $save, $del, $cancel)); $f.CancelButton = $cancel
    $f.Height = $by + 80
    $r = $f.ShowDialog($script:Form)
    if ($r -eq 'OK') {
        $e = @{}; foreach ($k in $fields.Keys) { if ($boxes[$k].Enabled -and $boxes[$k].Text.Trim()) { $e[$k] = $boxes[$k].Text.Trim() } }
        if (-not $e.Url) { [void](Show-Msg (T 'ml.nourl')); return }
        if ($e.Url -notmatch '^https?://') { [void](Show-Msg (T 'ml.badurl')); return }
        if ($e.Sha256 -and $e.Sha256 -notmatch '^[0-9a-fA-F]{64}$') { [void](Show-Msg (T 'ml.badsha')); return }
        Set-ManualLink $It.Nombre $e
        Write-UiLog (T 'log.linksaved' $It.Nombre $e.Url)
    } elseif ($r -eq 'Abort') {
        Set-ManualLink $It.Nombre $null
        Write-UiLog (T 'log.linkremoved' $It.Nombre)
    } else { return }
    # refrescar la fila y verificar de nuevo
    $fresh = New-IsoItem (Get-Item -LiteralPath $It.Path) (Read-ManualLinks)
    $fresh.Canal = $It.Canal
    $idx = $script:Items.IndexOf($It); if ($idx -ge 0) { $script:Items[$idx] = $fresh }
    $row = Get-RowFor $It; if ($row) { Set-GridRow $row $fresh }
    Start-Recheck @($fresh) $true
}

# ---------------------------------------------------------------- descargas
function Start-Downloads {
    $sel = @(Get-TargetItems)
    if (-not $sel.Count) { [void](Show-Msg (T 'gui.selectfirst')); return }
    $ok = @($sel | Where-Object { $_.Descargable -and $_.Url })
    $manual = @($sel | Where-Object { -not ($_.Descargable -and $_.Url) })
    $lines = New-Object System.Collections.Generic.List[string]
    $total = [int64]0
    foreach ($it in $ok) {
        $acc = Get-ActionCode ([string](Get-RowFor $it).Cells['Accion'].Value)
        $sz = '?'
        if ($it.TamanoRemoto) { $sz = Format-Size $it.TamanoRemoto; $total += [int64]$it.TamanoRemoto }
        $lines.Add("• $($it.Nombre)  →  $($it.GuardarComo)  ($sz)  [$(Get-ActionLabel $acc)]")
    }
    $msg = ''
    if ($ok.Count) {
        $free = (Get-PSDrive ((Get-IsoDrive).Substring(0, 1))).Free
        $msg = (T 'dl.confirm' $ok.Count) + "`n`n" + ($lines -join "`n") + "`n`n" + (T 'dl.totals' (Format-Size $total) (Format-Size $free))
        if ($total -gt $free) { $msg += "`n`n" + (T 'dl.nospace') }
        if (@($ok | Where-Object { (Get-ActionCode ([string](Get-RowFor $_).Cells['Accion'].Value)) -eq 'Reemplazar' }).Count) {
            $msg += "`n`n" + $(if ((Get-IsoConfig).Borrado -eq 'Permanente') { T 'dl.replaceperm' } else { T 'dl.replacerecycle' })
        }
    }
    if ($manual.Count) { $msg += "`n`n" + (T 'dl.manualpages' $manual.Count) }
    if ((Show-Msg ($msg.Trim() + "`n`n" + (T 'gui.continue')) (T 'dl.title') 'YesNo' 'Question') -ne 'Yes') { return }

    foreach ($it in $ok) {
        if ($script:Active | Where-Object { $_.Item -eq $it }) { continue }
        $row = Get-RowFor $it
        $final = Join-Path (Split-Path $it.Path -Parent) $it.GuardarComo
        $d = [pscustomobject]@{
            Item = $it; Accion = (Get-ActionCode ([string]$row.Cells['Accion'].Value)); Final = $final; Part = "$final.part"
            Job = $null; Pid = $null; Total = [int64]$it.TamanoRemoto; Fase = 'queued'; Error = $null; Ok = $null
            LastSize = [int64]0; LastTime = Get-Date; Speed = 0
        }
        $row.Cells['Progreso'].Value = T 'dl.queued'
        [void]$script:Active.Add($d)
        Write-UiLog (T 'log.queued' $it.GuardarComo (Get-ActionLabel $d.Accion))
    }
    foreach ($it in $manual) {
        if ($it.Pagina) { Start-Process $it.Pagina; Write-UiLog (T 'log.pageopened' $it.Distro $it.Pagina) }
        else { Write-UiLog (T 'log.nolink' $it.Nombre) }
    }
    Start-QueuedDownloads
}

function Start-QueuedDownloads {
    $max = [math]::Max(1, [int]$script:MaxDl)
    $running = @($script:Active | Where-Object { $_.Job }).Count
    foreach ($d in @($script:Active | Where-Object { -not $_.Job })) {
        if ($running -ge $max) { break }
        $d.Job = Start-Job -ScriptBlock (Get-DownloadJobScript) -ArgumentList $script:App, (Get-IsoDrive), $d.Item, $d.Part
        $d.Fase = 'downloading'
        $running++
        Write-UiLog (T 'log.downloading' $d.Item.Url)
    }
}

function Update-Downloads {
    foreach ($d in @($script:Active | Where-Object { $_.Job })) {
        foreach ($o in @(Receive-Job $d.Job -ErrorAction SilentlyContinue)) {
            switch ($o.Tipo) {
                'total' { if ([int64]$o.Total -gt 0) { $d.Total = [int64]$o.Total } }
                'pid' { $d.Pid = $o.Pid }
                'fase' { $d.Fase = $o.Fase }
                'error' { $d.Error = $o.Mensaje }
                'ok' { $d.Ok = $o.Verificado }
            }
        }
        $row = Get-RowFor $d.Item
        $size = if (Test-Path -LiteralPath $d.Part) { (Get-Item -LiteralPath $d.Part).Length } else { 0 }
        $now = Get-Date
        $dt = ($now - $d.LastTime).TotalSeconds
        if ($dt -ge 1) { $d.Speed = ($size - $d.LastSize) / $dt; $d.LastSize = $size; $d.LastTime = $now }
        if ($d.Fase -eq 'downloading') {
            $txt = if ($d.Total -gt 0) { T 'dl.progress' ('{0:N0}' -f (100 * $size / $d.Total)) (Format-Size $size) (Format-Size $d.Total) } else { Format-Size $size }
            if ($d.Speed -gt 0) { $txt += ' · {0}/s' -f (Format-Size $d.Speed) }
            if ($row) { $row.Cells['Progreso'].Value = $txt }
        } elseif ($row) { $row.Cells['Progreso'].Value = $d.Fase }

        if ($d.Job.State -in 'Completed', 'Failed', 'Stopped') {
            foreach ($o in @(Receive-Job $d.Job -ErrorAction SilentlyContinue)) { if ($o.Tipo -eq 'error') { $d.Error = $o.Mensaje } elseif ($o.Tipo -eq 'ok') { $d.Ok = $o.Verificado } }
            if ($d.Job.State -eq 'Failed' -and -not $d.Error) { $d.Error = [string]$d.Job.ChildJobs[0].JobStateInfo.Reason.Message }
            Remove-Job $d.Job -Force
            [void]$script:Active.Remove($d)
            if ($d.Ok -and -not $d.Error) { Complete-Download $d $row }
            else {
                if (-not $d.Error) { $d.Error = T 'dl.cancelled' }
                if ($row) { $row.Cells['Progreso'].Value = T 'st.Error'; $row.Cells['Progreso'].Style.ForeColor = [Drawing.Color]::DarkRed }
                Write-UiLog (T 'log.error' $d.Item.GuardarComo $d.Error)
            }
            Start-QueuedDownloads
        }
    }
}

function Complete-Download($D, $Row) {
    $it = $D.Item
    try {
        $r = Complete-IsoUpdate -OldPath $it.Path -PartPath $D.Part -FinalPath $D.Final -Accion $D.Accion
        Write-UiLog (T 'log.done' ([IO.Path]::GetFileName($r.Final)) $D.Ok ($r.Log -join '; '))
        if (Test-Path -LiteralPath $r.Final -PathType Leaf) {
            $newIt = New-IsoItem (Get-Item -LiteralPath $r.Final) (Read-ManualLinks)
            $newIt.Canal = $it.Canal
            $newIt.Instalada = $(if ($it.Disponible) { $it.Disponible } else { $newIt.Instalada })
            $newIt.Estado = 'Actualizado'
            $newIt.Nota = (T 'dl.donenote' $D.Ok) + ' ' + ($r.Log -join '; ')
            if ($D.Accion -eq 'Mantener ambas') {
                [void]$script:Items.Add($newIt)
                $nr = Add-GridItem $newIt; $nr.Cells['Progreso'].Value = T 'dl.completed'
                if ($Row) { $Row.Cells['Progreso'].Value = T 'dl.kept'; $Row.Cells['Sel'].Value = $false }
            } else {
                $idx = $script:Items.IndexOf($it); if ($idx -ge 0) { $script:Items[$idx] = $newIt }
                if ($Row) { Set-GridRow $Row $newIt; $Row.Cells['Progreso'].Value = T 'dl.completed'; $Row.Cells['Sel'].Value = $false }
            }
        } elseif ($Row) { $Row.Cells['Progreso'].Value = T 'dl.completed'; $Row.Cells['Nota'].Value = ($r.Log -join '; ') }
        Update-Summary
    } catch {
        Write-UiLog (T 'log.error' $D.Final $_.Exception.Message)
        if ($Row) { $Row.Cells['Progreso'].Value = T 'dl.placefail' }
    }
}

function Stop-Download($It) {
    $d = $script:Active | Where-Object { $_.Item -eq $It } | Select-Object -First 1
    if (-not $d) { return }
    if ($d.Pid) { Stop-Process -Id $d.Pid -Force -ErrorAction SilentlyContinue }
    if ($d.Job) { Stop-Job $d.Job -ErrorAction SilentlyContinue }
    else { [void]$script:Active.Remove($d); $r = Get-RowFor $It; if ($r) { $r.Cells['Progreso'].Value = T 'dl.cancelled' } }
    Write-UiLog (T 'log.cancelled' $It.GuardarComo)
}

# ---------------------------------------------------------------- idioma
function Restart-App {
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-WindowStyle', 'Hidden', '-File', "`"$(Join-Path $script:App 'ISOUpdater.ps1')`"", '-Unidad', "`"$((Get-IsoDrive).TrimEnd('\'))`"")
    Start-Process powershell.exe -ArgumentList $argList
    $script:Restarting = $true
    $script:Form.Close()
}

function New-Button([string]$Text, [scriptblock]$OnClick, [string]$Tip) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $Text; $b.AutoSize = $true; $b.Padding = '6,2,6,2'; $b.Margin = '3,3,3,3'
    $b.Add_Click($OnClick)
    if ($Tip) { $script:Tips.SetToolTip($b, $Tip) }
    $b
}

function Show-IsoUpdaterGui {
    [Windows.Forms.Application]::EnableVisualStyles()
    $script:State = Read-IsoState
    $script:StateDirty = $false
    $script:Items = New-Object System.Collections.ArrayList
    $script:CheckJobs = New-Object System.Collections.ArrayList
    $script:Active = New-Object System.Collections.ArrayList
    $script:CheckTotal = 0; $script:CheckDone = 0
    $script:MaxDl = if ($script:State.Descargas) { [int]$script:State.Descargas } else { [math]::Max(1, [int](Get-IsoConfig).DescargasSimultaneas) }
    $script:VentoyInfo = $null; $script:VentoyJob = $null
    $script:Tips = New-Object Windows.Forms.ToolTip

    $form = New-Object Windows.Forms.Form
    $form.Text = "Ventoy ISO Updater — $(Get-IsoDrive)"
    $form.Size = New-Object Drawing.Size(1500, 850)
    $form.StartPosition = 'CenterScreen'
    $form.Font = New-Object Drawing.Font('Segoe UI', 9)
    $form.AutoScaleMode = 'Dpi'
    $script:Form = $form
    $script:BoldFont = New-Object Drawing.Font('Segoe UI', 9, [Drawing.FontStyle]::Bold)

    # ---- barra superior
    $bar = New-Object Windows.Forms.FlowLayoutPanel
    $bar.Dock = 'Top'; $bar.AutoSize = $true; $bar.WrapContents = $true; $bar.Padding = '4,4,4,0'
    $bar.Controls.Add((New-Button (T 'btn.scan') { Invoke-Scan } (T 'tip.scan')))
    $bar.Controls.Add((New-Button (T 'btn.check') {
                if ($script:CheckJobs.Count) { return }
                $script:CheckTotal = 0; $script:CheckDone = 0
                $sel = Get-CheckedItems
                $target = if ($sel.Count) { $sel } else { @($script:Items) }
                Write-UiLog (T 'log.checking' $target.Count)
                Start-CheckJobs $target $script:NoCacheBox.Checked
                if (-not $script:VentoyJob) {
                    $script:VentoyJob = Start-Job -ScriptBlock { param($a, $d) . (Join-Path $a 'lib\Core.ps1'); Initialize-IsoUpdater -AppRoot $a -DriveRoot $d; Get-VentoyInfo } -ArgumentList $script:App, (Get-IsoDrive)
                }
            } (T 'tip.check')))
    $bar.Controls.Add((New-Button (T 'btn.markold') {
                foreach ($r in $script:Grid.Rows) { $it = $r.Tag; $r.Cells['Sel'].Value = [bool]($r.Visible -and $it.Descargable -and ($it.Estado -in 'Previo', 'Obsoleto' -or $it.Integridad -ne 'OK')) }
            } (T 'tip.markold')))
    $bar.Controls.Add((New-Button (T 'btn.download') { Start-Downloads } (T 'tip.download')))
    $bar.Controls.Add((New-Button (T 'btn.remove') { Invoke-RemoveItems (Get-TargetItems) } (T 'tip.remove')))
    $bar.Controls.Add((New-Button (T 'btn.link') { Show-ManualLinkDialog (Get-CurrentItem) } (T 'tip.link')))
    $bar.Controls.Add((New-Button (T 'btn.page') { $it = Get-CurrentItem; if ($it -and $it.Pagina) { Start-Process $it.Pagina } }))
    $bar.Controls.Add((New-Button 'DistroWatch' { $it = Get-CurrentItem; if ($it -and $it.DwUrl) { Start-Process $it.DwUrl } }))
    $bar.Controls.Add((New-Button (T 'btn.report') {
                $r = Export-IsoReport @($script:Items) (Join-Path $script:App 'reportes'); Write-UiLog (T 'log.report' $r.Html); Start-Process $r.Html
            }))
    $lbl = New-Object Windows.Forms.Label; $lbl.Text = '  ' + (T 'gui.show'); $lbl.AutoSize = $true; $lbl.Margin = '3,9,0,0'
    $bar.Controls.Add($lbl)
    $fb = New-Object Windows.Forms.ComboBox
    $fb.DropDownStyle = 'DropDownList'; $fb.Width = 165; $fb.Margin = '3,6,3,3'
    $script:FilterCodes = @('all', 'attention', 'Actual', 'Previo', 'Obsoleto', 'Abandonado', 'damaged', 'manual', 'Sin verificar', 'No identificado')
    foreach ($c in $script:FilterCodes) { [void]$fb.Items.Add($(if ($c -in $script:StateCodes) { Format-State $c } else { T "flt.$c" })) }
    $fb.SelectedIndex = 0
    $fb.Add_SelectedIndexChanged({ Apply-Filter })
    $script:FilterBox = $fb
    $bar.Controls.Add($fb)
    $nc = New-Object Windows.Forms.CheckBox; $nc.Text = T 'gui.nocache'; $nc.AutoSize = $true; $nc.Margin = '10,8,3,3'
    $script:NoCacheBox = $nc
    $bar.Controls.Add($nc)
    # descargas simultáneas (se aplica en caliente)
    $dl = New-Object Windows.Forms.Label; $dl.Text = '  ' + (T 'gui.simul'); $dl.AutoSize = $true; $dl.Margin = '3,9,0,0'
    $bar.Controls.Add($dl)
    $nd = New-Object Windows.Forms.NumericUpDown; $nd.Minimum = 1; $nd.Maximum = 10; $nd.Width = 48; $nd.Margin = '3,6,3,3'
    $nd.Value = [math]::Min(10, [math]::Max(1, $script:MaxDl))
    $script:Tips.SetToolTip($nd, (T 'tip.simul'))
    $nd.Add_ValueChanged({
            $script:MaxDl = [int]$script:SimulBox.Value
            $script:State.Descargas = $script:MaxDl; Save-IsoState $script:State
            Write-UiLog (T 'log.simul' $script:MaxDl)
            if ($script:Active.Count) { Start-QueuedDownloads }
        })
    $script:SimulBox = $nd
    $bar.Controls.Add($nd)
    # selector de idioma
    $ll = New-Object Windows.Forms.Label; $ll.Text = '  ' + (T 'gui.language'); $ll.AutoSize = $true; $ll.Margin = '3,9,0,0'
    $bar.Controls.Add($ll)
    $lb = New-Object Windows.Forms.ComboBox; $lb.DropDownStyle = 'DropDownList'; $lb.Width = 150; $lb.Margin = '3,6,3,3'
    $langs = Get-IsoLanguages
    $script:LangCodes = @('auto') + @($langs.Keys)
    [void]$lb.Items.Add((T 'gui.langauto' $langs[(Get-IsoLanguage)]))
    foreach ($k in $langs.Keys) { [void]$lb.Items.Add($langs[$k]) }
    $sel = [array]::IndexOf($script:LangCodes, [string]$script:State.Idioma); if ($sel -lt 0) { $sel = 0 }
    $lb.SelectedIndex = $sel
    $lb.Add_SelectedIndexChanged({
            $code = $script:LangCodes[$script:LangBox.SelectedIndex]
            if ($code -eq [string]$script:State.Idioma) { return }
            $script:State.Idioma = $code; Save-IsoState $script:State
            if ($script:Active.Count -or $script:CheckJobs.Count) { [void](Show-Msg (T 'gui.langlater')); return }
            if ((Show-Msg (T 'gui.langrestart') 'Ventoy ISO Updater' 'YesNo' 'Question') -eq 'Yes') { Restart-App }
        })
    $script:LangBox = $lb
    $bar.Controls.Add($lb)

    # ---- tabla
    $g = New-Object Windows.Forms.DataGridView
    $g.Dock = 'Fill'; $g.AllowUserToAddRows = $false; $g.AllowUserToDeleteRows = $false; $g.RowHeadersVisible = $false
    $g.SelectionMode = 'FullRowSelect'; $g.MultiSelect = $false; $g.BackgroundColor = [Drawing.Color]::White
    $g.AutoSizeRowsMode = 'None'; $g.EditMode = 'EditOnEnter'
    $g.DefaultCellStyle.SelectionBackColor = [Drawing.Color]::FromArgb(187, 222, 251)
    $g.DefaultCellStyle.SelectionForeColor = [Drawing.Color]::Black
    $script:Grid = $g
    $cols = @(
        @{ N = 'Sel'; W = 28; T = 'check' }
        @{ N = 'Estado'; W = 95 }
        @{ N = 'Carpeta'; W = 120 }
        @{ N = 'Archivo'; W = 300 }
        @{ N = 'Integridad'; W = 110 }
        @{ N = 'Tamano'; W = 70 }
        @{ N = 'Distro'; W = 130 }
        @{ N = 'Instalada'; W = 105 }
        @{ N = 'Canal'; W = 70; T = 'combo' }
        @{ N = 'Disponible'; W = 105 }
        @{ N = 'Soporte'; W = 90 }
        @{ N = 'Accion'; W = 135; T = 'accion' }
        @{ N = 'Progreso'; W = 170 }
        @{ N = 'Nota'; W = 400 }
    )
    foreach ($c in $cols) {
        switch ($c.T) {
            'check' { $col = New-Object Windows.Forms.DataGridViewCheckBoxColumn }
            'combo' { $col = New-Object Windows.Forms.DataGridViewComboBoxColumn; $col.FlatStyle = 'Flat'; $col.DisplayStyle = 'DropDownButton' }
            'accion' { $col = New-Object Windows.Forms.DataGridViewComboBoxColumn; $col.FlatStyle = 'Flat'; $col.DisplayStyle = 'DropDownButton'; foreach ($a in $script:ActionCodes) { [void]$col.Items.Add((Get-ActionLabel $a)) } }
            default { $col = New-Object Windows.Forms.DataGridViewTextBoxColumn; $col.ReadOnly = $true }
        }
        $col.Name = $c.N; $col.HeaderText = $(if ($c.N -eq 'Sel') { '' } else { T "col.$($c.N)" }); $col.Width = $c.W
        [void]$g.Columns.Add($col)
    }
    $g.Columns['Nota'].AutoSizeMode = 'Fill'; $g.Columns['Nota'].MinimumWidth = 200
    $g.Columns['Sel'].SortMode = 'NotSortable'
    $g.Add_DataError({ param($s, $e) $e.ThrowException = $false })
    $g.Add_CurrentCellDirtyStateChanged({ if ($script:Grid.IsCurrentCellDirty) { $script:Grid.CommitEdit('CurrentCellChange') } })
    $g.Add_CellValueChanged({
            param($s, $e)
            if ($e.RowIndex -lt 0) { return }
            $row = $script:Grid.Rows[$e.RowIndex]; $it = $row.Tag
            if (-not $it) { return }
            $name = $script:Grid.Columns[$e.ColumnIndex].Name
            if ($name -eq 'Canal') {
                $key = Get-ChannelCode ([string]$row.Cells['Canal'].Value)
                if ($key -and $key -ne $it.Canal) {
                    $it.Canal = $key; $script:State.Canal[$it.Rel] = $key; Save-IsoState $script:State
                    Write-UiLog (T 'log.channel' $it.Nombre (T "ch.$key"))
                    Start-Recheck @($it) $false
                }
            } elseif ($name -eq 'Accion') {
                $script:State.Accion[$it.Rel] = Get-ActionCode ([string]$row.Cells['Accion'].Value); Save-IsoState $script:State
            }
        })
    $g.Add_CellDoubleClick({ param($s, $e) if ($e.RowIndex -ge 0) { $it = $script:Grid.Rows[$e.RowIndex].Tag; if ($it.Pagina) { Start-Process $it.Pagina } elseif (-not $it.EntryId) { Show-ManualLinkDialog $it } } })
    $g.Add_CellMouseDown({ param($s, $e) if ($e.Button -eq 'Right' -and $e.RowIndex -ge 0) { $script:Grid.CurrentCell = $script:Grid.Rows[$e.RowIndex].Cells['Archivo'] } })

    # ---- menú contextual
    $cm = New-Object Windows.Forms.ContextMenuStrip
    [void]$cm.Items.Add((T 'cm.page'), $null, { $it = Get-CurrentItem; if ($it.Pagina) { Start-Process $it.Pagina } })
    [void]$cm.Items.Add((T 'cm.dw'), $null, { $it = Get-CurrentItem; if ($it.DwUrl) { Start-Process $it.DwUrl } })
    [void]$cm.Items.Add((T 'cm.explorer'), $null, { $it = Get-CurrentItem; if ($it) { Start-Process explorer.exe "/select,`"$($it.Path)`"" } })
    [void]$cm.Items.Add((T 'cm.copyurl'), $null, { $it = Get-CurrentItem; if ($it.Url) { [Windows.Forms.Clipboard]::SetText($it.Url); Write-UiLog (T 'log.urlcopied' $it.Url) } })
    [void]$cm.Items.Add((T 'cm.checkone'), $null, { $it = Get-CurrentItem; if ($it) { Start-Recheck @($it) $true } })
    [void]$cm.Items.Add('-')
    [void]$cm.Items.Add((T 'cm.link'), $null, { Show-ManualLinkDialog (Get-CurrentItem) })
    [void]$cm.Items.Add((T 'cm.remove'), $null, { Invoke-RemoveItems @(Get-CurrentItem) })
    [void]$cm.Items.Add((T 'cm.cancel'), $null, { $it = Get-CurrentItem; if ($it) { Stop-Download $it } })
    $g.ContextMenuStrip = $cm

    # ---- parte inferior
    $log = New-Object Windows.Forms.TextBox
    $log.Multiline = $true; $log.ReadOnly = $true; $log.ScrollBars = 'Vertical'; $log.Dock = 'Bottom'; $log.Height = 120
    $log.Font = New-Object Drawing.Font('Consolas', 8.5); $log.BackColor = [Drawing.Color]::FromArgb(250, 250, 250)
    $script:LogBox = $log
    $sum = New-Object Windows.Forms.Label
    $sum.Dock = 'Bottom'; $sum.Height = 24; $sum.TextAlign = 'MiddleLeft'; $sum.Padding = '6,0,0,0'
    $sum.Font = $script:BoldFont
    $script:SummaryLabel = $sum
    $ss = New-Object Windows.Forms.StatusStrip
    $sl = New-Object Windows.Forms.ToolStripStatusLabel; $sl.Spring = $true; $sl.TextAlign = 'MiddleLeft'; $sl.Text = T 'gui.ready'
    $pb = New-Object Windows.Forms.ToolStripProgressBar; $pb.Width = 250; $pb.Visible = $false
    [void]$ss.Items.Add($sl); [void]$ss.Items.Add($pb)
    $script:StatusLabel = $sl; $script:Progress = $pb

    $legend = New-Object Windows.Forms.Label
    $legend.Dock = 'Bottom'; $legend.Height = 20; $legend.Padding = '6,0,0,0'; $legend.ForeColor = [Drawing.Color]::DimGray
    $legend.Text = T 'gui.legend'

    $form.Controls.Add($g)
    $form.Controls.Add($bar)
    $form.Controls.Add($legend)
    $form.Controls.Add($sum)
    $form.Controls.Add($log)
    $form.Controls.Add($ss)
    $g.BringToFront()

    # ---- temporizador: recoge resultados de verificaciones y descargas
    $timer = New-Object Windows.Forms.Timer
    $timer.Interval = 700
    $timer.Add_Tick({
            foreach ($j in @($script:CheckJobs)) {
                foreach ($r in @(Receive-Job $j -ErrorAction SilentlyContinue)) { if ($r.Rel) { Receive-CheckResult $r } }
                if ($j.State -in 'Completed', 'Failed', 'Stopped') {
                    foreach ($r in @(Receive-Job $j -ErrorAction SilentlyContinue)) { if ($r.Rel) { Receive-CheckResult $r } }
                    if ($j.State -eq 'Failed') { Write-UiLog (T 'log.checkerr' $j.ChildJobs[0].JobStateInfo.Reason.Message) }
                    Remove-Job $j -Force; [void]$script:CheckJobs.Remove($j)
                    if (-not $script:CheckJobs.Count) {
                        $script:Progress.Visible = $false; $script:StatusLabel.Text = T 'gui.checkdone'
                        Write-UiLog (T 'gui.checkdone')
                        if ($script:StateDirty) { Save-IsoState $script:State; $script:StateDirty = $false }
                        Update-Summary; Apply-Filter
                    }
                }
            }
            if ($script:VentoyJob -and $script:VentoyJob -isnot [string] -and $script:VentoyJob.State -eq 'Completed') {
                $v = Receive-Job $script:VentoyJob; Remove-Job $script:VentoyJob
                $script:VentoyJob = 'done'
                if ($v) { $script:VentoyInfo = @{ Local = $v.Local; Latest = $v.Latest }; Update-Summary }
            }
            if ($script:Active.Count) {
                Update-Downloads
                $n = $script:Active.Count
                $script:StatusLabel.Text = if ($n) { T 'gui.dlactive' $n } else { T 'gui.dldone' }
            }
        })
    $timer.Start()

    $form.Add_Shown({ Write-UiLog (T 'log.start' (Get-IsoDrive) @($script:Catalog).Count (Get-IsoLanguage)); Invoke-Scan })
    $form.Add_FormClosing({
            param($s, $e)
            if ($script:Active.Count) {
                if ((Show-Msg (T 'gui.quitdl' $script:Active.Count) 'Ventoy ISO Updater' 'YesNo' 'Warning') -ne 'Yes') { $e.Cancel = $true; return }
                foreach ($d in @($script:Active)) { if ($d.Pid) { Stop-Process -Id $d.Pid -Force -ErrorAction SilentlyContinue } }
            }
            $timer.Stop()
            Get-Job | Remove-Job -Force -ErrorAction SilentlyContinue
            if ($script:StateDirty) { Save-IsoState $script:State }
        })
    [void]$form.ShowDialog()
}
