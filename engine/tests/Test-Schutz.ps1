function Get-SchutzWert {
    param([AllowNull()][string[]]$Zeilen, [Parameter(Mandatory = $true)][string]$Name)
    $treffer = [System.Collections.Generic.List[string]]::new()
    foreach ($z in $Zeilen) { if ($null -ne $z -and $z.StartsWith($Name + '=', [System.StringComparison]::Ordinal)) { $treffer.Add($z.Substring($Name.Length + 1)) } }
    if ($treffer.Count -ne 1) { return $null }
    return $treffer[0]
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Schattenmodule vorn in PSModulePath werden von der Engine nie geladen' -Skript {
    $ordner = New-WaechterTestOrdner 'schatten'
    try {
        $marker = Join-Path $ordner 'geladen.txt'
        $modulWurzel = Join-Path $ordner 'Modules'
        $schatten = [ordered]@{
            'Microsoft.PowerShell.Management' = @('Join-Path', 'Test-Path', 'Get-Item', 'Get-ChildItem', 'Split-Path', 'Get-ItemProperty')
            'Microsoft.PowerShell.Utility'    = @('ConvertTo-Json', 'ConvertFrom-Json', 'Select-Object', 'Sort-Object', 'Get-Date')
            'Microsoft.PowerShell.Security'   = @('Get-Acl', 'Get-AuthenticodeSignature')
            'CimCmdlets'                      = @('Get-CimInstance')
            'Defender'                        = @('Get-MpComputerStatus', 'Get-MpPreference')
            'ConfigDefender'                  = @('Get-MpComputerStatus', 'Get-MpPreference')
            'ScheduledTasks'                  = @('Get-ScheduledTask', 'Get-ScheduledTaskInfo')
            'NetTCPIP'                        = @('Get-NetTCPConnection')
        }
        foreach ($modName in @($schatten.Keys)) {
            $modOrdner = Join-Path $modulWurzel $modName
            [void][System.IO.Directory]::CreateDirectory($modOrdner)
            $zeilen = [System.Collections.Generic.List[string]]::new()
            $zeilen.Add((Get-WaechterMarkerZeile -Marker $marker -Text $modName))
            foreach ($befehl in $schatten[$modName]) { $zeilen.Add(('function ' + $befehl + ' { ' + (Get-WaechterMarkerZeile -Marker $marker -Text ($modName + '\' + $befehl)) + ' }')) }
            $zeilen.Add('Export-ModuleMember -Function *')
            Write-WaechterTestDatei -Pfad (Join-Path $modOrdner ($modName + '.psm1')) -Inhalt ($zeilen.ToArray() -join "`r`n")
        }
        $umgebung = @{ PSModulePath = ($modulWurzel + ';' + [System.IO.Path]::Combine($PSHOME, 'Modules')); PSModuleAnalysisCachePath = (Join-Path $ordner 'analyse.cache') }

        $probe = Join-Path $ordner 'probe.ps1'
        Write-WaechterTestDatei -Pfad $probe -Inhalt "`$null = Join-Path 'a' 'b'"
        $null = Invoke-WaechterEngineProzess -Skript $probe -Argumente @() -Umgebung $umgebung -ZeitlimitSek 60
        Assert-WaechterWahr ((Get-WaechterMarkerText $marker) -match 'Microsoft\.PowerShell\.Management') 'Gegenprobe: ohne Schutz wird das Schattenmodul geladen'
        [System.IO.File]::Delete($marker)

        $daten = Join-Path $ordner 'daten'
        $leer = Join-Path $ordner 'leer'; [void][System.IO.Directory]::CreateDirectory($leer)
        $st = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Status') -Umgebung $umgebung
        Assert-WaechterGleich 0 $st.ExitCode ('Status-Exitcode, stderr: ' + $st.Stderr)
        Assert-WaechterEreignisseGueltig $st 'Status'
        Assert-WaechterFalsch ([System.IO.File]::Exists($marker)) ('Engine (Status) hat Schattenmodule geladen: ' + (Get-WaechterMarkerText $marker))
        $ps = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'ProjektScan', '-ProjektPfade', $leer, '-OhneBericht') -Umgebung $umgebung
        Assert-WaechterGleich 0 $ps.ExitCode ('ProjektScan-Exitcode, stderr: ' + $ps.Stderr)
        Assert-WaechterEreignisseGueltig $ps 'ProjektScan'
        Assert-WaechterFalsch ([System.IO.File]::Exists($marker)) ('Engine (ProjektScan) hat Schattenmodule geladen: ' + (Get-WaechterMarkerText $marker))
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Alle Befehle der Engine laden mit eingeschraenktem PSModulePath, nur aus dem Windows-PowerShell-Ordner' -Skript {
    $basis = Get-WaechterPfad -Art Basis
    $engineDatei = Join-Path $basis 'Waechter.ps1'
    $dateien = [System.Collections.Generic.List[string]]::new()
    $dateien.Add($engineDatei)
    foreach ($libDatei in @([System.IO.Directory]::GetFiles((Join-Path $basis 'lib')) | Sort-Object)) {
        if ([System.IO.Path]::GetFileName($libDatei) -cmatch '^[A-Za-z0-9_-]+\.ps1\z') { $dateien.Add($libDatei) }
    }
    $fehlendeModule = [System.Collections.Generic.List[string]]::new()
    foreach ($m in $script:WaechterModulDateien) {
        $mp = Join-Path $basis ('modules\' + $m + '.ps1')
        $dateien.Add($mp)
        if (-not [System.IO.File]::Exists($mp)) { $fehlendeModule.Add($m) }
    }
    $eigene = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $namen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $geprueft = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($d in $dateien) {
        if (-not [System.IO.File]::Exists($d)) { continue }
        $tok = $null; $err = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($d, [ref]$tok, [ref]$err)
        $istEngine = [string]::Equals($d, $engineDatei, [System.StringComparison]::OrdinalIgnoreCase)
        foreach ($fd in $ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
            $fn = [string]$fd.Name
            $fm = [regex]::Match($fn, '^(?:[Ss][Cc][Rr][Ii][Pp][Tt]|[Gg][Ll][Oo][Bb][Aa][Ll]):(.+)\z')
            if ($fm.Success) { $fn = $fm.Groups[1].Value }
            [void]$eigene.Add($fn)
        }
        foreach ($c in $ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] }, $true)) {
            $n = $c.GetCommandName()
            if ([string]::IsNullOrEmpty($n)) { continue }
            if ($istEngine -and [string]::Equals($n, 'Test-WaechterFunktion', [System.StringComparison]::OrdinalIgnoreCase) -and $c.CommandElements.Count -ge 2 -and
                $c.CommandElements[1] -is [System.Management.Automation.Language.StringConstantExpressionAst]) {
                [void]$geprueft.Add([string]$c.CommandElements[1].Value)
            }
            if ($n -cmatch '\.(?:[Ee][Xx][Ee]|[Cc][Mm][Dd]|[Bb][Aa][Tt]|[Cc][Oo][Mm]|[Pp][Ss]1)\z') { continue }
            if ($n.Contains('\') -and $n -cnotmatch '^[A-Za-z0-9.]+\\[A-Za-z]+-[A-Za-z0-9]+\z') { continue }
            [void]$namen.Add($n)
        }
    }
    $pruefen = [System.Collections.Generic.List[string]]::new()
    foreach ($n in $namen) { if (-not $eigene.Contains($n)) { $pruefen.Add($n) } }
    Assert-WaechterWahr ($pruefen.Count -ge 20) ('zu wenige Befehle gefunden: ' + $pruefen.Count)
    $optional = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($n in $pruefen) {
        if ($geprueft.Contains($n) -and $n -cmatch '^[A-Z][a-z]+-Waechter[A-Za-z0-9]+\z') {
            if ($fehlendeModule.Count -eq 0) { throw ('Funktion ' + $n + ' wird von Waechter.ps1 aufgerufen, ist aber in keiner Datei definiert.') }
            [void]$optional.Add($n)
        }
    }
    $ordner = New-WaechterTestOrdner 'befehle'
    try {
        $liste = Join-Path $ordner 'befehle.txt'
        [System.IO.File]::WriteAllLines($liste, $pruefen.ToArray())
        $skript = Join-Path $ordner 'aufloesen.ps1'
        Write-WaechterTestDatei -Pfad $skript -Inhalt (@(
            'param([string]$Liste)'
            '[Environment]::SetEnvironmentVariable(''PSModulePath'', [System.IO.Path]::Combine($PSHOME, ''Modules''), [EnvironmentVariableTarget]::Process)'
            'foreach ($n in [System.IO.File]::ReadAllLines($Liste)) {'
            '    if ([string]::IsNullOrWhiteSpace($n)) { continue }'
            '    $c = $null'
            '    try { $c = Get-Command -Name $n -ErrorAction Stop | Select-Object -First 1 } catch { $c = $null }'
            '    if ($null -eq $c) { [Console]::Out.WriteLine(''FEHLT|'' + $n); continue }'
            '    if ($c.CommandType -eq ''Alias'' -and $null -ne $c.ResolvedCommand) { $c = $c.ResolvedCommand }'
            '    $quelle = ''''; if ($null -ne $c.Module) { $quelle = [string]$c.Module.ModuleBase }'
            '    if ($c.CommandType -eq ''Application'') { $quelle = [string]$c.Source }'
            '    [Console]::Out.WriteLine(''OK|'' + $n + ''|'' + $quelle + ''|'' + [string]$c.CommandType)'
            '}'
        ) -join "`r`n")
        $r = Invoke-WaechterEngineProzess -Skript $skript -Argumente @('-Liste', $liste) -Umgebung @{ PSModuleAnalysisCachePath = (Join-Path $ordner 'analyse.cache') } -ZeitlimitSek 170
        $fehlt = [System.Collections.Generic.List[string]]::new(); $fremd = [System.Collections.Generic.List[string]]::new(); $ok = 0
        $optionalFehlt = 0
        $psOrdner = [System.IO.Path]::GetFullPath($PSHOME).TrimEnd('\') + '\'
        $sysOrdner = [Environment]::SystemDirectory.TrimEnd('\') + '\'
        foreach ($z in $r.Fremdzeilen) {
            $teile = $z.Split('|')
            if (Test-WaechterTestTextIn $teile[0] @('FEHLT')) {
                if ($optional.Contains($teile[1])) { $optionalFehlt++ } else { $fehlt.Add($teile[1]) }
            }
            elseif ((Test-WaechterTestTextIn $teile[0] @('OK')) -and $teile.Count -ge 4) {
                $ok++
                $quelle = $teile[2]
                if ($quelle.Length -eq 0) { continue }
                $erlaubt = $psOrdner
                if (Test-WaechterTestTextIn $teile[3] @('Application')) { $erlaubt = $sysOrdner }
                if (-not ($quelle.TrimEnd('\') + '\').StartsWith($erlaubt, [System.StringComparison]::OrdinalIgnoreCase)) { $fremd.Add($teile[1] + ' <- ' + $quelle) }
            }
        }
        Assert-WaechterGleich 0 $fehlt.Count ('Befehle ohne Quelle (eingeschraenktes PSModulePath): ' + ($fehlt.ToArray() -join ', '))
        Assert-WaechterGleich 0 $fremd.Count ('Befehle ausserhalb von $PSHOME: ' + ($fremd.ToArray() -join '; '))
        Assert-WaechterGleich $pruefen.Count ($ok + $optionalFehlt) ('alle Befehle geprueft, stderr: ' + $r.Stderr)
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Gefaehrliche Umgebungsvariable -> kritischer ENG-Fund ohne Whitelist und Warnung' -Skript {
    $ordner = New-WaechterTestOrdner 'umgebung'
    try {
        $daten = Join-Path $ordner 'daten'
        $leer = Join-Path $ordner 'leer'; [void][System.IO.Directory]::CreateDirectory($leer)
        $umgebung = Get-WaechterSaubereUmgebung
        $umgebung['COMPlus_WaechterTestDummy'] = '1'
        $lauf = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'ProjektScan', '-ProjektPfade', $leer, '-OhneBericht') -Umgebung $umgebung
        Assert-WaechterGleich 0 $lauf.ExitCode ('Exitcode, stderr: ' + $lauf.Stderr)
        Assert-WaechterEreignisseGueltig $lauf 'ProjektScan'
        $funde = @(Get-WaechterTestEreignisse $lauf 'fund' | Where-Object { Test-WaechterTestTextIn $_.fund.Kategorie @('Engine-Umgebung') })
        Assert-WaechterGleich 1 $funde.Count 'genau ein Engine-Umgebung-Fund'
        $f = $funde[0].fund
        Assert-WaechterGleichExakt 'Kritisch' $f.Schwere 'Schwere'
        Assert-WaechterGleichExakt 'Engine' $f.Modul 'Modul'
        Assert-WaechterGleichExakt 'COMPlus_WaechterTestDummy' $f.Name 'Name'
        Assert-WaechterGleichExakt 'Engine:Prozessumgebung' $f.Ort 'Ort'
        Assert-WaechterGleichExakt 'Keine' $f.Aktion.Typ 'keine Aktion'
        Assert-WaechterWahr ($null -eq $f.Whitelist) 'nie ueber die Whitelist abgeschwaecht'
        Assert-WaechterWahr ([string]$f.Id -cmatch '^ENG-[0-9a-f]{16}(-[0-9]{1,3})?\z') ('Id: ' + $f.Id)
        $warnFilter = { (Test-WaechterTestTextIn $_.stufe @('warnung')) -and ([string]$_.text).Contains('COMPlus_WaechterTestDummy') }
        $warn = @(Get-WaechterTestEreignisse $lauf 'log' | Where-Object $warnFilter)
        Assert-WaechterWahr ($warn.Count -ge 1) 'Warnung im Log'
        $ende = @($lauf.Ereignisse)[-1]
        Assert-WaechterWahr ([int]$ende.zaehlung.Kritisch -ge 1) 'ende.zaehlung.Kritisch'

        $st = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Status') -Umgebung $umgebung
        Assert-WaechterGleich 0 $st.ExitCode ('Status-Exitcode, stderr: ' + $st.Stderr)
        Assert-WaechterEreignisseGueltig $st 'Status'
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $st 'fund').Count 'Status meldet keine Funde'
        Assert-WaechterWahr (@(Get-WaechterTestEreignisse $st 'log' | Where-Object $warnFilter).Count -ge 1) 'Status warnt'

        $sauber = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'ProjektScan', '-ProjektPfade', $leer, '-OhneBericht') -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $sauber.ExitCode ('Exitcode sauber, stderr: ' + $sauber.Stderr)
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $sauber 'fund' | Where-Object { Test-WaechterTestTextIn $_.fund.Kategorie @('Engine-Umgebung') }).Count 'ohne Variable kein Fund'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Nur feste Modulliste; Lade-/Laufzeitfehler und ungueltige Ids werden ENG-Funde ohne Whitelist' -Skript {
    $ordner = New-WaechterTestOrdner 'ladeliste'
    try {
        $kopie = New-WaechterEngineKopie -Ordner $ordner -ModulPlatzhalter
        $marker = Join-Path $ordner 'geladen.txt'
        $modOrdner = Join-Path $kopie 'modules'
        $fremdDateien = @('Boese.ps1', 'Projekte.ps1.bak', 'System.ps1~', 'Persistenz.ps1x', 'Bericht.PS1.alt')
        foreach ($fremd in $fremdDateien) { Write-WaechterTestDatei -Pfad (Join-Path $modOrdner $fremd) -Inhalt (Get-WaechterMarkerZeile -Marker $marker -Text $fremd) }
        [System.IO.File]::Delete((Join-Path $modOrdner 'Bericht.ps1'))
        Write-WaechterTestDatei -Pfad (Join-Path $modOrdner 'System.ps1') -Inhalt "throw 'Testfehler beim Laden (harmlos)'"
        Write-WaechterTestDatei -Pfad (Join-Path $modOrdner 'Projekte.ps1') -Inhalt (@(
            'function Invoke-WaechterProjekte {'
            '    param($Kontext)'
            '    New-WaechterFund -Modul Projekte -Kategorie ''Test'' -Schwere Niedrig -Titel ''Gueltiger Testfund'' -Beschreibung ''B'' -Ort ''C:\Test\harmlos.txt'' -Wert ''Write-Output test'''
            '    $f = New-WaechterFund -Modul Projekte -Kategorie ''Test'' -Schwere Niedrig -Titel ''Testfund mit falscher Id'' -Beschreibung ''B'' -Ort ''C:\Test\anders.txt'' -Wert ''Write-Output test'' -OhneEreignis'
            '    $f.Id = ''PROJ-1;x'''
            '    $f'
            '    throw ''Laufzeit-Testfehler (harmlos)'''
            '}'
        ) -join "`r`n")
        $daten = Join-Path $ordner 'daten'
        $leer = Join-Path $ordner 'leer'; [void][System.IO.Directory]::CreateDirectory($leer)
        $skript = Join-Path $kopie 'Waechter.ps1'

        $lauf = Invoke-WaechterEngineProzess -Skript $skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'ProjektScan', '-ProjektPfade', $leer, '-OhneBericht') -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $lauf.ExitCode ('Exitcode, stderr: ' + $lauf.Stderr)
        Assert-WaechterEreignisseGueltig $lauf 'ProjektScan'
        Assert-WaechterFalsch ([System.IO.File]::Exists($marker)) ('fremde Datei im Modulordner wurde geladen: ' + (Get-WaechterMarkerText $marker))
        $eng = @(Get-WaechterTestEreignisse $lauf 'fund' | Where-Object { Test-WaechterTestTextIn $_.fund.Kategorie @('Engine-Fehler') })
        $bericht = @($eng | Where-Object { ([string]$_.fund.Ort).EndsWith('\modules\Bericht.ps1', [System.StringComparison]::OrdinalIgnoreCase) })
        Assert-WaechterGleich 1 $bericht.Count 'ENG-Fund fuer fehlendes modules\Bericht.ps1'
        Assert-WaechterGleichExakt 'Datei fehlt.' $bericht[0].fund.Wert 'Grund fehlende Datei'
        $system = @($eng | Where-Object { ([string]$_.fund.Ort).EndsWith('\modules\System.ps1', [System.StringComparison]::OrdinalIgnoreCase) })
        Assert-WaechterGleich 1 $system.Count 'ENG-Fund fuer modules\System.ps1 mit Ladefehler'
        Assert-WaechterWahr (([string]$system[0].fund.Wert).Contains('Testfehler beim Laden')) ('Fehlertext: ' + $system[0].fund.Wert)
        $laufzeit = @($eng | Where-Object { (Test-WaechterTestTextIn $_.fund.Ort @('Engine:Modul:Projekte')) -and ([string]$_.fund.Wert).Contains('Laufzeit-Testfehler') })
        Assert-WaechterGleich 1 $laufzeit.Count 'ENG-Fund fuer den Laufzeitfehler im Modul'
        $ungueltig = @($eng | Where-Object { (Test-WaechterTestTextIn $_.fund.Ort @('Engine:Modul:Projekte')) -and ([string]$_.fund.Wert).StartsWith('1 ungueltige', [System.StringComparison]::Ordinal) })
        Assert-WaechterGleich 1 $ungueltig.Count 'ENG-Fund fuer das verworfene Objekt'
        foreach ($e in $eng) {
            Assert-WaechterGleichExakt 'Engine' $e.fund.Modul 'Modul'
            Assert-WaechterWahr ($null -eq $e.fund.Whitelist) ('ohne Whitelist: ' + $e.fund.Ort)
            Assert-WaechterWahr ([string]$e.fund.Id -cmatch '^ENG-[0-9a-f]{16}(-[0-9]{1,3})?\z') ('Id: ' + $e.fund.Id)
        }
        $alleIds = @(Get-WaechterTestEreignisse $lauf 'fund' | ForEach-Object { [string]$_.fund.Id })
        foreach ($id in $alleIds) { Assert-WaechterWahr (Test-WaechterFundIdFormat $id) ('fund-Ereignis mit ungueltiger Id: ' + $id) }
        $gueltig = @(Get-WaechterTestEreignisse $lauf 'fund' | Where-Object { Test-WaechterTestTextIn $_.fund.Modul @('Projekte') })
        Assert-WaechterGleich 1 $gueltig.Count 'nur der gueltige Modul-Fund wird gemeldet'
        Assert-WaechterGleichExakt 'Gueltiger Testfund' $gueltig[0].fund.Titel 'gueltiger Fund'
        $modEnde = @(Get-WaechterTestEreignisse $lauf 'modul' -Name 'Projekte')[-1]
        Assert-WaechterGleichExakt 'fehler' $modEnde.status 'modul.status bei Laufzeitfehler'
        Assert-WaechterGleich 1 ([int]$modEnde.anzahl) 'modul.anzahl zaehlt nur gueltige Funde'
        $warnText = (@(Get-WaechterTestEreignisse $lauf 'log' | Where-Object { Test-WaechterTestTextIn $_.stufe @('warnung') } | ForEach-Object { [string]$_.text }) -join "`n")
        foreach ($fremd in $fremdDateien) { Assert-WaechterWahr ($warnText.Contains('\' + $fremd)) ('Warnung fuer unbekannte Datei ' + $fremd) }

        $st = Invoke-WaechterEngineProzess -Skript $skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Status') -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $st.ExitCode ('Status-Exitcode, stderr: ' + $st.Stderr)
        Assert-WaechterEreignisseGueltig $st 'Status'
        Assert-WaechterWahr (@(Get-WaechterTestEreignisse $st 'log' | Where-Object { (Test-WaechterTestTextIn $_.stufe @('fehler')) -and ([string]$_.text).Contains('Bericht.ps1') }).Count -ge 1) 'Status meldet den Ladefehler'
        Assert-WaechterFalsch ([System.IO.File]::Exists($marker)) 'Status laedt keine fremden Dateien'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Fehlende lib\Schutz.ps1 bzw. lib\Common.ps1 -> Exitcode 1 mit Meldung' -Skript {
    $ordner = New-WaechterTestOrdner 'libfehlt'
    try {
        $kopie = New-WaechterEngineKopie -Ordner $ordner -ModulPlatzhalter
        $skript = Join-Path $kopie 'Waechter.ps1'
        $argumente = @('-Ausgabe', 'JsonStream', '-DatenOrdner', (Join-Path $ordner 'daten'), '-Modus', 'Status')
        [System.IO.File]::Delete((Join-Path $kopie 'lib\Schutz.ps1'))
        $r = Invoke-WaechterEngineProzess -Skript $skript -Argumente $argumente
        Assert-WaechterGleich 1 $r.ExitCode 'Exitcode ohne Schutz.ps1'
        Assert-WaechterWahr ($r.Stderr -match 'Schutz\.ps1') ('stderr nennt lib\Schutz.ps1: ' + $r.Stderr)
        Assert-WaechterGleich 0 @($r.Fremdzeilen).Count 'kein freier Text auf stdout'
        [System.IO.File]::Delete((Join-Path $kopie 'lib\Common.ps1'))
        $r = Invoke-WaechterEngineProzess -Skript $skript -Argumente $argumente
        Assert-WaechterGleich 1 $r.ExitCode 'Exitcode ohne Common.ps1'
        Assert-WaechterWahr ($r.Stderr -match 'Common\.ps1') ('stderr nennt lib\Common.ps1: ' + $r.Stderr)
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Datenordner ohne Adminrechte (Standard, eigener Ordner, ungueltige Pfade)' -Skript {
    $ordner = New-WaechterTestOrdner 'datenwahl'
    try {
        $nieAufrufen = { throw 'Admin-Initialisierung darf ohne Adminrechte nicht laufen' }
        $std = Join-Path $ordner 'lokal\ONIDEV\Shield'
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $null -IstAdmin $false -BenutzerStandardOrdner $std -AdminStandardOrdner (Join-Path $ordner 'admin') -AdminInitialisierung $nieAufrufen
        Assert-WaechterGleich 0 $r.ExitCode ('Standard: ' + $r.Fehler)
        Assert-WaechterGleich $std $r.Pfad 'Standard-Pfad'
        Assert-WaechterWahr ([System.IO.Directory]::Exists($std) -and $r.Angelegt) 'Standardordner angelegt'
        Assert-WaechterWahr (@($r.Meldungen | Where-Object { (Test-WaechterTestTextIn $_.Typ @('Detail')) -and ([string]$_.Text).Contains('Datenordner') }).Count -eq 1) 'Detail-Meldung'

        $r = Resolve-WaechterDatenOrdner -DatenOrdner '' -IstAdmin $false -BenutzerStandardOrdner $null -AdminInitialisierung $nieAufrufen
        Assert-WaechterGleich 1 $r.ExitCode 'Standard nicht ermittelbar -> 1'

        $eigen = Join-Path $ordner 'eigen'
        $r = Resolve-WaechterDatenOrdner -DatenOrdner ('  "' + $eigen + '\"  ') -IstAdmin $false -BenutzerStandardOrdner $std -AdminInitialisierung $nieAufrufen
        Assert-WaechterGleich 0 $r.ExitCode ('eigener Ordner: ' + $r.Fehler)
        Assert-WaechterGleich $eigen $r.Pfad 'Anfuehrungszeichen/Schluss-Backslash entfernt'
        Assert-WaechterWahr ([System.IO.Directory]::Exists($eigen)) 'eigener Ordner angelegt'

        $relativ = 'fixtures\relativ-' + [guid]::NewGuid().ToString('N').Substring(0, 8)
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $relativ -IstAdmin $false -BenutzerStandardOrdner $std -AdminInitialisierung $nieAufrufen
        Assert-WaechterGleich 2 $r.ExitCode 'relativer Pfad -> 2'
        Assert-WaechterWahr ([string]$r.Fehler -match 'absoluter Pfad') ('Meldung: ' + $r.Fehler)

        $datei = Join-Path $ordner 'datei.txt'
        [System.IO.File]::WriteAllText($datei, 'Write-Output test')
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $datei -IstAdmin $false -BenutzerStandardOrdner $std -AdminInitialisierung $nieAufrufen
        Assert-WaechterGleich 1 $r.ExitCode 'Datei statt Ordner -> 1'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Datenordner im Admin-Lauf (Test-Double statt echtem ProgramData)' -Skript {
    $ordner = New-WaechterTestOrdner 'datenadmin'
    try {
        $std = Join-Path $ordner 'ProgramData\ONIDEV\Shield'
        $aufrufe = [System.Collections.Generic.List[string]]::new()
        $initOk = { $aufrufe.Add('init'); [pscustomobject]@{ Ok = $true; Pfad = $std; Grund = $null; Meldungen = [string[]]@(('Unsicherer Datenordner wurde NICHT uebernommen, sondern beiseite gelegt: ' + $std + ' -> ' + $std + '.unsicher-20261206000000. Grund: Test'), ('Datenordner mit geschuetzter ACL angelegt: ' + $std)) } }.GetNewClosure()
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $null -IstAdmin $true -AdminStandardOrdner $std -BenutzerStandardOrdner (Join-Path $ordner 'lokal') -AdminInitialisierung $initOk
        Assert-WaechterGleich 0 $r.ExitCode ('Standard im Admin-Lauf: ' + $r.Fehler)
        Assert-WaechterGleich $std $r.Pfad 'Admin-Standardordner'
        Assert-WaechterGleich 1 $aufrufe.Count 'Initialisierung genau einmal'
        Assert-WaechterWahr (@($r.Meldungen | Where-Object { (Test-WaechterTestTextIn $_.Typ @('Warnung')) -and ([string]$_.Text).Contains('NICHT uebernommen') }).Count -eq 1) 'Beiseitelegen als Warnung'
        Assert-WaechterWahr (@($r.Meldungen | Where-Object { (Test-WaechterTestTextIn $_.Typ @('Info')) -and ([string]$_.Text).Contains('geschuetzter ACL') }).Count -eq 1) 'Anlegen als Info'
        Assert-WaechterFalsch ([System.IO.Directory]::Exists((Join-Path $ordner 'lokal'))) 'Benutzerordner im Admin-Lauf nicht angelegt'

        $r = Resolve-WaechterDatenOrdner -DatenOrdner ($std + '\') -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initOk
        Assert-WaechterGleich 0 $r.ExitCode ('expliziter Standardordner: ' + $r.Fehler)
        Assert-WaechterGleich 2 $aufrufe.Count 'Initialisierung auch fuer expliziten Standardordner'

        $initNein = { [pscustomobject]@{ Ok = $false; Pfad = $null; Grund = 'Testgrund-Init'; Meldungen = [string[]]@() } }
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initNein
        Assert-WaechterGleich 1 $r.ExitCode 'Initialisierung gescheitert -> 1'
        Assert-WaechterWahr ([string]$r.Fehler -match 'Testgrund-Init') ('Grund weitergegeben: ' + $r.Fehler)
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung { throw 'Testausnahme-Init' }
        Assert-WaechterGleich 1 $r.ExitCode 'Initialisierung wirft -> 1'
        $initAnders = { [pscustomobject]@{ Ok = $true; Pfad = 'C:\Anderer\Ordner'; Grund = $null; Meldungen = [string[]]@() } }
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initAnders
        Assert-WaechterGleich 1 $r.ExitCode 'Initialisierung prueft anderen Ordner -> 1'
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $null -AdminInitialisierung $initOk
        Assert-WaechterGleich 1 $r.ExitCode 'Admin-Standardordner nicht ermittelbar -> 1'

        $aufrufe.Clear()
        $eigen = Join-Path $ordner 'eigen'; [void][System.IO.Directory]::CreateDirectory($eigen)
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $eigen -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initOk
        Assert-WaechterGleich 2 $r.ExitCode 'ungeschuetzter eigener Ordner -> 2'
        Assert-WaechterWahr ([string]$r.Fehler -match 'nicht geschuetzt') ('Meldung: ' + $r.Fehler)
        Assert-WaechterWahr ([string]$r.Fehler -match [regex]::Escape($std)) 'Meldung nennt den Standardordner'
        $neu = Join-Path $ordner 'neu\daten'
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $neu -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initOk
        Assert-WaechterGleich 2 $r.ExitCode 'fehlender Ordner unter ungeschuetztem Ordner -> 2'
        Assert-WaechterWahr ([string]$r.Fehler -match 'ungeschuetzten Ordner') ('Meldung: ' + $r.Fehler)
        Assert-WaechterFalsch ([System.IO.Directory]::Exists((Join-Path $ordner 'neu'))) 'nichts angelegt'
        Assert-WaechterGleich 0 $aufrufe.Count 'Initialisierung nur fuer den Standardordner'

        $r = Resolve-WaechterDatenOrdner -DatenOrdner '\\server.example.invalid\freigabe\daten' -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initOk
        Assert-WaechterGleich 2 $r.ExitCode 'Netzwerkpfad -> 2'
        Assert-WaechterWahr ([string]$r.Fehler -match 'Netzwerkpfad') ('Meldung: ' + $r.Fehler)
        $r = Resolve-WaechterDatenOrdner -DatenOrdner 'relativ\daten' -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initOk
        Assert-WaechterGleich 2 $r.ExitCode 'relativ -> 2'

        $sys = [Environment]::SystemDirectory
        $sysSchutz = Get-WaechterOrdnerSchutz -Pfad $sys -MitEltern
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $sys -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initOk
        if ($sysSchutz.Ok) {
            Assert-WaechterGleich 0 $r.ExitCode ('geschuetzter vorhandener Ordner: ' + $r.Fehler)
            Assert-WaechterFalsch $r.Angelegt 'nichts angelegt'
        } else {
            Assert-WaechterGleich 2 $r.ExitCode ('Systemordner hier nicht geschuetzt (' + $sysSchutz.Grund + '): -> 2')
        }
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Parameter -BerichtPfad im Admin-Lauf nur direkt aus <Daten>\Berichte\ und ohne Umleitung' -Skript {
    $ordner = New-WaechterTestOrdner 'berichtpfad'
    try {
        $initOk = { [pscustomobject]@{ Ok = $true; Pfad = $null; Grund = $null; Meldungen = [string[]]@() } }
        $std = Join-Path $ordner 'std'
        $neueDatei = { param($Pfad) [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($Pfad)); [System.IO.File]::WriteAllText($Pfad, '{}') }
        $fremd = Join-Path $ordner 'fremd\Bericht_20261206_000000.json'; & $neueDatei $fremd
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $fremd -AdminInitialisierung $initOk
        Assert-WaechterGleich 2 $r.ExitCode 'Bericht ausserhalb -> 2'
        Assert-WaechterWahr ([string]$r.Fehler -match 'BerichtPfad muss im geschuetzten Ordner') ('Meldung: ' + $r.Fehler)
        $tief = Join-Path $std 'Berichte\unter\Bericht_20261206_000000.json'; & $neueDatei $tief
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $tief -AdminInitialisierung $initOk
        Assert-WaechterGleich 2 $r.ExitCode 'Unterordner von Berichte -> 2'
        $nachbar = Join-Path $std 'Berichte-alt\Bericht_20261206_000000.json'; & $neueDatei $nachbar
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $nachbar -AdminInitialisierung $initOk
        Assert-WaechterGleich 2 $r.ExitCode 'Nachbarordner mit gleichem Anfang -> 2'
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad ($std + '\Berichte\') -AdminInitialisierung $initOk
        Assert-WaechterGleich 2 $r.ExitCode 'nur der Ordner selbst -> 2'
        $gut = Join-Path $std 'Berichte\Bericht_20261206_000000.json'; & $neueDatei $gut
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $gut -AdminInitialisierung $initOk
        Assert-WaechterGleich 0 $r.ExitCode ('Bericht direkt in Berichte: ' + $r.Fehler)

        $std2 = Join-Path $ordner 'std2'; [void][System.IO.Directory]::CreateDirectory($std2)
        $ziel = Join-Path $ordner 'woanders'; & $neueDatei (Join-Path $ziel 'Bericht_20261206_000000.json')
        $null = New-Item -ItemType Junction -Path (Join-Path $std2 'Berichte') -Target $ziel
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std2 -BerichtPfad (Join-Path $std2 'Berichte\Bericht_20261206_000000.json') -AdminInitialisierung $initOk
        Assert-WaechterGleich 2 $r.ExitCode 'Bericht ueber Junction -> 2'
        Assert-WaechterWahr ([string]$r.Fehler -match 'Umleitung') ('Meldung: ' + $r.Fehler)

        $r = Resolve-WaechterDatenOrdner -DatenOrdner (Join-Path $ordner 'nichtadmin') -IstAdmin $false -BenutzerStandardOrdner $std -BerichtPfad $fremd -AdminInitialisierung { throw 'nie' }
        Assert-WaechterGleich 0 $r.ExitCode ('Nicht-Admin: ' + $r.Fehler)
    } finally { Remove-WaechterTestOrdner $ordner }
}

$script:SchutzNetzStubs = {
    $t30Netz = Get-WaechterTestFreiesLaufwerk
    $t30Zugriffe = [System.Collections.Generic.List[string]]::new()
    $t30OrigAttr = ${function:Get-WaechterPfadAttribute}
    $t30OrigLink = ${function:Get-WaechterLinkDaten}
    function Test-WaechterNetzLaufwerk { param([string]$Buchstabe) return [string]::Equals($Buchstabe.Substring(0, 1), $t30Netz, [System.StringComparison]::OrdinalIgnoreCase) }
    function Get-WaechterPfadAttribute {
        param([Parameter(Mandatory = $true)][string]$Pfad)
        $t30Zugriffe.Add('ATTR:' + $Pfad)
        if (-not (Test-WaechterTestLokalerPfad $Pfad $t30Netz)) { throw ('Test-Stub: kein Zugriff auf ' + $Pfad) }
        return (& $t30OrigAttr -Pfad $Pfad)
    }
    function Get-WaechterLinkDaten {
        param([Parameter(Mandatory = $true)][string]$Pfad)
        $t30Zugriffe.Add('LINK:' + $Pfad)
        if (-not (Test-WaechterTestLokalerPfad $Pfad $t30Netz)) { throw ('Test-Stub: kein Zugriff auf ' + $Pfad) }
        return (& $t30OrigLink -Pfad $Pfad)
    }
    function Test-WaechterOrdnerVorhanden {
        param([AllowNull()][string]$Pfad)
        $t30Zugriffe.Add('ORDNER:' + $Pfad)
        if (-not (Test-WaechterTestLokalerPfad $Pfad $t30Netz)) { return $false }
        return [System.IO.Directory]::Exists($Pfad)
    }
    function Test-WaechterDateiVorhanden {
        param([AllowNull()][string]$Pfad)
        $t30Zugriffe.Add('DATEI:' + $Pfad)
        if (-not (Test-WaechterTestLokalerPfad $Pfad $t30Netz)) { return $false }
        return [System.IO.File]::Exists($Pfad)
    }
    [Environment]::SetEnvironmentVariable('WAECHTERTEST_NETZPFAD', '\\server.example.invalid\freigabe', [System.EnvironmentVariableTarget]::Process)
    Clear-WaechterNetzwerkCache
}

function Assert-SchutzNurLokaleZugriffe {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.Generic.List[string]]$Zugriffe, [Parameter(Mandatory = $true)][string]$NetzLaufwerk)
    foreach ($z in $Zugriffe) {
        $pfad = $z.Substring($z.IndexOf([char]':') + 1)
        Assert-WaechterWahr (Test-WaechterTestLokalerPfad $pfad $NetzLaufwerk) ('Zugriff auf einen Netzwerkpfad: ' + $z)
    }
}

function Get-SchutzZugriffe {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.Generic.List[string]]$Zugriffe, [Parameter(Mandatory = $true)][string]$Art)
    $liste = [System.Collections.Generic.List[string]]::new()
    foreach ($z in $Zugriffe) { if ($z.StartsWith($Art + ':', [System.StringComparison]::Ordinal)) { $liste.Add($z.Substring($Art.Length + 1)) } }
    return , $liste.ToArray()
}

function Test-SchutzTextIn {
    param([AllowNull()][string]$Wert, [AllowEmptyCollection()][string[]]$Liste)
    foreach ($l in $Liste) { if ([string]::Equals($l, $Wert, [System.StringComparison]::OrdinalIgnoreCase)) { return $true } }
    return $false
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Parameter -ProjektPfade und -BerichtPfad erst durch die Netzwerkpruefung, nie ein Zugriff auf Netzwerkpfade (Stubs)' -Skript {
    $ordner = New-WaechterTestOrdner 'parampfade'
    . $script:SchutzNetzStubs
    try {
        $lokal = Join-Path $ordner 'repo'; [void][System.IO.Directory]::CreateDirectory($lokal)
        $datei = Join-Path $ordner 'datei.txt'; [System.IO.File]::WriteAllText($datei, 'Write-Output test')
        $fehlt = Join-Path $ordner 'fehlt'
        $sys = [System.IO.Path]::GetFullPath([Environment]::ExpandEnvironmentVariables('%SystemRoot%\System32'))
        $netzwerk = @('\\server.example.invalid\freigabe\repo', '//server.example.invalid/freigabe/repo', '\/server.example.invalid\freigabe\repo',
            '\\?\UNC\server.example.invalid\freigabe\repo', '\\server.example.invalid@SSL\DavWWWRoot\repo', 'file://server.example.invalid/freigabe/repo',
            '\\203.0.113.7\c$\repo', '%WAECHTERTEST_NETZPFAD%\repo', ($t30Netz + ':\repo'), ('\\?\' + $t30Netz + ':\repo'))
        $eingaben = [System.Collections.Generic.List[string]]::new()
        foreach ($x in @($lokal, ('  "' + $lokal.ToUpperInvariant() + '\"  '), $fehlt, $datei, '%SystemRoot%\System32', 'relativ\repo', '')) { $eingaben.Add($x) }
        foreach ($x in $netzwerk) { $eingaben.Add($x) }
        $r = Resolve-WaechterProjektPfade -Pfade $eingaben.ToArray()
        Assert-WaechterGleichExakt ($lokal + '|' + $sys) (@($r.Gueltig) -join '|') 'nur lokale, vorhandene Ordner (normalisiert, ohne Doppelte)'
        $hinweise = [string[]]@($r.Hinweise)
        Assert-WaechterGleich ($netzwerk.Count + 3) $hinweise.Count ('je uebersprungenem Eintrag ein Hinweis: ' + ($hinweise -join ' / '))
        Assert-WaechterGleich $netzwerk.Count @($hinweise | Where-Object { $_.StartsWith('Projektpfad uebersprungen: ', [System.StringComparison]::Ordinal) -and $_.Contains('Netzwerkpfad, nicht geprueft') }).Count 'jeder Netzwerkpfad mit Grund'
        Assert-WaechterGleich 1 @($hinweise | Where-Object { $_.Contains('relativ\repo') -and $_.Contains('nicht pruefbar') }).Count 'relativer Pfad: nicht pruefbar'
        foreach ($x in @($fehlt, $datei)) { Assert-WaechterGleich 1 @($hinweise | Where-Object { $_.Contains('nicht gefunden') -and $_.EndsWith($x, [System.StringComparison]::Ordinal) }).Count ('nicht gefunden: ' + $x) }
        Assert-SchutzNurLokaleZugriffe $t30Zugriffe $t30Netz
        $ordnerZugriffe = Get-SchutzZugriffe $t30Zugriffe 'ORDNER'
        foreach ($o in $ordnerZugriffe) { Assert-WaechterWahr (Test-SchutzTextIn $o @($lokal, $datei, $sys)) ('Ordnerpruefung nur nach bestandener Netzwerkpruefung: ' + $o) }
        foreach ($o in @($lokal, $datei, $sys)) { Assert-WaechterWahr (Test-SchutzTextIn $o $ordnerZugriffe) ('Ordnerpruefung fuer ' + $o) }

        $t30Zugriffe.Clear()
        $bericht = Join-Path $ordner 'Bericht_20261206_000000.json'; [System.IO.File]::WriteAllText($bericht, '{}')
        $online = Join-Path $ordner 'Bericht_20261206_000001.json'; [System.IO.File]::WriteAllText($online, '{}')
        $offline = Join-Path $ordner 'Bericht_20261206_000002.json'; [System.IO.File]::WriteAllText($offline, '{}')
        [System.IO.File]::SetAttributes($offline, [System.IO.FileAttributes]::Offline)
        Assert-WaechterWahr (([int][System.IO.File]::GetAttributes($offline) -band 0x1000) -ne 0) 'Testdatei traegt das Offline-Attribut'
        $t30Spion = ${function:Get-WaechterPfadAttribute}
        function Get-WaechterPfadAttribute {
            param([Parameter(Mandatory = $true)][string]$Pfad)
            $a = & $t30Spion -Pfad $Pfad
            if ($null -ne $a -and [string]::Equals($Pfad, $online, [System.StringComparison]::OrdinalIgnoreCase)) { return [System.Enum]::ToObject([System.IO.FileAttributes], ([int]$a -bor 0x400000)) }
            return $a
        }
        $b = Resolve-WaechterBerichtPfad -Pfad ('  "' + $bericht + '"')
        Assert-WaechterWahr $b.Ok ('lokaler Bericht: ' + $b.Fehler)
        Assert-WaechterGleichExakt $bericht $b.Pfad 'normalisierter Pfad'
        $b = Resolve-WaechterBerichtPfad -Pfad $offline
        Assert-WaechterWahr $b.Ok ('Bericht mit OFFLINE (lokal) wird gelesen: ' + $b.Fehler)
        foreach ($fall in @(@((Join-Path $ordner 'fehlt.json'), 'Bericht nicht gefunden'), @($lokal, 'Bericht nicht gefunden'), @($online, $script:WaechterNurOnlineGrund), @('Bericht.json', 'nicht pruefbar'), @('', 'Kein -BerichtPfad'))) {
            $b = Resolve-WaechterBerichtPfad -Pfad $fall[0]
            Assert-WaechterFalsch $b.Ok ('abgelehnt: ' + $fall[0])
            Assert-WaechterWahr ([string]$b.Fehler).Contains($fall[1]) ('Grund fuer ' + $fall[0] + ': ' + $b.Fehler)
        }
        foreach ($n in @('\\server.example.invalid\freigabe\Bericht.json', ($t30Netz + ':\Berichte\Bericht.json'), '%WAECHTERTEST_NETZPFAD%\Bericht.json', 'file://server.example.invalid/Bericht.json', '//203.0.113.7/c$/Bericht.json')) {
            $b = Resolve-WaechterBerichtPfad -Pfad $n
            Assert-WaechterFalsch $b.Ok ('Netzwerkpfad abgelehnt: ' + $n)
            Assert-WaechterWahr (([string]$b.Fehler).StartsWith('-BerichtPfad wird nicht gelesen: ', [System.StringComparison]::Ordinal) -and ([string]$b.Fehler).Contains('Netzwerkpfad, nicht geprueft')) ('Grund: ' + $b.Fehler)
        }
        Assert-SchutzNurLokaleZugriffe $t30Zugriffe $t30Netz
        $dateiZugriffe = Get-SchutzZugriffe $t30Zugriffe 'DATEI'
        Assert-WaechterGleich 3 $dateiZugriffe.Count ('Dateipruefung nur fuer die beiden lokalen Berichte und den Ordner: ' + ($dateiZugriffe -join ' / '))
        foreach ($o in @($bericht, $offline, $lokal)) { Assert-WaechterWahr (Test-SchutzTextIn $o $dateiZugriffe) ('Dateipruefung fuer ' + $o) }
    } finally {
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_NETZPFAD', $null, [System.EnvironmentVariableTarget]::Process)
        Clear-WaechterNetzwerkCache
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Parameter -DatenOrdner erst durch die Netzwerkpruefung (auch Netzlaufwerk im Admin-Lauf), -BerichtPfad im Admin-Lauf selbst normalisiert (Stubs)' -Skript {
    $ordner = New-WaechterTestOrdner 'datennetz'
    . $script:SchutzNetzStubs
    try {
        $nie = { throw 'Initialisierung darf hier nicht laufen' }
        $initAufrufe = [System.Collections.Generic.List[string]]::new()
        $initOk = { $initAufrufe.Add('init'); [pscustomobject]@{ Ok = $true; Pfad = $null; Grund = $null; Meldungen = [string[]]@() } }.GetNewClosure()
        $std = Join-Path $ordner 'ProgramData\ONIDEV\Shield'
        $lokalStd = Join-Path $ordner 'lokal-std'
        $netzOrdner = @('\\server.example.invalid\freigabe\daten', '//server.example.invalid/freigabe/daten', '\\?\UNC\server.example.invalid\freigabe\daten',
            '\\server.example.invalid@8080\daten', '%WAECHTERTEST_NETZPFAD%\daten', ($t30Netz + ':\daten'), ('\\?\' + $t30Netz + ':\daten'))
        foreach ($admin in @($false, $true)) {
            foreach ($d in $netzOrdner) {
                $r = Resolve-WaechterDatenOrdner -DatenOrdner $d -IstAdmin $admin -AdminStandardOrdner $std -BenutzerStandardOrdner $lokalStd -AdminInitialisierung $nie
                Assert-WaechterGleich 2 $r.ExitCode ('-DatenOrdner ' + $d + ' (Admin ' + $admin + '): ' + $r.Fehler)
                Assert-WaechterWahr ([string]$r.Fehler).Contains('Netzwerkpfad, nicht geprueft') ('Grund: ' + $r.Fehler)
                Assert-WaechterFalsch $r.Angelegt 'nichts angelegt'
            }
        }
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $null -IstAdmin $false -BenutzerStandardOrdner ($t30Netz + ':\Users\Test\AppData\Local\ONIDEV\Shield') -AdminInitialisierung $nie
        Assert-WaechterGleich 1 $r.ExitCode ('Standardordner auf Netzlaufwerk: ' + $r.Fehler)
        Assert-WaechterWahr ([string]$r.Fehler).Contains('Netzwerkpfad, nicht geprueft') ('Grund: ' + $r.Fehler)
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $null -IstAdmin $true -AdminStandardOrdner ($t30Netz + ':\ProgramData\ONIDEV\Shield') -AdminInitialisierung $initOk
        Assert-WaechterGleich 1 $r.ExitCode ('Admin-Standardordner auf Netzlaufwerk: ' + $r.Fehler)
        Assert-WaechterGleich 0 $initAufrufe.Count 'Initialisierung nie aufgerufen'
        Assert-SchutzNurLokaleZugriffe $t30Zugriffe $t30Netz
        Assert-WaechterFalsch ([System.IO.Directory]::Exists($lokalStd)) 'kein Ordner angelegt'

        $t30Zugriffe.Clear()
        $lokal = Join-Path $ordner 'lokal'
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $lokal -IstAdmin $false -BenutzerStandardOrdner $lokalStd -AdminInitialisierung $nie
        Assert-WaechterGleich 0 $r.ExitCode ('lokaler Ordner: ' + $r.Fehler)
        Assert-WaechterWahr ($r.Angelegt -and [System.IO.Directory]::Exists($lokal)) 'lokaler Ordner angelegt'
        Assert-WaechterWahr (Test-SchutzTextIn $lokal (Get-SchutzZugriffe $t30Zugriffe 'ORDNER')) 'Ordnerpruefung ueber den Wrapper'

        $berichte = Join-Path $std 'Berichte'; [void][System.IO.Directory]::CreateDirectory($berichte)
        $gut = Join-Path $berichte 'Bericht_20261206_000000.json'; [System.IO.File]::WriteAllText($gut, '{}')
        $fremd = Join-Path $ordner 'fremd'; [void][System.IO.Directory]::CreateDirectory($fremd)
        [System.IO.File]::WriteAllText((Join-Path $fremd 'Bericht_20261206_000000.json'), '{}')
        $abgelehnt = @(
            ($berichte + '\..\..\..\..\fremd\Bericht_20261206_000000.json'),
            ($berichte + '\../../../../fremd/Bericht_20261206_000000.json'),
            ($berichte + '/../../../../fremd/Bericht_20261206_000000.json'),
            ($berichte + '\unter\..\..\Berichte-alt\Bericht_20261206_000000.json'),
            ($gut + ':strom'),
            '\\server.example.invalid\freigabe\Berichte\Bericht_20261206_000000.json',
            ($t30Netz + ':\Berichte\Bericht_20261206_000000.json'),
            'Berichte\Bericht_20261206_000000.json')
        foreach ($b in $abgelehnt) {
            $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $b -AdminInitialisierung $initOk
            Assert-WaechterGleich 2 $r.ExitCode ('-BerichtPfad ' + $b + ': ' + $r.Fehler)
            Assert-WaechterWahr ([string]$r.Fehler).Contains('-BerichtPfad') ('Meldung: ' + $r.Fehler)
        }
        Assert-WaechterGleich 0 $initAufrufe.Count 'abgelehnt vor der Initialisierung'
        foreach ($b in @(($berichte + '\.\Bericht_20261206_000000.json'), ($std + '/Berichte/Bericht_20261206_000000.json'), ('"' + $gut + '"'))) {
            $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $b -AdminInitialisierung $initOk
            Assert-WaechterGleich 0 $r.ExitCode ('normalisiert direkt in Berichte: ' + $b + ' - ' + $r.Fehler)
        }
        Assert-SchutzNurLokaleZugriffe $t30Zugriffe $t30Netz
    } finally {
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_NETZPFAD', $null, [System.EnvironmentVariableTarget]::Process)
        Clear-WaechterNetzwerkCache
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Eigener Admin-Datenordner: vorhandener Inhalt (Berichte, Quarantaene) muss geschuetzt sein' -Skript {
    $ordner = New-WaechterTestOrdner 'dateninhalt'
    try {
        $std = Join-Path $ordner 'ProgramData\ONIDEV\Shield'
        $initNie = { throw 'Initialisierung nur fuer den Standardordner' }
        $eigen = Join-Path $ordner 'eigen'; [void][System.IO.Directory]::CreateDirectory($eigen)
        function Get-WaechterOrdnerSchutz {
            param([string]$Pfad, [switch]$Vorfahr, [switch]$MitEltern)
            [pscustomobject]@{ Pfad = $Pfad; Existiert = $true; IstOrdner = $true; Umleitung = $null; Besitzer = 'S-1-5-32-544'; BesitzerOk = $true; Geschuetzt = $true; Schreibende = [string[]]@(); Ok = $true; Grund = $null }
        }
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $eigen -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initNie
        Assert-WaechterGleich 0 $r.ExitCode ('ohne Berichte/Quarantaene nichts zu pruefen: ' + $r.Fehler)

        $berichte = Join-Path $eigen 'Berichte'; [void][System.IO.Directory]::CreateDirectory($berichte)
        [System.IO.File]::WriteAllText((Join-Path $berichte 'Bericht_20261206_000000.json'), '{}')
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $eigen -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initNie
        Assert-WaechterGleich 2 $r.ExitCode 'Inhalt eines Nicht-Admins -> 2'
        Assert-WaechterWahr (([string]$r.Fehler).Contains('enthaelt Daten') -and ([string]$r.Fehler).Contains($berichte)) ('Meldung nennt den Eintrag: ' + $r.Fehler)
        $einzeln = Get-WaechterDatenInhaltSchutz -Pfad $eigen
        Assert-WaechterFalsch $einzeln.Ok 'Inhaltspruefung direkt'
        Assert-WaechterWahr ([string]$einzeln.Grund).Contains('Besitzer') ('Grund: ' + $einzeln.Grund)

        $geprueft = [System.Collections.Generic.List[string]]::new()
        function Get-WaechterEintragSchutz { param([string]$Pfad, [bool]$IstOrdner) $geprueft.Add($Pfad); [pscustomobject]@{ Ok = $true; Grund = $null } }
        $q = Join-Path $eigen 'Quarantaene\q-20261206-0001'; [void][System.IO.Directory]::CreateDirectory($q)
        [System.IO.File]::WriteAllText((Join-Path $q 'meta.json'), '{}')
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $eigen -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initNie
        Assert-WaechterGleich 0 $r.ExitCode ('geschuetzter Inhalt: ' + $r.Fehler)
        foreach ($e in @($berichte, (Join-Path $berichte 'Bericht_20261206_000000.json'), (Join-Path $eigen 'Quarantaene'), $q, (Join-Path $q 'meta.json'))) {
            Assert-WaechterWahr (Test-SchutzTextIn $e $geprueft.ToArray()) ('geprueft: ' + $e)
        }
        Assert-WaechterGleich 5 $geprueft.Count ('jeder Eintrag genau einmal: ' + ($geprueft -join ' / '))

        $ziel = Join-Path $ordner 'woanders'; [void][System.IO.Directory]::CreateDirectory($ziel)
        [System.IO.File]::WriteAllText((Join-Path $ziel 'Bericht_20261206_000000.json'), '{}')
        $null = New-Item -ItemType Junction -Path (Join-Path $berichte 'alt') -Target $ziel
        $geprueft.Clear()
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $eigen -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initNie
        Assert-WaechterGleich 2 $r.ExitCode 'Junction im Inhalt -> 2'
        Assert-WaechterWahr ([string]$r.Fehler).Contains('Reparse-Punkt') ('Meldung: ' + $r.Fehler)
        foreach ($g in $geprueft) { Assert-WaechterFalsch ($g.StartsWith((Join-Path $berichte 'alt'), [System.StringComparison]::OrdinalIgnoreCase)) ('hinter der Junction gelesen: ' + $g) }

        $grenze = Get-WaechterDatenInhaltSchutz -Pfad $eigen -Namen @('Quarantaene') -MaxEintraege 2
        Assert-WaechterFalsch $grenze.Ok 'mehr Eintraege als erlaubt'
        Assert-WaechterWahr ([string]$grenze.Grund).Contains('nicht vollstaendig pruefbar') ('Grund: ' + $grenze.Grund)
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Im Code steht die Netzwerkpruefung vor jedem Zugriff auf Parameterpfade (AST)' -Skript {
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($script:SchutzDatei, [ref]$null, [ref]$null)
    $funktionen = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($f in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) { $funktionen[$f.Name] = $f }
    $istIo = { param($t) $n = [string]$t.TypeName.FullName; $n.StartsWith('System.IO.', [System.StringComparison]::OrdinalIgnoreCase) -or $n.StartsWith('IO.', [System.StringComparison]::OrdinalIgnoreCase) }
    $erlaubt = [System.Collections.Generic.HashSet[string]]::new([string[]]@('Get-WaechterParameterPfad', 'Expand-WaechterUmgebung', 'Get-WaechterNetzwerkPruefung',
        'Test-WaechterOrdnerVorhanden', 'Test-WaechterDateiVorhanden', 'Get-WaechterKurznameGrund', 'Get-WaechterKurztext',
        'Split-WaechterLokalPfad', 'Get-WaechterMehrdeutigText'), [System.StringComparer]::OrdinalIgnoreCase)
    $nachNetz = [System.Collections.Generic.HashSet[string]]::new([string[]]@('Test-WaechterOrdnerVorhanden', 'Test-WaechterDateiVorhanden', 'Get-WaechterKurznameGrund', 'Get-WaechterLangerPfad'), [System.StringComparer]::OrdinalIgnoreCase)
    foreach ($name in @('Get-WaechterParameterPfad', 'Resolve-WaechterProjektPfade', 'Resolve-WaechterBerichtPfad', 'Resolve-WaechterAusschluesse')) {
        Assert-WaechterWahr $funktionen.ContainsKey($name) ('Funktion vorhanden: ' + $name)
        $fn = $funktionen[$name]
        foreach ($t in $fn.FindAll({ param($n) $n -is [System.Management.Automation.Language.TypeExpressionAst] -or $n -is [System.Management.Automation.Language.TypeConstraintAst] }, $true)) {
            Assert-WaechterFalsch (& $istIo $t) ($name + ': kein Dateizugriff ueber ' + $t.TypeName.FullName)
        }
        $ersteNetz = [int]::MaxValue
        foreach ($c in $fn.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true)) {
            Assert-WaechterWahr $erlaubt.Contains([string]$c.GetCommandName()) ($name + ': unerwarteter Befehl ' + $c.GetCommandName())
            if ([string]::Equals([string]$c.GetCommandName(), 'Get-WaechterNetzwerkPruefung', [System.StringComparison]::OrdinalIgnoreCase)) { $ersteNetz = [Math]::Min($ersteNetz, $c.Extent.StartOffset) }
        }
        foreach ($c in $fn.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true)) {
            if ($nachNetz.Contains([string]$c.GetCommandName())) { Assert-WaechterWahr ($c.Extent.StartOffset -gt $ersteNetz) ($name + ': Zugriff vor der Netzwerkpruefung: ' + $c.Extent.Text) }
        }
    }
    $fn = $funktionen['Resolve-WaechterDatenOrdner']
    $rumpf = $fn.Body.EndBlock
    $netzPos = [int]::MaxValue
    foreach ($c in $rumpf.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true)) {
        if ([string]::Equals([string]$c.GetCommandName(), 'Get-WaechterNetzwerkPruefung', [System.StringComparison]::OrdinalIgnoreCase)) { $netzPos = [Math]::Min($netzPos, $c.Extent.StartOffset) }
    }
    Assert-WaechterWahr ($netzPos -lt [int]::MaxValue) 'Resolve-WaechterDatenOrdner ruft Get-WaechterNetzwerkPruefung'
    foreach ($t in $rumpf.FindAll({ param($n) $n -is [System.Management.Automation.Language.TypeExpressionAst] }, $true)) {
        if (& $istIo $t) { Assert-WaechterWahr ($t.Extent.StartOffset -gt $netzPos) ('System.IO vor der Netzwerkpruefung: ' + $t.Extent.Text + ' (Zeile ' + $t.Extent.StartLineNumber + ')') }
    }
    $zugriff = [System.Collections.Generic.HashSet[string]]::new([string[]]@('Test-WaechterOrdnerVorhanden', 'Test-WaechterDateiVorhanden', 'Get-WaechterOrdnerSchutz', 'Get-WaechterUmleitung',
        'Get-WaechterDatenInhaltSchutz', 'Get-WaechterKurznameGrund', 'Get-WaechterLangerPfad', 'New-Object', 'Test-Path', 'Get-Item', 'Get-ChildItem', 'New-Item'), [System.StringComparer]::OrdinalIgnoreCase)
    foreach ($c in $rumpf.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true)) {
        if ($zugriff.Contains([string]$c.GetCommandName())) { Assert-WaechterWahr ($c.Extent.StartOffset -gt $netzPos) ('Zugriff vor der Netzwerkpruefung: ' + $c.Extent.Text + ' (Zeile ' + $c.Extent.StartLineNumber + ')') }
        Assert-WaechterFalsch ([string]::Equals([string]$c.GetCommandName(), 'ConvertTo-WaechterNormPfad', [System.StringComparison]::OrdinalIgnoreCase)) ('Resolve-WaechterDatenOrdner: ConvertTo-WaechterNormPfad (Zeile ' + $c.Extent.StartLineNumber + ')')
    }
    $istErsetzen = { param($n) ($n -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -and $n.Member -is [System.Management.Automation.Language.StringConstantExpressionAst] -and [string]::Equals([string]$n.Member.Value, 'ExpandEnvironmentVariables', [System.StringComparison]::OrdinalIgnoreCase)) -or
        ($n -is [System.Management.Automation.Language.CommandAst] -and [string]::Equals([string]$n.GetCommandName(), 'Expand-WaechterUmgebung', [System.StringComparison]::OrdinalIgnoreCase)) }
    $ersetzen = [System.Collections.Generic.List[object]]::new()
    foreach ($x in $ast.FindAll($istErsetzen, $true)) { $ersetzen.Add($x) }
    Assert-WaechterGleich 1 $ersetzen.Count 'lib\Schutz.ps1: genau eine Ersetzung'
    foreach ($x in $ersetzen) {
        Assert-WaechterWahr ($x -is [System.Management.Automation.Language.CommandAst]) ('lib\Schutz.ps1 ersetzt selbst mit ExpandEnvironmentVariables (Zeile ' + $x.Extent.StartLineNumber + ') statt Expand-WaechterUmgebung')
        $p = $x.Parent
        while ($null -ne $p -and -not ($p -is [System.Management.Automation.Language.FunctionDefinitionAst])) { $p = $p.Parent }
        Assert-WaechterWahr ($null -ne $p -and [string]::Equals($p.Name, 'Get-WaechterParameterPfad', [System.StringComparison]::Ordinal)) ('Ersetzung ausserhalb von Get-WaechterParameterPfad (Zeile ' + $x.Extent.StartLineNumber + ')')
    }
    $engine = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $script:WaechterWurzel 'Waechter.ps1'), [ref]$null, [ref]$null)
    $befehle = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($c in $engine.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true)) { [void]$befehle.Add([string]$c.GetCommandName()) }
    foreach ($n in @('Resolve-WaechterProjektPfade', 'Resolve-WaechterBerichtPfad', 'Resolve-WaechterDatenOrdner', 'Resolve-WaechterAusschluesse')) { Assert-WaechterWahr $befehle.Contains($n) ('Waechter.ps1 nutzt ' + $n) }
    foreach ($x in $engine.FindAll($istErsetzen, $true)) { Assert-WaechterWahr $false ('Waechter.ps1 ersetzt Umgebungsvariablen selbst (Zeile ' + $x.Extent.StartLineNumber + '): ' + $x.Extent.Text) }
    foreach ($v in $engine.FindAll({ param($n) $n -is [System.Management.Automation.Language.InvokeMemberExpressionAst] }, $true)) {
        $text = $v.Extent.Text
        foreach ($param in @('$p', '$n', '$BerichtPfad', '$ProjektPfade', '$pfadListe')) {
            Assert-WaechterFalsch (($text.IndexOf('::Exists(' + $param + ')', [System.StringComparison]::OrdinalIgnoreCase) -ge 0) -or ($text.IndexOf('GetFullPath(' + $param + ')', [System.StringComparison]::OrdinalIgnoreCase) -ge 0)) ('Waechter.ps1 fasst einen Parameterpfad direkt an: ' + $text)
        }
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Umgebungsvariablen in Parameterpfaden genau einmal ersetzt: bleibt ein %, wird der Pfad nie verwendet (nur Prozess-Variablen, Stubs)' -Skript {
    $ordner = New-WaechterTestOrdner 'prozent'
    $prozess = [System.EnvironmentVariableTarget]::Process
    $variablen = [ordered]@{
        WAECHTERTEST_Y1 = '%WAECHTERTEST_Y2%'; WAECHTERTEST_Y2 = '%WAECHTERTEST_Z%'; WAECHTERTEST_Z = 'std\Berichte'
        WAECHTERTEST_W1 = '%WAECHTERTEST_W2%'; WAECHTERTEST_W2 = 'daten-anders'
        WAECHTERTEST_P1 = '%WAECHTERTEST_P2%'; WAECHTERTEST_P2 = 'projekt-anders'
        WAECHTERTEST_K = 'anders'; WAECHTERTEST_FIX = $ordner
    }
    . $script:SchutzNetzStubs
    try {
        if ($ordner.IndexOf([char]'%') -ge 0 -or $ordner.IndexOf([char]'~') -ge 0) { Skip-WaechterTest ('Testordner enthaelt selbst % oder ~: ' + $ordner) }
        foreach ($n in $variablen.Keys) { [Environment]::SetEnvironmentVariable($n, $variablen[$n], $prozess) }
        $grund = [string]$script:WaechterProzentGrund
        $kurzGrund = [string]$script:WaechterKurznameProzentGrund
        Assert-WaechterWahr ($grund.Length -gt 0 -and $kurzGrund.Length -gt 0) 'Gruende definiert'
        $initAufrufe = [System.Collections.Generic.List[string]]::new()
        $initOk = { $initAufrufe.Add('init'); [pscustomobject]@{ Ok = $true; Pfad = $null; Grund = $null; Meldungen = [string[]]@() } }.GetNewClosure()
        $nie = { throw 'Initialisierung darf hier nicht laufen' }
        $std = Join-Path $ordner 'std'
        $berichte = Join-Path $std 'Berichte'
        $lokalStd = Join-Path $ordner 'lokal-std'
        foreach ($o in @('%WAECHTERTEST_Y2%', '%WAECHTERTEST_Z%', 'std\Berichte', '100%')) { $d = Join-Path $ordner $o; [void][System.IO.Directory]::CreateDirectory($d); [System.IO.File]::WriteAllText((Join-Path $d 'x.json'), '{}') }
        [System.IO.File]::WriteAllText((Join-Path $berichte '100%.json'), '{}')
        foreach ($o in @('%WAECHTERTEST_P2%', 'projekt-anders')) { [void][System.IO.Directory]::CreateDirectory((Join-Path $ordner $o)) }

        $vorher = $t30Zugriffe.Count
        foreach ($p in @(($ordner + '\%WAECHTERTEST_Y1%\x.json'), ($ordner + '\100%\x.json'), '%WAECHTERTEST_GIBTESNICHT%\x.json', ($berichte + '\100%.json'))) {
            $b = Resolve-WaechterBerichtPfad -Pfad $p
            Assert-WaechterFalsch $b.Ok ('-BerichtPfad ' + $p)
            Assert-WaechterWahr ([string]$b.Fehler).Contains($grund) ('Grund fuer ' + $p + ': ' + $b.Fehler)
            Assert-WaechterWahr ($null -eq $b.Pfad) ('kein Pfad fuer ' + $p)
        }
        Assert-WaechterGleich $vorher $t30Zugriffe.Count 'abgelehnt ohne jeden Zugriff'
        foreach ($p in @(($ordner + '\%WAECHTERTEST_Y2%\x.json'), ($berichte + '\%WAECHTERTEST_Z%.json'), ($berichte + '\100%.json'))) {
            $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $p -AdminInitialisierung $initOk
            Assert-WaechterGleich 2 $r.ExitCode ('Admin -BerichtPfad ' + $p + ': ' + $r.Fehler)
            Assert-WaechterWahr (([string]$r.Fehler).Contains('-BerichtPfad') -and ([string]$r.Fehler).Contains($grund)) ('Meldung: ' + $r.Fehler)
        }
        Assert-WaechterGleich 0 $initAufrufe.Count 'abgelehnt vor der Initialisierung'
        $b = Resolve-WaechterBerichtPfad -Pfad '%WAECHTERTEST_FIX%\std\Berichte\x.json'
        Assert-WaechterWahr $b.Ok ('%WAECHTERTEST_FIX%: ' + $b.Fehler)
        Assert-WaechterGleichExakt (Join-Path $berichte 'x.json') $b.Pfad 'einmal ersetzt'
        $b2 = Resolve-WaechterBerichtPfad -Pfad ($ordner + '\%WAECHTERTEST_Z%\x.json')
        Assert-WaechterWahr $b2.Ok ('eine Ebene: ' + $b2.Fehler)
        Assert-WaechterGleichExakt (Join-Path $berichte 'x.json') $b2.Pfad 'eine Ebene: das Ziel der Variable, nicht der Ordner namens %WAECHTERTEST_Z%'
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $b.Pfad -AdminInitialisierung $initOk
        Assert-WaechterGleich 0 $r.ExitCode ('Admin-Lauf mit dem aufgeloesten Bericht: ' + $r.Fehler)

        $initAufrufe.Clear()
        $vorher = $t30Zugriffe.Count
        foreach ($admin in @($false, $true)) {
            foreach ($d in @(($ordner + '\daten-%WAECHTERTEST_W1%'), ($ordner + '\100%'), '%WAECHTERTEST_GIBTESNICHT%\daten')) {
                $r = Resolve-WaechterDatenOrdner -DatenOrdner $d -IstAdmin $admin -AdminStandardOrdner $std -BenutzerStandardOrdner $lokalStd -AdminInitialisierung $initOk
                Assert-WaechterGleich 2 $r.ExitCode ('-DatenOrdner ' + $d + ' (Admin ' + $admin + '): ' + $r.Fehler)
                Assert-WaechterWahr (([string]$r.Fehler).Contains('-DatenOrdner') -and ([string]$r.Fehler).Contains($grund)) ('Meldung: ' + $r.Fehler)
                Assert-WaechterFalsch $r.Angelegt 'nichts angelegt'
                Assert-WaechterWahr ($null -eq $r.Pfad) 'kein Datenordner'
            }
        }
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $null -IstAdmin $false -BenutzerStandardOrdner ($ordner + '\std-%WAECHTERTEST_W2%') -AdminInitialisierung $nie
        Assert-WaechterGleich 1 $r.ExitCode ('Standardordner mit %: ' + $r.Fehler)
        Assert-WaechterWahr ([string]$r.Fehler).Contains($grund) ('Meldung: ' + $r.Fehler)
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $null -IstAdmin $true -AdminStandardOrdner ($ordner + '\admin-%WAECHTERTEST_W2%') -AdminInitialisierung $initOk
        Assert-WaechterGleich 1 $r.ExitCode ('Admin-Standardordner mit %: ' + $r.Fehler)
        Assert-WaechterGleich 0 $initAufrufe.Count 'Initialisierung nie aufgerufen'
        Assert-WaechterGleich $vorher $t30Zugriffe.Count 'abgelehnt ohne jeden Zugriff'
        foreach ($x in @('daten-%WAECHTERTEST_W1%', 'daten-%WAECHTERTEST_W2%', 'daten-daten-anders', 'std-%WAECHTERTEST_W2%', 'std-daten-anders', 'admin-%WAECHTERTEST_W2%', 'lokal-std')) {
            Assert-WaechterFalsch ([System.IO.Directory]::Exists((Join-Path $ordner $x))) ('nichts angelegt: ' + $x)
        }
        $r = Resolve-WaechterDatenOrdner -DatenOrdner '%WAECHTERTEST_FIX%\daten' -IstAdmin $false -BenutzerStandardOrdner $lokalStd -AdminInitialisierung $nie
        Assert-WaechterGleich 0 $r.ExitCode ('%WAECHTERTEST_FIX%\daten: ' + $r.Fehler)
        Assert-WaechterGleichExakt (Join-Path $ordner 'daten') $r.Pfad 'einmal ersetzt'
        Assert-WaechterWahr ($r.Angelegt -and [System.IO.Directory]::Exists((Join-Path $ordner 'daten'))) 'angelegt unter tests\fixtures'

        $vorher = $t30Zugriffe.Count
        $abgelehnt = @(($ordner + '\%WAECHTERTEST_P1%'), ($ordner + '\100%'), '%WAECHTERTEST_GIBTESNICHT%\repo', ($ordner + '\%WAECHTERTEST_Y1%'))
        $r = Resolve-WaechterProjektPfade -Pfade $abgelehnt
        Assert-WaechterGleich 0 @($r.Gueltig).Count ('nichts gueltig: ' + (@($r.Gueltig) -join ' / '))
        Assert-WaechterGleich $abgelehnt.Count @($r.Hinweise | Where-Object { $_.StartsWith('Projektpfad uebersprungen: ', [System.StringComparison]::Ordinal) -and $_.Contains($grund) }).Count ('je Eintrag ein Hinweis mit Grund: ' + (@($r.Hinweise) -join ' / '))
        Assert-WaechterGleich $vorher $t30Zugriffe.Count 'uebersprungen ohne jeden Zugriff'
        $anders = Join-Path $ordner 'projekt-anders'
        $r = Resolve-WaechterProjektPfade -Pfade @(($ordner + '\%WAECHTERTEST_P2%'), '%WAECHTERTEST_FIX%\projekt-anders')
        Assert-WaechterGleichExakt $anders (@($r.Gueltig) -join '|') 'einmal ersetzt, ohne Doppelte'
        $neu = $t30Zugriffe.GetRange($vorher, $t30Zugriffe.Count - $vorher)
        $ordnerZugriffe = Get-SchutzZugriffe $neu 'ORDNER'
        Assert-WaechterGleich 2 $ordnerZugriffe.Count ('Ordnerpruefungen: ' + ($ordnerZugriffe -join ' / '))
        foreach ($o in $ordnerZugriffe) { Assert-WaechterGleichExakt $anders $o 'Ordnerpruefung genau auf dem verwendeten Pfad' }
        $temp = [Environment]::ExpandEnvironmentVariables('%TEMP%').Trim([char[]]@([char]32, [char]9, [char]34))
        if ($temp.Length -gt 3) { $temp = $temp.TrimEnd([char]'\') }
        if ($temp.IndexOf([char]'%') -lt 0 -and [System.IO.Directory]::Exists($temp)) {
            $r = Resolve-WaechterProjektPfade -Pfade @('%TEMP%')
            Assert-WaechterGleich $temp (@($r.Gueltig) -join '|') ('%TEMP% gueltig: ' + (@($r.Hinweise) -join ' / '))
        }

        Assert-WaechterWahr ($null -eq (Get-WaechterKurznameGrund -Pfad $anders)) 'ohne ~: kein Grund'
        $lang = Join-Path $ordner 'langer-name-%WAECHTERTEST_K%'
        [void][System.IO.Directory]::CreateDirectory($lang)
        [System.IO.File]::WriteAllText((Join-Path $lang 'x.json'), '{}')
        [void][System.IO.Directory]::CreateDirectory((Join-Path $ordner 'langer-name-anders'))
        $kurzName = $null
        try { $kurzName = [string](New-Object -ComObject Scripting.FileSystemObject).GetFolder($lang).ShortName } catch { $kurzName = $null }
        $kurz = $null; $voll = $null
        if (-not [string]::IsNullOrEmpty($kurzName)) {
            $kurz = Join-Path $ordner $kurzName
            try { $voll = [System.IO.Path]::GetFullPath($kurz) } catch { $voll = $null }
        }
        if ($null -ne $kurz -and $kurz.IndexOf([char]'~') -ge 0 -and $kurz.IndexOf([char]'%') -lt 0 -and $null -ne $voll -and $voll.IndexOf([char]'%') -ge 0) {
            Assert-WaechterGleichExakt $kurzGrund ([string](Get-WaechterKurznameGrund -Pfad $kurz)) ('Kurzname erkannt: ' + $kurz)
            $r = Resolve-WaechterProjektPfade -Pfade @($kurz)
            Assert-WaechterGleich 0 @($r.Gueltig).Count ('Kurzname nicht verwendet: ' + (@($r.Gueltig) -join ' / '))
            Assert-WaechterGleich 1 @($r.Hinweise | Where-Object { $_.Contains($kurzGrund) }).Count ('Hinweis: ' + (@($r.Hinweise) -join ' / '))
            $b = Resolve-WaechterBerichtPfad -Pfad ($kurz + '\x.json')
            Assert-WaechterWahr ((-not $b.Ok) -and ([string]$b.Fehler).Contains($kurzGrund)) ('Bericht ueber den Kurznamen: ' + $b.Fehler)
            $r = Resolve-WaechterDatenOrdner -DatenOrdner $kurz -IstAdmin $false -BenutzerStandardOrdner $lokalStd -AdminInitialisierung $nie
            Assert-WaechterWahr ($r.ExitCode -eq 2 -and ([string]$r.Fehler).Contains($kurzGrund)) ('Datenordner ueber den Kurznamen: ' + $r.Fehler)
        }

        foreach ($z in $t30Zugriffe) { Assert-WaechterFalsch ($z.IndexOf([char]'%') -ge 0) ('Zugriff auf einen Pfad mit %: ' + $z) }
        Assert-SchutzNurLokaleZugriffe $t30Zugriffe $t30Netz
    } finally {
        foreach ($n in $variablen.Keys) { [Environment]::SetEnvironmentVariable($n, $null, $prozess) }
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_NETZPFAD', $null, $prozess)
        Clear-WaechterNetzwerkCache
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Parameter -Ausschluesse: nur absolute Pfade, kein % nach dem Ersetzen, kein 8.3-Kurzname mit % dahinter; Netzwerkpfade nur als Text (Stubs)' -Skript {
    $ordner = New-WaechterTestOrdner 'ausschluss'
    $prozess = [System.EnvironmentVariableTarget]::Process
    . $script:SchutzNetzStubs
    try {
        if ($ordner.IndexOf([char]'%') -ge 0 -or $ordner.IndexOf([char]'~') -ge 0) { Skip-WaechterTest ('Testordner enthaelt selbst % oder ~: ' + $ordner) }
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_K', 'anders', $prozess)
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_FIX', $ordner, $prozess)
        $grund = [string]$script:WaechterProzentGrund
        $kurzGrund = [string]$script:WaechterKurznameProzentGrund
        $tilde = Join-Path $ordner 'name~mit-tilde'
        [void][System.IO.Directory]::CreateDirectory($tilde)
        $netzLw = $t30Netz + ':\freigabe\alt~3'
        $r = Resolve-WaechterAusschluesse -Eintraege @(('  "' + $tilde + '"  '), '\\server.example.invalid\freigabe\alt~1', $netzLw, ($ordner + '\gibt-es-nicht~2'), '%WAECHTERTEST_FIX%\x', '')
        Assert-WaechterWahr ($null -eq $r.Fehler) ('gueltig: ' + $r.Fehler)
        $erwartet = $tilde + '|\\server.example.invalid\freigabe\alt~1|' + $netzLw + '|' + $ordner + '\gibt-es-nicht~2|' + $ordner + '\x'
        Assert-WaechterGleichExakt $erwartet (@($r.Gueltig) -join '|') 'uebernommen wie geprueft'
        Assert-SchutzNurLokaleZugriffe $t30Zugriffe $t30Netz
        $uebernommen = @(Set-WaechterAusschluesse -Pfade ([string[]]$r.Gueltig))
        Assert-WaechterGleich $erwartet ($uebernommen -join '|') 'Set-WaechterAusschluesse: Liste unveraendert'
        $aktiv = [System.Collections.Generic.HashSet[string]]::new([string[]]@(Get-WaechterStandardAusschluesse), [System.StringComparer]::OrdinalIgnoreCase)
        foreach ($g in @($r.Gueltig)) { Assert-WaechterWahr $aktiv.Contains($g) ('Update-WaechterAusschluesse: unveraendert ausgeschlossen: ' + $g + ' (aktiv: ' + (@(Get-WaechterStandardAusschluesse) -join ' / ') + ')') }
        Assert-SchutzNurLokaleZugriffe $t30Zugriffe $t30Netz
        foreach ($a in @('relativ\ordner', ($ordner + '\100%'), '%WAECHTERTEST_GIBTESNICHT%\x')) {
            $r = Resolve-WaechterAusschluesse -Eintraege @($tilde, $a)
            Assert-WaechterWahr (([string]$r.Fehler).StartsWith('-Ausschluesse: ', [System.StringComparison]::Ordinal)) ('abgelehnt: ' + $a + ' - ' + $r.Fehler)
            Assert-WaechterGleich 0 @($r.Gueltig).Count ('nichts uebernommen: ' + $a)
        }
        Assert-WaechterWahr ([string](Resolve-WaechterAusschluesse -Eintraege @(($ordner + '\100%'))).Fehler).Contains($grund) 'Grund bei %'
        $lang = Join-Path $ordner 'langer-name-%WAECHTERTEST_K%'
        [void][System.IO.Directory]::CreateDirectory($lang)
        [void][System.IO.Directory]::CreateDirectory((Join-Path $ordner 'langer-name-anders'))
        $kurzName = $null
        try { $kurzName = [string](New-Object -ComObject Scripting.FileSystemObject).GetFolder($lang).ShortName } catch { $kurzName = $null }
        $kurz = $null; $voll = $null
        if (-not [string]::IsNullOrEmpty($kurzName)) { $kurz = Join-Path $ordner $kurzName; try { $voll = [System.IO.Path]::GetFullPath($kurz) } catch { $voll = $null } }
        if ($null -ne $kurz -and $kurz.IndexOf([char]'~') -ge 0 -and $kurz.IndexOf([char]'%') -lt 0 -and $null -ne $voll -and $voll.IndexOf([char]'%') -ge 0) {
            $r = Resolve-WaechterAusschluesse -Eintraege @($kurz)
            Assert-WaechterWahr ([string]$r.Fehler).Contains($kurzGrund) ('Kurzname abgelehnt: ' + $r.Fehler)
            Assert-WaechterGleich 0 @($r.Gueltig).Count 'Kurzname nicht uebernommen'
        }
        Assert-SchutzNurLokaleZugriffe $t30Zugriffe $t30Netz
    } finally {
        [void](Set-WaechterAusschluesse -Pfade $null)
        foreach ($n in @('WAECHTERTEST_K', 'WAECHTERTEST_FIX', 'WAECHTERTEST_NETZPFAD')) { [Environment]::SetEnvironmentVariable($n, $null, $prozess) }
        Clear-WaechterNetzwerkCache
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Mehrdeutige Namen an jeder Stelle eines Parameterpfads: nie verwendet, nie angefasst, nichts angelegt; ohne das Zeichen laeuft derselbe Pfad (Stubs)' -Skript {
    $ordner = New-WaechterTestOrdner 'mehrdeutig'
    . $script:SchutzNetzStubs
    try {
        $selbst = Split-WaechterLokalPfad $ordner -MitGrund
        if ($ordner.IndexOf([char]'%') -ge 0 -or $ordner.IndexOf([char]'~') -ge 0 -or $null -eq $selbst -or $null -ne $selbst.Mehrdeutig) { Skip-WaechterTest ('Testordner selbst nicht eindeutig: ' + $ordner) }
        $kennung = [string]$script:WaechterMehrdeutigGrund
        Assert-WaechterWahr ($kennung.Length -gt 0) 'Grund definiert (lib\Common.ps1)'
        $nbsp = [string][char]0xA0
        $nel = [string][char]0x85
        $roh = [char[]]@([char]0xA0, [char]0x85)
        $varianten = {
            param([string]$Eltern, [string]$Name)
            return @(
                [pscustomobject]@{ Text = ($Eltern + '.\' + $Name); Code = 'U+002E' }
                [pscustomobject]@{ Text = ($Eltern + '..\' + $Name); Code = 'U+002E' }
                [pscustomobject]@{ Text = ($Eltern + ' \' + $Name); Code = 'U+0020' }
                [pscustomobject]@{ Text = ($Eltern + $nbsp + '\' + $Name); Code = 'U+00A0' }
                [pscustomobject]@{ Text = ($Eltern + $nel + '\' + $Name); Code = 'U+0085' }
                [pscustomobject]@{ Text = ($Eltern + '\' + $Name + '.'); Code = 'U+002E' }
                [pscustomobject]@{ Text = ($Eltern + '\' + $Name + ' \'); Code = 'U+0020' }
                [pscustomobject]@{ Text = ($Eltern + '\' + $Name + $nbsp); Code = 'U+00A0' }
                [pscustomobject]@{ Text = ($Eltern + '\' + $Name + $nel); Code = 'U+0085' }
                [pscustomobject]@{ Text = ('  "' + $Eltern + '\' + $Name + '."  '); Code = 'U+002E' }
            )
        }
        $pruefeMeldung = {
            param([string]$Meldung, $Variante, [string]$Was)
            $z = Split-WaechterLokalPfad $Variante.Text -MitGrund
            Assert-WaechterWahr ($null -ne $z -and $null -ne $z.Mehrdeutig) ($Was + ': Kern-As Helfer erkennt den Namen als mehrdeutig')
            $erwartet = Get-WaechterMehrdeutigText -Grund ([string]$z.Mehrdeutig)
            Assert-WaechterWahr ($Meldung.Contains($erwartet) -and $Meldung.Contains($kennung) -and $Meldung.Contains($Variante.Code)) ($Was + ': Grund genannt (' + $erwartet + '): ' + $Meldung)
            Assert-WaechterWahr ($Meldung.IndexOfAny($roh) -lt 0) ($Was + ': Zeichen nur als Code sichtbar: ' + (ConvertTo-WaechterAnzeigeText $Meldung))
        }
        $bestand = {
            $s = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
            foreach ($e in [System.IO.Directory]::GetFileSystemEntries(('\\?\' + $ordner), '*', [System.IO.SearchOption]::AllDirectories)) { [void]$s.Add($e) }
            return , $s
        }
        $gibtEs = { param([string]$Pfad) return ([System.IO.Directory]::Exists('\\?\' + $Pfad) -or [System.IO.File]::Exists('\\?\' + $Pfad)) }
        $proj = Join-Path $ordner 'proj'
        $projX = Join-Path $proj 'x'
        [void][System.IO.Directory]::CreateDirectory($projX)
        $std = Join-Path $ordner 'std'
        $berichte = Join-Path $std 'Berichte'
        [void][System.IO.Directory]::CreateDirectory($berichte)
        $bericht = Join-Path $berichte 'x.json'
        [System.IO.File]::WriteAllText($bericht, '{}')
        $daten = Join-Path $ordner 'daten'
        $lokalStd = Join-Path $ordner 'lokal-std'
        $initAufrufe = [System.Collections.Generic.List[string]]::new()
        $initOk = { $initAufrufe.Add('init'); [pscustomobject]@{ Ok = $true; Pfad = $null; Grund = $null; Meldungen = [string[]]@() } }.GetNewClosure()
        $nie = { throw 'Initialisierung darf hier nicht laufen' }

        $bestandVorher = & $bestand
        $vorher = $t30Zugriffe.Count
        foreach ($v in (& $varianten $proj 'x')) {
            $was = '-ProjektPfade ' + (ConvertTo-WaechterAnzeigeText $v.Text)
            $r = Resolve-WaechterProjektPfade -Pfade @($v.Text)
            Assert-WaechterGleich 0 @($r.Gueltig).Count ($was + ': nicht verwendet (' + (@($r.Gueltig) -join ' / ') + ')')
            $h = [string[]]@($r.Hinweise)
            Assert-WaechterGleich 1 $h.Count ($was + ': ein Hinweis')
            Assert-WaechterWahr ($h[0].StartsWith('Projektpfad uebersprungen: ', [System.StringComparison]::Ordinal)) ($was + ': ' + $h[0])
            & $pruefeMeldung $h[0] $v $was
        }
        Assert-WaechterGleich $vorher $t30Zugriffe.Count '-ProjektPfade: uebersprungen ohne jeden Zugriff'
        Assert-WaechterWahr ((& $bestand).SetEquals($bestandVorher)) '-ProjektPfade: nichts angelegt'
        $r = Resolve-WaechterProjektPfade -Pfade @($projX, ($projX + ' '), ($projX + '\'))
        Assert-WaechterGleichExakt $projX (@($r.Gueltig) -join '|') ('ohne das Zeichen gueltig: ' + (@($r.Hinweise) -join ' / '))

        $bestandVorher = & $bestand
        $vorher = $t30Zugriffe.Count
        foreach ($v in (& $varianten $berichte 'x.json')) {
            $was = '-BerichtPfad ' + (ConvertTo-WaechterAnzeigeText $v.Text)
            $b = Resolve-WaechterBerichtPfad -Pfad $v.Text
            Assert-WaechterWahr ((-not $b.Ok) -and $null -eq $b.Pfad) ($was + ': nicht gelesen')
            Assert-WaechterWahr ([string]$b.Fehler).StartsWith('-BerichtPfad wird nicht gelesen: ', [System.StringComparison]::Ordinal) ($was + ': ' + $b.Fehler)
            & $pruefeMeldung ([string]$b.Fehler) $v $was
        }
        Assert-WaechterGleich $vorher $t30Zugriffe.Count '-BerichtPfad: abgelehnt ohne jeden Zugriff'
        foreach ($v in (& $varianten $berichte 'x.json')) {
            $was = 'Admin -BerichtPfad ' + (ConvertTo-WaechterAnzeigeText $v.Text)
            $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $v.Text -AdminInitialisierung $initOk
            Assert-WaechterGleich 2 $r.ExitCode ($was + ': ' + $r.Fehler)
            Assert-WaechterWahr ([string]$r.Fehler).StartsWith('Admin-Lauf: -BerichtPfad wird nicht gelesen: ', [System.StringComparison]::Ordinal) ($was + ': ' + $r.Fehler)
            & $pruefeMeldung ([string]$r.Fehler) $v $was
        }
        Assert-WaechterGleich 0 $initAufrufe.Count 'Admin -BerichtPfad: abgelehnt vor der Initialisierung'
        foreach ($z in $t30Zugriffe.GetRange($vorher, $t30Zugriffe.Count - $vorher)) { Assert-WaechterFalsch ($z.IndexOf('Berichte', [System.StringComparison]::OrdinalIgnoreCase) -ge 0) ('Bericht angefasst: ' + $z) }
        Assert-WaechterWahr ((& $bestand).SetEquals($bestandVorher)) '-BerichtPfad: nichts angelegt'
        $b = Resolve-WaechterBerichtPfad -Pfad $bericht
        Assert-WaechterWahr $b.Ok ('ohne das Zeichen: ' + $b.Fehler)
        Assert-WaechterGleichExakt $bericht $b.Pfad 'gelesen wird genau der gepruefte Bericht'
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $b.Pfad -AdminInitialisierung $initOk
        Assert-WaechterGleich 0 $r.ExitCode ('Admin-Lauf ohne das Zeichen: ' + $r.Fehler)
        Assert-WaechterGleichExakt $bericht $r.BerichtPfad 'Admin-Lauf: derselbe Bericht'

        $initAufrufe.Clear()
        [void][System.IO.Directory]::CreateDirectory($daten)
        $bestandVorher = & $bestand
        $vorher = $t30Zugriffe.Count
        foreach ($v in (& $varianten $daten 'neu')) {
            foreach ($admin in @($false, $true)) {
                $was = '-DatenOrdner ' + (ConvertTo-WaechterAnzeigeText $v.Text) + ' (Admin ' + $admin + ')'
                $r = Resolve-WaechterDatenOrdner -DatenOrdner $v.Text -IstAdmin $admin -AdminStandardOrdner $std -BenutzerStandardOrdner $lokalStd -AdminInitialisierung $initOk
                Assert-WaechterGleich 2 $r.ExitCode ($was + ': ' + $r.Fehler)
                Assert-WaechterWahr ([string]$r.Fehler).StartsWith('-DatenOrdner wird nicht verwendet: ', [System.StringComparison]::Ordinal) ($was + ': ' + $r.Fehler)
                & $pruefeMeldung ([string]$r.Fehler) $v $was
                Assert-WaechterWahr ((-not $r.Angelegt) -and $null -eq $r.Pfad) ($was + ': nichts angelegt, kein Datenordner')
            }
            $was = 'Standardordner ' + (ConvertTo-WaechterAnzeigeText $v.Text)
            $r = Resolve-WaechterDatenOrdner -DatenOrdner $null -IstAdmin $false -BenutzerStandardOrdner $v.Text -AdminInitialisierung $nie
            Assert-WaechterGleich 1 $r.ExitCode ($was + ': ' + $r.Fehler)
            Assert-WaechterWahr ([string]$r.Fehler).StartsWith('Standard-Datenordner wird nicht verwendet: ', [System.StringComparison]::Ordinal) ($was + ': ' + $r.Fehler)
            & $pruefeMeldung ([string]$r.Fehler) $v $was
            $r = Resolve-WaechterDatenOrdner -DatenOrdner $null -IstAdmin $true -AdminStandardOrdner $v.Text -AdminInitialisierung $initOk
            Assert-WaechterGleich 1 $r.ExitCode ('Admin-' + $was + ': ' + $r.Fehler)
            & $pruefeMeldung ([string]$r.Fehler) $v ('Admin-' + $was)
            Assert-WaechterWahr ((-not $r.Angelegt) -and $null -eq $r.Pfad) ('Admin-' + $was + ': nichts angelegt')
        }
        Assert-WaechterGleich 0 $initAufrufe.Count 'Initialisierung nie aufgerufen'
        Assert-WaechterGleich $vorher $t30Zugriffe.Count '-DatenOrdner/Standardordner: abgelehnt ohne jeden Zugriff'
        Assert-WaechterWahr ((& $bestand).SetEquals($bestandVorher)) 'nichts angelegt'
        Assert-WaechterFalsch (& $gibtEs (Join-Path $daten 'neu')) 'beim Nachbarn nichts angelegt'
        $neu = Join-Path $daten 'neu'
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $neu -IstAdmin $false -BenutzerStandardOrdner $lokalStd -AdminInitialisierung $nie
        Assert-WaechterGleich 0 $r.ExitCode ('-DatenOrdner ohne das Zeichen: ' + $r.Fehler)
        Assert-WaechterGleichExakt $neu $r.Pfad 'derselbe Ordner'
        Assert-WaechterWahr ($r.Angelegt -and [System.IO.Directory]::Exists($neu)) 'angelegt unter tests\fixtures'
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $null -IstAdmin $false -BenutzerStandardOrdner $lokalStd -AdminInitialisierung $nie
        Assert-WaechterGleich 0 $r.ExitCode ('Standardordner ohne das Zeichen: ' + $r.Fehler)
        Assert-WaechterGleichExakt $lokalStd $r.Pfad 'Standardordner verwendet'

        $aus = Join-Path $ordner 'aus'
        $bestandVorher = & $bestand
        $vorher = $t30Zugriffe.Count
        foreach ($v in (& $varianten $aus 'x')) {
            $was = '-Ausschluesse ' + (ConvertTo-WaechterAnzeigeText $v.Text)
            $r = Resolve-WaechterAusschluesse -Eintraege @($projX, $v.Text)
            Assert-WaechterWahr ([string]$r.Fehler).StartsWith('-Ausschluesse: ', [System.StringComparison]::Ordinal) ($was + ': ' + $r.Fehler)
            & $pruefeMeldung ([string]$r.Fehler) $v $was
            Assert-WaechterGleich 0 @($r.Gueltig).Count ($was + ': nichts uebernommen')
        }
        Assert-WaechterGleich $vorher $t30Zugriffe.Count '-Ausschluesse: abgelehnt ohne jeden Zugriff'
        Assert-WaechterWahr ((& $bestand).SetEquals($bestandVorher)) '-Ausschluesse: nichts angelegt'
        $sauber = Join-Path $aus 'x'
        $r = Resolve-WaechterAusschluesse -Eintraege @($sauber)
        Assert-WaechterWahr ($null -eq $r.Fehler) ('gueltig: ' + $r.Fehler)
        Assert-WaechterGleichExakt $sauber (@($r.Gueltig) -join '|') 'uebernommen wie geprueft'
        $uebernommen = @(Set-WaechterAusschluesse -Pfade ([string[]]$r.Gueltig))
        Assert-WaechterGleich $sauber ($uebernommen -join '|') 'Set-WaechterAusschluesse: Liste unveraendert'
        [void](Set-WaechterAusschluesse -Pfade $null)

        $mitte = @(
            [pscustomobject]@{ Name = 'daten3 '; Nachbar = 'daten3'; Code = 'U+0020' }
            [pscustomobject]@{ Name = 'daten4..'; Nachbar = 'daten4'; Code = 'U+002E' }
            [pscustomobject]@{ Name = ('mitte' + $nbsp); Nachbar = 'mitte'; Code = 'U+00A0' }
            [pscustomobject]@{ Name = 'mitte '; Nachbar = 'mitte'; Code = 'U+0020' }
        )
        foreach ($m in $mitte) { [void][System.IO.Directory]::CreateDirectory((Join-Path $ordner $m.Nachbar)) }
        $initAufrufe.Clear()
        $bestandVorher = & $bestand
        $vorher = $t30Zugriffe.Count
        foreach ($m in $mitte) {
            $weg = $ordner + '\' + $m.Name + '\x'
            $v = [pscustomobject]@{ Text = $weg; Code = $m.Code }
            $vb = [pscustomobject]@{ Text = ($weg + '.json'); Code = $m.Code }
            $anzeige = ConvertTo-WaechterAnzeigeText $weg
            foreach ($admin in @($false, $true)) {
                $was = 'Mitte -DatenOrdner ' + $anzeige + ' (Admin ' + $admin + ')'
                $r = Resolve-WaechterDatenOrdner -DatenOrdner $weg -IstAdmin $admin -AdminStandardOrdner $std -BenutzerStandardOrdner $lokalStd -AdminInitialisierung $initOk
                Assert-WaechterGleich 2 $r.ExitCode ($was + ': ' + $r.Fehler)
                Assert-WaechterWahr ([string]$r.Fehler).StartsWith('-DatenOrdner wird nicht verwendet: ', [System.StringComparison]::Ordinal) ($was + ': ' + $r.Fehler)
                & $pruefeMeldung ([string]$r.Fehler) $v $was
                Assert-WaechterWahr ((-not $r.Angelegt) -and $null -eq $r.Pfad) ($was + ': nichts angelegt, kein Datenordner')
            }
            $was = 'Mitte -BerichtPfad ' + $anzeige
            $b = Resolve-WaechterBerichtPfad -Pfad $vb.Text
            Assert-WaechterWahr ((-not $b.Ok) -and $null -eq $b.Pfad -and ([string]$b.Fehler).StartsWith('-BerichtPfad wird nicht gelesen: ', [System.StringComparison]::Ordinal)) ($was + ': ' + $b.Fehler)
            & $pruefeMeldung ([string]$b.Fehler) $vb $was
            $was = 'Mitte -ProjektPfade ' + $anzeige
            $h = [string[]]@((Resolve-WaechterProjektPfade -Pfade @($weg)).Hinweise)
            Assert-WaechterWahr ($h.Count -eq 1 -and $h[0].StartsWith('Projektpfad uebersprungen: ', [System.StringComparison]::Ordinal)) ($was + ': ' + ($h -join ' / '))
            & $pruefeMeldung $h[0] $v $was
            $was = 'Mitte -Ausschluesse ' + $anzeige
            $r = Resolve-WaechterAusschluesse -Eintraege @($projX, $weg)
            Assert-WaechterWahr (([string]$r.Fehler).StartsWith('-Ausschluesse: ', [System.StringComparison]::Ordinal) -and @($r.Gueltig).Count -eq 0) ($was + ': ' + $r.Fehler)
            & $pruefeMeldung ([string]$r.Fehler) $v $was
        }
        Assert-WaechterGleich $vorher $t30Zugriffe.Count 'Mitte: abgelehnt ohne jeden Zugriff'
        foreach ($m in $mitte) {
            $vb = [pscustomobject]@{ Text = ($ordner + '\' + $m.Name + '\x.json'); Code = $m.Code }
            $was = 'Mitte Admin -BerichtPfad ' + (ConvertTo-WaechterAnzeigeText $vb.Text)
            $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $vb.Text -AdminInitialisierung $initOk
            Assert-WaechterWahr ($r.ExitCode -eq 2 -and ([string]$r.Fehler).StartsWith('Admin-Lauf: -BerichtPfad wird nicht gelesen: ', [System.StringComparison]::Ordinal)) ($was + ': ' + $r.Fehler)
            & $pruefeMeldung ([string]$r.Fehler) $vb $was
        }
        foreach ($z in $t30Zugriffe.GetRange($vorher, $t30Zugriffe.Count - $vorher)) {
            foreach ($m in $mitte) { Assert-WaechterFalsch ($z.IndexOf(('\' + $m.Nachbar), [System.StringComparison]::OrdinalIgnoreCase) -ge 0) ('Mitte: Weg angefasst: ' + (ConvertTo-WaechterAnzeigeText $z)) }
        }
        Assert-WaechterGleich 0 $initAufrufe.Count 'Mitte: Initialisierung nie aufgerufen'
        Assert-WaechterWahr ((& $bestand).SetEquals($bestandVorher)) 'Mitte: nichts angelegt'
        foreach ($m in $mitte) {
            Assert-WaechterFalsch (& $gibtEs ($ordner + '\' + $m.Name)) ('Mitte: Ordner mit dem Zeichen nicht angelegt: ' + (ConvertTo-WaechterAnzeigeText $m.Name))
            Assert-WaechterFalsch (& $gibtEs ($ordner + '\' + $m.Nachbar + '\x')) ('Mitte: beim Nachbarn nichts angelegt: ' + $m.Nachbar + '\x')
        }
        Assert-SchutzNurLokaleZugriffe $t30Zugriffe $t30Netz
    } finally {
        [void](Set-WaechterAusschluesse -Pfade $null)
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_NETZPFAD', $null, [System.EnvironmentVariableTarget]::Process)
        Clear-WaechterNetzwerkCache
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Admin-Lauf legt den Datenordner an: jeder abgeleitete Elternordner wird vor Exists als Text geprueft (Stubs)' -Skript {
    $ordner = New-WaechterTestOrdner 'adminweg'
    try {
        $selbst = Split-WaechterLokalPfad $ordner -MitGrund
        if ($ordner.IndexOf([char]'%') -ge 0 -or $ordner.IndexOf([char]'~') -ge 0 -or $null -eq $selbst -or $null -ne $selbst.Mehrdeutig) { Skip-WaechterTest ('Testordner selbst nicht eindeutig: ' + $ordner) }
        $nbsp = [string][char]0xA0
        $nel = [string][char]0x85
        $roh = [char[]]@([char]0xA0, [char]0x85)
        $std = Join-Path $ordner 'ProgramData\ONIDEV\Shield'
        $initNie = { throw 'Initialisierung nur fuer den Standardordner' }
        function Get-WaechterParameterPfad { param([AllowNull()][string]$Pfad, [switch]$OhneErsetzen) return [pscustomobject]@{ Text = $Pfad; Anzeige = (Get-WaechterKurztext $Pfad 400); Grund = $null } }
        function Get-WaechterNetzwerkPruefung { param([AllowNull()][string]$Pfad, [int]$Tiefe = 0) return (New-WaechterNetzErgebnis -Pfad $Pfad -Ok $true -Normiert $Pfad -Existiert $false) }
        $f52Schutz = [System.Collections.Generic.List[string]]::new()
        function Get-WaechterOrdnerSchutz {
            param([string]$Pfad, [switch]$Vorfahr, [switch]$MitEltern)
            $f52Schutz.Add($Pfad)
            return [pscustomobject]@{ Pfad = $Pfad; Existiert = $true; IstOrdner = $true; Umleitung = $null; Besitzer = 'S-1-5-21-0-0-0-1001'; BesitzerOk = $false; Geschuetzt = $false; Schreibende = [string[]]@(); Ok = $false; Grund = 'Test-Stub: ungeschuetzt' }
        }
        foreach ($n in @('daten3', 'daten4', 'daten5', 'daten6', 'daten7')) { [void][System.IO.Directory]::CreateDirectory((Join-Path $ordner $n)) }
        $bestand = {
            $s = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
            foreach ($e in [System.IO.Directory]::GetFileSystemEntries(('\\?\' + $ordner), '*', [System.IO.SearchOption]::AllDirectories)) { [void]$s.Add($e) }
            return , $s
        }
        $bestandVorher = & $bestand
        $faelle = @(
            [pscustomobject]@{ Pfad = ($ordner + '\daten3 \x'); Code = 'U+0020' }
            [pscustomobject]@{ Pfad = ($ordner + '\daten4..\x'); Code = 'U+002E' }
            [pscustomobject]@{ Pfad = ($ordner + '\daten5' + $nbsp + '\x'); Code = 'U+00A0' }
            [pscustomobject]@{ Pfad = ($ordner + '\daten6' + $nel + '\x'); Code = 'U+0085' }
            [pscustomobject]@{ Pfad = ($ordner + '\daten7 \y\z'); Code = 'U+0020' }
        )
        foreach ($f in $faelle) {
            $was = ConvertTo-WaechterAnzeigeText $f.Pfad
            $r = Resolve-WaechterDatenOrdner -DatenOrdner $f.Pfad -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initNie
            $t = [string]$r.Fehler
            Assert-WaechterGleich 2 $r.ExitCode ($was + ': ' + (ConvertTo-WaechterAnzeigeText $t))
            Assert-WaechterWahr ($t.StartsWith('Admin-Lauf: Der Datenordner ', [System.StringComparison]::Ordinal) -and $t.Contains('laege in einem ungeschuetzten Ordner') -and $t.Contains([string]$script:WaechterMehrdeutigGrund) -and $t.Contains($f.Code)) ($was + ': ' + (ConvertTo-WaechterAnzeigeText $t))
            Assert-WaechterWahr ($t.IndexOfAny($roh) -lt 0) ($was + ': Zeichen nur als Code sichtbar')
            Assert-WaechterFalsch $r.Angelegt ($was + ': nichts angelegt')
            Assert-WaechterGleich 0 $f52Schutz.Count ($was + ': Schutzpruefung nie aufgerufen (sie traefe den Nachbarn): ' + (($f52Schutz.ToArray() | ForEach-Object { ConvertTo-WaechterAnzeigeText $_ }) -join ' / '))
        }
        Assert-WaechterWahr ((& $bestand).SetEquals($bestandVorher)) 'nichts angelegt'
        $r = Resolve-WaechterDatenOrdner -DatenOrdner ($ordner + '\neu\x') -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initNie
        Assert-WaechterGleich 2 $r.ExitCode ('Gegenprobe: ' + $r.Fehler)
        Assert-WaechterWahr ([string]$r.Fehler).Contains('Test-Stub: ungeschuetzt') ('Gegenprobe ueber die Schutzpruefung: ' + $r.Fehler)
        Assert-WaechterGleich 1 $f52Schutz.Count ('Gegenprobe: eine Schutzpruefung: ' + ($f52Schutz.ToArray() -join ' / '))
        Assert-WaechterGleichExakt $ordner $f52Schutz[0] 'Gegenprobe: naechster vorhandener Elternordner'
        Assert-WaechterWahr ((& $bestand).SetEquals($bestandVorher)) 'Gegenprobe: nichts angelegt (ungeschuetzt)'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Admin-Datenordner: mehrdeutige Namen in Berichte/Quarantaene werden abgelehnt, bevor Besitzer und ACL gelesen werden (Stubs)' -Skript {
    $ordner = New-WaechterTestOrdner 'inhaltname'
    try {
        $selbst = Split-WaechterLokalPfad $ordner -MitGrund
        if ($ordner.IndexOf([char]'%') -ge 0 -or $ordner.IndexOf([char]'~') -ge 0 -or $null -eq $selbst -or $null -ne $selbst.Mehrdeutig) { Skip-WaechterTest ('Testordner selbst nicht eindeutig: ' + $ordner) }
        $nbsp = [string][char]0xA0
        $nel = [string][char]0x85
        $roh = [char[]]@([char]0xA0, [char]0x85)
        $std = Join-Path $ordner 'ProgramData\ONIDEV\Shield'
        $initNie = { throw 'Initialisierung nur fuer den Standardordner' }
        $eigen = Join-Path $ordner 'eigen'
        $berichte = Join-Path $eigen 'Berichte'; [void][System.IO.Directory]::CreateDirectory($berichte)
        $quarantaene = Join-Path $eigen 'Quarantaene'; [void][System.IO.Directory]::CreateDirectory($quarantaene)
        function Get-WaechterOrdnerSchutz {
            param([string]$Pfad, [switch]$Vorfahr, [switch]$MitEltern)
            return [pscustomobject]@{ Pfad = $Pfad; Existiert = $true; IstOrdner = $true; Umleitung = $null; Besitzer = 'S-1-5-32-544'; BesitzerOk = $true; Geschuetzt = $true; Schreibende = [string[]]@(); Ok = $true; Grund = $null }
        }
        $g52Geprueft = [System.Collections.Generic.List[string]]::new()
        function Get-WaechterEintragSchutz { param([string]$Pfad, [bool]$IstOrdner) $g52Geprueft.Add($Pfad); return [pscustomobject]@{ Ok = $true; Grund = $null } }
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $eigen -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initNie
        Assert-WaechterGleich 0 $r.ExitCode ('ohne solche Eintraege: ' + $r.Fehler)
        $faelle = @(
            [pscustomobject]@{ Ort = $berichte; Name = ('Bericht_20261206_000000.json' + $nbsp); Ordner = $false; Alt = $false }
            [pscustomobject]@{ Ort = $berichte; Name = ('Bericht_20261206_000001.json' + $nel); Ordner = $false; Alt = $false }
            [pscustomobject]@{ Ort = $berichte; Name = 'Bericht_20261206_000002.json.'; Ordner = $false; Alt = $true }
            [pscustomobject]@{ Ort = $berichte; Name = 'Bericht_20261206_000003.json '; Ordner = $false; Alt = $true }
            [pscustomobject]@{ Ort = $quarantaene; Name = ('q-20261206-0001' + $nbsp); Ordner = $true; Alt = $false }
            [pscustomobject]@{ Ort = $quarantaene; Name = ('q-20261206-0002' + $nel); Ordner = $true; Alt = $false }
            [pscustomobject]@{ Ort = $quarantaene; Name = 'q-20261206-0003.'; Ordner = $true; Alt = $true }
            [pscustomobject]@{ Ort = $quarantaene; Name = 'q-20261206-0004 '; Ordner = $true; Alt = $true }
        )
        foreach ($f in $faelle) {
            $e = $f.Ort + '\' + $f.Name
            $x = '\\?\' + $e
            $was = ConvertTo-WaechterAnzeigeText $e
            if ($f.Ordner) { [void][System.IO.Directory]::CreateDirectory($x) } else { [System.IO.File]::WriteAllText($x, '{}') }
            try {
                Assert-WaechterWahr ([System.IO.Directory]::Exists($x) -or [System.IO.File]::Exists($x)) ($was + ': exakt angelegt')
                $g52Geprueft.Clear()
                $inhalt = Get-WaechterDatenInhaltSchutz -Pfad $eigen
                Assert-WaechterFalsch $inhalt.Ok ($was + ': abgelehnt')
                Assert-WaechterGleichExakt $e ([string]$inhalt.Eintrag) ($was + ': Eintrag genannt')
                $grund = [string]$inhalt.Grund
                if ($f.Alt) { Assert-WaechterGleichExakt ('Name mit Punkt oder Leerzeichen am Ende: ' + $e) $grund ($was + ': bisheriger Text') }
                else {
                    $z = Split-WaechterLokalPfad $e -MitGrund -Roh
                    Assert-WaechterWahr ($null -ne $z -and $null -ne $z.Mehrdeutig) ($was + ': Kern-As Helfer erkennt den Namen als mehrdeutig')
                    Assert-WaechterGleichExakt ((Get-WaechterMehrdeutigText -Grund ([string]$z.Mehrdeutig)) + ': ' + (Get-WaechterKurztext $e 400)) $grund ($was + ': Grund')
                    Assert-WaechterWahr ($grund.IndexOfAny($roh) -lt 0) ($was + ': Zeichen nur als Code sichtbar')
                }
                foreach ($p in $g52Geprueft) { Assert-WaechterFalsch ([string]::Equals($p, $e, [System.StringComparison]::Ordinal)) ($was + ': Besitzer/ACL ueber den normalen Pfad gelesen') }
                $r = Resolve-WaechterDatenOrdner -DatenOrdner $eigen -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initNie
                Assert-WaechterGleich 2 $r.ExitCode ($was + ': Admin-Lauf')
                Assert-WaechterWahr ([string]$r.Fehler).Contains('enthaelt Daten') ($was + ': ' + (ConvertTo-WaechterAnzeigeText ([string]$r.Fehler)))
            } finally {
                if ($f.Ordner) { if ([System.IO.Directory]::Exists($x)) { [System.IO.Directory]::Delete($x, $false) } }
                elseif ([System.IO.File]::Exists($x)) { [System.IO.File]::Delete($x) }
            }
        }
        $r = Resolve-WaechterDatenOrdner -DatenOrdner $eigen -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $initNie
        Assert-WaechterGleich 0 $r.ExitCode ('Gegenprobe nach dem Entfernen: ' + $r.Fehler)
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name '8.3-Kurzname: der lange Name muss in allen Aufloesern dieselben Regeln bestehen (Punkt, Leerzeichen, U+00A0 am Ende, %, nicht aufloesbar; Stub)' -Skript {
    $ordner = New-WaechterTestOrdner 'kurzname'
    . $script:SchutzNetzStubs
    try {
        $selbst = Split-WaechterLokalPfad $ordner -MitGrund
        if ($ordner.IndexOf([char]'%') -ge 0 -or $ordner.IndexOf([char]'~') -ge 0 -or $null -eq $selbst -or $null -ne $selbst.Mehrdeutig) { Skip-WaechterTest ('Testordner selbst nicht eindeutig: ' + $ordner) }
        $roh = [char[]]@([char]0xA0, [char]0x85)
        $h8Karte = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        $h8Karte['N~1'] = 'n '
        $h8Karte['D~1'] = 'd.'
        $h8Karte['K~1'] = ('k' + [string][char]0xA0)
        $h8Karte['P~1'] = 'p%WAECHTERTEST_K%'
        $h8Karte['B~1'] = 'bericht.json '
        $h8Aufrufe = [System.Collections.Generic.List[string]]::new()
        $h8Lang = {
            param([string]$Pfad)
            $teile = $Pfad.Split([char]'\')
            for ($i = 0; $i -lt $teile.Length; $i++) {
                if ([string]::Equals($teile[$i], 'F~1', [System.StringComparison]::OrdinalIgnoreCase)) { throw 'Test-Stub: 8.3-Name nicht aufloesbar' }
                $l = $null
                if ($h8Karte.TryGetValue($teile[$i], [ref]$l)) { $teile[$i] = $l }
            }
            return ($teile -join '\')
        }
        function Get-WaechterLangerPfad { param([Parameter(Mandatory = $true)][string]$Pfad) $h8Aufrufe.Add($Pfad); return (& $h8Lang $Pfad) }
        $erwartet = {
            param([string]$Pfad)
            $l = $null
            try { $l = [string](& $h8Lang $Pfad) } catch { $l = $null }
            if ($null -eq $l) { return (Get-WaechterMehrdeutigText -Grund $script:WaechterKurznameNichtAufloesbarText) }
            if ($l.IndexOf([char]'%') -ge 0) { return [string]$script:WaechterKurznameProzentGrund }
            $z = Split-WaechterLokalPfad $l -MitGrund -Roh
            if ($null -eq $z -or $null -eq $z.Mehrdeutig) { return $null }
            return (Get-WaechterMehrdeutigText -Grund ([string]$z.Mehrdeutig + ', ' + $script:WaechterKurznameLangText))
        }
        foreach ($k in @('N~1', 'D~1', 'K~1', 'P~1', 'F~1', 'G~1')) {
            $d = Join-Path $ordner $k
            [void][System.IO.Directory]::CreateDirectory($d)
            [System.IO.File]::WriteAllText((Join-Path $d 'x.json'), '{}')
        }
        $ohne = Join-Path $ordner 'ohne'; [void][System.IO.Directory]::CreateDirectory($ohne)
        $std = Join-Path $ordner 'std'
        $berichte = Join-Path $std 'Berichte'; [void][System.IO.Directory]::CreateDirectory($berichte)
        foreach ($k in @('B~1', 'G~1')) { [System.IO.File]::WriteAllText((Join-Path $berichte $k), '{}') }
        $lokalStd = Join-Path $ordner 'lokal-std'
        $initAufrufe = [System.Collections.Generic.List[string]]::new()
        $initOk = { $initAufrufe.Add('init'); [pscustomobject]@{ Ok = $true; Pfad = $null; Grund = $null; Meldungen = [string[]]@() } }.GetNewClosure()
        $nie = { throw 'Initialisierung darf hier nicht laufen' }
        $bestand = {
            $s = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
            foreach ($e in [System.IO.Directory]::GetFileSystemEntries(('\\?\' + $ordner), '*', [System.IO.SearchOption]::AllDirectories)) { [void]$s.Add($e) }
            return , $s
        }
        $bestandVorher = & $bestand
        $meldungen = [System.Collections.Generic.List[string]]::new()
        foreach ($k in @('N~1', 'D~1', 'K~1', 'P~1', 'F~1')) {
            $kurz = Join-Path $ordner $k
            $g = & $erwartet $kurz
            Assert-WaechterWahr (-not [string]::IsNullOrEmpty($g)) ($k + ': Grund erwartet')
            $r = Resolve-WaechterProjektPfade -Pfade @($kurz)
            Assert-WaechterGleich 0 @($r.Gueltig).Count ($k + ' -ProjektPfade: nicht verwendet')
            Assert-WaechterGleichExakt ('Projektpfad uebersprungen: ' + $kurz + ' - ' + $g) (@($r.Hinweise) -join ' / ') ($k + ' -ProjektPfade')
            $meldungen.Add((@($r.Hinweise) -join ' / '))
            $bp = $kurz + '\x.json'
            $b = Resolve-WaechterBerichtPfad -Pfad $bp
            Assert-WaechterWahr ((-not $b.Ok) -and $null -eq $b.Pfad) ($k + ' -BerichtPfad: nicht gelesen')
            Assert-WaechterGleichExakt ('-BerichtPfad wird nicht gelesen: ' + $bp + ' - ' + (& $erwartet $bp)) ([string]$b.Fehler) ($k + ' -BerichtPfad')
            $meldungen.Add([string]$b.Fehler)
            $dp = $kurz + '\daten'
            foreach ($admin in @($false, $true)) {
                $r = Resolve-WaechterDatenOrdner -DatenOrdner $dp -IstAdmin $admin -AdminStandardOrdner $std -BenutzerStandardOrdner $lokalStd -AdminInitialisierung $initOk
                Assert-WaechterGleich 2 $r.ExitCode ($k + ' -DatenOrdner (Admin ' + $admin + '): ' + $r.Fehler)
                Assert-WaechterGleichExakt ('-DatenOrdner wird nicht verwendet: ' + $dp + ' - ' + (& $erwartet $dp) + '. Nur lokale Ordner ohne % sind erlaubt.') ([string]$r.Fehler) ($k + ' -DatenOrdner (Admin ' + $admin + ')')
                Assert-WaechterWahr ((-not $r.Angelegt) -and $null -eq $r.Pfad) ($k + ' -DatenOrdner: nichts angelegt')
                $meldungen.Add([string]$r.Fehler)
            }
            $r = Resolve-WaechterAusschluesse -Eintraege @($ohne, $kurz)
            Assert-WaechterGleichExakt ('-Ausschluesse: ' + $kurz + ' - ' + $g + '.') ([string]$r.Fehler) ($k + ' -Ausschluesse')
            Assert-WaechterGleich 0 @($r.Gueltig).Count ($k + ' -Ausschluesse: nichts uebernommen')
            $meldungen.Add([string]$r.Fehler)
        }
        $bk = Join-Path $berichte 'B~1'
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $bk -AdminInitialisierung $initOk
        Assert-WaechterGleich 2 $r.ExitCode ('Admin -BerichtPfad B~1: ' + $r.Fehler)
        Assert-WaechterGleichExakt ('Admin-Lauf: -BerichtPfad wird nicht gelesen: ' + $bk + ' - ' + (& $erwartet $bk)) ([string]$r.Fehler) 'Admin -BerichtPfad B~1'
        $meldungen.Add([string]$r.Fehler)
        Assert-WaechterGleich 0 $initAufrufe.Count 'abgelehnt vor der Initialisierung'
        foreach ($t in $meldungen) { Assert-WaechterWahr ($t.IndexOfAny($roh) -lt 0) ('Zeichen nur als Code sichtbar: ' + (ConvertTo-WaechterAnzeigeText $t)) }
        Assert-WaechterWahr ((& $bestand).SetEquals($bestandVorher)) 'nichts angelegt'
        $vorher = $h8Aufrufe.Count
        [void](Resolve-WaechterProjektPfade -Pfade @($ohne))
        [void](Resolve-WaechterBerichtPfad -Pfad ($ohne + '\fehlt.json'))
        [void](Resolve-WaechterAusschluesse -Eintraege @($ohne))
        Assert-WaechterGleich $vorher $h8Aufrufe.Count 'ohne ~: Get-WaechterLangerPfad nie aufgerufen'
        $gk = Join-Path $ordner 'G~1'
        $r = Resolve-WaechterProjektPfade -Pfade @($gk)
        Assert-WaechterGleichExakt $gk (@($r.Gueltig) -join '|') ('G~1 -ProjektPfade: ' + (@($r.Hinweise) -join ' / '))
        $b = Resolve-WaechterBerichtPfad -Pfad ($gk + '\x.json')
        Assert-WaechterWahr $b.Ok ('G~1 -BerichtPfad: ' + $b.Fehler)
        $r = Resolve-WaechterAusschluesse -Eintraege @($gk)
        Assert-WaechterWahr ($null -eq $r.Fehler) ('G~1 -Ausschluesse: ' + $r.Fehler)
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad (Join-Path $berichte 'G~1') -AdminInitialisierung $initOk
        Assert-WaechterGleich 0 $r.ExitCode ('G~1 Admin -BerichtPfad: ' + $r.Fehler)
        $r = Resolve-WaechterDatenOrdner -DatenOrdner ($gk + '\daten') -IstAdmin $false -BenutzerStandardOrdner $lokalStd -AdminInitialisierung $nie
        Assert-WaechterGleich 0 $r.ExitCode ('G~1 -DatenOrdner: ' + $r.Fehler)
        Assert-WaechterWahr ($r.Angelegt -and [System.IO.Directory]::Exists($gk + '\daten')) 'G~1 -DatenOrdner angelegt'
        Assert-WaechterWahr ($h8Aufrufe.Count -gt $vorher) 'Gegenprobe ueber den Stub'
        Assert-SchutzNurLokaleZugriffe $t30Zugriffe $t30Netz
    } finally {
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_NETZPFAD', $null, [System.EnvironmentVariableTarget]::Process)
        Clear-WaechterNetzwerkCache
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Test-WaechterFundMitAktion: mehrdeutiger Name mit gueltigem ExaktPfad zaehlt trotz Aktion Keine, alles andere wie bisher' -Skript {
    $nb = [string][char]0xA0; $nel = [string][char]0x85; $rlo = [string][char]0x202E; $shy = [string][char]0xAD
    $b = 'C:\WaechterTest77'
    $neu = {
        param($Typ, $Indikatoren, $Daten)
        $a = $null; if ($null -ne $Typ) { $a = @{ Typ = $Typ } }
        return [pscustomobject]@{ Id = 'PERS-0000000000000077'; Aktion = $a; Indikatoren = $Indikatoren; Daten = $Daten }
    }
    $ind = [string[]]@('autostart-ziel', 'mehrdeutiger-name')
    $gut = '\\?\' + $b + '\upd.exe.'
    foreach ($exakt in @($gut, ('\\?\' + $b + '\upd.exe '), ('\\?\' + $b + '\upd.exe' + $nb), ('\\?\' + $b + '\upd.exe' + $nel),
                         ('\\?\' + $b + '\upd.exe..'), '\\?\C:\upd.exe.', ('\\?\' + $b + '\a b\c d\upd.exe.'))) {
        $anzeige = ConvertTo-WaechterAnzeigeText $exakt
        Assert-WaechterWahr (Test-WaechterFundMitAktion (& $neu 'Keine' $ind @{ ExaktPfad = $exakt })) ('gueltig: ' + $anzeige)
        Assert-WaechterWahr (Test-WaechterFundExaktZiel (& $neu 'Keine' $ind @{ ExaktPfad = $exakt })) ('ExaktZiel gueltig: ' + $anzeige)
    }
    $ordinal = [hashtable]::new([System.StringComparer]::OrdinalIgnoreCase); $ordinal['ExaktPfad'] = $gut; $ordinal['IstOrdner'] = $false
    Assert-WaechterWahr (Test-WaechterFundMitAktion (& $neu 'Keine' $ind ([pscustomobject]@{ ExaktPfad = $gut }))) 'Daten als PSObject'
    Assert-WaechterWahr (Test-WaechterFundMitAktion (& $neu 'Keine' $ind $ordinal)) 'Daten als ordinale Tabelle'
    Assert-WaechterWahr (Test-WaechterFundMitAktion (& $neu 'Keine' 'mehrdeutiger-name' @{ ExaktPfad = $gut })) 'Indikatoren als einzelner Text'
    Assert-WaechterWahr (Test-WaechterFundMitAktion (& $neu 'Keine' @('Mehrdeutiger-Name') @{ ExaktPfad = $gut })) 'Indikator ohne Gross-/Kleinschreibung (wie die Quarantaene)'
    Assert-WaechterWahr (Test-WaechterFundMitAktion (& $neu 'keine' $ind @{ ExaktPfad = $gut })) 'Aktion keine (klein) mit Indikator'

    $falsch = [ordered]@{
        'ohne exakte Form'              = ($b + '\upd.exe.')
        'Name eindeutig'                = ('\\?\' + $b + '\upd.exe')
        'Ordner auf dem Weg mit Punkt'  = ('\\?\' + $b + '\a.\upd.exe.')
        'Ordner auf dem Weg mit U+00A0' = ('\\?\' + $b + '\a' + $nb + '\upd.exe.')
        'Ordner auf dem Weg mit U+0085' = ('\\?\' + $b + '\a' + $nel + '\upd.exe.')
        '.. auf dem Weg'                = ('\\?\' + $b + '\x\..\upd.exe.')
        'doppelter Trenner'             = ('\\?\' + $b + '\\upd.exe.')
        'Trenner am Ende'               = ('\\?\' + $b + '\upd.exe.\')
        'Schraegstrich'                 = ('\\?\' + $b + '/upd.exe.')
        'nur Punkte'                    = ('\\?\' + $b + '\...')
        'nur Leerzeichen'               = ('\\?\' + $b + '\  ')
        'Datenstrom'                    = ('\\?\' + $b + '\upd.exe:x.')
        'Platzhalter'                   = ('\\?\' + $b + '\upd*.exe.')
        'Steuerzeichen'                 = ('\\?\' + $b + '\upd' + [char]9 + '.exe.')
        'privates Zeichen'              = ('\\?\' + $b + '\upd' + [char]0xF8FF + '.exe.')
        'UNC'                           = '\\?\UNC\server.example.invalid\f\upd.exe.'
        'Volume-GUID'                   = '\\?\Volume{01234567-89ab-cdef-0123-456789abcdef}\upd.exe.'
        'NT-Form'                       = ('\??\' + $b + '\upd.exe.')
        'Geraeteform'                   = ('\\.\' + $b + '\upd.exe.')
        'ohne Laufwerk'                 = '\\?\upd.exe.'
        'U+202E davor'                  = ($rlo + $gut)
        'Name zu lang'                  = ('\\?\' + $b + '\' + ('a' * 256) + '.')
        'leer'                          = ''
    }
    foreach ($fall in $falsch.Keys) {
        Assert-WaechterFalsch (Test-WaechterFundMitAktion (& $neu 'Keine' $ind @{ ExaktPfad = $falsch[$fall] })) ('ungueltiges ExaktPfad: ' + $fall)
    }
    foreach ($wert in @($null, 42, $true, ([string[]]@($gut)), ([pscustomobject]@{ Pfad = $gut }))) {
        Assert-WaechterFalsch (Test-WaechterFundMitAktion (& $neu 'Keine' $ind @{ ExaktPfad = $wert })) ('ExaktPfad kein Text: ' + [string]$wert)
    }
    Assert-WaechterFalsch (Test-WaechterFundMitAktion (& $neu 'Keine' @('autostart-ziel') @{ ExaktPfad = $gut })) 'ohne Indikator'
    Assert-WaechterFalsch (Test-WaechterFundMitAktion (& $neu 'Keine' $null @{ ExaktPfad = $gut })) 'Indikatoren null'
    Assert-WaechterFalsch (Test-WaechterFundMitAktion (& $neu 'Keine' @('mehrdeutiger-name' + $rlo) @{ ExaktPfad = $gut })) 'Indikator mit U+202E'
    Assert-WaechterFalsch (Test-WaechterFundMitAktion (& $neu 'Keine' @('mehrdeutiger' + $shy + '-name') @{ ExaktPfad = $gut })) 'Indikator mit U+00AD'
    Assert-WaechterFalsch (Test-WaechterFundMitAktion (& $neu 'Keine' $ind $null)) 'ohne Daten'
    Assert-WaechterFalsch (Test-WaechterFundMitAktion (& $neu 'Keine' $ind 'Daten als Text')) 'Daten als Text'
    Assert-WaechterFalsch (Test-WaechterFundMitAktion (& $neu 'Keine' $ind @{ ExaktPfad = $gut; IstOrdner = $true })) 'Ordner (nimmt die Quarantaene nie)'
    $kultur = @{}; $kultur[('Exakt' + $shy + 'Pfad')] = $gut
    Assert-WaechterFalsch (Test-WaechterFundMitAktion (& $neu 'Keine' $ind $kultur)) 'nur Schluessel Exakt+U+00AD+Pfad (in @{}): kein ExaktPfad'
    Assert-WaechterFalsch (Test-WaechterFundMitAktion (& $neu 'Keine' $ind ([pscustomobject]@{ ('Exakt' + $shy + 'Pfad') = $gut }))) 'nur Eigenschaft Exakt+U+00AD+Pfad: kein ExaktPfad'

    Assert-WaechterFalsch (Test-WaechterFundMitAktion $null) 'null'
    Assert-WaechterFalsch (Test-WaechterFundMitAktion (& $neu 'Keine' @() @{})) 'Aktion Keine ohne Indikator'
    Assert-WaechterFalsch (Test-WaechterFundMitAktion (& $neu 'KEINE' @() @{})) 'Aktion KEINE'
    Assert-WaechterWahr (Test-WaechterFundMitAktion (& $neu 'Datei' @() @{})) 'Aktion Datei'
    Assert-WaechterWahr (Test-WaechterFundMitAktion (& $neu $null @() @{})) 'ohne Aktion (wie bisher: die Vorschau erklaert es)'
    Assert-WaechterWahr (Test-WaechterFundMitAktion (& $neu ('Kei' + $rlo + 'ne') @() @{})) 'Kei+U+202E+ne ist nicht Keine (ordinal)'
    Assert-WaechterWahr (Test-WaechterFundMitAktion (& $neu 'Datei' $ind @{ ExaktPfad = ($b + '\x.') })) 'Aktion Datei bleibt, auch mit ungueltigem ExaktPfad'

    $ordner = New-WaechterTestOrdner 'fundaktion'
    try {
        $daten = Join-Path $ordner 'daten'
        Set-WaechterDatenOrdner -Pfad $daten
        $k = New-WaechterKontext -Modus Scan -DatenOrdner $daten -KeineFragen -ProjektPfade @($ordner)
        $exakt = '\\?\' + $ordner + '\upd.exe' + $nb
        $f1 = New-WaechterFund -Modul Persistenz -Kategorie 'Test mehrdeutiger Name' -Schwere Hoch -Titel 'Mehrdeutig' -Beschreibung 'B' -Ort ($ordner + '\upd.exe' + $nb) -Wert 'Write-Output test' -Indikatoren @('mehrdeutiger-name') -Daten @{ ExaktPfad = $exakt; IstOrdner = $false } -OhneWhitelist
        $f2 = New-WaechterFund -Modul Persistenz -Kategorie 'Test mehrdeutiger Name' -Schwere Hoch -Titel 'Ohne Indikator' -Beschreibung 'B' -Ort ($ordner + '\b.exe') -Wert 'Write-Output test' -Daten @{ ExaktPfad = $exakt } -OhneWhitelist
        $bericht = Export-WaechterBerichtJson -Funde @($f1, $f2) -Kontext $k -DauerMs 1
        $geladen = Import-WaechterBerichtJson -Pfad $bericht
        $g = Find-WaechterFundExakt -Funde $geladen.Funde -Ids @($f1.Id, $f2.Id)
        Assert-WaechterGleichExakt $exakt ([string]$g[$f1.Id].Daten['ExaktPfad']) 'ExaktPfad uebersteht die Rundreise (mit U+00A0)'
        Assert-WaechterWahr (Test-WaechterFundMitAktion $g[$f1.Id]) 'Bericht: mehrdeutiger Fund zaehlt'
        Assert-WaechterFalsch (Test-WaechterFundMitAktion $g[$f2.Id]) 'Bericht: ohne Indikator nicht'
        $ziel = [string[]]@($geladen.Funde | Where-Object { (Test-WaechterFundMitAktion $_) -and (Test-WaechterFundIdFormat ([string]$_.Id)) } | ForEach-Object { [string]$_.Id })
        Assert-WaechterGleichExakt $f1.Id ($ziel -join '|') 'Auswahl wie Vorschau ohne -Ids'
    } finally { Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis); Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Get-WaechterFehlerstromText: Meldung und Stelle im Modul (auch Write-Error direkt in der Funktion)' -Skript {
    $ordner = New-WaechterTestOrdner 'fehlerstrom'
    try {
        $ErrorActionPreference = 'Continue'
        $datei = Join-Path $ordner 'ProbeModul.ps1'
        $fehlt = Join-Path $ordner 'fehlt\nicht-da.txt'
        Write-WaechterTestDatei -Pfad $datei -Inhalt ((@(
            'function Invoke-SchutzProbeFehlerstrom {'
            '    Write-Error ''WAECHTERTEST-FEHLERSTROM-1'''
            ('    $null = Get-Item -LiteralPath ''' + $fehlt.Replace("'", "''") + '''')
            '    & { Write-Error ''WAECHTERTEST-FEHLERSTROM-3'' }'
            '}'
        ) -join "`r`n"))
        . $datei
        $fehler = [System.Collections.Generic.List[object]]::new()
        Invoke-SchutzProbeFehlerstrom 2>&1 | ForEach-Object { if ($_ -is [System.Management.Automation.ErrorRecord]) { $fehler.Add($_) } }
        Assert-WaechterGleich 3 $fehler.Count 'drei Fehler im Fehlerstrom'
        $erwartet = @(@('WAECHTERTEST-FEHLERSTROM-1', 2), @('nicht-da.txt', 3), @('WAECHTERTEST-FEHLERSTROM-3', 4))
        for ($i = 0; $i -lt 3; $i++) {
            $text = Get-WaechterFehlerstromText -Fehler $fehler[$i]
            Assert-WaechterWahr ($text.Contains([string]$erwartet[$i][0])) ('Meldung: ' + $text)
            Assert-WaechterWahr ($text.EndsWith((' (ProbeModul.ps1, Zeile ' + $erwartet[$i][1] + ')'), [System.StringComparison]::Ordinal)) ('Stelle im Modul, nicht beim Aufrufer: ' + $text)
        }
        Assert-WaechterGleichExakt 'nur Text' (Get-WaechterFehlerstromText -Fehler 'nur Text') 'Text'
        Assert-WaechterGleichExakt 'unbekannter Fehler' (Get-WaechterFehlerstromText -Fehler $null) 'ohne Fehler'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Standard-Datenordner aus GetFolderPath; Admin-Ordner unabhaengig von Umgebungsvariablen' -Skript {
    $lokal = Get-WaechterStandardDatenOrdner
    $admin = Get-WaechterStandardDatenOrdner -Admin
    Assert-WaechterGleich (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'ONIDEV\Shield') $lokal 'Nicht-Admin: LocalApplicationData\ONIDEV\Shield'
    Assert-WaechterGleich (Join-Path ([Environment]::GetFolderPath('CommonApplicationData')) 'ONIDEV\Shield') $admin 'Admin: CommonApplicationData\ONIDEV\Shield'
    $ordner = New-WaechterTestOrdner 'stdordner'
    try {
        $skript = Join-Path $ordner 'probe.ps1'
        $common = Join-Path (Get-WaechterPfad -Art Lib) 'Common.ps1'
        Write-WaechterTestDatei -Pfad $skript -Inhalt (". '" + $common.Replace("'", "''") + "'`r`n[Console]::Out.WriteLine('ADMIN=' + (Get-WaechterStandardDatenOrdner -Admin))")
        $gefaelscht = Join-Path $ordner 'gefaelscht'
        $r = Invoke-WaechterEngineProzess -Skript $skript -Argumente @() -Umgebung @{ ProgramData = $gefaelscht; ALLUSERSPROFILE = $gefaelscht; PUBLIC = $gefaelscht } -ZeitlimitSek 60
        Assert-WaechterGleich $admin (Get-SchutzWert -Zeilen $r.Fremdzeilen -Name 'ADMIN') ('Admin-Ordner trotz gefaelschtem ProgramData, stderr: ' + $r.Stderr)
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'New-WaechterGeschuetzteAcl (nur Objekt) und Get-WaechterOrdnerSchutz auf Testordnern' -Skript {
    $sidTyp = [System.Security.Principal.SecurityIdentifier]
    $acl = New-WaechterGeschuetzteAcl
    Assert-WaechterWahr $acl.AreAccessRulesProtected 'Vererbung aus'
    Assert-WaechterGleich 'S-1-5-32-544' $acl.GetOwner($sidTyp).Value 'Besitzer Administratoren'
    $rechte = @{}
    foreach ($regel in $acl.GetAccessRules($true, $true, $sidTyp)) {
        Assert-WaechterGleich 'Allow' ([string]$regel.AccessControlType) 'nur Erlauben-Regeln'
        Assert-WaechterGleich ([System.Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit') $regel.InheritanceFlags ('Vererbung an Unterobjekte: ' + $regel.IdentityReference.Value)
        $rechte[$regel.IdentityReference.Value] = [int]$regel.FileSystemRights
    }
    Assert-WaechterGleich 3 $rechte.Count ('genau drei Regeln: ' + (@($rechte.Keys) -join ', '))
    $voll = [int][System.Security.AccessControl.FileSystemRights]::FullControl
    Assert-WaechterGleich $voll $rechte['S-1-5-18'] 'SYSTEM Vollzugriff'
    Assert-WaechterGleich $voll $rechte['S-1-5-32-544'] 'Administratoren Vollzugriff'
    Assert-WaechterGleich 0 ($rechte['S-1-5-32-545'] -band 0x500D0046) 'Benutzer ohne Schreib-/Loesch-/Rechteaenderung'

    $ordner = New-WaechterTestOrdner 'acl'
    try {
        $s = Get-WaechterOrdnerSchutz -Pfad $ordner
        Assert-WaechterWahr ($s.Existiert -and $s.IstOrdner) 'Testordner erkannt'
        Assert-WaechterFalsch $s.Ok 'Testordner (Benutzer darf schreiben) ist nicht geschuetzt'
        Assert-WaechterFalsch (Test-WaechterGeschuetzterOrdner -Pfad $ordner) 'Test-WaechterGeschuetzterOrdner'
        $di = [System.IO.DirectoryInfo]::new($ordner)
        $sec = $di.GetAccessControl([System.Security.AccessControl.AccessControlSections]::Access)
        $jeder = [System.Security.Principal.SecurityIdentifier]::new('S-1-1-0')
        $sec.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new($jeder, [System.Security.AccessControl.FileSystemRights]::Write, [System.Security.AccessControl.InheritanceFlags]::None, [System.Security.AccessControl.PropagationFlags]::None, [System.Security.AccessControl.AccessControlType]::Allow))
        $di.SetAccessControl($sec)
        $s2 = Get-WaechterOrdnerSchutz -Pfad $ordner
        Assert-WaechterWahr (@($s2.Schreibende | Where-Object { ([string]$_).StartsWith('S-1-1-0:', [System.StringComparison]::Ordinal) }).Count -ge 1) ('Jeder als Schreibender erkannt: ' + (@($s2.Schreibende) -join '; '))
        Assert-WaechterFalsch $s2.Ok 'mit Jeder-Schreibrecht nicht geschuetzt'

        $fehlt = Get-WaechterOrdnerSchutz -Pfad (Join-Path $ordner 'gibt-es-nicht')
        Assert-WaechterFalsch ($fehlt.Ok -or $fehlt.Existiert) 'fehlender Ordner'
        $datei = Join-Path $ordner 'datei.txt'; [System.IO.File]::WriteAllText($datei, 'Write-Output test')
        $d = Get-WaechterOrdnerSchutz -Pfad $datei
        Assert-WaechterWahr ($d.Existiert -and -not $d.IstOrdner -and -not $d.Ok) 'Datei ist kein Ordner'
        $unc = Get-WaechterOrdnerSchutz -Pfad '\\server.example.invalid\freigabe'
        Assert-WaechterFalsch $unc.Ok 'Netzwerkpfad nie geschuetzt'
        $ziel = Join-Path $ordner 'ziel'; [void][System.IO.Directory]::CreateDirectory($ziel)
        $link = Join-Path $ordner 'link'
        $null = New-Item -ItemType Junction -Path $link -Target $ziel
        $j = Get-WaechterOrdnerSchutz -Pfad $link
        Assert-WaechterWahr ($null -ne $j.Umleitung -and -not $j.Ok) 'Junction wird als Umleitung erkannt'
        $j2 = Get-WaechterOrdnerSchutz -Pfad (Join-Path $link 'unter')
        Assert-WaechterFalsch $j2.Ok 'Pfad hinter einer Junction'

        $sys = Get-WaechterOrdnerSchutz -Pfad ([Environment]::SystemDirectory) -MitEltern
        Assert-WaechterWahr $sys.Ok ('System32 samt Eltern geschuetzt: ' + $sys.Grund)
        Assert-WaechterWahr $sys.BesitzerOk 'System32-Besitzer vertraut'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Initialize-WaechterAdminDatenOrdner ohne Adminrechte lehnt sofort ab' -Skript {
    if (Test-WaechterAdmin) { Skip-WaechterTest 'Testlauf hat Adminrechte: Initialize-WaechterAdminDatenOrdner wuerde den echten Ordner %ProgramData%\ONIDEV anlegen bzw. pruefen - in Tests verboten.' }
    $r = Initialize-WaechterAdminDatenOrdner
    Assert-WaechterFalsch $r.Ok 'ohne Adminrechte nie Ok'
    Assert-WaechterWahr ([string]$r.Grund -match 'Admin') ('Grund: ' + $r.Grund)
    Assert-WaechterGleich 0 @($r.Meldungen).Count 'keine Aenderungsmeldungen'
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Fremd angelegter Admin-Datenordner wird beiseite gelegt, ein blockierter fuehrt zum Ersatzordner; -BerichtPfad nur aus dem tatsaechlichen Ordner (Stubs)' -Skript {
    $ordner = New-WaechterTestOrdner 'admin'
    try {
        if ($ordner.IndexOf([char]'%') -ge 0 -or $ordner.IndexOf([char]'~') -ge 0) { Skip-WaechterTest ('Testordner enthaelt selbst % oder ~: ' + $ordner) }
        $s43Sicher = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        $s43Gesperrt = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        $s43InitAufrufe = [System.Collections.Generic.List[string]]::new()
        $s43Basis = $null
        function Get-WaechterOrdnerSchutz { param([string]$Pfad, [switch]$Vorfahr, [switch]$MitEltern)
            $s43Voll = $Pfad.TrimEnd([char]'\')
            $s43Ok = ([bool]$Vorfahr -or $s43Sicher.Contains($s43Voll))
            $s43Grund = $null
            if (-not $s43Ok) { $s43Grund = 'Besitzer ist nicht SYSTEM/Administratoren/TrustedInstaller: S-1-5-21-0-0-0-1001' }
            return [pscustomobject]@{ Pfad = $s43Voll; Ok = $s43Ok; Geschuetzt = $s43Ok; Grund = $s43Grund; Umleitung = $null }
        }
        function New-WaechterGeschuetzterOrdner { param([string]$Pfad)
            [void][System.IO.Directory]::CreateDirectory($Pfad)
            [void]$s43Sicher.Add($Pfad.TrimEnd([char]'\'))
        }
        function Move-WaechterBeiseite { param([string]$Pfad, [string]$Ziel, [switch]$IstOrdner)
            if ($s43Gesperrt.Contains($Pfad)) { throw (New-Object System.IO.IOException('Stub: Ordner wird von einem anderen Prozess verwendet.')) }
            [System.IO.Directory]::Move($Pfad, $Ziel)
        }
        $s43Init = { $s43InitAufrufe.Add('init'); Initialize-WaechterAdminDatenOrdner -Basis $s43Basis -IstAdmin $true }
        $s43Inhalt = {
            param([string]$Wurzel)
            $s43Liste = [System.Collections.Generic.List[string]]::new()
            foreach ($e in [System.IO.Directory]::GetFileSystemEntries($Wurzel, '*', [System.IO.SearchOption]::AllDirectories)) { $s43Liste.Add($e.Substring($Wurzel.Length)) }
            $s43Liste.Sort([System.StringComparer]::Ordinal)
            return ($s43Liste.ToArray() -join '|')
        }
        $s43Fremd = {
            param([string]$Basis)
            [void][System.IO.Directory]::CreateDirectory($Basis + '\ONIDEV\Shield\Berichte')
            [System.IO.File]::WriteAllText($Basis + '\ONIDEV\Shield\Berichte\Bericht_20261206_000000.json', '{"funde":[]}')
        }
        $s43Warnungen = { param($Ergebnis) return , @($Ergebnis.Meldungen | Where-Object { [string]::Equals([string]$_.Typ, 'Warnung', [System.StringComparison]::Ordinal) }) }
        $s43Detail = { param($Ergebnis, [string]$Pfad) return (@($Ergebnis.Meldungen | Where-Object { [string]::Equals([string]$_.Text, 'Datenordner: ' + $Pfad, [System.StringComparison]::Ordinal) }).Count -eq 1) }

        $s43Basis = Join-Path $ordner 'PDA'
        $std = $s43Basis + '\ONIDEV\Shield'
        & $s43Fremd $s43Basis
        $vorher = & $s43Inhalt ($s43Basis + '\ONIDEV')
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $s43Init
        Assert-WaechterGleich 0 $r.ExitCode ('A fremder Ordner: ' + $r.Fehler)
        Assert-WaechterGleichExakt $std $r.Pfad 'A: neu angelegter Standardordner'
        Assert-WaechterWahr $s43Sicher.Contains($std) 'A: vom Admin-Lauf geschuetzt angelegt'
        Assert-WaechterFalsch ([System.IO.File]::Exists($std + '\Berichte\Bericht_20261206_000000.json')) 'A: fremder Bericht nicht im neuen Ordner'
        $beiseite = @([System.IO.Directory]::GetDirectories($s43Basis, 'ONIDEV.unsicher-*'))
        Assert-WaechterGleich 1 $beiseite.Count 'A: genau ein beiseite gelegter Ordner'
        $beiseiteA = [string]$beiseite[0]
        Assert-WaechterGleichExakt $vorher (& $s43Inhalt $beiseiteA) 'A: beiseite gelegter Ordner unveraendert'
        $w = & $s43Warnungen $r
        Assert-WaechterGleich 1 $w.Count ('A: eine Warnung: ' + (@($r.Meldungen | ForEach-Object { $_.Typ + ': ' + $_.Text }) -join ' / '))
        Assert-WaechterWahr (([string]$w[0].Text).Contains('NICHT uebernommen') -and ([string]$w[0].Text).Contains($beiseiteA)) ('A: Warnung nennt den beiseite gelegten Pfad: ' + $w[0].Text)
        Assert-WaechterWahr (& $s43Detail $r $std) 'A: Detail nennt den Datenordner'
        Assert-WaechterGleich 1 $s43InitAufrufe.Count 'A: Initialisierung einmal'

        $s43Basis = Join-Path $ordner 'PDB'
        $std = $s43Basis + '\ONIDEV\Shield'
        & $s43Fremd $s43Basis
        $vorher = & $s43Inhalt ($s43Basis + '\ONIDEV')
        $b = Resolve-WaechterBerichtPfad -Pfad ($std + '\Berichte\Bericht_20261206_000000.json')
        Assert-WaechterWahr $b.Ok ('B: Bericht vor dem Lauf vorhanden: ' + $b.Fehler)
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $b.Pfad -AdminInitialisierung $s43Init
        Assert-WaechterGleich 2 $r.ExitCode ('B: Bericht im beiseite gelegten Ordner: ' + $r.Fehler)
        Assert-WaechterWahr (([string]$r.Fehler).Contains('-BerichtPfad') -and ([string]$r.Fehler).Contains('beiseite gelegten')) ('B: Meldung: ' + $r.Fehler)
        Assert-WaechterWahr ($null -eq $r.BerichtPfad) 'B: kein Bericht'
        $beiseite = @([System.IO.Directory]::GetDirectories($s43Basis, 'ONIDEV.unsicher-*'))
        Assert-WaechterGleich 1 $beiseite.Count 'B: beiseite gelegt'
        Assert-WaechterGleichExakt $vorher (& $s43Inhalt ([string]$beiseite[0])) 'B: im beiseite gelegten Ordner nichts Neues, nichts weg'
        Assert-WaechterGleich 1 (& $s43Warnungen $r).Count 'B: Warnung auch bei Exitcode 2'

        $s43Basis = Join-Path $ordner 'PDA'
        $std = $s43Basis + '\ONIDEV\Shield'
        $vorher = & $s43Inhalt $beiseiteA
        $aufrufe = $s43InitAufrufe.Count
        $b = Resolve-WaechterBerichtPfad -Pfad ($beiseiteA + '\Shield\Berichte\Bericht_20261206_000000.json')
        Assert-WaechterWahr $b.Ok ('C: Datei im beiseite gelegten Ordner vorhanden: ' + $b.Fehler)
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $b.Pfad -AdminInitialisierung $s43Init
        Assert-WaechterGleich 2 $r.ExitCode ('C: Bericht aus dem beiseite gelegten Ordner: ' + $r.Fehler)
        Assert-WaechterWahr ([string]$r.Fehler).Contains('BerichtPfad muss im geschuetzten Ordner') ('C: Meldung: ' + $r.Fehler)
        Assert-WaechterGleich $aufrufe $s43InitAufrufe.Count 'C: abgelehnt vor der Initialisierung'
        Assert-WaechterGleichExakt $vorher (& $s43Inhalt $beiseiteA) 'C: beiseite gelegter Ordner unveraendert'

        $s43Basis = Join-Path $ordner 'PDD'
        $std = $s43Basis + '\ONIDEV\Shield'
        & $s43Fremd $s43Basis
        [void]$s43Gesperrt.Add($s43Basis + '\ONIDEV')
        $vorher = & $s43Inhalt ($s43Basis + '\ONIDEV')
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $s43Init
        Assert-WaechterGleich 0 $r.ExitCode ('D blockiert: ' + $r.Fehler)
        $ersatz = [string]$r.Pfad
        Assert-WaechterWahr ($ersatz -cmatch ('^' + [regex]::Escape($s43Basis) + '\\ONIDEV-[0-9a-f]{16}\\Shield\z')) ('D: Ersatzordner: ' + $ersatz)
        Assert-WaechterWahr $s43Sicher.Contains($ersatz) 'D: Ersatzordner vom Admin-Lauf geschuetzt angelegt'
        $w = & $s43Warnungen $r
        Assert-WaechterGleich 1 $w.Count ('D: eine Warnung: ' + (@($r.Meldungen | ForEach-Object { $_.Typ + ': ' + $_.Text }) -join ' / '))
        Assert-WaechterWahr (([string]$w[0].Text).Contains($s43Basis + '\ONIDEV') -and ([string]$w[0].Text).Contains($ersatz)) ('D: Warnung nennt blockierten Ordner und Ersatz: ' + $w[0].Text)
        Assert-WaechterWahr (([string]$w[0].Text).EndsWith((' Dieser Lauf nutzt den geschuetzten Ersatzordner ' + $ersatz + '.'), [System.StringComparison]::Ordinal)) ('D: Warnung endet mit dem Satz zum Ersatzordner: ' + $w[0].Text)
        Assert-WaechterWahr (& $s43Detail $r $ersatz) 'D: Detail nennt den Ersatzordner'
        Assert-WaechterGleichExakt $vorher (& $s43Inhalt ($s43Basis + '\ONIDEV')) 'D: blockierter Ordner unveraendert'
        $b = Resolve-WaechterBerichtPfad -Pfad ($std + '\Berichte\Bericht_20261206_000000.json')
        Assert-WaechterWahr $b.Ok ('D2: Datei im blockierten Ordner vorhanden: ' + $b.Fehler)
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $b.Pfad -AdminInitialisierung $s43Init
        Assert-WaechterGleich 2 $r.ExitCode ('D2: Bericht im blockierten Ordner: ' + $r.Fehler)
        Assert-WaechterWahr ([string]$r.Fehler).Contains($ersatz + '\Berichte\') ('D2: Meldung nennt den tatsaechlichen Ordner: ' + $r.Fehler)
        Assert-WaechterGleich 1 (& $s43Warnungen $r).Count 'D2: Warnung auch bei Exitcode 2'
        Assert-WaechterGleichExakt $vorher (& $s43Inhalt ($s43Basis + '\ONIDEV')) 'D2: blockierter Ordner unveraendert'
        $ersatzBericht = $ersatz + '\Berichte\Bericht_20261206_000001.json'
        [void][System.IO.Directory]::CreateDirectory($ersatz + '\Berichte')
        [System.IO.File]::WriteAllText($ersatzBericht, '{"funde":[]}')
        $b = Resolve-WaechterBerichtPfad -Pfad $ersatzBericht
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $b.Pfad -AdminInitialisierung $s43Init
        Assert-WaechterGleich 0 $r.ExitCode ('D3: Bericht im Ersatzordner: ' + $r.Fehler)
        Assert-WaechterGleichExakt $ersatz $r.Pfad 'D3: Ersatzordner wiederverwendet'
        Assert-WaechterGleichExakt $ersatzBericht $r.BerichtPfad 'D3: gelesen wird genau der gepruefte Bericht'
        $nachgemacht = $s43Basis + '\ONIDEV-0123456789abcdef\Shield'
        [void][System.IO.Directory]::CreateDirectory($nachgemacht + '\Berichte')
        [System.IO.File]::WriteAllText($nachgemacht + '\Berichte\Bericht_20261206_000002.json', '{"funde":[]}')
        $vorherNach = & $s43Inhalt ($s43Basis + '\ONIDEV-0123456789abcdef')
        $b = Resolve-WaechterBerichtPfad -Pfad ($nachgemacht + '\Berichte\Bericht_20261206_000002.json')
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $b.Pfad -AdminInitialisierung $s43Init
        Assert-WaechterGleich 2 $r.ExitCode ('D4: nachgemachter Ersatzordner: ' + $r.Fehler)
        Assert-WaechterGleichExakt $vorherNach (& $s43Inhalt ($s43Basis + '\ONIDEV-0123456789abcdef')) 'D4: nachgemachter Ordner unveraendert'
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung $s43Init
        Assert-WaechterGleichExakt $ersatz $r.Pfad 'D4: weiter der geschuetzte Ersatzordner'

        $s43Basis = Join-Path $ordner 'PDE'
        $std = $s43Basis + '\ONIDEV\Shield'
        & $s43Fremd $s43Basis
        $vorher = & $s43Inhalt $s43Basis
        $aussen = Join-Path $ordner 'fremd\Bericht_20261206_000000.json'
        [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($aussen)); [System.IO.File]::WriteAllText($aussen, '{}')
        $aufrufe = $s43InitAufrufe.Count
        foreach ($p in @($aussen, ($s43Basis + '\ONIDEV.unsicher-20261206000000-0123abcd\Shield\Berichte\Bericht_20261206_000000.json'),
                ($s43Basis + '\ONIDEV-0123456789abcdef\Shield\Berichte\unter\Bericht_20261206_000000.json'), ($s43Basis + '\ONIDEV-0123456789ABCDEFG\Shield\Berichte\Bericht_20261206_000000.json'))) {
            $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -BerichtPfad $p -AdminInitialisierung $s43Init
            Assert-WaechterGleich 2 $r.ExitCode ('E: ' + $p + ' - ' + $r.Fehler)
        }
        Assert-WaechterGleich $aufrufe $s43InitAufrufe.Count 'E: abgelehnt vor der Initialisierung'
        Assert-WaechterGleichExakt $vorher (& $s43Inhalt $s43Basis) 'E: nichts geaendert'

        $s43Basis = Join-Path $ordner 'PDF'
        $std = $s43Basis + '\ONIDEV\Shield'
        $gut = $s43Basis + '\ONIDEV-0123456789abcdef\Shield'
        $faelle = @(
            @{ Pfad = $gut; IstErsatz = $true; Exit = 0 },
            @{ Pfad = ($gut + '\'); IstErsatz = $true; Exit = 0 },
            @{ Pfad = $gut; IstErsatz = $false; Exit = 1 },
            @{ Pfad = ($s43Basis + '\fremd\Shield'); IstErsatz = $true; Exit = 1 },
            @{ Pfad = ((Join-Path $ordner 'anders') + '\ONIDEV-0123456789abcdef\Shield'); IstErsatz = $true; Exit = 1 },
            @{ Pfad = ($s43Basis + '\ONIDEV-0123456789abcdef\Shield\unter'); IstErsatz = $true; Exit = 1 },
            @{ Pfad = ($s43Basis + '\ONIDEV-0123456789abcde\Shield'); IstErsatz = $true; Exit = 1 })
        foreach ($f in $faelle) {
            $s43Fall = $f
            $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung { [pscustomobject]@{ Ok = $true; Pfad = $s43Fall.Pfad; Grund = $null; Meldungen = [string[]]@(); IstErsatz = $s43Fall.IstErsatz } }
            Assert-WaechterGleich $f.Exit $r.ExitCode ('F: ' + $f.Pfad + ' (IstErsatz ' + $f.IstErsatz + '): ' + $r.Fehler)
            if ($f.Exit -eq 0) { Assert-WaechterGleichExakt $gut $r.Pfad 'F: Ersatzordner als Datenordner' }
        }
        $r = Resolve-WaechterDatenOrdner -IstAdmin $true -AdminStandardOrdner $std -AdminInitialisierung { [pscustomobject]@{ Ok = $false; Pfad = $null; Grund = 'Testgrund'; Meldungen = [string[]]@('Unsicherer Datenordner wurde NICHT uebernommen, sondern beiseite gelegt: X -> Y. Grund: Test'); IstErsatz = $false } }
        Assert-WaechterGleich 1 $r.ExitCode ('F: Initialisierung gescheitert: ' + $r.Fehler)
        Assert-WaechterGleich 1 (& $s43Warnungen $r).Count 'F: Warnung auch bei Exitcode 1'

        $engineAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $script:WaechterWurzel 'Waechter.ps1'), [ref]$null, [ref]$null)
        $stopPos = [int]::MaxValue; $warnPos = [int]::MaxValue
        foreach ($c in $engineAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true)) {
            $t = $c.Extent.Text
            if ($t.StartsWith('Stop-WaechterMitParameterFehler $datenWahl.Fehler', [System.StringComparison]::Ordinal)) { $stopPos = [Math]::Min($stopPos, $c.Extent.StartOffset) }
            if ($t.StartsWith('Send-WaechterEreignis', [System.StringComparison]::Ordinal) -and $t.Contains("stufe = 'warnung'") -and $t.Contains('$m.Text')) { $warnPos = [Math]::Min($warnPos, $c.Extent.StartOffset) }
        }
        Assert-WaechterWahr ($stopPos -lt [int]::MaxValue -and $warnPos -lt $stopPos) 'Waechter.ps1: Warnungen der Datenordner-Wahl vor dem Abbruch'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'HTML-Bericht im Admin-Lauf nie oeffnen (Test-Double), Waechter.ps1 startet nichts selbst' -Skript {
    $protokoll = [System.Collections.Generic.List[string]]::new()
    $ja = { param($Text) $protokoll.Add('frage'); $true }.GetNewClosure()
    $nein = { param($Text) $protokoll.Add('frage'); $false }.GetNewClosure()
    $oeffnen = { param($Pfad) $protokoll.Add('oeffnen:' + $Pfad) }.GetNewClosure()
    $html = 'C:\Test\Bericht_20261206_000000.html'
    Assert-WaechterGleich 'nurPfad' (Invoke-WaechterBerichtAngebot -HtmlPfad $html -IstAdmin $true -Frage $ja -Oeffnen $oeffnen) 'Admin-Lauf'
    Assert-WaechterGleich 0 $protokoll.Count 'Admin-Lauf: weder gefragt noch geoeffnet'
    Assert-WaechterGleich 'geoeffnet' (Invoke-WaechterBerichtAngebot -HtmlPfad $html -IstAdmin $false -Frage $ja -Oeffnen $oeffnen) 'Nicht-Admin, Ja'
    Assert-WaechterGleich ('frage|oeffnen:' + $html) ($protokoll.ToArray() -join '|') 'gefragt, dann geoeffnet'
    $protokoll.Clear()
    Assert-WaechterGleich 'abgelehnt' (Invoke-WaechterBerichtAngebot -HtmlPfad $html -IstAdmin $false -Frage $nein -Oeffnen $oeffnen) 'Nicht-Admin, Nein'
    Assert-WaechterGleich 'frage' ($protokoll.ToArray() -join '|') 'nicht geoeffnet'
    Assert-WaechterGleich 'keinBericht' (Invoke-WaechterBerichtAngebot -HtmlPfad $null -IstAdmin $false -Frage $ja -Oeffnen $oeffnen) 'ohne Bericht'

    $tok = $null; $err = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path (Get-WaechterPfad -Art Basis) 'Waechter.ps1'), [ref]$tok, [ref]$err)
    $verboten = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($v in @('Invoke-Item', 'ii', 'Start-Process', 'start', 'saps', 'Invoke-Expression', 'iex')) { [void]$verboten.Add($v) }
    foreach ($c in $ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] }, $true)) {
        $n = $c.GetCommandName()
        if ([string]::IsNullOrEmpty($n)) { continue }
        $kurz = $n.Substring($n.LastIndexOf([char]92) + 1)
        if ($verboten.Contains($n) -or $verboten.Contains($kurz)) { throw ('Waechter.ps1 Zeile ' + $c.Extent.StartLineNumber + ': ' + $n + ' (Programme/Dateien nur ueber Invoke-WaechterBerichtAngebot oeffnen)') }
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Start-Waechter.cmd bereinigt die Umgebung und findet PowerShell trotz gefaelschter Variablen' -Skript {
    $ordner = New-WaechterTestOrdner 'cmdumgebung'
    try {
        $cmdDatei = Join-Path (Get-WaechterPfad -Art Basis) 'Start-Waechter.cmd'
        $cmdExe = [System.IO.Path]::Combine([Environment]::SystemDirectory, 'cmd.exe')
        $windows = [System.IO.Path]::GetDirectoryName([Environment]::SystemDirectory)
        $umgebung = @{
            ComSpec = (Join-Path $ordner 'gefaelscht.exe'); SystemRoot = $ordner; windir = $ordner; '__APPDIR__' = ($ordner + '\')
            PSModulePath = (Join-Path $ordner 'Modules'); WAECHTER_TESTMODUS = '1'
            COMPlus_WaechterTestDummy = '1'; CORECLR_WaechterTestDummy = '1'
            COR_PROFILER = '{00000000-0000-0000-0000-000000000000}'
            DOTNET_STARTUP_HOOKS = (Join-Path $ordner 'nicht-vorhanden.dll')
        }
        $r = Invoke-WaechterTestProzess -Programm $cmdExe -Befehlszeile ('/d /c ""' + $cmdDatei + '" /selbsttest"') -Umgebung $umgebung -ZeitlimitSek 60
        Assert-WaechterGleich 0 $r.ExitCode ('Exitcode, Ausgabe: ' + $r.Stdout + ' ' + $r.Stderr)
        $zeilen = @($r.Stdout -split "`r?`n")
        $sysroot = Get-SchutzWert -Zeilen $zeilen -Name 'SYSROOT'
        Assert-WaechterGleich $windows $sysroot 'Windows-Ordner aus HKLM statt aus SystemRoot/windir'
        Assert-WaechterGleich $cmdExe (Get-SchutzWert -Zeilen $zeilen -Name 'COMSPEC') 'ComSpec aus dem Systemordner'
        $ps = Get-SchutzWert -Zeilen $zeilen -Name 'PS'
        Assert-WaechterWahr ($null -ne $ps -and $ps.StartsWith($windows + '\', [System.StringComparison]::OrdinalIgnoreCase) -and $ps.EndsWith('\WindowsPowerShell\v1.0\powershell.exe', [System.StringComparison]::OrdinalIgnoreCase) -and [System.IO.File]::Exists($ps)) ('PowerShell-Pfad: ' + $ps)
        Assert-WaechterGleich ($windows + '\System32\WindowsPowerShell\v1.0\Modules') (Get-SchutzWert -Zeilen $zeilen -Name 'PSMODULEPATH') 'PSModulePath'
        $rest = @($zeilen | Where-Object { $_.StartsWith('REST=', [System.StringComparison]::Ordinal) -or $_.StartsWith('PSREST=', [System.StringComparison]::Ordinal) })
        Assert-WaechterGleich 0 $rest.Count ('Variablen nicht entfernt: ' + ($rest -join ', '))
        $psKind = Get-SchutzWert -Zeilen $zeilen -Name 'PSKIND'
        Assert-WaechterWahr ($null -ne $psKind) ('PowerShell lief nicht: ' + $r.Stdout + ' ' + $r.Stderr)
        $teile = $psKind.Split('|')
        Assert-WaechterGleich $windows $teile[0] 'SystemRoot in PowerShell'
        Assert-WaechterWahr ($teile[1].IndexOf($ordner, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) ('gefaelschtes PSModulePath in PowerShell: ' + $teile[1])
        foreach ($v in @('COMPlus_WaechterTestDummy', 'CORECLR_WaechterTestDummy', 'COR_PROFILER', 'DOTNET_STARTUP_HOOKS')) {
            Assert-WaechterWahr ($r.Stdout -match ('entfernt: ' + [regex]::Escape($v))) ('Warnung fuer ' + $v)
        }
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Start-Waechter.cmd ist reines ASCII mit CRLF, das Menue laeuft' -Skript {
    $cmdDatei = Join-Path (Get-WaechterPfad -Art Basis) 'Start-Waechter.cmd'
    $b = [System.IO.File]::ReadAllBytes($cmdDatei)
    $cr = 0; $lf = 0; $einzeln = 0; $hoch = 0
    for ($i = 0; $i -lt $b.Length; $i++) {
        if ($b[$i] -gt 127) { $hoch++ }
        if ($b[$i] -eq 13) { $cr++ }
        if ($b[$i] -eq 10) { $lf++; if ($i -eq 0 -or $b[$i - 1] -ne 13) { $einzeln++ } }
    }
    Assert-WaechterGleich 0 $hoch 'nur ASCII'
    Assert-WaechterGleich $lf $cr 'Anzahl CR = Anzahl LF'
    Assert-WaechterGleich 0 $einzeln 'kein LF ohne CR'
    Assert-WaechterWahr ($lf -gt 50) ('Zeilen: ' + $lf)
    Assert-WaechterWahr ($b.Length -gt 0 -and $b[$b.Length - 1] -eq 10) 'endet mit Zeilenende'

    $ordner = New-WaechterTestOrdner 'cmdmenue'
    try {
        $eingabe = Join-Path $ordner 'eingabe.txt'
        [System.IO.File]::WriteAllText($eingabe, "9`r`n0`r`n", [System.Text.Encoding]::ASCII)
        $cmdExe = [System.IO.Path]::Combine([Environment]::SystemDirectory, 'cmd.exe')
        $r = Invoke-WaechterTestProzess -Programm $cmdExe -Befehlszeile ('/d /c ""' + $cmdDatei + '" < "' + $eingabe + '""') -Umgebung (Get-WaechterSaubereUmgebung) -ZeitlimitSek 60
        Assert-WaechterFalsch $r.ZeitUeberschritten 'Menue haengt nicht'
        Assert-WaechterGleich 0 $r.ExitCode ('Exitcode, Ausgabe: ' + $r.Stdout + ' ' + $r.Stderr)
        Assert-WaechterGleich 2 ([regex]::Matches($r.Stdout, 'Auswahl:')).Count 'Menue zweimal angezeigt'
        Assert-WaechterWahr ($r.Stdout -match 'Rechte: (Standardbenutzer|Administrator)') 'Rechte angezeigt'
        Assert-WaechterWahr ([string]::IsNullOrWhiteSpace($r.Stderr)) ('keine cmd-Fehler: ' + $r.Stderr)
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Testrunner: Argumente nach Windows-Regeln in Anfuehrungszeichen (Rundreise durch echten Prozess)' -Skript {
    Assert-WaechterGleich 'abc' (ConvertTo-WaechterTestArgument 'abc') 'einfach'
    Assert-WaechterGleich '""' (ConvertTo-WaechterTestArgument '') 'leer'
    Assert-WaechterGleich '"a b"' (ConvertTo-WaechterTestArgument 'a b') 'Leerzeichen'
    Assert-WaechterGleich '"a\"b"' (ConvertTo-WaechterTestArgument 'a"b') 'Anfuehrungszeichen'
    Assert-WaechterGleich '"C:\x y\\"' (ConvertTo-WaechterTestArgument 'C:\x y\') 'Backslash am Ende'
    Assert-WaechterGleich '"a\\\"b c"' (ConvertTo-WaechterTestArgument 'a\"b c') 'Backslash vor Anfuehrungszeichen'
    Assert-WaechterGleich 'C:\x\y' (ConvertTo-WaechterTestArgument 'C:\x\y') 'Backslashes ohne Anfuehrungszeichen bleiben'
    $ordner = New-WaechterTestOrdner 'argumente'
    try {
        $skript = Join-Path $ordner 'echo.ps1'
        Write-WaechterTestDatei -Pfad $skript -Inhalt 'foreach ($a in $args) { [Console]::Out.WriteLine(''ARG='' + [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes([string]$a))) }'
        $werte = @('a b', 'a"b', 'C:\x y\', 'x\\"y z', 'tab	ende', 'Umlaut ae oe ue')
        $r = Invoke-WaechterEngineProzess -Skript $skript -Argumente $werte -ZeitlimitSek 60
        $zurueck = [System.Collections.Generic.List[string]]::new()
        foreach ($z in $r.Fremdzeilen) { if ($z.StartsWith('ARG=', [System.StringComparison]::Ordinal)) { $zurueck.Add([System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($z.Substring(4)))) } }
        Assert-WaechterGleichExakt ($werte -join '|') ($zurueck.ToArray() -join '|') ('Argumente unveraendert angekommen, stderr: ' + $r.Stderr)
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Testrunner: Zeitlimit beendet den ganzen Prozessbaum' -Skript {
    $ordner = New-WaechterTestOrdner 'zeitlimit'
    $enkel = 0
    try {
        $pidDatei = Join-Path $ordner 'enkel.pid'
        $psExe = [System.IO.Path]::Combine([Environment]::SystemDirectory, 'WindowsPowerShell\v1.0\powershell.exe')
        $skript = Join-Path $ordner 'haengt.ps1'
        Write-WaechterTestDatei -Pfad $skript -Inhalt (@(
            ('$e = Start-Process -FilePath ''' + $psExe + ''' -ArgumentList ''-NoProfile -NonInteractive -Command Start-Sleep -Seconds 120'' -WindowStyle Hidden -PassThru')
            ('[System.IO.File]::WriteAllText(''' + $pidDatei.Replace("'", "''") + ''', [string]$e.Id)')
            'Start-Sleep -Seconds 120'
        ) -join "`r`n")
        $uhr = [System.Diagnostics.Stopwatch]::StartNew()
        $r = Invoke-WaechterTestProzess -Programm $psExe -Argumente @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', $skript) -ZeitlimitSek 15
        $uhr.Stop()
        Assert-WaechterWahr $r.ZeitUeberschritten 'Zeitlimit erkannt'
        Assert-WaechterWahr ($uhr.ElapsedMilliseconds -lt 60000) ('Abbruch dauerte ' + $uhr.ElapsedMilliseconds + ' ms')
        Assert-WaechterWahr ([System.IO.File]::Exists($pidDatei)) 'Enkelprozess wurde gestartet'
        $enkel = [int][System.IO.File]::ReadAllText($pidDatei)
        $lebt = $true
        for ($i = 0; $i -lt 20; $i++) {
            $p = $null
            try { $p = [System.Diagnostics.Process]::GetProcessById($enkel) } catch { $p = $null }
            $weg = $true
            if ($null -ne $p) { try { $weg = ($p.HasExited -or -not [string]::Equals($p.ProcessName, 'powershell', [System.StringComparison]::OrdinalIgnoreCase)) } catch { $weg = $true } }
            if ($weg) { $lebt = $false; break }
            Start-Sleep -Milliseconds 250
        }
        Assert-WaechterFalsch $lebt ('Enkelprozess ' + $enkel + ' laeuft nach dem Abbruch noch')

        $schlaeft = Join-Path $ordner 'schlaeft.ps1'
        Write-WaechterTestDatei -Pfad $schlaeft -Inhalt 'Start-Sleep -Seconds 60'
        Assert-WaechterFehler { Invoke-WaechterEngineProzess -Skript $schlaeft -Argumente @() -ZeitlimitSek 3 } 'Invoke-WaechterEngineProzess meldet Zeitueberschreitung als Fehler'
    } finally {
        foreach ($datei in @((Join-Path $ordner 'enkel.pid'))) {
            if (-not [System.IO.File]::Exists($datei)) { continue }
            $n = 0
            if ([int]::TryParse([System.IO.File]::ReadAllText($datei), [ref]$n) -and $n -gt 0) {
                try { $p = [System.Diagnostics.Process]::GetProcessById($n); if ([string]::Equals($p.ProcessName, 'powershell', [System.StringComparison]::OrdinalIgnoreCase) -and -not $p.HasExited) { $p.Kill() } } catch { }
            }
        }
        Start-Sleep -Milliseconds 300
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Testrunner: Registry-Testwerte nur unter der eigenen Laufwurzel, Zeitstempel kulturunabhaengig' -Skript {
    $m = [regex]::Match($script:TestRegistryWurzel, '^Software\\WaechterTest\\lauf-([0-9]{14})-p([0-9]{1,10})-[0-9a-f]{6}\z')
    Assert-WaechterWahr $m.Success ('Laufwurzel: ' + $script:TestRegistryWurzel)
    Assert-WaechterGleichExakt ($PID.ToString([System.Globalization.CultureInfo]::InvariantCulture)) $m.Groups[2].Value 'PID dieses Laufs in der Wurzel'
    $zeit = [datetime]::MinValue
    Assert-WaechterWahr ([datetime]::TryParseExact($m.Groups[1].Value, 'yyyyMMddHHmmss', [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$zeit)) 'Zeitstempel gregorianisch lesbar'
    Assert-WaechterWahr ([Math]::Abs(((Get-Date) - $zeit).TotalHours) -lt 24) ('Zeitstempel plausibel: ' + $m.Groups[1].Value)
    $eigen = New-WaechterTestRegistrySchluessel 'schutz-wache'
    Set-WaechterTestRegistryWert -Schluessel $eigen -Name 'W' -Wert 'Write-Output test'
    Assert-WaechterFehler { Set-WaechterTestRegistryWert -Schluessel 'HKCU:\Software\WaechterTest\lauf-19990101000000-abcdef\x' -Name 'W' -Wert 'x' } 'fremde Laufwurzel'
    Assert-WaechterFehler { Set-WaechterTestRegistryWert -Schluessel 'HKCU:\Software\WaechterTest\x' -Name 'W' -Wert 'x' } 'Basis ohne Laufwurzel'
    Assert-WaechterFehler { Set-WaechterTestRegistryWert -Schluessel ($eigen + '\..\..\fremd') -Name 'W' -Wert 'x' } 'Punkt-Punkt'
    Assert-WaechterFehler { Set-WaechterTestRegistryWert -Schluessel ('HKLM:\' + $script:TestRegistryWurzel + '\x') -Name 'W' -Wert 'x' } 'nur HKCU'
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Testrunner: Registry-Wurzeln beendeter Laeufe werden weggeraeumt (auch nach hartem Abbruch), laufende und fremde bleiben' -Skript {
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $zeit = (Get-Date).ToString('yyyyMMddHHmmss', $inv)
    $eigenePid = $PID.ToString($inv)
    Assert-WaechterFalsch (Test-WaechterTestRegistryWurzelVerwaist -Name $script:TestRegistryWurzel.Substring($script:TestRegistryBasis.Length + 1)) 'eigene Wurzel nie'
    Assert-WaechterFalsch (Test-WaechterTestRegistryWurzelVerwaist -Name ('lauf-' + $zeit + '-p' + $eigenePid + '-abcdef')) 'Prozess laeuft und ist vor der Wurzel gestartet'
    Assert-WaechterWahr (Test-WaechterTestRegistryWurzelVerwaist -Name ('lauf-19990101000000-p' + $eigenePid + '-abcdef')) 'PID neu vergeben: Prozess ist juenger als die Wurzel'
    Assert-WaechterFalsch (Test-WaechterTestRegistryWurzelVerwaist -Name ('lauf-' + $zeit + '-abcdef')) 'Format ohne PID, juenger als 2 Stunden'
    Assert-WaechterWahr (Test-WaechterTestRegistryWurzelVerwaist -Name 'lauf-19990101000000-abcdef') 'Format ohne PID, aelter als 2 Stunden'
    foreach ($fremd in @('fremd', 'Run', 'lauf-x', ('lauf-' + $zeit + '-p' + $eigenePid + '-abcdef-x'), ('lauf-' + $zeit + '-p' + $eigenePid + '-ABCDEF'), ('lauf-19990101000000-p' + $eigenePid + '-abcdef' + [char]0x202E))) {
        Assert-WaechterFalsch (Test-WaechterTestRegistryWurzelVerwaist -Name $fremd) ('fremder Name wird nie angefasst: ' + $fremd)
    }

    $ordner = New-WaechterTestOrdner 'regabbruch'
    $kopieWurzel = $null
    try {
        $kopie = New-WaechterEngineKopie -Ordner $ordner -MitRunner -ModulPlatzhalter
        $marker = Join-Path $ordner 'wurzel.txt'
        Write-WaechterTestDatei -Pfad (Join-Path $kopie 'tests\Test-Probe.ps1') -Inhalt ("Register-WaechterTest -Gruppe 'Probe' -Name 'Abbruch' -Skript { [void](New-WaechterTestRegistrySchluessel 'probe'); [System.IO.File]::WriteAllText('" + $marker.Replace("'", "''") + "', `$script:TestRegistryWurzel); [System.Diagnostics.Process]::GetCurrentProcess().Kill() }")
        $psExe = [System.IO.Path]::Combine([Environment]::SystemDirectory, 'WindowsPowerShell\v1.0\powershell.exe')
        $r = Invoke-WaechterTestProzess -Programm $psExe -Argumente @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $kopie 'tests\Invoke-WaechterTests.ps1'), '-Gruppe', 'Probe') -Umgebung (Get-WaechterSaubereUmgebung) -ZeitlimitSek 150
        Assert-WaechterFalsch $r.ZeitUeberschritten 'Runner-Kopie beendet sich selbst'
        Assert-WaechterWahr ([System.IO.File]::Exists($marker)) ('Probe lief, Ausgabe: ' + $r.Stdout + ' ' + $r.Stderr)
        $kopieWurzel = [System.IO.File]::ReadAllText($marker).Trim()
        Assert-WaechterWahr ($kopieWurzel -cmatch '^Software\\WaechterTest\\lauf-[0-9]{14}-p[0-9]{1,10}-[0-9a-f]{6}\z') ('Wurzel der Kopie: ' + $kopieWurzel)
        Assert-WaechterFalsch ([string]::Equals($kopieWurzel, $script:TestRegistryWurzel, [System.StringComparison]::OrdinalIgnoreCase)) 'eigene Wurzel der Kopie'
        $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($kopieWurzel)
        Assert-WaechterWahr ($null -ne $k) 'nach dem harten Abbruch blieb die Wurzel stehen (finally lief nicht)'
        $k.Close()
        $eigen = New-WaechterTestRegistrySchluessel 'aufraeumen-wache'
        Clear-WaechterTestRegistryAlt
        $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($kopieWurzel)
        Assert-WaechterWahr ($null -eq $k) 'Wurzel des beendeten Laufs weggeraeumt'
        if ($null -ne $k) { $k.Close() }
        $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($eigen.Substring(6))
        Assert-WaechterWahr ($null -ne $k) 'eigene Wurzel bleibt'
        if ($null -ne $k) { $k.Close() }
    } finally {
        if ($null -ne $kopieWurzel -and $kopieWurzel -cmatch '^Software\\WaechterTest\\lauf-[0-9]{14}-p[0-9]{1,10}-[0-9a-f]{6}\z' -and -not [string]::Equals($kopieWurzel, $script:TestRegistryWurzel, [System.StringComparison]::OrdinalIgnoreCase)) {
            try { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($kopieWurzel, $false) } catch { }
        }
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Testrunner laedt nur tests\Test-<Name>.ps1 und die feste Modulliste' -Skript {
    $ordner = New-WaechterTestOrdner 'runnerkopie'
    try {
        $kopie = New-WaechterEngineKopie -Ordner $ordner -MitRunner -ModulPlatzhalter
        $marker = Join-Path $ordner 'geladen.txt'
        $tests = Join-Path $kopie 'tests'
        Write-WaechterTestDatei -Pfad (Join-Path $tests 'Test-Probe.ps1') -Inhalt "Register-WaechterTest -Gruppe 'Probe' -Name 'Probe-Test' -Skript { Assert-WaechterWahr `$true 'immer wahr' }"
        foreach ($fremd in @('Test-Boese.ps1~', 'Test-Boese.ps1.bak', 'Test-Boese.ps1x', 'test-boese.ps1', 'Test-Bo ese.ps1', 'Boese.ps1')) {
            Write-WaechterTestDatei -Pfad (Join-Path $tests $fremd) -Inhalt (Get-WaechterMarkerZeile -Marker $marker -Text $fremd)
        }
        Write-WaechterTestDatei -Pfad (Join-Path $kopie 'modules\Boese.ps1') -Inhalt (Get-WaechterMarkerZeile -Marker $marker -Text 'modules\Boese.ps1')
        $r = Invoke-WaechterEngineProzess -Skript (Join-Path $tests 'Invoke-WaechterTests.ps1') -Argumente @('-Gruppe', 'Probe') -Umgebung (Get-WaechterSaubereUmgebung) -ZeitlimitSek 170
        $text = (@($r.Zeilen) -join "`n")
        Assert-WaechterGleich 0 $r.ExitCode ('Exitcode, Ausgabe: ' + $text + ' ' + $r.Stderr)
        Assert-WaechterWahr ($text -match '\[ OK \] Probe / Probe-Test') 'Probe-Test lief'
        Assert-WaechterWahr ($text -match 'Ergebnis: 1 bestanden, 0 fehlgeschlagen') ('Ergebnis: ' + $text)
        Assert-WaechterFalsch ([System.IO.File]::Exists($marker)) ('fremde Datei geladen: ' + (Get-WaechterMarkerText $marker))
    } finally { Remove-WaechterTestOrdner $ordner }
}

function Get-SchutzOrdnerStand {
    param([Parameter(Mandatory = $true)][string]$Ordner)
    $zeilen = [System.Collections.Generic.List[string]]::new()
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        foreach ($f in [System.IO.Directory]::GetFiles($Ordner, '*', [System.IO.SearchOption]::AllDirectories)) {
            $zeilen.Add($f.Substring($Ordner.Length) + '|' + [int][System.IO.File]::GetAttributes($f) + '|' + [System.BitConverter]::ToString($sha.ComputeHash([System.IO.File]::ReadAllBytes($f))))
        }
        foreach ($d in [System.IO.Directory]::GetDirectories($Ordner, '*', [System.IO.SearchOption]::AllDirectories)) { $zeilen.Add($d.Substring($Ordner.Length) + '|Ordner') }
    } finally { $sha.Dispose() }
    $zeilen.Sort([System.StringComparer]::Ordinal)
    return ($zeilen.ToArray() -join "`n")
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Remove-WaechterTestOrdner verweigert Wege ueber eine Junction und ungueltige Namen, entfernt Verweise nur als Verweis, aendert Attribute harter Links nie' -Skript {
    $aussen = New-WaechterTestOrdner 'link-aussen'
    $ordner = New-WaechterTestOrdner 'link'
    $hl = Join-Path $aussen 'hl.txt'
    try {
        $opfer = Join-Path $aussen 'opfer'
        [void][System.IO.Directory]::CreateDirectory((Join-Path $opfer 'unter'))
        Write-WaechterTestDatei -Pfad (Join-Path $opfer 'a.txt') -Inhalt 'aussen a'
        Write-WaechterTestDatei -Pfad (Join-Path $opfer 'unter\b.txt') -Inhalt 'aussen b'
        [System.IO.File]::SetAttributes((Join-Path $opfer 'a.txt'), [System.IO.FileAttributes]::ReadOnly)
        $vorher = Get-SchutzOrdnerStand $opfer
        Assert-WaechterWahr ($vorher.Length -gt 0) 'Fingerabdruck vorhanden'

        $j3 = Join-Path $ordner 'j3'
        $null = New-Item -ItemType Junction -Path $j3 -Value $aussen
        foreach ($p in @((Join-Path $j3 'opfer'), ('\\?\' + (Join-Path $j3 'opfer')), (Join-Path $j3 'opfer\unter'), ('\\?\' + (Join-Path $j3 'opfer\unter')))) {
            $meldung = ''
            try { Remove-WaechterTestOrdner $p } catch { $meldung = $_.Exception.Message }
            Assert-WaechterWahr ($meldung.IndexOf('Verweis auf dem Weg', [System.StringComparison]::Ordinal) -ge 0) ('verweigert wegen Junction: ' + $p + ' -> ' + $meldung)
            Assert-WaechterGleichExakt $vorher (Get-SchutzOrdnerStand $opfer) ('Inhalt aussen unberuehrt nach ' + $p)
        }
        $x = Join-Path $ordner 'x'
        [void][System.IO.Directory]::CreateDirectory($x)
        $j4 = Join-Path $x 'j4'
        $null = New-Item -ItemType Junction -Path $j4 -Value $aussen
        foreach ($p in @((Join-Path $j4 'opfer'), ('\\?\' + (Join-Path $j4 'opfer')))) {
            Assert-WaechterFehler { Remove-WaechterTestOrdner $p } ('Junction mitten im Weg: ' + $p)
            Assert-WaechterGleichExakt $vorher (Get-SchutzOrdnerStand $opfer) ('Inhalt aussen unberuehrt nach ' + $p)
        }
        foreach ($p in @(($ordner + '\x:strom'), ('\\?\' + $ordner + '\x:strom'), ($ordner + '\x\a*b'), ('\\?\' + $ordner + '\x' + [char]9))) {
            $meldung = ''
            try { Remove-WaechterTestOrdner $p } catch { $meldung = $_.Exception.Message }
            Assert-WaechterWahr ($meldung.IndexOf('nur exakte Pfade unter tests\fixtures', [System.StringComparison]::Ordinal) -ge 0) ('ungueltiges Namenszeichen abgelehnt: ' + $p + ' -> ' + $meldung)
        }
        Assert-WaechterWahr ([System.IO.Directory]::Exists($x)) 'x bleibt nach den abgelehnten Aufrufen'

        Remove-WaechterTestOrdner $j4
        Assert-WaechterFalsch ([System.IO.Directory]::Exists($j4)) 'Junction j4 entfernt'
        Assert-WaechterGleichExakt $vorher (Get-SchutzOrdnerStand $opfer) 'Inhalt aussen unberuehrt (Ziel war die Junction)'

        Write-WaechterTestDatei -Pfad $hl -Inhalt 'harter Link'
        $innen = Join-Path $ordner 'innen'
        $innen2 = Join-Path $ordner 'innen2'
        foreach ($d in @($innen, $innen2)) {
            [void][System.IO.Directory]::CreateDirectory($d)
            $null = New-Item -ItemType HardLink -Path (Join-Path $d 'hl.txt') -Value $hl
        }
        Assert-WaechterGleichExakt 'HardLink' ([string]([System.IO.FileInfo]::new($hl)).LinkType) 'Vorbedingung: harter Link angelegt'
        [System.IO.File]::SetAttributes($hl, [System.IO.FileAttributes]::Hidden)
        $eigen = Join-Path $innen 'eigen.txt'
        Write-WaechterTestDatei -Pfad $eigen -Inhalt 'eigen'
        [System.IO.File]::SetAttributes($eigen, [System.IO.FileAttributes]::ReadOnly)
        Remove-WaechterTestOrdner $innen
        Assert-WaechterFalsch ([System.IO.Directory]::Exists($innen)) 'innen entfernt (auch die eigene schreibgeschuetzte Datei)'
        Assert-WaechterWahr (([int][System.IO.File]::GetAttributes($hl) -band [int][System.IO.FileAttributes]::Hidden) -ne 0) 'Attribut Versteckt der Datei aussen bleibt'
        Assert-WaechterGleichExakt 'harter Link' ([System.IO.File]::ReadAllText($hl)) 'Inhalt der Datei aussen unveraendert'
        [System.IO.File]::SetAttributes($hl, [System.IO.FileAttributes]::ReadOnly)
        $meldung = ''
        try { Remove-WaechterTestOrdner ('\\?\' + $innen2) } catch { $meldung = $_.Exception.Message }
        Assert-WaechterWahr ($meldung.IndexOf('schreibgeschuetzt', [System.StringComparison]::Ordinal) -ge 0) ('schreibgeschuetzter harter Link: Fehler mit Grund -> ' + $meldung)
        Assert-WaechterWahr (([int][System.IO.File]::GetAttributes($hl) -band [int][System.IO.FileAttributes]::ReadOnly) -ne 0) 'Schreibschutz der Datei aussen bleibt'
        [System.IO.File]::SetAttributes($hl, [System.IO.FileAttributes]::Normal)

        Remove-WaechterTestOrdner $ordner
        Assert-WaechterFalsch ([System.IO.Directory]::Exists($ordner)) 'Testordner entfernt'
        Assert-WaechterGleichExakt $vorher (Get-SchutzOrdnerStand $opfer) 'Inhalt aussen unberuehrt nach dem Loeschen des Testordners'
        Assert-WaechterGleichExakt 'harter Link' ([System.IO.File]::ReadAllText($hl)) 'Datei aussen noch da'
    } finally {
        try { if ([System.IO.File]::Exists($hl)) { [System.IO.File]::SetAttributes($hl, [System.IO.FileAttributes]::Normal) } } catch { }
        Remove-WaechterTestOrdner $ordner
        Remove-WaechterTestOrdner $aussen
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Remove-WaechterTestOrdner: nicht feststellbare Linkzahl zaehlt wie mehrere Links, der Schreibschutz der Datei aussen bleibt' -Skript {
    $aussen = New-WaechterTestOrdner 'zahl-aussen'
    $ordner = New-WaechterTestOrdner 'zahl'
    $alle = [System.Collections.Generic.List[object]]::new()
    $sperre = $null
    $verweigert = $null
    $ord = [System.StringComparison]::Ordinal
    $istRo = { param([string]$p) return (([int][System.IO.File]::GetAttributes($p) -band [int][System.IO.FileAttributes]::ReadOnly) -ne 0) }
    $neuerFall = {
        param([string]$k)
        $h = Join-Path $aussen ('hart-' + $k + '.txt')
        $f = Join-Path $ordner ('fall-' + $k)
        [void][System.IO.Directory]::CreateDirectory($f)
        Write-WaechterTestDatei -Pfad $h -Inhalt ('aussen ' + $k)
        $null = New-Item -ItemType HardLink -Path (Join-Path $f 'h.txt') -Value $h
        [System.IO.File]::SetAttributes($h, [System.IO.FileAttributes]::ReadOnly)
        return [pscustomobject]@{ Hart = $h; Fall = $f; Link = (Join-Path $f 'h.txt') }
    }
    try {
        $a = & $neuerFall 'a'; $alle.Add($a)
        $b = & $neuerFall 'b'; $alle.Add($b)
        $c = & $neuerFall 'c'; $alle.Add($c)
        foreach ($x in $alle) {
            Assert-WaechterWahr (Test-WaechterTestMehrfachLink -Pfad $x.Link) ('ohne Sperre: zwei Links erkannt: ' + $x.Link)
            Assert-WaechterWahr (& $istRo $x.Link) ('Vorbedingung: Link schreibgeschuetzt: ' + $x.Link)
        }

        $sperre = [System.IO.File]::Open($a.Hart, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
        $lt = ([System.IO.FileInfo]::new($a.Link)).LinkType
        Assert-WaechterWahr ($null -eq $lt) ('Vorbedingung: gesperrt liefert LinkType still $null, nicht ' + [string]$lt)
        Assert-WaechterWahr (Test-WaechterTestMehrfachLink -Pfad $a.Link) 'gesperrt ohne Lese-Freigabe: Linkzahl unbekannt -> $true'
        Assert-WaechterWahr (Test-WaechterTestMehrfachLink -Pfad ('\\?\' + $a.Link)) 'gesperrt, \\?\-Form: $true'
        $meldung = ''
        try { Remove-WaechterTestOrdner $a.Fall } catch { $meldung = $_.Exception.Message }
        Assert-WaechterWahr ($meldung.IndexOf('Datei nicht entfernt (schreibgeschuetzt', $ord) -ge 0) ('T38: Fehler mit Grund -> ' + $meldung)
        Assert-WaechterWahr (& $istRo $a.Hart) 'T38: Schreibschutz der Datei aussen bleibt'
        Assert-WaechterWahr ([System.IO.File]::Exists($a.Link)) 'T38: Link bleibt'
        $sperre.Dispose(); $sperre = $null

        $ich = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
        $regel = [System.Security.AccessControl.FileSystemAccessRule]::new($ich, [System.Security.AccessControl.FileSystemRights]::ReadData, [System.Security.AccessControl.AccessControlType]::Deny)
        $verweigert = [pscustomobject]@{ Pfad = $b.Hart; Regel = $regel }
        $acl = [System.IO.File]::GetAccessControl($b.Hart)
        $acl.AddAccessRule($regel)
        [System.IO.File]::SetAccessControl($b.Hart, $acl)
        Assert-WaechterFehler { [void][System.IO.File]::ReadAllBytes($b.Link) } 'Vorbedingung: Leserecht verweigert'
        $lt = ([System.IO.FileInfo]::new($b.Link)).LinkType
        Assert-WaechterWahr ($null -eq $lt) ('Vorbedingung: ohne Leserecht liefert LinkType still $null, nicht ' + [string]$lt)
        Assert-WaechterWahr (Test-WaechterTestMehrfachLink -Pfad $b.Link) 'ohne Leserecht: Linkzahl unbekannt -> $true'
        $meldung = ''
        try { Remove-WaechterTestOrdner ('\\?\' + $b.Fall) } catch { $meldung = $_.Exception.Message }
        Assert-WaechterWahr ($meldung.IndexOf('Datei nicht entfernt (schreibgeschuetzt', $ord) -ge 0) ('ohne Leserecht: Fehler mit Grund -> ' + $meldung)
        Assert-WaechterWahr (& $istRo $b.Hart) 'ohne Leserecht: Schreibschutz der Datei aussen bleibt'
        Assert-WaechterWahr ([System.IO.File]::Exists($b.Link)) 'ohne Leserecht: Link bleibt'
        $acl = [System.IO.File]::GetAccessControl($b.Hart)
        [void]$acl.RemoveAccessRule($regel)
        [System.IO.File]::SetAccessControl($b.Hart, $acl)
        $verweigert = $null
        Assert-WaechterGleichExakt 'aussen b' ([System.IO.File]::ReadAllText($b.Hart)) 'Leserecht zurueck, Inhalt aussen unveraendert'
        Assert-WaechterWahr (Test-WaechterTestMehrfachLink -Pfad $b.Link) 'wieder lesbar: zwei Links erkannt'

        $sperre = [System.IO.File]::Open($c.Hart, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::Read)
        Assert-WaechterGleichExakt 'HardLink' ([string]([System.IO.FileInfo]::new($c.Link)).LinkType) 'T38b: mit Lese-Freigabe kennt LinkType die Links'
        Assert-WaechterWahr (Test-WaechterTestMehrfachLink -Pfad $c.Link) 'T38b: zwei Links -> $true'
        $meldung = ''
        try { Remove-WaechterTestOrdner $c.Fall } catch { $meldung = $_.Exception.Message }
        Assert-WaechterWahr ($meldung.IndexOf('Datei nicht entfernt (schreibgeschuetzt', $ord) -ge 0) ('T38b: Fehler mit Grund -> ' + $meldung)
        Assert-WaechterWahr (& $istRo $c.Hart) 'T38b: Schreibschutz der Datei aussen bleibt'
        $sperre.Dispose(); $sperre = $null

        $einzeln = Join-Path $ordner 'einzeln.txt'
        Write-WaechterTestDatei -Pfad $einzeln -Inhalt 'ein Link'
        Assert-WaechterFalsch (Test-WaechterTestMehrfachLink -Pfad $einzeln) 'ein Link, lesbar: $false'
        Assert-WaechterWahr (Test-WaechterTestMehrfachLink -Pfad (Join-Path $ordner 'fehlt.txt')) 'Datei fehlt: unbekannt -> $true'
        $sperre = [System.IO.File]::Open($einzeln, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
        Assert-WaechterWahr (Test-WaechterTestMehrfachLink -Pfad $einzeln) 'ein Link, gesperrt: unbekannt -> $true'
        $sperre.Dispose(); $sperre = $null
        [System.IO.File]::SetAttributes($einzeln, [System.IO.FileAttributes]::ReadOnly)

        foreach ($x in $alle) { [System.IO.File]::SetAttributes($x.Hart, [System.IO.FileAttributes]::Normal) }
        $fixtures = [System.IO.Path]::Combine($script:TestOrdner, 'fixtures').TrimEnd('\') + '\'
        Assert-WaechterWahr ($ordner.StartsWith($fixtures, $ord)) 'Vorbedingung: Testordner in eigener Schreibweise unter tests\fixtures'
        $anders = $fixtures.ToUpperInvariant() + $ordner.Substring($fixtures.Length)
        Assert-WaechterFalsch ([string]::Equals($anders, $ordner, $ord)) 'Vorbedingung: Aufruf in anderer Schreibweise'
        $echterHelfer = ${function:Remove-WaechterTestDatei}
        $gesehen = [System.Collections.Generic.List[string]]::new()
        & {
            function Remove-WaechterTestDatei { param([Parameter(Mandatory = $true)][string]$Pfad) $gesehen.Add($Pfad); & $echterHelfer -Pfad $Pfad }
            Remove-WaechterTestOrdner $anders
        }
        Assert-WaechterFalsch ([System.IO.Directory]::Exists($ordner)) 'Testordner entfernt (auch die eigene schreibgeschuetzte Datei)'
        Assert-WaechterGleich 4 $gesehen.Count 'vier Dateien ueber den Helfer entfernt'
        foreach ($g in $gesehen) { Assert-WaechterWahr ($g.StartsWith('\\?\' + $ordner + '\', $ord)) ('Loeschziel in eigener Schreibweise: ' + $g) }
        foreach ($x in $alle) {
            Assert-WaechterGleichExakt ('aussen ' + $x.Hart.Substring($x.Hart.Length - 5, 1)) ([System.IO.File]::ReadAllText($x.Hart)) ('Datei aussen noch da: ' + $x.Hart)
            Assert-WaechterFalsch (Test-WaechterTestMehrfachLink -Pfad $x.Hart) ('Datei aussen hat wieder genau einen Link: ' + $x.Hart)
        }
    } finally {
        if ($null -ne $sperre) { $sperre.Dispose() }
        if ($null -ne $verweigert) {
            try { $acl = [System.IO.File]::GetAccessControl($verweigert.Pfad); [void]$acl.RemoveAccessRule($verweigert.Regel); [System.IO.File]::SetAccessControl($verweigert.Pfad, $acl) } catch { }
        }
        foreach ($x in $alle) { try { if ([System.IO.File]::Exists($x.Hart)) { [System.IO.File]::SetAttributes($x.Hart, [System.IO.FileAttributes]::Normal) } } catch { } }
        Remove-WaechterTestOrdner $ordner
        Remove-WaechterTestOrdner $aussen
    }
}

function ConvertTo-SchutzUtf16Hex {
    param([AllowEmptyString()][string]$Text)
    $b = [byte[]]::new($Text.Length * 2)
    if ($Text.Length -gt 0) { [System.Buffer]::BlockCopy($Text.ToCharArray(), 0, $b, 0, $b.Length) }
    return [System.BitConverter]::ToString($b)
}

function ConvertTo-SchutzNativVergleich {
    param([AllowNull()][object]$Wert)
    if ($null -eq $Wert) { return 'null' }
    if ($Wert -is [byte[]]) { return ('byte[]:' + [Convert]::ToBase64String($Wert)) }
    if ($Wert -is [string[]]) {
        $teile = [System.Collections.Generic.List[string]]::new()
        foreach ($t in $Wert) { $teile.Add((ConvertTo-SchutzUtf16Hex $t)) }
        return ('string[' + $Wert.Length + ']:' + ($teile.ToArray() -join '|'))
    }
    if ($Wert -is [string]) { return ('string:' + (ConvertTo-SchutzUtf16Hex $Wert)) }
    return ($Wert.GetType().FullName + ':' + [System.Convert]::ToString($Wert, [System.Globalization.CultureInfo]::InvariantCulture))
}

function Get-SchutzNativNetzWerte {
    param([Parameter(Mandatory = $true)][string]$Unterpfad)
    $erg = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::Ordinal)
    $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($Unterpfad, $false)
    if ($null -eq $k) { throw ('Testschluessel fehlt: ' + $Unterpfad) }
    try {
        foreach ($n in $k.GetValueNames()) {
            $erg.Add($n, [pscustomobject]@{ Art = [string]$k.GetValueKind($n); Wert = $k.GetValue($n, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames) })
        }
    } finally { $k.Close() }
    return , $erg
}

function New-SchutzNativTestWert {
    param([Parameter(Mandatory = $true)][string]$Unterpfad, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text)
    $wurzel = [string]$script:TestRegistryWurzel
    if ([string]::IsNullOrEmpty($wurzel) -or $Unterpfad.IndexOf([char]0) -ge 0 -or $Unterpfad -match '(?:^|\\)\.\.?(?:\\|$)' -or
        -not $Unterpfad.StartsWith($wurzel + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
        throw ('New-SchutzNativTestWert: nur unterhalb HKCU:\' + $wurzel + '\')
    }
    if (-not ($script:SchutzNativSetzTyp -is [type])) {
        $asm = [AppDomain]::CurrentDomain.DefineDynamicAssembly([System.Reflection.AssemblyName]::new('WaechterNativTest'), [System.Reflection.Emit.AssemblyBuilderAccess]::Run)
        $tb = $asm.DefineDynamicModule('WaechterNativTest').DefineType('WaechterNativTest.Setzen', [System.Reflection.TypeAttributes]'Public, Sealed, Abstract')
        $u = [uint32]
        $mb = $tb.DefinePInvokeMethod('WertSetzen', ('nt' + 'dll.dll'), ('Nt' + 'Set' + 'Value' + 'Key'), [System.Reflection.MethodAttributes]'Public, Static, PinvokeImpl, HideBySig',
            [System.Reflection.CallingConventions]::Standard, [int], [Type[]]@([Microsoft.Win32.SafeHandles.SafeRegistryHandle], [byte[]], $u, $u, [byte[]], $u),
            [System.Runtime.InteropServices.CallingConvention]::Winapi, [System.Runtime.InteropServices.CharSet]::Unicode)
        $mb.SetImplementationFlags([System.Reflection.MethodImplAttributes]::PreserveSig)
        $script:SchutzNativSetzTyp = $tb.CreateType()
    }
    $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($Unterpfad, $true)
    if ($null -eq $k) { throw ('Testschluessel fehlt: ' + $Unterpfad) }
    $us = $null
    try {
        $us = New-WaechterNativNamensStruktur -Name $Name
        $daten = [byte[]]::new(($Text.Length + 1) * 2)
        if ($Text.Length -gt 0) { [System.Buffer]::BlockCopy($Text.ToCharArray(), 0, $daten, 0, $Text.Length * 2) }
        $st = [int]$script:SchutzNativSetzTyp::WertSetzen($k.Handle, $us.Struktur, [uint32]0, [uint32]1, $daten, [uint32]$daten.Length)
        if ($st -ne 0) { throw ('Testwert nicht angelegt: Windows meldet Status 0x' + $st.ToString('X8', [System.Globalization.CultureInfo]::InvariantCulture)) }
    } finally {
        if ($null -ne $us) { $us.Griff.Free() }
        $k.Close()
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Nativ: Registry-Fassaden im eigenen Testschluessel liefern Namen, Arten und Werte exakt wie .NET, dazu Grenzen, Kernel-Name und Schreibzeit' -Skript {
    $ErrorActionPreference = 'Continue'
    $warnungen = [System.Collections.Generic.List[string]]::new()
    function Write-WaechterStatus { param([Parameter(Position = 0)][AllowEmptyString()][string]$Text, [Parameter(Position = 1)][string]$Typ = 'Info', $Prozent, [switch]$Erzwingen)
        if ([string]::Equals($Typ, 'Warnung', [System.StringComparison]::Ordinal)) { $warnungen.Add($Text) }
    }
    $script:WaechterAktuellesModul = 'NativTest-' + [guid]::NewGuid().ToString('N').Substring(0, 8)
    Reset-WaechterNativ
    $pfad = New-WaechterTestRegistrySchluessel 'nativ-werte'
    $unter = $pfad.Substring(6)
    $zeitPfad = $null
    $ersatz = 'Ersatz' + [char]0xD800 + 'zeichen'
    $gross = [byte[]]::new(70000)
    for ($i = 0; $i -lt $gross.Length; $i++) { $gross[$i] = [byte]($i % 251) }
    $laengen = [System.Collections.Generic.Dictionary[string,long]]::new([System.StringComparer]::Ordinal)
    foreach ($paar in @(@('', 26), @('Text', 22), @('Erweitert', 32), @('Zahl', 4), @('Zahl64', 8), @('Liste', 24), @('Roh', 4), @('Leer', 0), @('Ohne', 2), @('Riesig', 70000), @($ersatz, 16))) {
        $laengen.Add([string]$paar[0], [long]$paar[1])
    }
    try {
        $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($unter, $true)
        try {
            $k.SetValue('', 'Standardwert', [Microsoft.Win32.RegistryValueKind]::String)
            $k.SetValue('Text', 'Hallo Welt', [Microsoft.Win32.RegistryValueKind]::String)
            $k.SetValue('Erweitert', '%TEMP%\waechter', [Microsoft.Win32.RegistryValueKind]::ExpandString)
            $k.SetValue('Zahl', ([int](-5)), [Microsoft.Win32.RegistryValueKind]::DWord)
            $k.SetValue('Zahl64', ([long]1234567890123), [Microsoft.Win32.RegistryValueKind]::QWord)
            $k.SetValue('Liste', [string[]]@('eins', '', 'drei'), [Microsoft.Win32.RegistryValueKind]::MultiString)
            $k.SetValue('Roh', [byte[]]@(0, 1, 2, 255), [Microsoft.Win32.RegistryValueKind]::Binary)
            $k.SetValue('Leer', [byte[]]::new(0), [Microsoft.Win32.RegistryValueKind]::Binary)
            $k.SetValue('Ohne', [byte[]]@(7, 8), [Microsoft.Win32.RegistryValueKind]::None)
            $k.SetValue('Riesig', $gross, [Microsoft.Win32.RegistryValueKind]::Binary)
            $k.SetValue($ersatz, 'einzeln', [Microsoft.Win32.RegistryValueKind]::String)
        } finally { $k.Close() }
        $netz = Get-SchutzNativNetzWerte -Unterpfad $unter
        Assert-WaechterGleich 11 $netz.Count 'Gegenprobe .NET: 11 Werte'

        $roh = @(Get-WaechterRegWerteNativ -Pfad $pfad)
        Assert-WaechterGleich 1 $roh.Count 'genau ein Ergebnisobjekt (Pipeline sauber)'
        $alle = $roh[0]
        Assert-WaechterWahr ($null -ne $alle) ('Systemfunktionen verfuegbar: ' + (Get-WaechterNativFehler))
        Assert-WaechterWahr ($alle.Vorhanden -and $alle.Vollstaendig -and $null -eq $alle.Fehler) ('vollstaendig gelesen: ' + $alle.Fehler)
        Assert-WaechterGleich $netz.Count @($alle.Werte).Count 'so viele Werte wie .NET'
        foreach ($w in $alle.Werte) {
            $n = $null
            Assert-WaechterWahr ($netz.TryGetValue([string]$w.Name, [ref]$n)) ('Name exakt wie .NET: ' + $w.Anzeige)
            Assert-WaechterGleichExakt $n.Art ([string]$w.Art) ('Art von ' + $w.Anzeige)
            Assert-WaechterGleichExakt (ConvertTo-SchutzNativVergleich $n.Wert) (ConvertTo-SchutzNativVergleich $w.Wert) ('Wert von ' + $w.Anzeige)
            Assert-WaechterWahr (-not $w.Gekuerzt -and -not $w.HatNul -and $null -ne $w.Daten) ('vollstaendig, ohne NUL: ' + $w.Anzeige)
            Assert-WaechterGleich $laengen[[string]$w.Name] ([long]$w.DatenLaenge) ('DatenLaenge von ' + $w.Anzeige)
            Assert-WaechterGleich ([long]$w.DatenLaenge) ([long]$w.Daten.Length) ('Daten vollstaendig: ' + $w.Anzeige)
        }

        $namen = Get-WaechterRegWerteNativ -Pfad $pfad -NurNamen
        Assert-WaechterWahr ($namen.Vorhanden -and $namen.Vollstaendig -and $null -eq $namen.Fehler) ('-NurNamen vollstaendig: ' + $namen.Fehler)
        Assert-WaechterGleich $netz.Count @($namen.Werte).Count '-NurNamen: alle Werte'
        foreach ($w in $namen.Werte) {
            $n = $null
            Assert-WaechterWahr ($netz.TryGetValue([string]$w.Name, [ref]$n)) ('-NurNamen: Name exakt: ' + $w.Anzeige)
            Assert-WaechterGleichExakt $n.Art ([string]$w.Art) ('-NurNamen: Art von ' + $w.Anzeige)
            Assert-WaechterWahr ($null -eq $w.Daten -and $null -eq $w.Wert -and $null -eq $w.DatenLaenge -and -not $w.Gekuerzt) ('-NurNamen ohne Daten: ' + $w.Anzeige)
        }

        foreach ($grenze in @(0, 4)) {
            $teil = Get-WaechterRegWerteNativ -Pfad $pfad -MaxDaten $grenze
            Assert-WaechterWahr ($teil.Vollstaendig -and $null -eq $teil.Fehler -and @($teil.Werte).Count -eq $netz.Count) ('-MaxDaten ' + $grenze + ': alle Werte, ' + $teil.Fehler)
            foreach ($w in $teil.Werte) {
                $n = $null
                Assert-WaechterWahr ($netz.TryGetValue([string]$w.Name, [ref]$n)) ('-MaxDaten: Name exakt: ' + $w.Anzeige)
                $soll = $laengen[[string]$w.Name]
                $was = '-MaxDaten ' + $grenze + ', ' + $w.Anzeige
                Assert-WaechterGleichExakt $n.Art ([string]$w.Art) ('Art: ' + $was)
                Assert-WaechterGleich $soll ([long]$w.DatenLaenge) ('DatenLaenge: ' + $was)
                if ($soll -le $grenze) {
                    Assert-WaechterFalsch $w.Gekuerzt ('nicht gekuerzt: ' + $was)
                    Assert-WaechterGleichExakt (ConvertTo-SchutzNativVergleich $n.Wert) (ConvertTo-SchutzNativVergleich $w.Wert) ('Wert: ' + $was)
                } else {
                    Assert-WaechterWahr ($w.Gekuerzt -and $null -eq $w.Daten -and $null -eq $w.Wert) ('gekuerzt ohne Daten: ' + $was)
                }
            }
        }

        $zwei = Get-WaechterRegWerteNativ -Pfad $pfad -MaxAnzahl 2
        Assert-WaechterWahr ($zwei.Vorhanden -and -not $zwei.Vollstaendig -and @($zwei.Werte).Count -eq 2) ('-MaxAnzahl 2: zwei Werte, unvollstaendig (' + @($zwei.Werte).Count + ')')
        Assert-WaechterGleichExakt 'mehr als 2 Werte, die weiteren wurden nicht gelesen' ([string]$zwei.Fehler) '-MaxAnzahl 2: Grund'
        foreach ($w in $zwei.Werte) { Assert-WaechterWahr ($netz.ContainsKey([string]$w.Name)) ('-MaxAnzahl 2: Name exakt: ' + $w.Anzeige) }
        $genau = Get-WaechterRegWerteNativ -Pfad $pfad -MaxAnzahl $netz.Count -NurNamen
        Assert-WaechterWahr ($genau.Vollstaendig -and $null -eq $genau.Fehler -and @($genau.Werte).Count -eq $netz.Count) ('-MaxAnzahl = Anzahl: vollstaendig, ' + $genau.Fehler)
        $abgelehnt = $false
        try { $null = Get-WaechterRegWerteNativ -Pfad $pfad -MaxAnzahl 0 } catch { $abgelehnt = $true }
        Assert-WaechterWahr $abgelehnt '-MaxAnzahl 0 abgelehnt'

        foreach ($budget in @(0, 30)) {
            $b = Get-WaechterRegWerteNativ -Pfad $pfad -MaxGesamt $budget
            Assert-WaechterWahr ($b.Vollstaendig -and $null -eq $b.Fehler -and @($b.Werte).Count -eq $netz.Count) ('-MaxGesamt ' + $budget + ': alle Werte, ' + $b.Fehler)
            $summe = [long]0; $gekuerzt = 0
            foreach ($w in $b.Werte) {
                Assert-WaechterGleich $laengen[[string]$w.Name] ([long]$w.DatenLaenge) ('-MaxGesamt ' + $budget + ': DatenLaenge von ' + $w.Anzeige)
                if ($w.Gekuerzt) { $gekuerzt++; Assert-WaechterWahr ($null -eq $w.Daten) ('-MaxGesamt: gekuerzt ohne Daten: ' + $w.Anzeige); continue }
                $summe += $w.Daten.Length
                Assert-WaechterGleichExakt (ConvertTo-SchutzNativVergleich $netz[[string]$w.Name].Wert) (ConvertTo-SchutzNativVergleich $w.Wert) ('-MaxGesamt: Wert von ' + $w.Anzeige)
            }
            Assert-WaechterWahr ($summe -le $budget -and $gekuerzt -ge 1) ('-MaxGesamt ' + $budget + ': ' + $summe + ' Byte gelesen, ' + $gekuerzt + ' gekuerzt')
        }

        foreach ($name in @($netz.Keys)) {
            $e = Get-WaechterRegWertNativ -Pfad $pfad -Name $name
            $was = 'Einzelwert [' + (ConvertTo-WaechterAnzeigeText $name) + ']'
            Assert-WaechterWahr ($e.Vorhanden -and $e.Gefunden -and $null -eq $e.Fehler) ($was + ': gefunden, ' + $e.Fehler)
            Assert-WaechterWahr ([string]::Equals([string]$e.Name, $name, [System.StringComparison]::Ordinal)) ($was + ': Name exakt')
            Assert-WaechterGleichExakt $netz[$name].Art ([string]$e.Art) ($was + ': Art')
            Assert-WaechterGleichExakt (ConvertTo-SchutzNativVergleich $netz[$name].Wert) (ConvertTo-SchutzNativVergleich $e.Wert) ($was + ': Wert')
            Assert-WaechterGleich $laengen[$name] ([long]$e.DatenLaenge) ($was + ': DatenLaenge')
            Assert-WaechterFalsch $e.Gekuerzt ($was + ': nicht gekuerzt')
        }
        $r0 = Get-WaechterRegWertNativ -Pfad $pfad -Name 'Riesig' -MaxDaten 0
        Assert-WaechterWahr ($r0.Gefunden -and $r0.Gekuerzt -and $null -eq $r0.Daten -and $null -eq $r0.Wert) 'Riesig -MaxDaten 0: gekuerzt ohne Daten'
        Assert-WaechterWahr ([long]$r0.DatenLaenge -eq 70000 -and [long]$r0.Typ -eq 3) ('Riesig -MaxDaten 0: Laenge ' + $r0.DatenLaenge + ', Typ ' + $r0.Typ)
        Assert-WaechterGleichExakt 'Binary' ([string]$r0.Art) 'Riesig -MaxDaten 0: Art'
        $t4 = Get-WaechterRegWertNativ -Pfad $pfad -Name 'Text' -MaxDaten 4
        Assert-WaechterWahr ($t4.Gefunden -and $t4.Gekuerzt -and $null -eq $t4.Daten -and [long]$t4.DatenLaenge -eq 22 -and [long]$t4.Typ -eq 1) ('Text -MaxDaten 4: gekuerzt, Laenge ' + $t4.DatenLaenge)
        $z4 = Get-WaechterRegWertNativ -Pfad $pfad -Name 'Zahl' -MaxDaten 4
        Assert-WaechterWahr ($z4.Gefunden -and -not $z4.Gekuerzt -and $z4.Wert -is [int] -and $z4.Wert -eq -5) ('Zahl -MaxDaten 4: ' + $z4.Wert)
        $l0 = Get-WaechterRegWertNativ -Pfad $pfad -Name 'Leer' -MaxDaten 0
        Assert-WaechterWahr ($l0.Gefunden -and -not $l0.Gekuerzt -and [long]$l0.DatenLaenge -eq 0 -and $l0.Daten -is [byte[]]) 'Leer -MaxDaten 0: vollstaendig (0 Byte)'
        $fehlt = Get-WaechterRegWertNativ -Pfad $pfad -Name 'GibtEsNicht'
        Assert-WaechterWahr ($fehlt.Vorhanden -and -not $fehlt.Gefunden -and $null -eq $fehlt.Fehler -and $null -eq $fehlt.Wert) 'fehlender Wert: Gefunden $false ohne Fehler'
        $ohneSchluessel = Get-WaechterRegWertNativ -Pfad ($pfad + '\fehlt') -Name 'Text'
        Assert-WaechterWahr (-not $ohneSchluessel.Vorhanden -and -not $ohneSchluessel.Gefunden -and $null -eq $ohneSchluessel.Fehler) 'fehlender Schluessel: Vorhanden $false ohne Fehler'
        $ohneWerte = Get-WaechterRegWerteNativ -Pfad ($pfad + '\fehlt')
        Assert-WaechterWahr (-not $ohneWerte.Vorhanden -and -not $ohneWerte.Vollstaendig -and $null -eq $ohneWerte.Fehler -and @($ohneWerte.Werte).Count -eq 0) 'fehlender Schluessel: keine Werte, kein Fehler'

        $sid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        $kern = Get-WaechterRegKernelName -Pfad $pfad
        Assert-WaechterWahr ([string]::Equals([string]$kern, ('\REGISTRY\USER\' + $sid + '\' + $unter), [System.StringComparison]::OrdinalIgnoreCase)) ('Kernel-Name: ' + $kern)
        foreach ($form in @(('HKEY_CURRENT_USER\' + $unter), ('Registry::HKCU\' + $unter), ('HKCU\' + $unter + '\'))) {
            Assert-WaechterGleichExakt $kern ([string](Get-WaechterRegKernelName -Pfad $form)) ('gleicher Kernel-Name fuer ' + $form)
        }
        Assert-WaechterWahr ([string]::Equals([string](Get-WaechterRegKernelName -Pfad 'HKCU:\'), ('\REGISTRY\USER\' + $sid), [System.StringComparison]::OrdinalIgnoreCase)) 'Kernel-Name der Wurzel'
        Assert-WaechterWahr ($null -eq (Get-WaechterRegKernelName -Pfad ($pfad + '\fehlt'))) 'fehlender Schluessel: Kernel-Name $null'
        foreach ($schlecht in @(($pfad + [char]0 + 'x'), $pfad.Replace('\WaechterTest\', '\\WaechterTest\'), (' ' + $pfad), ([string][char]9 + $pfad))) {
            Assert-WaechterWahr ($null -eq (Get-WaechterRegKernelName -Pfad $schlecht)) ('nicht exakt oeffenbar, Kernel-Name $null: ' + (ConvertTo-WaechterAnzeigeText $schlecht))
            $x = Get-WaechterRegWerteNativ -Pfad $schlecht
            Assert-WaechterWahr (-not $x.Vorhanden -and ([string]$x.Fehler).Contains('nicht exakt oeffnen')) ('Grund: ' + $x.Fehler)
        }

        $vorher = [DateTime]::Now.AddSeconds(-2)
        $zeitPfad = New-WaechterTestRegistrySchluessel 'nativ-zeit'
        Set-WaechterTestRegistryWert -Schluessel $zeitPfad -Name 'x' -Wert 'y'
        $nachher = [DateTime]::Now.AddSeconds(2)
        $kz = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($zeitPfad.Substring(6), $false)
        try { $zeit = Get-WaechterRegSchreibzeit -Schluessel $kz } finally { $kz.Close() }
        Assert-WaechterWahr ($zeit -is [DateTime]) 'Schreibzeit als DateTime'
        Assert-WaechterWahr ($zeit -ge $vorher -and $zeit -le $nachher) ('Schreibzeit ' + $zeit.ToString('o', [System.Globalization.CultureInfo]::InvariantCulture) + ' liegt im Zeitfenster')
        Assert-WaechterGleich ([DateTimeKind]::Local) $zeit.Kind 'Schreibzeit in Ortszeit'
        $basis = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::CurrentUser, [Microsoft.Win32.RegistryView]::Registry64)
        try {
            Assert-WaechterWahr ((Get-WaechterRegSchreibzeit -Schluessel $basis) -is [DateTime]) 'Schreibzeit der Wurzel'
            $sw = $basis.OpenSubKey('Software')
            Assert-WaechterWahr ($null -ne $sw) 'Wurzel danach weiter nutzbar'
            $sw.Close()
        } finally { $basis.Close() }

        Assert-WaechterGleichExakt 'ok' ([string]$script:WaechterNativStand) 'Systemfunktionen bleiben verfuegbar'
        Assert-WaechterGleich 0 $warnungen.Count ('keine Warnungen: ' + ($warnungen.ToArray() -join ' / '))
    } finally {
        try { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($unter, $false) } catch { }
        if ($null -ne $zeitPfad) { try { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($zeitPfad.Substring(6), $false) } catch { } }
        Reset-WaechterNativ
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Nativ: Wertnamen mit NUL exakt aufgezaehlt und einzeln lesbar, nie mit dem abgeschnittenen Namen verwechselt; NUL am Namensende abgelehnt' -Skript {
    $ErrorActionPreference = 'Continue'
    Reset-WaechterNativ
    Assert-WaechterWahr (Import-WaechterNativ) ('Systemfunktionen geladen: ' + (Get-WaechterNativFehler))
    $pfad = New-WaechterTestRegistrySchluessel 'nativ-nul'
    $unter = $pfad.Substring(6)
    try {
        $nul = [string][char]0
        $versteckt = 'Eintrag' + $nul + 'versteckt'
        $vorn = $nul + 'vorn'
        Set-WaechterTestRegistryWert -Schluessel $pfad -Name 'Eintrag' -Wert 'sichtbar'
        New-SchutzNativTestWert -Unterpfad $unter -Name $versteckt -Text 'hinter NUL'
        New-SchutzNativTestWert -Unterpfad $unter -Name $vorn -Text 'NUL vorn'
        New-SchutzNativTestWert -Unterpfad $unter -Name ('Ende' + $nul + $nul) -Text 'ohne NUL am Ende'
        foreach ($fremd in @('Software\WaechterTest', ($script:TestRegistryWurzel + '-x\y'), ($unter + '\..\..\x'), ($unter + [char]0 + 'x'))) {
            $verweigert = $false
            try { New-SchutzNativTestWert -Unterpfad $fremd -Name 'x' -Text 'y' } catch { $verweigert = ([string]$_.Exception.Message).StartsWith('New-SchutzNativTestWert: nur unterhalb', [System.StringComparison]::Ordinal) }
            Assert-WaechterWahr $verweigert ('Testhelfer verweigert ' + (ConvertTo-WaechterAnzeigeText $fremd))
        }

        $erwartet = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::Ordinal)
        $erwartet.Add('Eintrag', 'sichtbar'); $erwartet.Add($versteckt, 'hinter NUL'); $erwartet.Add($vorn, 'NUL vorn'); $erwartet.Add('Ende', 'ohne NUL am Ende')
        $alle = Get-WaechterRegWerteNativ -Pfad $pfad
        Assert-WaechterWahr ($alle.Vorhanden -and $alle.Vollstaendig -and $null -eq $alle.Fehler) ('vollstaendig: ' + $alle.Fehler)
        Assert-WaechterGleich 4 @($alle.Werte).Count 'vier Werte, zwei davon mit NUL im Namen'
        foreach ($w in $alle.Werte) {
            $soll = $null
            $hex = ' (' + (ConvertTo-SchutzUtf16Hex ([string]$w.Name)) + ')'
            Assert-WaechterWahr ($erwartet.TryGetValue([string]$w.Name, [ref]$soll)) ('Name exakt: ' + $w.Anzeige + $hex)
            Assert-WaechterGleichExakt $soll ([string]$w.Wert) ('Wert von ' + $w.Anzeige + $hex)
            Assert-WaechterGleichExakt 'String' ([string]$w.Art) ('Art von ' + $w.Anzeige + $hex)
            Assert-WaechterGleich (([string]$w.Name).IndexOf([char]0) -ge 0) $w.HatNul ('HatNul: ' + $w.Anzeige + $hex)
            Assert-WaechterWahr (([string]$w.Anzeige).IndexOf([char]0) -lt 0) ('Anzeige ohne NUL: ' + $w.Anzeige + $hex)
        }
        $v = Get-WaechterRegWerteNativ -Pfad $pfad -NurNamen
        Assert-WaechterGleich 4 @($v.Werte | Where-Object { $erwartet.ContainsKey([string]$_.Name) }).Count '-NurNamen: dieselben exakten Namen'

        $e = Get-WaechterRegWertNativ -Pfad $pfad -Name $versteckt
        Assert-WaechterWahr ($e.Vorhanden -and $e.Gefunden -and $e.HatNul -and $null -eq $e.Fehler) 'Einzelwert mit NUL gefunden'
        Assert-WaechterGleichExakt 'hinter NUL' ([string]$e.Wert) 'Einzelwert mit NUL: eigener Wert, nicht der des abgeschnittenen Namens'
        $e = Get-WaechterRegWertNativ -Pfad $pfad -Name $vorn
        Assert-WaechterWahr ($e.Gefunden -and $e.HatNul -and $null -eq $e.Fehler) 'Einzelwert mit NUL vorn gefunden'
        Assert-WaechterGleichExakt 'NUL vorn' ([string]$e.Wert) 'Einzelwert mit NUL vorn: eigener Wert'
        Assert-WaechterGleichExakt 'sichtbar' ([string](Get-WaechterRegWertNativ -Pfad $pfad -Name 'Eintrag').Wert) 'abgeschnittener Name: der sichtbare Wert'
        $standard = Get-WaechterRegWertNativ -Pfad $pfad -Name ''
        Assert-WaechterWahr ($standard.Vorhanden -and -not $standard.Gefunden -and $null -eq $standard.Fehler) 'Standardwert (leerer Name) nicht mit dem Namen mit NUL vorn verwechselt'

        foreach ($name in @(('Eintrag' + $nul), ('Ende' + $nul), $nul)) {
            $e = Get-WaechterRegWertNativ -Pfad $pfad -Name $name
            $was = 'NUL am Ende (' + (ConvertTo-SchutzUtf16Hex $name) + ')'
            Assert-WaechterFalsch $e.Gefunden ($was + ': nicht gefunden')
            Assert-WaechterWahr ($null -eq $e.Wert -and $null -eq $e.Daten -and $null -eq $e.Typ) ($was + ': nichts gelesen')
            Assert-WaechterWahr (([string]$e.Fehler).StartsWith('Wertname endet mit NUL', [System.StringComparison]::Ordinal)) ($was + ': Fehler nennt den Grund: ' + $e.Fehler)
            Assert-WaechterWahr ([string]::Equals([string]$e.Name, $name, [System.StringComparison]::Ordinal) -and $e.HatNul) ($was + ': Name exakt wie angefragt')
        }

        $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($unter, $false)
        $us = $null
        try {
            $us = New-WaechterNativNamensStruktur -Name ('Eintrag' + $nul)
            $puffer = [byte[]]::new(256); $noetig = [uint32]0
            $st = [int]$script:WaechterNativTyp::WertNachName($k.Handle, $us.Struktur, [uint32]2, $puffer, [uint32]$puffer.Length, [ref]$noetig)
            Assert-WaechterGleich 0 $st 'Gegenprobe Windows: Abfrage mit NUL am Ende findet einen Wert'
            $dl = [int][BitConverter]::ToUInt32($puffer, 8)
            Assert-WaechterGleichExakt 'sichtbar' ([System.Text.Encoding]::Unicode.GetString($puffer, 12, $dl).TrimEnd([char]0)) 'Gegenprobe Windows: ... und zwar den von Eintrag'
            Assert-WaechterGleichExakt 'sichtbar' ([string]$k.GetValue($versteckt)) 'Gegenprobe .NET: liest den abgeschnittenen Namen'
            Assert-WaechterWahr ($null -eq $k.GetValue($vorn)) 'Gegenprobe .NET: der Name mit NUL vorn wird zum (fehlenden) Standardwert'
        } finally {
            if ($null -ne $us) { $us.Griff.Free() }
            $k.Close()
        }
    } finally {
        try { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($unter, $false) } catch { }
        Reset-WaechterNativ
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Nativ: geladene Treiber, Laufwerksziel und genau die neun lesenden und die drei Loesch-Importe aus Bruchstuecken, Typ einmal je Prozess' -Skript {
    $ErrorActionPreference = 'Continue'
    Reset-WaechterNativ
    try {
        $sysLw = [System.IO.Path]::GetPathRoot([Environment]::SystemDirectory).Substring(0, 2)
        $ziel = @(Get-WaechterDosGeraetZiel -Laufwerk $sysLw)
        Assert-WaechterGleich 1 $ziel.Count 'genau ein Ergebnis beim ersten Aufruf (Pipeline sauber)'
        $zielText = [string]$ziel[0]
        Assert-WaechterWahr ($zielText.StartsWith('\Device\', [System.StringComparison]::Ordinal) -or $zielText.StartsWith('\??\', [System.StringComparison]::Ordinal)) ('Ziel von ' + $sysLw + ': ' + $zielText)
        Assert-WaechterGleichExakt $zielText ([string](Get-WaechterDosGeraetZiel -Laufwerk $sysLw.ToLowerInvariant())) 'Kleinbuchstabe: dasselbe Ziel'
        $frei = Get-WaechterTestFreiesLaufwerk
        Assert-WaechterWahr ($null -eq (Get-WaechterDosGeraetZiel -Laufwerk ($frei + ':'))) ('freier Buchstabe ' + $frei + ': $null')
        foreach ($schlecht in @('', 'C', 'C:\', 'CC:', '1:', ' C:', 'C: ', ('C:' + [char]10), ('C:' + [char]0), '\\.\C:', 'C:x', ([string][char]0x0130 + ':'))) {
            $meldung = $null
            try { $null = Get-WaechterDosGeraetZiel -Laufwerk $schlecht } catch { $meldung = [string]$_.Exception.Message }
            Assert-WaechterWahr ($null -ne $meldung -and $meldung.StartsWith('Get-WaechterDosGeraetZiel: nur ein Laufwerksbuchstabe mit Doppelpunkt', [System.StringComparison]::Ordinal)) ('abgelehnt: [' + (ConvertTo-WaechterAnzeigeText $schlecht) + '] ' + $meldung)
        }

        $tr = Get-WaechterGeladeneTreiber
        Assert-WaechterWahr ($null -ne $tr) ('verfuegbar: ' + (Get-WaechterNativFehler))
        Assert-WaechterWahr ($tr.Anzahl -gt 0) ('Eintraege laut Kernel: ' + $tr.Anzahl)
        Assert-WaechterWahr ($tr.Treiber -is [string[]]) 'Treiber als string[]'
        Assert-WaechterGleich $tr.Anzahl ($tr.Treiber.Count + $tr.OhneName) 'jeder Eintrag: Name oder OhneName'
        if ($tr.Treiber.Count -gt 0) {
            Assert-WaechterWahr ($tr.Treiber[0].EndsWith('.exe', [System.StringComparison]::OrdinalIgnoreCase)) ('zuerst der Kernel: ' + $tr.Treiber[0])
            $sysDateien = 0
            foreach ($t in $tr.Treiber) {
                Assert-WaechterWahr (-not [string]::IsNullOrEmpty($t) -and $t.IndexOf([char]0) -lt 0) ('Name ohne NUL: ' + (ConvertTo-WaechterAnzeigeText $t))
                if ($t.EndsWith('.sys', [System.StringComparison]::OrdinalIgnoreCase)) { $sysDateien++ }
            }
            Assert-WaechterWahr ($sysDateien -gt 0) 'Treiberdateien (.sys) in der Liste'
            Assert-WaechterWahr ($null -eq $tr.Fehler) ('kein Fehler: ' + $tr.Fehler)
        } else {
            Assert-WaechterWahr (-not [string]::IsNullOrEmpty([string]$tr.Fehler)) 'ohne Namen: Grund in Fehler'
        }

        $typ = $script:WaechterNativTyp
        Assert-WaechterWahr ($typ -is [type]) 'Typ gebaut'
        $nt = 'nt' + 'dll.dll'; $adv = 'adv' + 'api32.dll'; $psa = 'ps' + 'api.dll'; $k32 = 'kern' + 'el32.dll'
        $h = 'SafeRegistryHandle'
        $sfh = 'SafeFileHandle'
        $soll = @(
            @('SchluesselInfo', $nt, ('Nt' + 'Query' + 'Key'), 'Int32', ($h + ',UInt32,Byte[],UInt32,UInt32&'), 'False'),
            @('WertNachIndex', $nt, ('Nt' + 'Enumerate' + 'Value' + 'Key'), 'Int32', ($h + ',UInt32,UInt32,Byte[],UInt32,UInt32&'), 'False'),
            @('WertNachName', $nt, ('Nt' + 'Query' + 'Value' + 'Key'), 'Int32', ($h + ',Byte[],UInt32,Byte[],UInt32,UInt32&'), 'False'),
            @('SchluesselZeit', $adv, ('Reg' + 'Query' + 'Info' + 'Key' + 'W'), 'Int32', ($h + (',IntPtr' * 10) + ',Int64&'), 'False'),
            @('TreiberBasen', $psa, ('Enum' + 'Device' + 'Drivers'), 'Boolean', 'IntPtr[],UInt32,UInt32&', 'False'),
            @('TreiberName', $psa, ('Get' + 'Device' + 'Driver' + 'File' + 'Name' + 'W'), 'UInt32', 'IntPtr,Byte[],UInt32', 'False'),
            @('GeraetZiel', $k32, ('Query' + 'Dos' + 'Device' + 'W'), 'UInt32', 'String,Byte[],UInt32', 'False'),
            @('EintragSuchen', $k32, ('Find' + 'First' + 'File' + 'Ex' + 'W'), 'IntPtr', 'String,Int32,Byte[],Int32,IntPtr,UInt32', 'False'),
            @('SucheSchliessen', $k32, ('Find' + 'Close'), 'Boolean', 'IntPtr', 'False'),
            @('DateiOeffnen', $k32, ('Create' + 'File' + 'W'), $sfh, 'String,UInt32,UInt32,IntPtr,UInt32,UInt32,IntPtr', 'True'),
            @('DateiInfoLesen', $k32, ('Get' + 'File' + 'Information' + 'By' + 'Handle'), 'Boolean', ($sfh + ',Byte[]'), 'True'),
            @('DateiInfoSetzen', $k32, ('Set' + 'File' + 'Information' + 'By' + 'Handle'), 'Boolean', ($sfh + ',Int32,Byte[],UInt32'), 'True'))
        $sollTexte = [System.Collections.Generic.List[string]]::new()
        foreach ($s in $soll) { $sollTexte.Add((($s[0..4] -join '|') + '|Unicode|PreserveSig|' + $s[5])) }
        $istTexte = [System.Collections.Generic.List[string]]::new()
        foreach ($m in $typ.GetMethods([System.Reflection.BindingFlags]'Public, NonPublic, Static, Instance, DeclaredOnly')) {
            $imp = [System.Attribute]::GetCustomAttribute($m, [System.Runtime.InteropServices.DllImportAttribute])
            $par = [System.Collections.Generic.List[string]]::new()
            foreach ($p in $m.GetParameters()) { $par.Add($p.ParameterType.Name) }
            $sig = 'HRESULT'; if ($null -ne $imp -and $imp.PreserveSig) { $sig = 'PreserveSig' }
            $sle = 'kein Import'; if ($null -ne $imp) { $sle = [string]$imp.SetLastError }
            $istTexte.Add((@($m.Name, [string]$imp.Value, [string]$imp.EntryPoint, $m.ReturnType.Name, ($par.ToArray() -join ','), [string]$imp.CharSet, $sig, $sle) -join '|'))
        }
        $sollTexte.Sort([System.StringComparer]::Ordinal)
        $istTexte.Sort([System.StringComparer]::Ordinal)
        Assert-WaechterGleich 12 $soll.Count 'zwoelf Importe erwartet'
        Assert-WaechterGleichExakt ($sollTexte.ToArray() -join ' / ') ($istTexte.ToArray() -join ' / ') 'genau die neun lesenden und die drei Loesch-Importe'
        Assert-WaechterGleich ([uint32]2148597760) $script:WaechterNativDateiRechte 'Rechte 0x80110000 (Lesen, Loeschen, Synchronisieren)'
        Assert-WaechterGleich ([uint32]1) $script:WaechterNativDateiFreigabe 'Freigabe nur Lesen'
        Assert-WaechterGleich ([uint32]3) $script:WaechterNativDateiVorhanden 'OPEN_EXISTING'
        Assert-WaechterGleich ([uint32]2097152) $script:WaechterNativDateiFlags 'nur FILE_FLAG_OPEN_REPARSE_POINT'
        Assert-WaechterGleich 4 $script:WaechterNativLoeschKlasse 'nur FileDispositionInfo'
        $quelle = [System.IO.Path]::Combine((Get-WaechterPfad -Art Basis), 'lib\Nativ.ps1')
        $tok = $null; $err = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($quelle, [ref]$tok, [ref]$err)
        Assert-WaechterGleich 0 @($err).Count 'lib\Nativ.ps1 ohne Syntaxfehler'
        $ganz = [System.Collections.Generic.List[string]]::new()
        foreach ($s in $soll) { $ganz.Add([string]$s[1]); $ganz.Add([string]$s[2]) }
        $texte = $ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.StringConstantExpressionAst] -or $x -is [System.Management.Automation.Language.ExpandableStringExpressionAst] }, $true)
        foreach ($lit in $texte) {
            foreach ($g in $ganz) {
                Assert-WaechterWahr (([string]$lit.Value).IndexOf($g, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) ('lib\Nativ.ps1 Zeile ' + $lit.Extent.StartLineNumber + ': vollstaendiger Name im Text')
            }
        }

        Reset-WaechterNativ
        Assert-WaechterWahr (Import-WaechterNativ) ('erneut geladen: ' + (Get-WaechterNativFehler))
        Assert-WaechterWahr ([object]::ReferenceEquals($typ, $script:WaechterNativTyp)) 'derselbe Typ nach Reset und erneutem Laden'
        $dynamisch = 0
        foreach ($asm in [AppDomain]::CurrentDomain.GetAssemblies()) {
            if ($asm.IsDynamic -and [string]::Equals($asm.GetName().Name, 'WaechterNativ', [System.StringComparison]::Ordinal)) { $dynamisch++ }
        }
        Assert-WaechterGleich 1 $dynamisch 'eine dynamische Assembly WaechterNativ je Prozess'
    } finally { Reset-WaechterNativ }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Nativ: laedt lib\Nativ.ps1 nicht vollstaendig, liefern alle Fassaden $null mit genau einer Warnung; Windows-Fehler gehen an den Aufrufer' -Skript {
    $ErrorActionPreference = 'Continue'
    $warnungen = [System.Collections.Generic.List[string]]::new()
    function Write-WaechterStatus { param([Parameter(Position = 0)][AllowEmptyString()][string]$Text, [Parameter(Position = 1)][string]$Typ = 'Info', $Prozent, [switch]$Erzwingen)
        if ([string]::Equals($Typ, 'Warnung', [System.StringComparison]::Ordinal)) { $warnungen.Add($Text) }
    }
    $folge = '; Pruefungen mit Systemfunktionen laufen ohne sie weiter'
    $praefix = 'Systemfunktionen (lib\Nativ.ps1): '
    $o = [System.StringComparison]::Ordinal
    $ordner = New-WaechterTestOrdner 'nativ-rueckfall'
    $pfad = New-WaechterTestRegistrySchluessel 'nativ-rueckfall'
    $pruefeAus = {
        param([string]$Fall, [int]$WarnungenVorher)
        Assert-WaechterWahr ($null -eq (Get-WaechterRegKernelName -Pfad $pfad)) ($Fall + ': Get-WaechterRegKernelName $null')
        Assert-WaechterGleichExakt 'fehler' ([string]$script:WaechterNativStand) ($Fall + ': Systemfunktionen aus')
        Assert-WaechterWahr ($null -eq (Get-WaechterRegWerteNativ -Pfad $pfad -NurNamen)) ($Fall + ': Get-WaechterRegWerteNativ $null')
        Assert-WaechterWahr ($null -eq (Get-WaechterRegWertNativ -Pfad $pfad -Name 'x')) ($Fall + ': Get-WaechterRegWertNativ $null')
        Assert-WaechterWahr ($null -eq (Get-WaechterGeladeneTreiber)) ($Fall + ': Get-WaechterGeladeneTreiber $null')
        Assert-WaechterWahr ($null -eq (Get-WaechterDosGeraetZiel -Laufwerk 'C:')) ($Fall + ': Get-WaechterDosGeraetZiel $null')
        $rg = $null
        Assert-WaechterWahr ($null -eq (Get-WaechterReparseTag -Pfad $ordner -Grund ([ref]$rg))) ($Fall + ': Get-WaechterReparseTag $null')
        Assert-WaechterGleichExakt 'Systemfunktionen nicht verfuegbar' $rg ($Fall + ': Get-WaechterReparseTag Grund')
        $kz = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($pfad.Substring(6), $false)
        try { Assert-WaechterWahr ($null -eq (Get-WaechterRegSchreibzeit -Schluessel $kz)) ($Fall + ': Get-WaechterRegSchreibzeit $null') } finally { $kz.Close() }
        Assert-WaechterGleich ($WarnungenVorher + 1) $warnungen.Count ($Fall + ': genau eine Warnung: ' + ($warnungen.ToArray() -join ' / '))
        $letzte = $warnungen[$warnungen.Count - 1]
        $grund = [string](Get-WaechterNativFehler)
        Assert-WaechterWahr ($letzte.StartsWith($praefix, $o) -and $letzte.Contains((ConvertTo-WaechterAnzeigeText $grund))) ($Fall + ': Warnung nennt den Grund: ' + $letzte)
        Assert-WaechterWahr ($grund.EndsWith($folge, $o)) ($Fall + ': Folge im Grund: ' + $grund)
    }
    $neuerFall = { param([string]$Art, [string]$Pfad) $script:WaechterAktuellesModul = 'NativTest-' + $Art + '-' + [guid]::NewGuid().ToString('N').Substring(0, 6); Reset-WaechterNativ -Pfad $Pfad }
    try {
        Reset-WaechterNativ
        Assert-WaechterWahr (Import-WaechterNativ) ('echte Datei laedt: ' + (Get-WaechterNativFehler))
        $echterTyp = $script:WaechterNativTyp
        $kopie = New-WaechterEngineKopie -Ordner $ordner -ModulPlatzhalter
        Assert-WaechterWahr ([System.IO.File]::Exists([System.IO.Path]::Combine($kopie, 'lib\Nativ.ps1'))) 'Engine-Kopie enthaelt lib\Nativ.ps1'
        $fix = [System.IO.Path]::Combine($ordner, 'fix')
        [void][System.IO.Directory]::CreateDirectory($fix)

        $fehlt = [System.IO.Path]::Combine($ordner, 'fehlt\Nativ.ps1')
        & $neuerFall 'fehlt' $fehlt
        Assert-WaechterWahr ($null -eq $script:WaechterNativStand) 'erst der erste Aufruf einer Fassade laedt die Datei'
        & $pruefeAus 'Datei fehlt' $warnungen.Count
        Assert-WaechterWahr (([string](Get-WaechterNativFehler)).StartsWith('lib\Nativ.ps1 ist nicht nutzbar: Datei fehlt: ' + $fehlt, $o)) ('Grund: ' + (Get-WaechterNativFehler))

        foreach ($rel in @('Nativ.ps1', 'C:Nativ.ps1', '\Nativ.ps1', '.\Nativ.ps1', 'C:/Nativ.ps1')) {
            & $neuerFall 'pfad' $rel
            & $pruefeAus ('Ladepfad ' + $rel) $warnungen.Count
            Assert-WaechterWahr (([string](Get-WaechterNativFehler)).StartsWith('lib\Nativ.ps1 ist nicht nutzbar: kein vollstaendiger lokaler Ladepfad: ' + $rel, $o)) ('Grund: ' + (Get-WaechterNativFehler))
        }

        $p = [System.IO.Path]::Combine($fix, 'wurf.ps1')
        Write-WaechterTestDatei -Pfad $p -Inhalt "throw 'Testfehler beim Laden der Systemfunktionen (harmlos)'"
        & $neuerFall 'wurf' $p
        & $pruefeAus 'throw' $warnungen.Count
        Assert-WaechterWahr (([string](Get-WaechterNativFehler)).StartsWith('lib\Nativ.ps1 ist nicht nutzbar: Testfehler beim Laden der Systemfunktionen (harmlos)', $o)) ('Grund: ' + (Get-WaechterNativFehler))

        $p = [System.IO.Path]::Combine($fix, 'amsi.ps1')
        Write-WaechterTestDatei -Pfad $p -Inhalt @'
$ex = [System.Management.Automation.ParseException]::new('Testsperre (harmlos)')
throw ([System.Management.Automation.ErrorRecord]::new($ex, 'ScriptContainedMaliciousContent', [System.Management.Automation.ErrorCategory]::ParserError, $null))
'@
        & $neuerFall 'amsi' $p
        & $pruefeAus 'AMSI' $warnungen.Count
        Assert-WaechterGleichExakt ('Dein Virenschutz hat lib\Nativ.ps1 beim Laden blockiert (AMSI)' + $folge) ([string](Get-WaechterNativFehler)) 'AMSI: eigener Text'

        $p = [System.IO.Path]::Combine($fix, 'syntax.ps1')
        Write-WaechterTestDatei -Pfad $p -Inhalt ("function Test-NativKaputt {`r`n    'offen'`r`n")
        & $neuerFall 'syntax' $p
        & $pruefeAus 'Syntaxfehler' $warnungen.Count
        $grund = [string](Get-WaechterNativFehler)
        Assert-WaechterWahr ($grund.StartsWith('lib\Nativ.ps1 ist nicht nutzbar: ', $o) -and -not $grund.Contains('AMSI')) ('Grund: ' + $grund)

        $p = [System.IO.Path]::Combine($fix, 'ohne-zeichen.ps1')
        Write-WaechterTestDatei -Pfad $p -Inhalt ("Write-Output 'Ausgabe der Testdatei'`r`n'noch eine Ausgabe'`r`n")
        & $neuerFall 'zeichen' $p
        & $pruefeAus 'ohne Fertig-Zeichen' $warnungen.Count
        Assert-WaechterWahr (([string](Get-WaechterNativFehler)).StartsWith('lib\Nativ.ps1 ist nicht nutzbar: die Datei hat die Systemfunktionen nicht bereitgestellt', $o)) ('Grund: ' + (Get-WaechterNativFehler))

        $p = [System.IO.Path]::Combine($fix, 'schnittstelle.ps1')
        Write-WaechterTestDatei -Pfad $p -Inhalt @'
$script:NativTestLadungen = 1 + [int]$script:NativTestLadungen
if (-not ($script:NativTestFehltTyp -is [type])) {
    $asm = [AppDomain]::CurrentDomain.DefineDynamicAssembly([System.Reflection.AssemblyName]::new('WaechterNativTestFehlt'), [System.Reflection.Emit.AssemblyBuilderAccess]::Run)
    $tb = $asm.DefineDynamicModule('WaechterNativTestFehlt').DefineType('WaechterNativTestFehlt.Aufrufe', [System.Reflection.TypeAttributes]'Public, Sealed, Abstract')
    $mb = $tb.DefinePInvokeMethod('Fehlt', ('kern' + 'el32.dll'), 'WaechterGibtEsNicht', [System.Reflection.MethodAttributes]'Public, Static, PinvokeImpl, HideBySig', [System.Reflection.CallingConventions]::Standard, [int], [Type[]]@(), [System.Runtime.InteropServices.CallingConvention]::Winapi, [System.Runtime.InteropServices.CharSet]::Unicode)
    $mb.SetImplementationFlags([System.Reflection.MethodImplAttributes]::PreserveSig)
    $script:NativTestFehltTyp = $tb.CreateType()
}
function script:Get-WaechterNativRegSchreibzeit { param($Schluessel) throw 'Schreibzeit des Registry-Schluessels nicht lesbar (Windows-Fehler 5)' }
function script:Get-WaechterNativRegKernelName { param($Pfad) return [int]$script:NativTestFehltTyp::Fehlt() }
$script:WaechterNativGeladen = $true
'@
        $script:NativTestLadungen = 0
        & $neuerFall 'schnitt' $p
        $vorher = $warnungen.Count
        $kz = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($pfad.Substring(6), $false)
        try {
            foreach ($runde in 1, 2) {
                $meldung = $null
                try { $null = Get-WaechterRegSchreibzeit -Schluessel $kz } catch { $meldung = [string]$_.Exception.Message }
                Assert-WaechterGleichExakt 'Schreibzeit des Registry-Schluessels nicht lesbar (Windows-Fehler 5)' $meldung ('Windows-Fehler geht an den Aufrufer (Runde ' + $runde + ')')
            }
        } finally { $kz.Close() }
        Assert-WaechterGleichExakt 'ok' ([string]$script:WaechterNativStand) 'nach einem Windows-Fehler bleiben die Systemfunktionen an'
        Assert-WaechterGleich $vorher $warnungen.Count 'Windows-Fehler: keine Warnung der Fassade (meldet der Aufrufer)'
        Assert-WaechterGleich 1 ([int]$script:NativTestLadungen) 'die Datei laedt einmal je Lauf'
        & $pruefeAus 'Einsprungpunkt fehlt' $vorher
        Assert-WaechterWahr (([string](Get-WaechterNativFehler)).Contains('WaechterGibtEsNicht')) ('Grund nennt den Einsprungpunkt: ' + (Get-WaechterNativFehler))
        Assert-WaechterGleich 1 ([int]$script:NativTestLadungen) 'abgeschaltet: kein erneutes Laden'
        Assert-WaechterWahr ([object]::ReferenceEquals($echterTyp, $script:WaechterNativTyp)) 'Fixtures lassen den echten Typ stehen'

        $kennung = 'ScriptContainedMaliciousContent'
        $er = [System.Management.Automation.ErrorRecord]::new([System.Exception]::new('x'), $kennung, [System.Management.Automation.ErrorCategory]::ParserError, $null)
        $innen = [System.Management.Automation.RuntimeException]::new('innen', $null, $er)
        Assert-WaechterWahr (Test-WaechterNativBlockiert -Fehler $er) 'Sperre: ErrorRecord'
        Assert-WaechterWahr (Test-WaechterNativBlockiert -Fehler ([System.Exception]::new('aussen', $innen))) 'Sperre: verschachtelt'
        Assert-WaechterFalsch (Test-WaechterNativBlockiert -Fehler ([System.Management.Automation.ErrorRecord]::new([System.Exception]::new('x'), 'Anders', [System.Management.Automation.ErrorCategory]::ParserError, $null))) 'Sperre: andere Kennung'
        Assert-WaechterFalsch (Test-WaechterNativBlockiert -Fehler $kennung) 'Sperre: Text allein zaehlt nicht'
        Assert-WaechterFalsch (Test-WaechterNativBlockiert -Fehler $null) 'Sperre: $null'
        foreach ($ex in @([System.TypeLoadException]::new('t'), [System.EntryPointNotFoundException]::new('e'), [System.DllNotFoundException]::new('d'),
                [System.Runtime.InteropServices.MarshalDirectiveException]::new('m'), [System.BadImageFormatException]::new('b'),
                [System.Management.Automation.CommandNotFoundException]::new('c'), [System.Management.Automation.ParameterBindingException]::new('p'),
                [System.Management.Automation.MethodException]::new('me'),
                [System.Management.Automation.MethodInvocationException]::new('mi', [System.EntryPointNotFoundException]::new('e2')))) {
            Assert-WaechterWahr (Test-WaechterNativSchnittstellenFehler -Fehler $ex) ('Schnittstellenfehler: ' + $ex.GetType().Name)
        }
        foreach ($ex in @([System.Management.Automation.MethodInvocationException]::new('mi', [System.ComponentModel.Win32Exception]::new(5)),
                [System.Management.Automation.RuntimeException]::new('r'), [System.IO.IOException]::new('io'), [System.UnauthorizedAccessException]::new('u'))) {
            Assert-WaechterFalsch (Test-WaechterNativSchnittstellenFehler -Fehler $ex) ('kein Schnittstellenfehler: ' + $ex.GetType().Name)
        }
        Assert-WaechterFalsch (Test-WaechterNativSchnittstellenFehler -Fehler $null) 'Schnittstelle: $null'
    } finally {
        Reset-WaechterNativ
        $null = Import-WaechterNativ
        Reset-WaechterNativ
        try { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($pfad.Substring(6), $false) } catch { }
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Import-WaechterNativ: break oder continue auf oberster Ebene von lib\Nativ.ps1 beendet nie die Schleife des Aufrufers, danach laedt die echte Datei' -Skript {
    $ErrorActionPreference = 'Continue'
    $warnungen = [System.Collections.Generic.List[string]]::new()
    function Write-WaechterStatus { param([Parameter(Position = 0)][AllowEmptyString()][string]$Text, [Parameter(Position = 1)][string]$Typ = 'Info', $Prozent, [switch]$Erzwingen)
        if ([string]::Equals($Typ, 'Warnung', [System.StringComparison]::Ordinal)) { $warnungen.Add($Text) }
    }
    $o = [System.StringComparison]::Ordinal
    $grundSoll = 'lib\Nativ.ps1 ist nicht nutzbar: Datei beendet das Laden vorzeitig (break oder continue auf oberster Ebene); Pruefungen mit Systemfunktionen laufen ohne sie weiter'
    $ordner = New-WaechterTestOrdner 'nativ-sprung'
    $pfad = New-WaechterTestRegistrySchluessel 'nativ-sprung'
    try {
        Reset-WaechterNativ
        Assert-WaechterWahr (Import-WaechterNativ) ('Vorbedingung: die echte Datei laedt: ' + (Get-WaechterNativFehler))
        $echterTyp = $script:WaechterNativTyp
        foreach ($fall in @(@('break', 'break'), @('continue', 'continue'), @('marke', 'break waechterFremdeMarke063'))) {
            $datei = [System.IO.Path]::Combine($ordner, $fall[0] + '.ps1')
            Write-WaechterTestDatei -Pfad $datei -Inhalt ('# Testdatei mit Sprungbefehl (harmlos)' + "`r`n" + $fall[1] + "`r`n" + '$script:WaechterNativGeladen = $true' + "`r`n")
            $script:WaechterAktuellesModul = 'NativTest-063-' + $fall[0] + '-' + [guid]::NewGuid().ToString('N').Substring(0, 6)
            Reset-WaechterNativ -Pfad $datei
            $vorher = $warnungen.Count
            $gelaufen = 0; $sicherung = $true
            :waechterFremdeMarke063 foreach ($runde in 1) {
                foreach ($i in 1..3) { $null = Get-WaechterRegKernelName -Pfad $pfad; $gelaufen++ }
                $sicherung = $false
            }
            Assert-WaechterFalsch $sicherung ($fall[1] + ': der Sprung erreichte die Schleife des Aufrufers')
            Assert-WaechterGleich 3 $gelaufen ($fall[1] + ': die Schleife des Aufrufers laeuft weiter (3 von 3)')
            Assert-WaechterGleichExakt 'fehler' ([string]$script:WaechterNativStand) ($fall[1] + ': Stand fehler')
            Assert-WaechterGleichExakt $grundSoll ([string](Get-WaechterNativFehler)) ($fall[1] + ': Grund')
            Assert-WaechterGleich ($vorher + 1) $warnungen.Count ($fall[1] + ': genau eine Warnung: ' + ($warnungen.ToArray() -join ' / '))
            $letzte = $warnungen[$warnungen.Count - 1]
            Assert-WaechterWahr ($letzte.StartsWith('Systemfunktionen (lib\Nativ.ps1): ', $o) -and $letzte.Contains($grundSoll)) ($fall[1] + ': Warnung nennt den Grund: ' + $letzte)
            Assert-WaechterWahr ($null -eq (Get-WaechterRegWerteNativ -Pfad $pfad -NurNamen)) ($fall[1] + ': Get-WaechterRegWerteNativ $null')
            Assert-WaechterWahr ($null -eq (Get-WaechterRegWertNativ -Pfad $pfad -Name 'x')) ($fall[1] + ': Get-WaechterRegWertNativ $null')
            Assert-WaechterWahr ($null -eq (Get-WaechterGeladeneTreiber)) ($fall[1] + ': Get-WaechterGeladeneTreiber $null')
            Assert-WaechterWahr ($null -eq (Get-WaechterDosGeraetZiel -Laufwerk 'C:')) ($fall[1] + ': Get-WaechterDosGeraetZiel $null')
            Assert-WaechterWahr ($null -eq (Get-WaechterReparseTag -Pfad $datei)) ($fall[1] + ': Get-WaechterReparseTag $null')
            $kz = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($pfad.Substring(6), $false)
            try { Assert-WaechterWahr ($null -eq (Get-WaechterRegSchreibzeit -Schluessel $kz)) ($fall[1] + ': Get-WaechterRegSchreibzeit $null') } finally { $kz.Close() }
            Assert-WaechterGleich ($vorher + 1) $warnungen.Count ($fall[1] + ': keine weitere Warnung')
            Assert-WaechterWahr ([object]::ReferenceEquals($echterTyp, $script:WaechterNativTyp)) ($fall[1] + ': der Typ bleibt')
        }
        Reset-WaechterNativ
        $gelaufen = 0; $namen = 0
        foreach ($i in 1..3) { if ($null -ne (Get-WaechterRegKernelName -Pfad $pfad)) { $namen++ }; $gelaufen++ }
        Assert-WaechterGleich 3 $gelaufen 'echte Datei: 3 von 3 Runden'
        Assert-WaechterGleich 3 $namen ('echte Datei: Kernel-Name in jeder Runde: ' + (Get-WaechterNativFehler))
        Assert-WaechterGleichExakt 'ok' ([string]$script:WaechterNativStand) 'echte Datei: Stand ok'
    } finally {
        Reset-WaechterNativ
        try { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($pfad.Substring(6), $false) } catch { }
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Nativ: lib\Schutz.ps1 erneut geladen behaelt denselben Typ und eine dynamische Assembly, ein anderer Typ im Skriptbereich wird verworfen' -Skript {
    $ErrorActionPreference = 'Continue'
    $pfad = New-WaechterTestRegistrySchluessel 'nativ-hinweise'
    $typ = $null
    try {
        Reset-WaechterNativ
        Assert-WaechterWahr (Import-WaechterNativ) ('Vorbedingung: die echte Datei laedt: ' + (Get-WaechterNativFehler))
        $typ = $script:WaechterNativTyp
        & { . $script:SchutzDatei }
        Assert-WaechterWahr ([object]::ReferenceEquals($typ, $script:WaechterNativTyp)) 'erneut geladen: derselbe Typ'
        Assert-WaechterWahr ($null -eq $script:WaechterNativStand) 'erneut geladen: Ladezustand zurueckgesetzt'
        Assert-WaechterWahr (Import-WaechterNativ) ('lib\Nativ.ps1 laedt erneut: ' + (Get-WaechterNativFehler))
        Assert-WaechterWahr ([object]::ReferenceEquals($typ, $script:WaechterNativTyp)) 'nach erneutem Laden von lib\Nativ.ps1 derselbe Typ'
        $dynamisch = 0
        foreach ($asm in [AppDomain]::CurrentDomain.GetAssemblies()) {
            if ($asm.IsDynamic -and [string]::Equals($asm.GetName().Name, 'WaechterNativ', [System.StringComparison]::Ordinal)) { $dynamisch++ }
        }
        Assert-WaechterGleich 1 $dynamisch 'eine dynamische Assembly WaechterNativ je Prozess'
        $script:WaechterNativTyp = [string]
        & { . $script:SchutzDatei }
        Assert-WaechterWahr ($null -eq $script:WaechterNativTyp) 'ein anderer Typ wird beim Laden verworfen'
        $script:WaechterNativTyp = $typ

        Reset-WaechterNativ
        $kz = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($pfad.Substring(6), $false)
        Assert-WaechterWahr ((Get-WaechterRegSchreibzeit -Schluessel $kz) -is [datetime]) ('offener Schluessel: Schreibzeit: ' + (Get-WaechterNativFehler))
        $kz.Close()
        $meldung = $null
        try { $null = Get-WaechterRegSchreibzeit -Schluessel $kz } catch { $meldung = [string]$_.Exception.Message }
        Assert-WaechterGleichExakt 'Schreibzeit des Registry-Schluessels nicht lesbar: der Schluessel ist geschlossen' $meldung 'geschlossener Schluessel: klare Meldung'
        Assert-WaechterGleichExakt 'ok' ([string]$script:WaechterNativStand) 'geschlossener Schluessel: Stand bleibt ok'
        $basis = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::CurrentUser, [Microsoft.Win32.RegistryView]::Default)
        $basis.Close()
        Assert-WaechterWahr ((Get-WaechterRegSchreibzeit -Schluessel $basis) -is [datetime]) 'geschlossener Basisschluessel: Zeit lesbar'
    } finally {
        if ($typ -is [type]) { $script:WaechterNativTyp = $typ }
        Reset-WaechterNativ
        try { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($pfad.Substring(6), $false) } catch { }
    }
}

function New-SchutzTestVerweis {
    param([Parameter(Mandatory = $true)][string]$Link, [Parameter(Mandatory = $true)][string]$Ziel, [AllowEmptyString()][string]$Art = 'J')
    $fixtures = [System.IO.Path]::Combine($script:TestOrdner, 'fixtures') + '\'
    foreach ($x in @($Link, $Ziel)) {
        if (-not $x.StartsWith($fixtures, [System.StringComparison]::OrdinalIgnoreCase)) { throw ('Verweis ausserhalb von tests\fixtures: ' + $x) }
    }
    $schalter = ''
    if ($Art.Length -gt 0) { $schalter = '/' + $Art + ' ' }
    $aus = & cmd.exe /d /c ('mklink ' + $schalter + '"' + $Link + '" "' + $Ziel + '" 2>&1')
    $teile = [System.Collections.Generic.List[string]]::new()
    foreach ($zeile in @($aus)) { $teile.Add([string]$zeile) }
    return ($teile.ToArray() -join ' ')
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Get-WaechterReparseTag: Junction mit Tag und Namensersatz, normale Eintraege ohne Tag, Platzhalter abgelehnt; die Suche wird immer geschlossen' -Skript {
    $ErrorActionPreference = 'Continue'
    $o = [System.StringComparison]::Ordinal
    $ordner = New-WaechterTestOrdner 'nativ-reparse'
    try {
        $echt = [System.IO.Path]::Combine($ordner, 'echt')
        [void][System.IO.Directory]::CreateDirectory($echt)
        [System.IO.File]::WriteAllText([System.IO.Path]::Combine($echt, 'innen.txt'), 'test')
        $datei = [System.IO.Path]::Combine($ordner, 'Datei.txt')
        [System.IO.File]::WriteAllText($datei, 'test')
        $verbindung = [System.IO.Path]::Combine($ordner, 'verbindung')
        $aus = New-SchutzTestVerweis -Link $verbindung -Ziel $echt -Art 'J'
        if (-not [System.IO.Directory]::Exists($verbindung)) { Skip-WaechterTest ('Junction konnte nicht angelegt werden: ' + $aus) }
        $tagJunction = [uint32]2684354563

        $platzhalter = 'Platzhalter im Pfad (* ? < > "): FindFirstFile laese den Namen als Muster'
        $ungueltig = 'ungueltiges Zeichen im Pfad (Steuerzeichen, /, : oder |)'
        $bestandteil = 'leerer Bestandteil, . oder .. im Pfad'
        $form = 'kein vollstaendiger lokaler Pfad (erwartet X:\... oder \\?\X:\...)'
        $wurzel = 'Laufwerkswurzel (kein Eintrag in einem Elternordner)'
        $faelle = @(
            @(($ordner + '\Datei.*'), $platzhalter), @(($ordner + '\Datei?txt'), $platzhalter), @(($ordner + '\D*'), $platzhalter),
            @(($ordner + '\Datei<'), $platzhalter), @(($ordner + '\Datei.tx>'), $platzhalter), @(($ordner + '\Datei"txt'), $platzhalter),
            @(($ordner + '\verbindun?'), $platzhalter), @(($ordner + '\*\Datei.txt'), $platzhalter), @(('\\?\' + $ordner + '\Datei.*'), $platzhalter),
            @(($ordner + '\Datei.txt:strom'), $ungueltig), @(($ordner + '/Datei.txt'), $ungueltig), @(($ordner + '\Datei|txt'), $ungueltig),
            @(($ordner + '\Datei.txt' + [char]0), $ungueltig), @(($ordner + '\Datei' + [char]10 + '.txt'), $ungueltig),
            @(($ordner + '\'), $bestandteil), @(($ordner + '\\Datei.txt'), $bestandteil), @(($ordner + '\.'), $bestandteil),
            @(($ordner + '\echt\..\Datei.txt'), $bestandteil),
            @('', $form), @('Datei.txt', $form), @('.\Datei.txt', $form), @('\Datei.txt', $form), @('C:Datei.txt', $form),
            @('\\server.example.invalid\freigabe\x.txt', $form), @('\\?\UNC\server.example.invalid\freigabe\x.txt', $form),
            @('\\.\C:\Windows', $form), @('\??\C:\Windows', $form), @(([string][char]0x212A + ':\x'), $form), @('1:\x', $form),
            @('C:\', $wurzel), @('\\?\C:\', $wurzel))
        Reset-WaechterNativ
        foreach ($f in $faelle) {
            $g = 'vorher'
            $r = Get-WaechterReparseTag -Pfad ([string]$f[0]) -Grund ([ref]$g)
            $anzeige = ConvertTo-WaechterAnzeigeText ([string]$f[0])
            Assert-WaechterWahr ($null -eq $r) ('abgelehnt: ' + $anzeige)
            Assert-WaechterGleichExakt ([string]$f[1]) $g ('Grund fuer ' + $anzeige)
        }
        function Test-WaechterNetzLaufwerk { param([Parameter(Mandatory = $true)][string]$Buchstabe) return [string]::Equals($Buchstabe, 'Q', [System.StringComparison]::OrdinalIgnoreCase) }
        foreach ($p in @('Q:\freigabe\x.txt', '\\?\Q:\freigabe\x.txt', 'q:\x')) {
            $g = $null
            Assert-WaechterWahr ($null -eq (Get-WaechterReparseTag -Pfad $p -Grund ([ref]$g))) ('Netzlaufwerk abgelehnt: ' + $p)
            Assert-WaechterGleichExakt 'Netzwerkpfad, nicht geprueft' $g ('Netzlaufwerk Grund: ' + $p)
        }
        Assert-WaechterWahr ($null -eq $script:WaechterNativStand) 'abgelehnte Pfade laden die Systemfunktionen nicht (kein Zugriff)'

        $g = 'vorher'
        $r = @(Get-WaechterReparseTag -Pfad $verbindung -Grund ([ref]$g))
        Assert-WaechterGleich 1 $r.Count 'genau ein Ergebnis (Pipeline sauber)'
        $r = $r[0]
        Assert-WaechterWahr ($null -eq $g) ('bei einem Ergebnis kein Grund: ' + $g)
        Assert-WaechterGleichExakt 'ok' ([string]$script:WaechterNativStand) ('Systemfunktionen geladen: ' + (Get-WaechterNativFehler))
        Assert-WaechterGleichExakt $verbindung $r.Pfad 'Junction: Pfad wie uebergeben'
        Assert-WaechterGleichExakt 'verbindung' $r.Name 'Junction: Name aus dem Eintrag'
        Assert-WaechterWahr ($r.NameExakt -is [bool] -and $r.NameExakt) 'Junction: Name exakt'
        Assert-WaechterWahr ($r.IstReparse -is [bool] -and $r.IstReparse) 'Junction: Reparse-Punkt'
        Assert-WaechterWahr ($r.Tag -is [uint32]) 'Junction: Tag als uint32'
        Assert-WaechterGleich $tagJunction $r.Tag 'Junction: Tag'
        Assert-WaechterWahr ($r.IstNamensErsatz -is [bool] -and $r.IstNamensErsatz) 'Junction: Namensersatz'
        Assert-WaechterWahr ($r.Attribute -is [uint32]) 'Attribute als uint32'
        Assert-WaechterGleich 0x410 ($r.Attribute -band 0x410) 'Junction: Attribute Ordner und Reparse-Punkt'
        $r2 = Get-WaechterReparseTag -Pfad ('\\?\' + $verbindung)
        Assert-WaechterWahr ($null -ne $r2 -and $r2.Tag -eq $tagJunction) 'Junction ueber \\?\: derselbe Tag'

        foreach ($fall in @(@($datei, 'Datei.txt', $false), @($echt, 'echt', $true), @(([System.IO.Path]::Combine($verbindung, 'innen.txt')), 'innen.txt', $false))) {
            $r = Get-WaechterReparseTag -Pfad ([string]$fall[0])
            Assert-WaechterWahr ($null -ne $r) ('Ergebnis fuer ' + $fall[1])
            Assert-WaechterGleichExakt ([string]$fall[1]) $r.Name ('Name ' + $fall[1])
            Assert-WaechterFalsch $r.IstReparse ('kein Reparse-Punkt: ' + $fall[1])
            Assert-WaechterWahr ($null -eq $r.Tag) ('kein Tag: ' + $fall[1])
            Assert-WaechterFalsch $r.IstNamensErsatz ('kein Namensersatz: ' + $fall[1])
            Assert-WaechterGleich 0 ($r.Attribute -band 0x400) ('Attribute ohne 0x400: ' + $fall[1])
            Assert-WaechterGleich ([bool]$fall[2]) (($r.Attribute -band 0x10) -ne 0) ('Ordner-Attribut: ' + $fall[1])
        }

        $r = Get-WaechterReparseTag -Pfad ([System.IO.Path]::Combine($ordner, 'VERBINDUNG'))
        Assert-WaechterWahr ($null -ne $r) 'andere Schreibweise: Ergebnis'
        Assert-WaechterGleichExakt 'verbindung' $r.Name 'andere Schreibweise: Name aus dem Eintrag'
        Assert-WaechterFalsch $r.NameExakt 'andere Schreibweise: NameExakt $false'
        Assert-WaechterGleich $tagJunction $r.Tag 'andere Schreibweise: Tag'

        foreach ($p in @(([System.IO.Path]::Combine($ordner, 'fehlt.txt')), ([System.IO.Path]::Combine($ordner, 'fehlt\x.txt')), ([System.IO.Path]::Combine($datei, 'x')))) {
            $g = $null
            Assert-WaechterWahr ($null -eq (Get-WaechterReparseTag -Pfad $p -Grund ([ref]$g))) ('fehlt: ' + $p)
            Assert-WaechterGleichExakt 'Eintrag nicht gefunden oder nicht lesbar' $g ('fehlt, Grund: ' + $p)
        }
        Assert-WaechterGleichExakt 'ok' ([string]$script:WaechterNativStand) 'fehlende Eintraege schalten die Systemfunktionen nicht ab'
        Assert-WaechterWahr ($null -eq (Get-WaechterNativFehler)) 'kein Elementfehler'

        $vorher = [System.Diagnostics.Process]::GetCurrentProcess().HandleCount
        for ($i = 0; $i -lt 200; $i++) {
            $null = Get-WaechterReparseTag -Pfad $verbindung
            $null = Get-WaechterReparseTag -Pfad $datei
            $null = Get-WaechterReparseTag -Pfad ([System.IO.Path]::Combine($ordner, 'fehlt.txt'))
        }
        $nachher = [System.Diagnostics.Process]::GetCurrentProcess().HandleCount
        Assert-WaechterWahr ($nachher - $vorher -lt 100) ('600 Abfragen: Handles ' + $vorher + ' -> ' + $nachher)
        function script:ConvertFrom-WaechterNativUtf16 { param($Puffer, $Start, $Laenge) throw 'Testfehler nach dem Finden (harmlos)' }
        $vorher = [System.Diagnostics.Process]::GetCurrentProcess().HandleCount
        $meldungen = 0
        for ($i = 0; $i -lt 200; $i++) {
            try { $null = Get-WaechterReparseTag -Pfad $verbindung }
            catch { if ([string]::Equals([string]$_.Exception.Message, 'Testfehler nach dem Finden (harmlos)', $o)) { $meldungen++ } }
        }
        $nachher = [System.Diagnostics.Process]::GetCurrentProcess().HandleCount
        Assert-WaechterGleich 200 $meldungen 'der Fehler geht unveraendert an den Aufrufer'
        Assert-WaechterWahr ($nachher - $vorher -lt 100) ('Fehler nach dem Finden: Handles ' + $vorher + ' -> ' + $nachher)
        Assert-WaechterGleichExakt 'ok' ([string]$script:WaechterNativStand) 'ein Fehler nach dem Finden schaltet die Systemfunktionen nicht ab'
    } finally {
        Reset-WaechterNativ
        $null = Import-WaechterNativ
        Reset-WaechterNativ
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Get-WaechterReparseTag: symbolischer Link auf Datei, Ordner und fehlendes Ziel (Tag 0xA000000C) - gelesen wird der Eintrag des Links, nie sein Ziel' -Skript {
    $ErrorActionPreference = 'Continue'
    $ordner = New-WaechterTestOrdner 'nativ-symlink'
    try {
        $ziel = [System.IO.Path]::Combine($ordner, 'ziel.txt')
        [System.IO.File]::WriteAllText($ziel, 'test')
        $zielOrdner = [System.IO.Path]::Combine($ordner, 'zielordner')
        [void][System.IO.Directory]::CreateDirectory($zielOrdner)
        $link = [System.IO.Path]::Combine($ordner, 'link.txt')
        $aus = New-SchutzTestVerweis -Link $link -Ziel $ziel -Art ''
        if (-not [System.IO.File]::Exists($link)) { Skip-WaechterTest ('symbolischer Link nicht anlegbar (braucht Adminrechte oder den Entwicklermodus): ' + $aus) }
        $linkOrdner = [System.IO.Path]::Combine($ordner, 'linkordner')
        $aus = New-SchutzTestVerweis -Link $linkOrdner -Ziel $zielOrdner -Art 'D'
        Assert-WaechterWahr ([System.IO.Directory]::Exists($linkOrdner)) ('Ordner-Symlink angelegt: ' + $aus)
        $verwaist = [System.IO.Path]::Combine($ordner, 'verwaist.txt')
        $aus = New-SchutzTestVerweis -Link $verwaist -Ziel ([System.IO.Path]::Combine($ordner, 'gibt-es-nicht.txt')) -Art ''
        $tagSymlink = [uint32]2684354572
        Reset-WaechterNativ
        foreach ($fall in @(@($link, 'link.txt', $false), @($linkOrdner, 'linkordner', $true), @($verwaist, 'verwaist.txt', $false))) {
            $g = $null
            $r = Get-WaechterReparseTag -Pfad ([string]$fall[0]) -Grund ([ref]$g)
            Assert-WaechterWahr ($null -ne $r) ('Ergebnis fuer ' + $fall[1] + ': ' + $g)
            Assert-WaechterGleichExakt ([string]$fall[1]) $r.Name ('Name ' + $fall[1])
            Assert-WaechterWahr $r.IstReparse ('Reparse-Punkt: ' + $fall[1])
            Assert-WaechterGleich $tagSymlink $r.Tag ('Tag: ' + $fall[1])
            Assert-WaechterWahr $r.IstNamensErsatz ('Namensersatz: ' + $fall[1])
            Assert-WaechterGleich ([bool]$fall[2]) (($r.Attribute -band 0x10) -ne 0) ('Ordner-Attribut des Links selbst: ' + $fall[1])
        }
        Assert-WaechterGleichExakt 'ok' ([string]$script:WaechterNativStand) 'Systemfunktionen an'
    } finally {
        Reset-WaechterNativ
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Get-WaechterReparseTag: ueber einen 8.3-Kurznamen passt der gefundene Name nicht, also $null mit Grund; ueber den langen Namen ein Ergebnis' -Skript {
    $ErrorActionPreference = 'Continue'
    $ordner = New-WaechterTestOrdner 'nativ-kurzname'
    $fso = $null
    try {
        $datei = [System.IO.Path]::Combine($ordner, 'Langer Dateiname fuer den Kurznamen.txt')
        [System.IO.File]::WriteAllText($datei, 'test')
        $unter = [System.IO.Path]::Combine($ordner, 'Ordner mit langem Namen')
        [void][System.IO.Directory]::CreateDirectory($unter)
        $echt = [System.IO.Path]::Combine($ordner, 'echt')
        [void][System.IO.Directory]::CreateDirectory($echt)
        $verbindung = [System.IO.Path]::Combine($ordner, 'Verbindung mit langem Namen')
        $aus = New-SchutzTestVerweis -Link $verbindung -Ziel $echt -Art 'J'
        Assert-WaechterWahr ([System.IO.Directory]::Exists($verbindung)) ('Junction angelegt: ' + $aus)
        $fso = New-Object -ComObject Scripting.FileSystemObject
        $faelle = @(
            @('Langer Dateiname fuer den Kurznamen.txt', [string]$fso.GetFile($datei).ShortName),
            @('Ordner mit langem Namen', [string]$fso.GetFolder($unter).ShortName),
            @('Verbindung mit langem Namen', [string]$fso.GetFolder($verbindung).ShortName))
        foreach ($f in $faelle) {
            if ([string]::IsNullOrEmpty([string]$f[1]) -or [string]::Equals([string]$f[0], [string]$f[1], [System.StringComparison]::OrdinalIgnoreCase)) {
                Skip-WaechterTest ('keine 8.3-Kurznamen auf dem Laufwerk von tests\fixtures (' + $f[0] + ' -> ' + $f[1] + ')')
            }
        }
        Reset-WaechterNativ
        foreach ($f in $faelle) {
            $g = $null
            $r = Get-WaechterReparseTag -Pfad ([System.IO.Path]::Combine($ordner, [string]$f[1])) -Grund ([ref]$g)
            Assert-WaechterWahr ($null -eq $r) ('Kurzname ' + $f[1] + ' -> $null')
            Assert-WaechterGleichExakt ('gefundener Eintrag passt nicht zum Namen (z.B. 8.3-Kurzname): ' + $f[0]) $g ('Grund fuer ' + $f[1])
            $r = Get-WaechterReparseTag -Pfad ([System.IO.Path]::Combine($ordner, [string]$f[0]))
            Assert-WaechterWahr ($null -ne $r -and $r.NameExakt) ('langer Name ' + $f[0] + ': Ergebnis')
        }
        Assert-WaechterGleich ([uint32]2684354563) (Get-WaechterReparseTag -Pfad $verbindung).Tag 'Junction ueber den langen Namen: Tag'
        Assert-WaechterGleichExakt 'ok' ([string]$script:WaechterNativStand) 'Systemfunktionen an'
    } finally {
        if ($null -ne $fso) { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($fso) }
        Reset-WaechterNativ
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Get-WaechterLinkDaten: Tag und TagName aus dem Verzeichniseintrag; ein Tag mit Namensersatz macht den Eintrag zum Link ohne lesbares Ziel' -Skript {
    $ErrorActionPreference = 'Continue'
    $o = [System.StringComparison]::Ordinal
    $ordner = New-WaechterTestOrdner 'linkdaten'
    try {
        $echt = [System.IO.Path]::Combine($ordner, 'echt')
        [void][System.IO.Directory]::CreateDirectory($echt)
        $datei = [System.IO.Path]::Combine($ordner, 'datei.txt')
        [System.IO.File]::WriteAllText($datei, 'test')
        $verbindung = [System.IO.Path]::Combine($ordner, 'verbindung')
        $aus = New-SchutzTestVerweis -Link $verbindung -Ziel $echt -Art 'J'
        if (-not [System.IO.Directory]::Exists($verbindung)) { Skip-WaechterTest ('Junction konnte nicht angelegt werden: ' + $aus) }
        $tagMount = [uint32]2684354563
        Reset-WaechterNativ

        $ld = Get-WaechterLinkDaten -Pfad $verbindung
        Assert-WaechterWahr $ld.IstLink 'Junction: Link'
        Assert-WaechterGleichExakt 'Junction' $ld.Typ 'Junction: Typ'
        Assert-WaechterGleich $echt ([string]$ld.Ziel).TrimEnd('\') 'Junction: Ziel als Text'
        Assert-WaechterWahr ($null -eq $ld.Fehler) ('Junction: kein Fehler: ' + $ld.Fehler)
        Assert-WaechterWahr ($ld.Tag -is [uint32] -and $ld.Tag -eq $tagMount) ('Junction: Tag ' + $ld.Tag)
        Assert-WaechterGleichExakt 'MOUNT_POINT' $ld.TagName 'Junction: TagName'
        $ld = Get-WaechterLinkDaten -Pfad $datei
        Assert-WaechterFalsch $ld.IstLink 'Datei: kein Link'
        Assert-WaechterWahr ($null -eq $ld.Tag -and $null -eq $ld.TagName) 'Datei: kein Tag'
        Assert-WaechterWahr ($null -eq $ld.Fehler) 'Datei: kein Fehler'

        $stub = @{ Tag = $null; Exakt = $true; Reparse = $true; Wirft = $false }
        function Get-WaechterReparseTag { param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad, [ref]$Grund)
            if ($stub.Wirft) { throw 'Teststub wirft (harmlos)' }
            $t = $stub.Tag
            return [pscustomobject]@{ Pfad = $Pfad; Name = 'x'; NameExakt = [bool]$stub.Exakt; Attribute = [uint32]1056; IstReparse = [bool]$stub.Reparse
                Tag = $t; IstNamensErsatz = ($null -ne $t -and (([uint32]$t -band [uint32]536870912) -ne 0)) }
        }
        foreach ($fall in @(@('A000001D', 'LX_SYMLINK', $null), @('A000000C', 'SYMLINK', 'SymbolicLink'), @('A0000003', 'MOUNT_POINT', 'Junction'), @('A0000099', '0xA0000099', $null))) {
            $stub.Tag = [Convert]::ToUInt32([string]$fall[0], 16)
            $ld = Get-WaechterLinkDaten -Pfad $datei
            Assert-WaechterWahr $ld.IstLink ('Namensersatz ' + $fall[1] + ': Link')
            Assert-WaechterWahr ($null -eq $ld.Ziel) ('Namensersatz ' + $fall[1] + ': kein Ziel')
            if ($null -eq $fall[2]) { Assert-WaechterWahr ($null -eq $ld.Typ) ('Namensersatz ' + $fall[1] + ': Typ $null') }
            else { Assert-WaechterGleichExakt ([string]$fall[2]) $ld.Typ ('Namensersatz ' + $fall[1] + ': Typ') }
            Assert-WaechterGleichExakt ([string]$fall[1]) $ld.TagName ('Namensersatz ' + $fall[1] + ': TagName')
            Assert-WaechterGleichExakt ('Reparse-Punkt mit Namensersatz (' + $fall[1] + '), PowerShell liest kein Ziel') $ld.Fehler ('Namensersatz ' + $fall[1] + ': Fehler')
            $zp = Get-WaechterLinkZielPruefung -LinkPfad $datei -Ziel $ld.Ziel -Typ $ld.Typ -Fehler $ld.Fehler
            Assert-WaechterWahr (-not $zp.Ok -and -not $zp.Pruefbar) ('Namensersatz ' + $fall[1] + ': Ziel nicht pruefbar')
            Assert-WaechterWahr (([string]$zp.Grund).Contains('Namensersatz')) ('Namensersatz ' + $fall[1] + ': Grund ' + $zp.Grund)
        }
        foreach ($fall in @(@('9000601A', 'CLOUD'), @('8000001B', 'APPEXECLINK'), @('80000013', 'DEDUP'))) {
            $stub.Tag = [Convert]::ToUInt32([string]$fall[0], 16)
            $ld = Get-WaechterLinkDaten -Pfad $datei
            Assert-WaechterFalsch $ld.IstLink ([string]$fall[1] + ': kein Link')
            Assert-WaechterGleichExakt ([string]$fall[1]) $ld.TagName ([string]$fall[1] + ': TagName')
            Assert-WaechterWahr ($null -eq $ld.Fehler) ([string]$fall[1] + ': kein Fehler')
        }
        $stub.Tag = [Convert]::ToUInt32('9000001A', 16)
        $ld = Get-WaechterLinkDaten -Pfad $verbindung
        Assert-WaechterWahr ($ld.IstLink -and [string]::Equals([string]$ld.Typ, 'Junction', $o)) 'Junction bleibt Link'
        Assert-WaechterGleich $echt ([string]$ld.Ziel).TrimEnd('\') 'Junction: Ziel weiter von PowerShell'
        $stub.Tag = [Convert]::ToUInt32('A000001D', 16)
        foreach ($art in @('Schreibweise', 'KeinReparse', 'Wirft')) {
            $stub.Exakt = -not [string]::Equals($art, 'Schreibweise', $o)
            $stub.Reparse = -not [string]::Equals($art, 'KeinReparse', $o)
            $stub.Wirft = [string]::Equals($art, 'Wirft', $o)
            $ld = Get-WaechterLinkDaten -Pfad $datei
            Assert-WaechterFalsch $ld.IstLink ($art + ': kein Link')
            Assert-WaechterWahr ($null -eq $ld.Tag -and $null -eq $ld.TagName) ($art + ': kein Tag')
        }
        $stub.Exakt = $true; $stub.Reparse = $true; $stub.Wirft = $false

        Assert-WaechterGleichExakt 'MOUNT_POINT' (Get-WaechterReparseTagName -Tag $tagMount) 'uint32'
        Assert-WaechterGleichExakt 'MOUNT_POINT' (Get-WaechterReparseTagName -Tag 0xA0000003) 'int-Literal'
        Assert-WaechterGleichExakt 'SYMLINK' (Get-WaechterReparseTagName -Tag ([long]2684354572)) 'long'
        foreach ($c in @('9000001A', '9000101A', '9000601A', '9000F01A')) {
            Assert-WaechterGleichExakt 'CLOUD' (Get-WaechterReparseTagName -Tag ([Convert]::ToUInt32($c, 16))) ('Cloud ' + $c)
        }
        Assert-WaechterGleichExakt '0x9000F01B' (Get-WaechterReparseTagName -Tag ([Convert]::ToUInt32('9000F01B', 16))) 'kein Cloud-Tag'
        Assert-WaechterGleichExakt '0x00000000' (Get-WaechterReparseTagName -Tag ([uint32]0)) 'null'
        Assert-WaechterWahr ($null -eq (Get-WaechterReparseTagName -Tag $null)) '$null'
        Assert-WaechterWahr ($null -eq (Get-WaechterReparseTagName -Tag 'A0000003')) 'Text'
        Assert-WaechterWahr ($null -eq (Get-WaechterReparseTagName -Tag ([long]-1))) 'long ausserhalb'
    } finally {
        Reset-WaechterNativ
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Nur lib\Common.ps1 geladen (ohne lib\Schutz.ps1): Get-WaechterLinkDaten wie bisher, Tag $null (Kindprozess)' -Skript {
    $ErrorActionPreference = 'Continue'
    $ordner = New-WaechterTestOrdner 'linkdaten-nurcommon'
    try {
        $echt = [System.IO.Path]::Combine($ordner, 'echt')
        [void][System.IO.Directory]::CreateDirectory($echt)
        $verbindung = [System.IO.Path]::Combine($ordner, 'verbindung')
        $aus = New-SchutzTestVerweis -Link $verbindung -Ziel $echt -Art 'J'
        if (-not [System.IO.Directory]::Exists($verbindung)) { Skip-WaechterTest ('Junction konnte nicht angelegt werden: ' + $aus) }
        $skript = [System.IO.Path]::Combine($ordner, 'nur-common.ps1')
        Write-WaechterTestDatei -Pfad $skript -Inhalt (@(
            'param([string]$Common, [string]$Link)',
            '$ErrorActionPreference = ''Continue''',
            '. $Common',
            '$ld = Get-WaechterLinkDaten -Pfad $Link',
            '$ohne = ($null -eq $ExecutionContext.InvokeCommand.GetCommand(''Get-WaechterReparseTag'', [System.Management.Automation.CommandTypes]::Function))',
            '[Console]::Out.WriteLine(''ERGEBNIS|'' + $ld.IstLink + ''|'' + $ld.Typ + ''|'' + ($null -eq $ld.Tag) + ''|'' + ($null -eq $ld.TagName) + ''|'' + ($null -eq $ld.Fehler) + ''|'' + $ohne)') -join "`r`n")
        $psExe = [System.IO.Path]::Combine([Environment]::SystemDirectory, 'WindowsPowerShell\v1.0\powershell.exe')
        $common = [System.IO.Path]::Combine($script:WaechterWurzel, 'lib\Common.ps1')
        $r = Invoke-WaechterTestProzess -Programm $psExe -Argumente @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', $skript, '-Common', $common, '-Link', $verbindung) -ZeitlimitSek 120
        Assert-WaechterFalsch $r.ZeitUeberschritten 'Kindprozess im Zeitlimit'
        Assert-WaechterGleich 0 $r.ExitCode ('Exitcode, stderr: ' + $r.Stderr)
        $zeile = $null
        foreach ($z in ($r.Stdout -split "`r?`n")) { if ($z.StartsWith('ERGEBNIS|', [System.StringComparison]::Ordinal)) { $zeile = $z } }
        Assert-WaechterGleichExakt 'ERGEBNIS|True|Junction|True|True|True|True' $zeile ('Ergebnis ohne lib\Schutz.ps1; stdout: ' + $r.Stdout + ' stderr: ' + $r.Stderr)
    } finally {
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Test-WaechterAktion ohne Kultur: Kelvin, U+00AD und U+0130 in Typ, Methode, SollwertArt und Registry-Wurzel ungueltig, gleiches Ergebnis unter tr-TR' -Skript {
    $k = [string][char]0x212A; $shy = [string][char]0x00AD; $idot = [string][char]0x0130
    $details = @{ DateiHash = ('0' * 64); Zeile = 1; Ausschnitt = 'x'; Zeilen = @(1) }
    $ungueltig = @(
        @{ Typ = ($k + 'eine') }, @{ Typ = ('Da' + $shy + 'tei'); Pfad = 'C:\WaechterTest\x.txt' }, @{ Typ = ('DATE' + $idot); Pfad = 'C:\WaechterTest\x.txt' },
        @{ Typ = 'DateiBereinigen'; Pfad = 'C:\WaechterTest\x.ps1'; Methode = ('Zei' + $shy + 'len'); Details = $details },
        @{ Typ = 'DateiBereinigen'; Pfad = 'C:\WaechterTest\x.ps1'; Methode = ('ZE' + $idot + 'LEN'); Details = $details },
        @{ Typ = 'RegistryWert'; Schluessel = ('H' + $k + 'CU:\Software\WaechterTest'); Name = 'x' },
        @{ Typ = 'RegistrySchluessel'; Schluessel = ('H' + $k + 'LM:\SOFTWARE\WaechterTest') },
        @{ Typ = 'RegistrySchluessel'; Schluessel = ' HKCU:\Software\WaechterTest' }, @{ Typ = 'RegistrySchluessel'; Schluessel = 'HKCU\Software\WaechterTest' },
        @{ Typ = 'RegistryWert'; Schluessel = 'HKCU:\Software\WaechterTest'; Name = 'x'; Sollwert = 1; SollwertArt = ('DWo' + $shy + 'rd') },
        @{ Typ = 'RegistryWert'; Schluessel = 'HKCU:\Software\WaechterTest'; Name = 'x'; Sollwert = 'y'; SollwertArt = ('STR' + $idot + 'NG') },
        @{ Typ = 'RegistryWert'; Schluessel = 'HKCU:\Software\WaechterTest'; Name = 'x'; Sollwert = 1; SollwertArt = @('DWord') },
        @{ Typ = @('Datei'); Pfad = 'C:\WaechterTest\x.txt' }, @{ Typ = 'Datei'; Pfad = @('C:\WaechterTest\x.txt') },
        @{ Typ = 'Datei'; Pfad = @('C:\WaechterTest\x.txt', 'C:\WaechterTest\y.txt') },
        @{ Typ = 'DateiBereinigen'; Pfad = 'C:\WaechterTest\x.ps1'; Methode = @('Zeilen'); Details = $details },
        @{ Typ = 'RegistryWert'; Schluessel = @('HKCU:\Software\WaechterTest'); Name = 'x' }, @{ Typ = 'RegistryWert'; Schluessel = 'HKCU:\Software\WaechterTest'; Name = 5 },
        @{ Typ = 'Dienst'; Name = @('Dienst1') }, @{ Typ = 'GeplanteAufgabe'; Pfad = '\'; Name = @('Aufgabe') })
    $gueltig = @(
        @{ Typ = 'keine' }, @{ Typ = 'DATEI'; Pfad = 'C:\WaechterTest\x.txt' }, @{ Typ = 'RegistryWert'; Schluessel = 'hkcu:\Software\WaechterTest'; Name = '' },
        @{ Typ = 'RegistrySchluessel'; Schluessel = 'Hkcr:\WaechterTest' }, @{ Typ = 'RegistrySchluessel'; Schluessel = 'HKU:\S-1-5-21-0\Software\WaechterTest' },
        @{ Typ = 'RegistryWert'; Schluessel = 'HKLM:\SOFTWARE\WaechterTest'; Name = 'x'; Sollwert = 1; SollwertArt = 'dword' },
        @{ Typ = 'RegistryWert'; Schluessel = 'HKLM:\SOFTWARE\WaechterTest'; Name = 'x'; Sollwert = 'y' },
        @{ Typ = 'RegistryWert'; Schluessel = 'HKLM:\SOFTWARE\WaechterTest'; Name = 'x'; SollwertArt = $null },
        @{ Typ = 'DateiBereinigen'; Pfad = 'C:\WaechterTest\x.ps1'; Methode = 'ZEILEN'; Details = $details })
    $ergebnisse = [System.Collections.Generic.List[string]]::new()
    $alt = [System.Threading.Thread]::CurrentThread.CurrentCulture
    try {
        foreach ($kultur in @($alt.Name, 'tr-TR')) {
            if ($kultur.Length -gt 0) { [System.Threading.Thread]::CurrentThread.CurrentCulture = [System.Globalization.CultureInfo]::GetCultureInfo($kultur) }
            $i = 0
            foreach ($a in $ungueltig) {
                $i++
                $f = Test-WaechterAktion -Aktion $a
                Assert-WaechterWahr ($null -ne $f) ('ungueltig ' + $i + ' (' + $kultur + '): ' + (ConvertTo-WaechterAnzeigeText ([string]$a['Typ'])))
                $ergebnisse.Add($kultur + '|u' + $i + '|' + $f)
            }
            $i = 0
            foreach ($a in $gueltig) {
                $i++
                $f = Test-WaechterAktion -Aktion $a
                Assert-WaechterWahr ($null -eq $f) ('gueltig ' + $i + ' (' + $kultur + '): ' + $f)
            }
        }
    } finally { [System.Threading.Thread]::CurrentThread.CurrentCulture = $alt }
    Assert-WaechterGleichExakt $alt.Name ([System.Threading.Thread]::CurrentThread.CurrentCulture.Name) 'Kultur zurueckgesetzt'
    $n = $ungueltig.Count
    for ($j = 0; $j -lt $n; $j++) {
        $erst = $ergebnisse[$j].Substring($ergebnisse[$j].IndexOf('|', [System.StringComparison]::Ordinal))
        $zweit = $ergebnisse[$n + $j].Substring($ergebnisse[$n + $j].IndexOf('|', [System.StringComparison]::Ordinal))
        Assert-WaechterGleichExakt $erst $zweit ('gleicher Fehlertext unter tr-TR, Fall ' + ($j + 1))
    }
    Assert-WaechterGleichExakt 'Aktion: Pfad muss Text sein' (Test-WaechterAktion -Aktion @{ Typ = 'Datei'; Pfad = @('C:\WaechterTest\x.txt') }) 'Text Pfad'
    Assert-WaechterGleichExakt 'RegistryWert: unbekannte SollwertArt "DWo<U+00AD>rd"' (Test-WaechterAktion -Aktion $ungueltig[9]) 'Text SollwertArt'
    Assert-WaechterFehler { New-WaechterAktion -Typ RegistryWert -Schluessel ('H' + $k + 'CU:\Software\WaechterTest') -Name 'x' } 'New-WaechterAktion: Kelvin in der Wurzel'
    $roh = New-WaechterAktion -Typ RegistryWert -Schluessel 'HKCU:\Software\WaechterTest' -Name 'x' -Sollwert @('a', 'b') -SollwertArt MultiString
    $zurueck = ConvertFrom-Json (ConvertTo-Json -InputObject $roh -Depth 5)
    Assert-WaechterWahr ($null -eq (Test-WaechterAktion -Aktion $zurueck)) 'JSON-Rundreise mit MultiString gueltig'
    foreach ($p in @('HKCU:\', 'hklm:\SOFTWARE', 'HKU:\x', 'HkCr:\x')) { Assert-WaechterWahr (Test-WaechterAktionRegPfad $p) ('Wurzel: ' + $p) }
    foreach ($p in @($null, '', 'HKCU:', 'HKCU\x', ' HKCU:\x', ('H' + $k + 'CU:\x'), 'HKEY_CURRENT_USER\x', 'Registry::HKCU\x', 'HKCC:\x')) {
        Assert-WaechterFalsch (Test-WaechterAktionRegPfad $p) ('keine Wurzel: ' + (ConvertTo-WaechterAnzeigeText ([string]$p)))
    }
    Assert-WaechterFalsch (Test-WaechterAktionRegPfad @('HKCU:\x')) 'Array ist kein Text'
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'ConvertTo-WaechterSicheresZiel: kein Bestandteil in 8.3-Kurzform (PROGRA~1), kein ~ am Anfang, Normalisierung nur als Text' -Skript {
    $cjk = [string][char]0x65E5 + [string][char]0x672C + [string][char]0x8A9E
    foreach ($n in @('PROGRA~1', 'progra~3', 'LONGFI~1.TXT', 'PR1A2B~1', 'A~1', '~1', 'FILE~10.HTM', 'AB~1.T', 'X~1.', 'x~1~2', ($cjk + '~1.TXT'))) {
        Assert-WaechterWahr (Test-WaechterKurznameForm $n) ('Kurzform: ' + (ConvertTo-WaechterAnzeigeText $n))
    }
    foreach ($n in @($null, '', '~', 'Program Files', '~$doc.docx', 'a~b', 'backup~', 'x~1y', 'PROGRA~1.HTML', 'VERYLONGNAME~1', 'A.B~1',
            ('PROGRA' + [string][char]0xFF5E + '1'), ('PROGRA~' + [string][char]0x0661), ('PROGRA~' + [string][char]0xFF11))) {
        Assert-WaechterFalsch (Test-WaechterKurznameForm $n) ('keine Kurzform: ' + (ConvertTo-WaechterAnzeigeText ([string]$n)))
    }
    foreach ($z in @('C:\PROGRA~1\Beispiel\start.bat', 'c:\progra~3\ONIDEV\Berichte\x.json', 'C:\WaechterTest\LONGFI~1.TXT', 'C:\WaechterTest\PR1A2B~1\x.txt',
            'C:/WaechterTest/EINLAN~1/x.txt', 'C:\WaechterTest\x\..\PROGRA~3\y.txt', '~', '~\a.txt', '~/a.txt', ' ~\a.txt', '"~\a.txt"', '~C:\a.txt')) {
        Assert-WaechterGleich $null (ConvertTo-WaechterSicheresZiel $z) ('abgelehnt: ' + $z)
    }
    Assert-WaechterGleich $null (Get-WaechterSchreibZiel 'C:\PROGRA~3\ONIDEV\x.json') 'Get-WaechterSchreibZiel (eindeutiger Zweig): Kurzform abgelehnt'
    $erlaubt = @(
        @{ Ein = 'C:\WaechterTest\~$doc.docx'; Aus = 'C:\WaechterTest\~$doc.docx' },
        @{ Ein = 'C:\WaechterTest\a~b\x.txt'; Aus = 'C:\WaechterTest\a~b\x.txt' },
        @{ Ein = 'C:\WaechterTest\backup~\x~1y.txt'; Aus = 'C:\WaechterTest\backup~\x~1y.txt' },
        @{ Ein = 'C:\WaechterTest\PROGRA~1\..\x.txt'; Aus = 'C:\WaechterTest\x.txt' },
        @{ Ein = 'C:\WaechterTest\x\..\b\a.txt'; Aus = 'C:\WaechterTest\b\a.txt' })
    foreach ($e in $erlaubt) { Assert-WaechterGleichExakt $e.Aus (ConvertTo-WaechterSicheresZiel $e.Ein) ('erlaubt: ' + $e.Ein) }
    $ordner = New-WaechterTestOrdner 'zielpfad'
    try {
        [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::Combine($ordner, 'Ordner~X'))
        $roh = $ordner + '\ORDNER~x\neu.txt'
        Assert-WaechterGleichExakt $roh (ConvertTo-WaechterSicheresZiel $roh) 'Schreibweise wie geprueft, nichts ausgeschrieben'
        $lang = [System.IO.Path]::Combine($ordner, 'ein langer Ordnername')
        [void][System.IO.Directory]::CreateDirectory($lang)
        Assert-WaechterGleichExakt ($lang + '\x.txt') (ConvertTo-WaechterSicheresZiel ($lang + '\x.txt')) 'langer Name erlaubt'
        $kurz = $null
        try {
            $fso = New-Object -ComObject Scripting.FileSystemObject
            try { $kurz = [string]$fso.GetFolder($lang).ShortName } finally { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($fso) }
        } catch { $kurz = $null }
        if (-not [string]::IsNullOrEmpty($kurz) -and $kurz.IndexOf([char]'~') -ge 0) {
            Assert-WaechterWahr (Test-WaechterKurznameForm $kurz) ('echter Kurzname hat die Form: ' + $kurz)
            Assert-WaechterGleich $null (ConvertTo-WaechterSicheresZiel ($ordner + '\' + $kurz + '\x.txt')) ('echter Kurzname abgelehnt: ' + $kurz)
        }
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Test-WaechterCloudOrdner: nur lokal vorhandene Cloud-Ordner (Tag CLOUD, kein Link, ohne Fehler, kein RECALL-Bit; OFFLINE allein zaehlt nicht)' -Skript {
    $cloud = [Convert]::ToUInt32('9000601A', 16)
    $neu = { param($IstLink, $Tag, $Fehler) return [pscustomobject]@{ Pfad = 'C:\WaechterTest\x'; IstLink = $IstLink; Typ = $null; Ziel = $null; Fehler = $Fehler; Tag = $Tag; TagName = $null } }
    foreach ($t in @($cloud, [Convert]::ToUInt32('9000001A', 16), [Convert]::ToUInt32('9000101A', 16), [Convert]::ToUInt32('9000F01A', 16), 0x9000601A)) {
        Assert-WaechterWahr (Test-WaechterCloudOrdner -LinkDaten (& $neu $false $t $null) -Attribute 0x410) ('Cloud-Ordner: ' + $t)
    }
    Assert-WaechterWahr (Test-WaechterCloudOrdner -LinkDaten (& $neu $false $cloud $null) -Attribute 0x411) 'schreibgeschuetzt zaehlt nicht'
    Assert-WaechterWahr (Test-WaechterCloudOrdner -LinkDaten (& $neu $false $cloud $null) -Attribute 0x1410) 'OFFLINE allein zaehlt nicht'
    foreach ($a in @(0x40410, 0x400410, 0x441410)) {
        Assert-WaechterFalsch (Test-WaechterCloudOrdner -LinkDaten (& $neu $false $cloud $null) -Attribute $a) ('nur online: 0x' + ('{0:X}' -f $a))
    }
    foreach ($t in @('9000001C', '80000021', '8000001B', 'A0000003', 'A000000C', '80000018', '8000001E', '9000F01B')) {
        Assert-WaechterFalsch (Test-WaechterCloudOrdner -LinkDaten (& $neu $false ([Convert]::ToUInt32($t, 16)) $null) -Attribute 0x410) ('kein Cloud-Tag: ' + $t)
    }
    Assert-WaechterFalsch (Test-WaechterCloudOrdner -LinkDaten (& $neu $false $null $null) -Attribute 0x410) 'Tag nicht lesbar'
    Assert-WaechterFalsch (Test-WaechterCloudOrdner -LinkDaten (& $neu $true $cloud $null) -Attribute 0x410) 'Link'
    Assert-WaechterFalsch (Test-WaechterCloudOrdner -LinkDaten (& $neu $null $cloud $null) -Attribute 0x410) 'IstLink $null'
    Assert-WaechterFalsch (Test-WaechterCloudOrdner -LinkDaten (& $neu 'False' $cloud $null) -Attribute 0x410) 'IstLink als Text'
    Assert-WaechterFalsch (Test-WaechterCloudOrdner -LinkDaten (& $neu $false $cloud 'Fehler') -Attribute 0x410) 'mit Fehler'
    Assert-WaechterFalsch (Test-WaechterCloudOrdner -LinkDaten $null -Attribute 0x410) 'ohne Link-Daten'
    Assert-WaechterFalsch (Test-WaechterCloudOrdner -LinkDaten (& $neu $false ([string]$cloud) $null) -Attribute 0x410) 'Tag als Text'
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Get-WaechterDateien: lokal vorhandener Cloud-Ordner (OneDrive) wird durchsucht, auch mit OFFLINE; Links und andere Reparse-Ordner nie' -Skript {
    $ErrorActionPreference = 'Continue'
    $o = [System.StringComparison]::Ordinal
    $nb = [string][char]0xA0; $nel = [string][char]0x85
    $ordner = New-WaechterTestOrdner 'cloud'
    $offline = $null
    try {
        $ziele = [System.IO.Path]::Combine($ordner, 'ziele')
        $wurzel = [System.IO.Path]::Combine($ordner, 'wurzel')
        [void][System.IO.Directory]::CreateDirectory($wurzel)
        $x = '\\?\' + $ordner
        foreach ($n in @('cloud', 'cloudoffline', 'projfs', 'ohnetag', 'link')) {
            [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::Combine($ziele, $n + '\unter'))
            [System.IO.File]::WriteAllText([System.IO.Path]::Combine($ziele, $n + '\' + $n + '.ps1'), 'Write-Output 1')
            [System.IO.File]::WriteAllText([System.IO.Path]::Combine($ziele, $n + '\unter\' + $n + '-unter.ps1'), 'Write-Output 2')
        }
        foreach ($n in @(('c.ps1' + $nb), ('d.ps1' + $nel))) { [System.IO.File]::WriteAllText($x + '\ziele\cloud\' + $n, 'Write-Output 3') }
        [void][System.IO.Directory]::CreateDirectory($x + '\ziele\cloud\ordner' + $nel)
        [System.IO.File]::WriteAllText($x + '\ziele\cloud\ordner' + $nel + '\e.ps1', 'Write-Output 4')
        foreach ($n in @(('mehr' + $nel), ('nb' + $nb))) {
            [void][System.IO.Directory]::CreateDirectory($x + '\wurzel\' + $n)
            [System.IO.File]::WriteAllText($x + '\wurzel\' + $n + '\k.ps1', 'Write-Output 5')
        }
        foreach ($n in @(('m.ps1' + $nel), ('n.ps1' + $nb))) { [System.IO.File]::WriteAllText($x + '\wurzel\' + $n, 'Write-Output 6') }
        [System.IO.File]::WriteAllText([System.IO.Path]::Combine($wurzel, 'normal.ps1'), 'Write-Output 7')
        foreach ($n in @('cloud', 'cloudoffline', 'projfs', 'ohnetag', 'link')) {
            $j = [System.IO.Path]::Combine($wurzel, $n)
            $aus = New-SchutzTestVerweis -Link $j -Ziel ([System.IO.Path]::Combine($ziele, $n)) -Art 'J'
            if (-not [System.IO.Directory]::Exists($j)) { Skip-WaechterTest ('Junction konnte nicht angelegt werden: ' + $aus) }
        }
        $offline = '\\?\' + [System.IO.Path]::Combine($wurzel, 'cloudoffline')
        [System.IO.File]::SetAttributes($offline, ([System.IO.File]::GetAttributes($offline) -bor [System.IO.FileAttributes]::Offline))
        Assert-WaechterGleich 0x1410 ([int][System.IO.File]::GetAttributes($offline) -band 0x1410) 'Vorbedingung: Junction mit OFFLINE'

        $aufrufe = [System.Collections.Generic.List[string]]::new()
        $cloudTag = [Convert]::ToUInt32('9000601A', 16)
        $karte = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::Ordinal)
        $karte['cloud'] = [pscustomobject]@{ IstLink = $false; Typ = $null; Ziel = $null; Fehler = $null; Tag = $cloudTag; TagName = 'CLOUD' }
        $karte['cloudoffline'] = $karte['cloud']
        $karte['projfs'] = [pscustomobject]@{ IstLink = $false; Typ = $null; Ziel = $null; Fehler = $null; Tag = [Convert]::ToUInt32('9000001C', 16); TagName = 'PROJFS' }
        $karte['ohnetag'] = [pscustomobject]@{ IstLink = $false; Typ = $null; Ziel = $null; Fehler = $null; Tag = $null; TagName = $null }
        $karte['link'] = [pscustomobject]@{ IstLink = $true; Typ = 'Junction'; Ziel = [System.IO.Path]::Combine($ziele, 'link'); Fehler = $null; Tag = [uint32]2684354563; TagName = 'MOUNT_POINT' }
        function Get-WaechterLinkDaten { param([Parameter(Mandatory = $true)][string]$Pfad)
            $aufrufe.Add($Pfad)
            $e = $null
            if (-not $karte.TryGetValue([System.IO.Path]::GetFileName($Pfad), [ref]$e)) { throw ('Test-Stub: unerwartete Link-Daten fuer ' + $Pfad) }
            return [pscustomobject]@{ Pfad = $Pfad; IstLink = $e.IstLink; Typ = $e.Typ; Ziel = $e.Ziel; Fehler = $e.Fehler; Tag = $e.Tag; TagName = $e.TagName }
        }
        $erg = Get-WaechterDateien -Wurzeln @($wurzel) -Erweiterungen @('.ps1')
        $geliefert = [System.Collections.Generic.List[string]]::new()
        foreach ($f in $erg.Dateien) { $geliefert.Add($f.FullName.Substring($wurzel.Length + 1)) }
        $geliefert.Sort([System.StringComparer]::Ordinal)
        Assert-WaechterGleichExakt 'cloud\cloud.ps1|cloud\unter\cloud-unter.ps1|cloudoffline\cloudoffline.ps1|cloudoffline\unter\cloudoffline-unter.ps1|normal.ps1' ($geliefert.ToArray() -join '|') 'geliefert: Cloud-Ordner (auch mit OFFLINE) durchsucht, sonst nur die Wurzel'
        Assert-WaechterGleich 0 $erg.OrdnerFehler 'keine Ordnerfehler'
        Assert-WaechterGleich 0 $erg.NurOnline 'nichts nur online'
        Assert-WaechterGleich 1 $erg.Links.Count 'ein Link'
        Assert-WaechterGleichExakt ([System.IO.Path]::Combine($wurzel, 'link')) ([string]$erg.Links[0].Pfad) 'Link-Pfad'
        Assert-WaechterGleich 2 $erg.NichtDurchsucht.Count 'zwei Reparse-Ordner nicht durchsucht'
        $nd = @{}
        foreach ($e in $erg.NichtDurchsucht) { $nd[[System.IO.Path]::GetFileName([string]$e.Pfad)] = $e }
        Assert-WaechterWahr ($nd.ContainsKey('projfs') -and $nd.ContainsKey('ohnetag')) 'die zwei erwarteten Ordner'
        $e = New-WaechterNichtDurchsuchtEintrag -Pfad ([System.IO.Path]::Combine($wurzel, 'cloudonline')) -Attribute 0x400410 -LinkDaten $null
        Assert-WaechterWahr ($e.NurOnline -is [bool] -and $e.NurOnline) 'nur online: NurOnline'
        Assert-WaechterGleich 0x400410 $e.Attribute 'nur online: Attribute'
        Assert-WaechterWahr ($null -eq $e.Tag -and $null -eq $e.TagName) 'nur online: kein Tag (Link-Daten nie gelesen)'
        Assert-WaechterGleichExakt $script:WaechterNichtDurchsuchtNurOnlineText $e.Grund 'nur online: Grund'
        $e = New-WaechterNichtDurchsuchtEintrag -Pfad ([System.IO.Path]::Combine($wurzel, 'cloudoffline')) -Attribute 0x1410 -LinkDaten $null
        Assert-WaechterFalsch $e.NurOnline 'OFFLINE allein: nicht nur online'
        Assert-WaechterGleichExakt ($script:WaechterNichtDurchsuchtReparseText + ' (Art nicht lesbar)') $e.Grund 'OFFLINE allein: Grund wie jeder Reparse-Ordner'
        $e = $nd['projfs']
        Assert-WaechterFalsch $e.NurOnline 'PROJFS: nicht nur online'
        Assert-WaechterGleichExakt 'PROJFS' $e.TagName 'PROJFS: TagName'
        Assert-WaechterGleichExakt ($script:WaechterNichtDurchsuchtReparseText + ' (PROJFS)') $e.Grund 'PROJFS: Grund'
        $e = $nd['ohnetag']
        Assert-WaechterWahr ($null -eq $e.Tag) 'ohne Tag: Tag $null'
        Assert-WaechterGleichExakt ($script:WaechterNichtDurchsuchtReparseText + ' (Art nicht lesbar)') $e.Grund 'ohne Tag: Grund'
        $gelesen = [System.Collections.Generic.List[string]]::new()
        foreach ($a in $aufrufe) { $gelesen.Add([System.IO.Path]::GetFileName($a)) }
        $gelesen.Sort([System.StringComparer]::Ordinal)
        Assert-WaechterGleichExakt 'cloud|cloudoffline|link|ohnetag|projfs' ($gelesen.ToArray() -join '|') 'Link-Daten fuer jeden Reparse-Ordner'
        $md = [System.Collections.Generic.List[string]]::new()
        foreach ($m in $erg.Mehrdeutig) { $md.Add((ConvertTo-WaechterAnzeigeText ([string]$m.Pfad).Substring($wurzel.Length + 1)) + '|' + $m.IstOrdner) }
        $md.Sort([System.StringComparer]::Ordinal)
        $erwartet = [System.Collections.Generic.List[string]]::new()
        foreach ($p in @(@(('cloud\c.ps1' + $nb), $false), @(('cloud\d.ps1' + $nel), $false), @(('cloud\ordner' + $nel), $true), @(('m.ps1' + $nel), $false),
                @(('mehr' + $nel), $true), @(('n.ps1' + $nb), $false), @(('nb' + $nb), $true))) {
            $erwartet.Add((ConvertTo-WaechterAnzeigeText ([string]$p[0])) + '|' + [bool]$p[1])
        }
        $erwartet.Sort([System.StringComparer]::Ordinal)
        Assert-WaechterGleichExakt ($erwartet.ToArray() -join ' / ') ($md.ToArray() -join ' / ') 'Mehrdeutig: U+0085 und U+00A0 am Ende, Dateien und Ordner'
        Assert-WaechterGleich $erg.Mehrdeutig.Count $erg.NichtEindeutig.Count 'NichtEindeutig wie Mehrdeutig'
        $aufrufe.Clear()
        $ohne = Get-WaechterDateien -Wurzeln @($wurzel) -Erweiterungen @('.ps1') -OrdnerAuslassen @('cloud', 'cloudoffline')
        Assert-WaechterGleich 1 $ohne.Dateien.Count 'Cloud-Ordner ausgelassen: nur normal.ps1'
    } finally {
        if ($null -ne $offline) {
            try { [System.IO.File]::SetAttributes($offline, ([System.IO.File]::GetAttributes($offline) -band (-bnot [System.IO.FileAttributes]::Offline))) } catch { }
        }
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Get-WaechterLinkDaten bei gesperrten Link-Daten: Typ aus dem Tag, Link ohne Ziel und nie pruefbar; der Zugriffsfehler bleibt nur ohne lesbaren Tag' -Skript {
    $ErrorActionPreference = 'Continue'
    $o = [System.StringComparison]::Ordinal
    $ordner = New-WaechterTestOrdner 'gesperrt'
    $icacls = [System.IO.Path]::Combine([Environment]::SystemDirectory, 'icacls.exe')
    $sid = '*' + [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $gesperrt = $null
    try {
        $echt = [System.IO.Path]::Combine($ordner, 'echt')
        [void][System.IO.Directory]::CreateDirectory($echt)
        [System.IO.File]::WriteAllText([System.IO.Path]::Combine($echt, 'innen.txt'), 'test')
        $verbindung = [System.IO.Path]::Combine($ordner, 'gesperrt')
        $aus = New-SchutzTestVerweis -Link $verbindung -Ziel $echt -Art 'J'
        if (-not [System.IO.Directory]::Exists($verbindung)) { Skip-WaechterTest ('Junction konnte nicht angelegt werden: ' + $aus) }
        $aus = & $icacls $verbindung '/L' '/deny' ($sid + ':(RD)')
        if ($LASTEXITCODE -ne 0) { Skip-WaechterTest ('Deny-ACL nicht setzbar: ' + (@($aus) -join ' ')) }
        $gesperrt = $verbindung
        $vorher = $null
        try { [void][Microsoft.PowerShell.Commands.InternalSymbolicLinkLinkCodeMethods]::GetLinkType([psobject]::AsPSObject([System.IO.FileInfo]::new('\\?\' + $verbindung))) }
        catch { $vorher = Get-WaechterInnererFehler $_.Exception }
        $verweigert = ($vorher -is [System.UnauthorizedAccessException]) -or ($vorher -is [System.ComponentModel.Win32Exception] -and $vorher.NativeErrorCode -eq 5)
        if (-not $verweigert) { Skip-WaechterTest ('Deny-ACL greift nicht auf die Link-Daten: ' + [string]$vorher) }
        Assert-WaechterGleich 1 @([System.IO.Directory]::GetFiles($echt)).Count 'Vorbedingung: Ziel selbst lesbar'
        $tagMount = [uint32]2684354563
        Reset-WaechterNativ

        $ld = Get-WaechterLinkDaten -Pfad $verbindung
        Assert-WaechterWahr ($ld.IstLink -is [bool] -and $ld.IstLink) 'gesperrte Junction: Link'
        Assert-WaechterGleichExakt 'Junction' $ld.Typ 'Typ aus dem Tag'
        Assert-WaechterWahr ($null -eq $ld.Ziel) 'kein Ziel'
        Assert-WaechterWahr ($ld.Tag -is [uint32] -and $ld.Tag -eq $tagMount) ('Tag ' + $ld.Tag)
        Assert-WaechterGleichExakt 'MOUNT_POINT' $ld.TagName 'TagName'
        Assert-WaechterGleichExakt ($script:WaechterLinkGesperrtText + ' (MOUNT_POINT)') $ld.Fehler 'Fehler nennt den Tag statt der Ausnahme'
        $np = Get-WaechterNetzwerkPruefung -Pfad ([System.IO.Path]::Combine($verbindung, 'innen.txt'))
        Assert-WaechterWahr (-not $np.Ok -and -not $np.Pruefbar) ('Weg ueber die gesperrte Junction nicht pruefbar: ' + $np.Grund)
        Assert-WaechterWahr (([string]$np.Grund).Contains($script:WaechterLinkGesperrtText)) ('Grund nennt die Sperre: ' + $np.Grund)

        $stub = @{ Tag = $null; Aus = $false }
        function Get-WaechterReparseTag { param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad, [ref]$Grund)
            if ($stub.Aus) { return $null }
            $t = [uint32]$stub.Tag
            return [pscustomobject]@{ Pfad = $Pfad; Name = 'gesperrt'; NameExakt = $true; Attribute = [uint32]1040; IstReparse = $true
                Tag = $t; IstNamensErsatz = (($t -band [uint32]536870912) -ne 0) }
        }
        foreach ($fall in @(@('A000000C', 'SYMLINK', 'SymbolicLink'), @('A0000003', 'MOUNT_POINT', 'Junction'), @('A000001D', 'LX_SYMLINK', $null), @('9000601A', 'CLOUD', $null))) {
            $stub.Tag = [Convert]::ToUInt32([string]$fall[0], 16)
            $ld = Get-WaechterLinkDaten -Pfad $verbindung
            Assert-WaechterWahr $ld.IstLink ([string]$fall[1] + ': Link')
            if ($null -eq $fall[2]) { Assert-WaechterWahr ($null -eq $ld.Typ) ([string]$fall[1] + ': Typ $null') }
            else { Assert-WaechterGleichExakt ([string]$fall[2]) $ld.Typ ([string]$fall[1] + ': Typ') }
            Assert-WaechterWahr ($null -eq $ld.Ziel) ([string]$fall[1] + ': kein Ziel')
            Assert-WaechterGleichExakt ([string]$fall[1]) $ld.TagName ([string]$fall[1] + ': TagName')
            Assert-WaechterGleichExakt ($script:WaechterLinkGesperrtText + ' (' + [string]$fall[1] + ')') $ld.Fehler ([string]$fall[1] + ': Fehler')
        }
        $stub.Aus = $true
        $ld = Get-WaechterLinkDaten -Pfad $verbindung
        Assert-WaechterWahr $ld.IstLink 'ohne Tag: Link'
        Assert-WaechterWahr ($null -eq $ld.Typ -and $null -eq $ld.Tag -and $null -eq $ld.TagName) 'ohne Tag: Typ und Tag $null'
        Assert-WaechterGleichExakt ([string]$vorher.Message) $ld.Fehler 'ohne Tag: Zugriffsfehler bleibt'
    } finally {
        if ($null -ne $gesperrt) { $null = & $icacls $gesperrt '/L' '/remove:d' $sid }
        Reset-WaechterNativ
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Get-WaechterPaketQuelleArt woertlich (http, IP, Netzwerkfreigabe, fremd, offiziell nur in ASCII, file:-Formen, Netzlaufwerk) und Get-WaechterQuelleAnzeige' -Skript {
    $sys = [Environment]::SystemDirectory.Substring(0, 2)
    $faelle = @(
        @('https://api.nuget.org/v3/index.json', ''), @('HTTPS://API.NUGET.ORG/v3/index.json', ''), @('https://www.nuget.org/api/v2', ''),
        @('https://nuget.org/api/v2', ''), @('"https://api.nuget.org/v3/index.json"', ''), @(("`t" + 'https://api.nuget.org/v3/index.json '), ''),
        @(('https://ap' + [char]0x0131 + '.nuget.org/'), 'fremd'), @(('https://' + [char]0xFF41 + 'pi.nuget.org/'), 'fremd'),
        @('https://api.nuget.org.example.invalid/', 'fremd'), @('https://api.nuget.org@example.invalid/', 'fremd'),
        @('https://example.invalid/feed', 'fremd'), @(' https://example.invalid/ ', 'fremd'), @('https://%WAECHTERTEST_QHOST%/v3/index.json', 'fremd'),
        @('http://example.invalid/feed', 'http'), @('HTTP://example.invalid/feed', 'http'), @('http://192.168.1.10/', 'http'),
        @(('http://localhost' + [char]0xA0 + '/'), 'http'), @('http://localhost:5000/', ''), @('http://127.0.0.1/', ''), @('http://[::1]/', ''),
        @('https://203.0.113.7/', 'ip'), @('https://[2001:db8::1]/', 'ip'), @('https://10.1.2.3/', ''), @('https://172.16.0.1/', ''),
        @('https://192.168.0.1/', ''), @('https://[fd00::1]/', ''), @('https://[fe80::1]/', ''),
        @('\\example.invalid\share\feed', 'netzwerk'), @('//example.invalid/share', 'netzwerk'), @('\\example.invalid@SSL\DavWWWRoot\feed', 'netzwerk'),
        @('ftp://example.invalid/feed', 'netzwerk'), @('file://example.invalid/share/feed', 'netzwerk'), @('file:////example.invalid/share', 'netzwerk'),
        @('file://localhost//example.invalid/share', 'netzwerk'), @('file:///%5C%5Cexample.invalid/share', 'netzwerk'), @('file:\\\\example.invalid\share', 'netzwerk'),
        @('Q:\feeds', 'netzwerk'), @('file:///Q:/feeds', 'netzwerk'), @('file:///C:/feeds/lokal', ''), @('file://localhost/C:/feeds', ''), @('file:/C:/feeds', ''),
        @(($sys + '\feeds\lokal'), ''), @('packages', ''), @('..\feed', ''), @('%WAECHTERTEST_QNETZ%\feed', ''), @('', ''))
    function Test-WaechterNetzLaufwerk { param([string]$Buchstabe) return [string]::Equals($Buchstabe.Substring(0, 1), 'Q', [System.StringComparison]::OrdinalIgnoreCase) }
    $alt = [Environment]::GetEnvironmentVariable('WAECHTERTEST_QNETZ', 'Process')
    try {
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_QNETZ', '\\example.invalid\s', 'Process')
        foreach ($f in $faelle) {
            $ist = Get-WaechterPaketQuelleArt -Quelle ([string]$f[0])
            Assert-WaechterGleichExakt ([string]$f[1]) ([string]$ist) ('Art von ' + (ConvertTo-WaechterAnzeigeText ([string]$f[0])))
        }
        Assert-WaechterWahr ($null -eq (Get-WaechterPaketQuelleArt -Quelle $null)) '$null'
        $npm = [string[]]@('registry.npmjs.org', 'registry.yarnpkg.com')
        Assert-WaechterWahr ($null -eq (Get-WaechterPaketQuelleArt -Quelle 'https://registry.npmjs.org/' -Offiziell $npm)) 'npm offiziell'
        Assert-WaechterGleichExakt 'fremd' ([string](Get-WaechterPaketQuelleArt -Quelle 'https://registry.npmjs.org/')) 'Standard: nur nuget.org offiziell'
        Assert-WaechterGleichExakt 'fremd' ([string](Get-WaechterPaketQuelleArt -Quelle ('https://regi' + [char]0x017F + 'try.npmjs.org/') -Offiziell $npm)) 'langes s'
        Assert-WaechterGleichExakt 'fremd' ([string](Get-WaechterPaketQuelleArt -Quelle 'https://api.nuget.org/' -Offiziell $null)) 'ohne offizielle Rechner'
    } finally { [Environment]::SetEnvironmentVariable('WAECHTERTEST_QNETZ', $alt, 'Process') }

    $anzeigen = @(
        @('https://user:geheim@example.invalid/feed', 'https://***@example.invalid/feed'),
        @(' "https://user:geheim@example.invalid/feed"', ' "https://***@example.invalid/feed"'),
        @('https://us@er:ge@heim@example.invalid/x', 'https://***@example.invalid/x'),
        @('https://a b https://u:p@example.invalid/', 'https://a b https://***@example.invalid/'),
        @('https://example.invalid/pfad@x', 'https://example.invalid/pfad@x'), @('https://example.invalid?x=1@y', 'https://example.invalid?x=1@y'),
        @('\\example.invalid\share', '\\example.invalid\share'), @('', ''))
    foreach ($a in $anzeigen) { Assert-WaechterGleichExakt ([string]$a[1]) ([string](Get-WaechterQuelleAnzeige -Quelle ([string]$a[0]))) ('Anzeige von ' + [string]$a[0]) }
    Assert-WaechterWahr ([string]::IsNullOrEmpty((Get-WaechterQuelleAnzeige -Quelle $null))) 'Anzeige $null (als [string] leer)'
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Get-WaechterPaketQuelleUrteil (ersetzt und woertlich, verschachtelt, abgeschaltet), Test-WaechterKlartextPasswort, Get-WaechterNuGetAbgeschaltet' -Skript {
    $namen = @('WAECHTERTEST_QFEED', 'WAECHTERTEST_QHOST', 'WAECHTERTEST_QOFFIZIELL', 'WAECHTERTEST_QNETZ', 'WAECHTERTEST_QA', 'WAECHTERTEST_QB', 'WAECHTERTEST_QPW', 'WAECHTERTEST_QGEHEIM')
    $alt = @{}
    foreach ($n in $namen) { $alt[$n] = [Environment]::GetEnvironmentVariable($n, 'Process') }
    try {
        $werte = @{ WAECHTERTEST_QFEED = 'http://example.invalid/feed'; WAECHTERTEST_QHOST = 'api.nuget.org'; WAECHTERTEST_QOFFIZIELL = 'https://api.nuget.org/v3/index.json'
                    WAECHTERTEST_QNETZ = '\\example.invalid\s'; WAECHTERTEST_QA = '%WAECHTERTEST_QB%'; WAECHTERTEST_QB = 'https://api.nuget.org/v3/index.json'
                    WAECHTERTEST_QPW = 'geheim-aus-variable'; WAECHTERTEST_QGEHEIM = 'http://user:geheim-aus-variable@example.invalid/' }
        foreach ($n in $namen) { [Environment]::SetEnvironmentVariable($n, [string]$werte[$n], 'Process') }
        $faelle = @(
            @('https://api.nuget.org/v3/index.json', '', '', $false, 'https://api.nuget.org/v3/index.json'),
            @('http://example.invalid/feed', 'http', 'Mittel', $false, 'http://example.invalid/feed'),
            @('https://203.0.113.7/v3/index.json', 'ip', 'Mittel', $false, 'https://203.0.113.7/v3/index.json'),
            @('\\example.invalid\share', 'netzwerk', 'Mittel', $false, '\\example.invalid\share'),
            @('https://example.invalid/v3/index.json', 'fremd', 'Info', $false, 'https://example.invalid/v3/index.json'),
            @('%WAECHTERTEST_QFEED%', 'http', 'Mittel', $false, '%WAECHTERTEST_QFEED%'),
            @('https://%WAECHTERTEST_QHOST%/v3/index.json', 'fremd', 'Info', $false, 'https://%WAECHTERTEST_QHOST%/v3/index.json'),
            @('%WAECHTERTEST_QOFFIZIELL%', '', '', $false, '%WAECHTERTEST_QOFFIZIELL%'),
            @('%WAECHTERTEST_QNETZ%\feed', 'netzwerk', 'Mittel', $false, '%WAECHTERTEST_QNETZ%\feed'),
            @('%WAECHTERTEST_QA%', '', 'Mittel', $true, '%WAECHTERTEST_QA%'),
            @('%WAECHTERTEST_QGEHEIM%', 'http', 'Mittel', $false, '%WAECHTERTEST_QGEHEIM%'),
            @('https://user:%WAECHTERTEST_QPW%@example.invalid/', 'fremd', 'Info', $false, 'https://***@example.invalid/'),
            @(('http://localhost' + [char]0xA0), 'http', 'Mittel', $false, ('http://localhost' + [char]0xA0)),
            @('', '', '', $false, ''))
        foreach ($f in $faelle) {
            $u = Get-WaechterPaketQuelleUrteil -Wert ([string]$f[0])
            $was = ConvertTo-WaechterAnzeigeText ([string]$f[0])
            Assert-WaechterGleichExakt ([string]$f[1]) ([string]$u.Art) ('Art von ' + $was)
            Assert-WaechterGleichExakt ([string]$f[2]) ([string]$u.Schwere) ('Schwere von ' + $was)
            Assert-WaechterGleich ([bool]$f[3]) ([bool]$u.Verschachtelt) ('Verschachtelt von ' + $was)
            Assert-WaechterFalsch ([bool]$u.Abgeschaltet) ('nicht abgeschaltet: ' + $was)
            Assert-WaechterGleichExakt ([string]$f[4]) ([string]$u.Anzeige) ('Anzeige von ' + $was)
            Assert-WaechterFalsch (([string]$u.Anzeige).IndexOf('geheim-aus-variable', [System.StringComparison]::Ordinal) -ge 0) ('kein ersetzter Wert in der Anzeige: ' + $was)
        }
        $n = Get-WaechterPaketQuelleUrteil -Wert $null
        Assert-WaechterWahr ($null -eq $n.Art -and $null -eq $n.Schwere -and [string]::IsNullOrEmpty([string]$n.Anzeige)) '$null'
        foreach ($f in @(@('http://example.invalid/', 'http'), @('%WAECHTERTEST_QA%', ''), @('https://example.invalid/', 'fremd'))) {
            $u = Get-WaechterPaketQuelleUrteil -Wert ([string]$f[0]) -Abgeschaltet
            Assert-WaechterGleichExakt 'Info' ([string]$u.Schwere) ('abgeschaltet: ' + [string]$f[0])
            Assert-WaechterGleichExakt ([string]$f[1]) ([string]$u.Art) ('abgeschaltet, Art bleibt: ' + [string]$f[0])
            Assert-WaechterWahr ([bool]$u.Abgeschaltet) ('Abgeschaltet: ' + [string]$f[0])
        }
        Assert-WaechterWahr ($null -eq (Get-WaechterPaketQuelleUrteil -Wert 'https://api.nuget.org/v3/index.json' -Abgeschaltet).Schwere) 'abgeschaltet und offiziell: kein Urteil'

        $pw = @(
            @('', $false), @('   ', $false), ("`t`r`n", $false), @('geheim', $true), @('%WAECHTERTEST_QPW%', $false), @('%WAECHTERTEST_QPW%%WAECHTERTEST_QPW%', $false),
            @('%WAECHTERTEST_QFEHLT_9A7C%', $true), @('x%WAECHTERTEST_QPW%', $true), @(' %WAECHTERTEST_QPW%', $true), @([string][char]0xA0, $true), @('%%', $true))
        foreach ($p in $pw) { Assert-WaechterGleich ([bool]$p[1]) (Test-WaechterKlartextPasswort -Wert ([string]$p[0])) ('ClearTextPassword ' + (ConvertTo-WaechterAnzeigeText ([string]$p[0]))) }
        Assert-WaechterFalsch (Test-WaechterKlartextPasswort -Wert $null) 'ClearTextPassword $null'
    } finally {
        foreach ($n in $namen) { [Environment]::SetEnvironmentVariable($n, $alt[$n], 'Process') }
    }

    $cfg = (@(
        '<?xml version="1.0" encoding="utf-8"?>', '<configuration>',
        '  <packageSources><add key="Feed A" value="http://example.invalid/a" /></packageSources>',
        '  <disabledPackageSources>', '    <add key="Alt" value="true" />', '    <clear />', '    <add key="Feed A" value="true" />',
        '    <add key="Feed B" value="false" />', '    <add key="Feed C" value="True" />', '    <add key="Feed &amp; Co" value="true" />',
        '    <add Key="Feed D" value="true" />', '    <Add key="Feed E" value="true" />', '    <add key="Feed F" />',
        '  </disabledPackageSources>', '</configuration>') -join "`r`n")
    $s = Get-WaechterNuGetAbgeschaltet -Text $cfg
    Assert-WaechterWahr ($s -is [System.Collections.Generic.HashSet[string]]) 'Rueckgabe ist die Menge selbst'
    Assert-WaechterGleich 2 $s.Count ('abgeschaltet: ' + (@($s) -join '|'))
    Assert-WaechterWahr ($s.Contains('Feed A') -and $s.Contains('Feed & Co')) 'Feed A und Feed & Co'
    Assert-WaechterFalsch ($s.Contains('feed a')) 'Name ordinal'
    $d = [System.Xml.XmlDocument]::new()
    $d.LoadXml($cfg)
    Assert-WaechterGleich 2 (Get-WaechterNuGetAbgeschaltet -Dokument $d).Count '-Dokument'
    $leer = @(
        $null, '', '<configuration><disabledPackageSources>', ('<!DOCTYPE configuration [<!ENTITY x "Feed A">]>' + $cfg.Substring($cfg.IndexOf('<configuration>', [System.StringComparison]::Ordinal))),
        $cfg.Replace('</configuration>', '<disabledPackageSources><add key="X" value="true" /></disabledPackageSources></configuration>'),
        '<configuration><packageSources><disabledPackageSources><add key="X" value="true" /></disabledPackageSources></packageSources></configuration>',
        '<settings><disabledPackageSources><add key="X" value="true" /></disabledPackageSources></settings>',
        '<configuration xmlns="urn:waechter-test"><disabledPackageSources><add key="X" value="true" /></disabledPackageSources></configuration>',
        '<configuration><x:disabledPackageSources xmlns:x="urn:waechter-test"><add key="X" value="true" /></x:disabledPackageSources></configuration>',
        '<configuration><DisabledPackageSources><add key="X" value="true" /></DisabledPackageSources></configuration>',
        '<configuration><disabledPackageSources><add key="X" value="true" /><clear /></disabledPackageSources></configuration>')
    $i = 0
    foreach ($t in $leer) {
        $i++
        $m = Get-WaechterNuGetAbgeschaltet -Text $t
        Assert-WaechterWahr ($m -is [System.Collections.Generic.HashSet[string]]) ('Fall ' + $i + ': Menge')
        Assert-WaechterGleich 0 $m.Count ('Fall ' + $i + ': nichts sicher abgeschaltet')
    }
}

function Get-SchutzPthCommon {
    $tok = $null; $err = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $script:WaechterWurzel 'lib\Common.ps1'), [ref]$tok, [ref]$err)
    $fn = $ast.Find({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and [string]::Equals($x.Name, 'Get-WaechterPthBewertung', [System.StringComparison]::Ordinal) }, $true)
    if ($null -eq $fn) { throw 'lib\Common.ps1: Get-WaechterPthBewertung fehlt' }
    return $fn.Body.GetScriptBlock()
}

function ConvertTo-SchutzPthText {
    param($B)
    $fehler = [System.Collections.Generic.List[string]]::new()
    foreach ($f in @($B.Fehler)) {
        $x = $f.Fehler
        if ($x -is [System.Management.Automation.ErrorRecord]) { $x = $x.Exception }
        $fehler.Add([string]$f.Pfad + '|' + (Get-WaechterInnererFehler $x).GetType().FullName)
    }
    $o = [pscustomobject][ordered]@{ Schwere = $B.Schwere; Indikatoren = @($B.Indikatoren); Zeile = $B.Zeile; Nummer = $B.Nummer; Zeilen = @($B.Zeilen)
        Unbekannt = $B.Unbekannt; Versteckt = $B.Versteckt; Ausgefuehrt = $B.Ausgefuehrt; Vorlagen = @($B.Vorlagen); Texte = @($B.Texte); Punkte = $B.Punkte
        Gruende = @($B.Gruende); Finder = @($B.Finder); Fehler = $fehler.ToArray(); Kodierung = $B.Kodierung }
    return (ConvertTo-Json -InputObject $o -Depth 6 -Compress)
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Get-WaechterPthBewertung nur aus Common, kein Modul ersetzt sie; der Weg zum Finder wird vorher geprueft (Netz, relativ: kein Zugriff)' -Skript {
    $pth = Get-SchutzPthCommon
    $cmd = $ExecutionContext.InvokeCommand.GetCommand('Get-WaechterPthBewertung', [System.Management.Automation.CommandTypes]::Function)
    Assert-WaechterWahr ($null -ne $cmd -and ([string]$cmd.ScriptBlock.File).EndsWith('\lib\Common.ps1', [System.StringComparison]::OrdinalIgnoreCase)) ('geladen aus lib\Common.ps1, nicht ersetzt: ' + [string]$cmd.ScriptBlock.File)
    $o = [System.StringComparison]::Ordinal
    $nl = [string][char]13 + [char]10
    $pruefe = {
        param([string]$Fall, [hashtable]$Argumente)
        $c = & $pth @Argumente
        Assert-WaechterWahr (-not [string]::IsNullOrEmpty((ConvertTo-SchutzPthText $c))) ($Fall + ': Ergebnis vollstaendig')
        return $c
    }

    $b = & $pruefe 'still' @{ Pfad = 'pfad.pth'; Text = ('C:\example\pfad' + $nl + '# import os' + $nl + $nl + ' import os' + $nl + 'Import os' + $nl + 'importos' + $nl) }
    Assert-WaechterWahr ($null -eq $b.Schwere -and $b.Ausgefuehrt -eq 0) 'Pfade, Kommentare, Einrueckung, Schreibweise: still'
    Assert-WaechterGleichExakt 'Text' ([string]$b.Kodierung) 'Kodierung bei -Text'
    [void](& $pruefe 'leer' @{ Pfad = 'leer.pth'; Text = '' })
    Assert-WaechterFehler -Skript { & $pth -Pfad 'test.pth' } -Nachricht 'ohne -Text und -Bytes'
    $b = & $pruefe 'import<Tab>' @{ Pfad = 'test.pth'; Text = ('C:\example\pfad' + $nl + 'import' + [char]9 + 'os' + $nl + 'import' + [char]9 + 'os' + $nl) }
    Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) 'import<Tab>: Niedrig'
    Assert-WaechterGleich 2 $b.Nummer 'import<Tab>: Zeile im Editor'
    Assert-WaechterGleich 1 $b.Unbekannt 'gleiche Zeile einmal'
    foreach ($c in @(0x0B, 0x0C, 0x1C, 0x1D, 0x1E, 0x85, 0x2028, 0x2029)) {
        $fall = 'U+' + ([int]$c).ToString('X4')
        $b = & $pruefe $fall @{ Pfad = 'test.pth'; Text = ('C:\example\a' + $nl + 'C:\example\b' + [char]$c + 'import os' + $nl + 'C:\example\c' + $nl) }
        Assert-WaechterGleichExakt 'Hoch' ([string]$b.Schwere) ($fall + ': versteckte Zeile mindestens Hoch')
        Assert-WaechterEnthaelt $b.Indikatoren 'pth-versteckte-zeile' ($fall + ': Indikator')
        Assert-WaechterGleich 2 $b.Nummer ($fall + ': Zeile im Editor')
        Assert-WaechterWahr ([string]::Equals([string]$b.Zeile, 'import os', $o)) ($fall + ': Zeile ab dem Zeilenende')
    }
    [void](& $pruefe 'CR allein' @{ Pfad = 'test.pth'; Text = ('C:\example\a' + [char]13 + 'import os') })
    [void](& $pruefe 'zwei Zeilen in einer Editorzeile' @{ Pfad = 'test.pth'; Text = ('import os' + [char]0x0C + 'import sys' + $nl) })
    [void](& $pruefe 'versteckte Zeile ist die auffaelligste' @{ Pfad = 'test.pth'; Text = ('import os' + $nl + 'C:\example\b' + [char]0x2028 + 'import sys' + $nl) })
    $viele = [System.Collections.Generic.List[string]]::new()
    for ($i = 1; $i -le 25; $i++) { $viele.Add('import m' + $i) }
    $b = & $pruefe '25 Zeilen' @{ Pfad = 'test.pth'; Text = (($viele.ToArray() -join $nl) + $nl) }
    Assert-WaechterGleich 20 @($b.Zeilen).Count 'hoechstens 20 Zeilen'

    $utf8 = [System.Text.UTF8Encoding]::new($false)
    $roh = {
        param([object[]]$Teile)
        $l = [System.Collections.Generic.List[byte]]::new()
        foreach ($t in $Teile) { if ($t -is [string]) { $l.AddRange($utf8.GetBytes([string]$t)) } else { $l.Add([byte]$t) } }
        return ,$l.ToArray()
    }
    $text = 'C:\example\pfad' + $nl + 'import os' + $nl
    $bytesFaelle = @(
        @('UTF-8 ohne BOM', (& $roh @($text)), 'UTF-8', 'Niedrig'),
        @('UTF-8 mit BOM', (& $roh @(0xEF, 0xBB, 0xBF, ('import os' + $nl))), 'UTF-8', 'Niedrig'),
        @('Nullbyte', (& $roh @(('import os' + $nl + 'C:\example\a'), 0, $nl)), 'UTF-8', 'Niedrig'),
        @('ungueltiges UTF-8', (& $roh @('C:\example\', 0xE4, ('y' + $nl + 'import os' + $nl))), 'ANSI', 'Niedrig'),
        @('ED A0 80', (& $roh @(('import os' + $nl + 'C:\example\'), 0xED, 0xA0, 0x80, $nl)), 'ANSI', 'Niedrig'),
        @('FF FE vor Ein-Byte-Zeilen', (& $roh @(0xFF, 0xFE, ($nl + 'import os' + $nl))), 'ANSI', 'Niedrig'),
        @('UTF-16 mit BOM', [byte[]](@(0xFF, 0xFE) + [System.Text.Encoding]::Unicode.GetBytes($text)), 'ANSI', $null),
        @('UTF-16 ohne BOM', [System.Text.Encoding]::Unicode.GetBytes($text), 'UTF-8', $null),
        @('U+2028 in UTF-8', (& $roh @(('C:\example\a' + [char]0x2028 + 'import os' + $nl))), 'UTF-8', 'Hoch'),
        @('Seitenvorschub in ANSI', (& $roh @('C:\example\', 0xE4, ('y' + [char]0x0C + 'import os' + $nl))), 'ANSI', 'Hoch'),
        @('leer', [byte[]]@(), 'UTF-8', $null))
    foreach ($f in $bytesFaelle) {
        $b = & $pruefe ([string]$f[0]) @{ Pfad = 'test.pth'; Bytes = [byte[]]$f[1] }
        Assert-WaechterGleichExakt ([string]$f[2]) ([string]$b.Kodierung) ([string]$f[0] + ': Kodierung')
        if ($null -eq $f[3]) { Assert-WaechterWahr ($null -eq $b.Schwere -and $b.Ausgefuehrt -eq 0) ([string]$f[0] + ': keine Zeile') }
        else {
            Assert-WaechterGleichExakt ([string]$f[3]) ([string]$b.Schwere) ([string]$f[0] + ': Schwere')
            Assert-WaechterWahr ([string]::Equals([string]$b.Zeile, 'import os', $o)) ([string]$f[0] + ': Zeile ohne BOM und Fremdzeichen')
        }
    }

    $dist = "import os; var = 'SETUPTOOLS_USE_DISTUTILS'; enabled = os.environ.get(var, 'local') == 'local'; enabled and __import__('_distutils_hack').add_shim(); "
    $ns = "import sys, types, os;has_mfs = sys.version_info > (3, 5);p = os.path.join(sys._getframe(1).f_locals['sitedir'], *('zope',));importlib = has_mfs and __import__('importlib.util');has_mfs and __import__('importlib.machinery');m = has_mfs and sys.modules.setdefault('zope', importlib.util.module_from_spec(importlib.machinery.PathFinder.find_spec('zope', [os.path.dirname(p)])));m = m or sys.modules.setdefault('zope', types.ModuleType('zope'));mp = (m or []) and m.__dict__.setdefault('__path__',[]);(p not in mp) and mp.append(p)"
    $ei = @('import sys; sys.__plen = len(sys.path)', './demo-1.0-py3.12.egg', "import sys; new = sys.path[sys.__plen:]; del sys.path[sys.__plen:]; p = getattr(sys, '__egginsert', 0); sys.path[p:p] = new; sys.__egginsert = p + len(new)")
    $vorlagen = @(
        @('distutils-precedence.pth', ($dist + $nl), 'setuptools'),
        @('distutils-precedence.pth', ($dist.Replace("'local') ==", "'stdlib') ==") + $nl), 'setuptools'),
        @('_virtualenv.pth', ('import _virtualenv' + $nl), 'virtualenv'),
        @('pywin32.pth', ((@('# .pth file for the PyWin32 extensions', 'win32', 'win32\lib', 'Pythonwin', 'import pywin32_bootstrap') -join $nl) + $nl), 'pywin32'),
        @('easy-install.pth', (($ei -join $nl) + $nl), 'easy-install'),
        @('zope.interface-6.0-py3.12-nspkg.pth', ($ns + $nl), 'nspkg'))
    foreach ($f in $vorlagen) {
        $b = & $pruefe ([string]$f[0]) @{ Pfad = [string]$f[0]; Text = [string]$f[1] }
        Assert-WaechterWahr ($null -eq $b.Schwere) ([string]$f[0] + ': Vorlage still')
        Assert-WaechterEnthaelt $b.Vorlagen ([string]$f[2]) ([string]$f[0] + ': Art der Vorlage')
        $b = & $pruefe ([string]$f[2] + ' unter anderem Namen') @{ Pfad = 'anders.pth'; Text = [string]$f[1] }
        Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) ([string]$f[2] + ' unter anderem Namen')
    }
    foreach ($f in @(@('distutils-precedence.pth', ($dist + "__import__('demo')")), @('_virtualenv.pth', 'import _virtualenv; import demo'), @('pywin32.pth', 'import pywin32_bootstrap, demo'),
            @('zope-nspkg.pth', ($ns + ";__import__('demo')")), @('easy-install.pth', (($ei -join $nl) + $nl + 'import demo')))) {
        $b = & $pruefe ([string]$f[0] + ' veraendert') @{ Pfad = [string]$f[0]; Text = ([string]$f[1] + $nl) }
        Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) ([string]$f[0] + ' mit veraendertem Inhalt')
        Assert-WaechterGleich 1 $b.Unbekannt ([string]$f[0] + ': genau die veraenderte Zeile')
    }
    $ed = 'import __editable___demo_1_0_finder; __editable___demo_1_0_finder.install()' + $nl
    $b = & $pruefe 'Editable ohne Ordner' @{ Pfad = '__editable__.demo-1.0.pth'; Text = $ed }
    Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) 'Editable ohne Ordner: nicht belegt'
    Assert-WaechterGleich 1 @($b.Gruende).Count 'Editable ohne Ordner: Grund'
    $b = & $pruefe 'fremder Finder' @{ Pfad = '__editable__.anders-1.0.pth'; Text = $ed }
    Assert-WaechterGleich 0 @($b.Gruende).Count 'fremder Finder: keine Vorlage, kein Grund'
    $sys = 'os.' + 'system'
    $merkmale = @(
        @('os.system', ('import os' + $nl + 'import os; ' + $sys + "('echo test')" + $nl), 'Hoch', 'py-os-system'),
        @('Kommentar', ('import os # ' + $sys + "('echo test')" + $nl), 'Niedrig', $null),
        @('# in Zeichenkette', ("import os; x = '#'; " + $sys + "('echo test')" + $nl), 'Hoch', 'py-os-system'),
        @('Konsole', ('import os; ' + $sys + "('" + (ConvertFrom-WaechterPlatzhalter '{{KonsHost}}.exe --{{KonsKopflos}} cmd.exe /c echo test') + "')" + $nl), 'Kritisch', $null),
        @('exec', ("import os; exec('x = 1')" + $nl), 'Hoch', 'py-exec'),
        @('Text als Code', ('import os; ' + (ConvertFrom-WaechterPlatzhalter '{{JsAusf|k}}') + "('1')" + $nl), 'Hoch', 'py-exec'),
        @('andere Programme', ('import os, ' + (ConvertFrom-WaechterPlatzhalter '{{UnterProz|k}}') + $nl), 'Hoch', (ConvertFrom-WaechterPlatzhalter 'py-{{UnterProz|k}}')),
        @('Base64', ('import ' + 'base' + '64' + $nl), 'Hoch', 'py-base64'),
        @('Netz', ('import urllib.request' + $nl), 'Hoch', 'py-netz'),
        @('ctypes', ('import ' + 'c' + 'types' + $nl), 'Hoch', 'py-ctypes'))
    foreach ($f in $merkmale) {
        $b = & $pruefe ('Merkmal ' + [string]$f[0]) @{ Pfad = 'test.pth'; Text = [string]$f[1] }
        Assert-WaechterGleichExakt ([string]$f[2]) ([string]$b.Schwere) ('Merkmal ' + [string]$f[0] + ': Schwere')
        if ($null -ne $f[3]) { Assert-WaechterEnthaelt $b.Indikatoren ([string]$f[3]) ('Merkmal ' + [string]$f[0] + ': Indikator') }
    }

    $ordner = New-WaechterTestOrdner 'schutz-pth'
    $griff = $null
    try {
        $name = '__editable__.demo-1.0.pth'
        $finder = '__editable___demo_1_0_finder'
        $zeile = 'import ' + $finder + '; ' + $finder + '.install()' + $nl
        $wort = ConvertFrom-WaechterPlatzhalter '{{UnterProz|k}}'
        $rumpf = @(("MAPPING = {'demo': 'C:\\example\\" + $wort + "\\demo'}"), 'NAMESPACES = {}', "PATH_PLACEHOLDER = '__editable__.demo-1.0.finder' + '.__path_hook__'", '', 'def install():', '    pass')
        $fz = ((@('import sys') + $rumpf) -join $nl) + $nl
        $sp = @{}
        foreach ($n in @('sp1', 'sp2', 'sp3', 'sp4', 'sp5')) { $sp[$n] = [System.IO.Path]::Combine($ordner, $n); [void][System.IO.Directory]::CreateDirectory($sp[$n]) }
        foreach ($n in @('sp1', 'sp2', 'sp3')) { Write-WaechterTestDatei -Pfad ([System.IO.Path]::Combine($sp[$n], $finder + '.py')) -Inhalt $fz }
        [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::Combine($sp['sp2'], $finder))
        [System.IO.File]::WriteAllBytes([System.IO.Path]::Combine($sp['sp3'], $finder + '.cp312-win_amd64.pyd'), [byte[]]@(77, 90, 0, 0))
        $f5 = [System.IO.Path]::Combine($sp['sp5'], $finder + '.py')
        Write-WaechterTestDatei -Pfad $f5 -Inhalt ((@(('import ' + 'base' + '64')) + $rumpf) -join $nl)
        $b = & $pruefe 'Finder passend' @{ Pfad = [System.IO.Path]::Combine($sp['sp1'], $name); Text = $zeile }
        Assert-WaechterWahr ($null -eq $b.Schwere) 'passender Finder: still'
        Assert-WaechterEnthaelt $b.Vorlagen 'editable' 'Art editable'
        Assert-WaechterGleich 0 (@($b.Finder).Count + @($b.Fehler).Count) 'Datenzeile ohne Merkmal, keine Fehler'
        $b = & $pruefe 'Finder -OhneFinder' @{ Pfad = [System.IO.Path]::Combine($sp['sp1'], $name); Text = $zeile; OhneFinder = $true }
        Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) '-OhneFinder: nicht belegt'
        $griff = [System.IO.File]::Open([System.IO.Path]::Combine($sp['sp1'], $finder + '.py'), [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
        $b = & $pruefe 'Finder gesperrt' @{ Pfad = [System.IO.Path]::Combine($sp['sp1'], $name); Text = $zeile }
        $griff.Dispose(); $griff = $null
        Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) 'gesperrter Finder: nicht belegt'
        Assert-WaechterGleich 1 @($b.Fehler).Count 'gesperrter Finder: ein Fehler fuer den Aufrufer'
        foreach ($n in @('sp2', 'sp3')) {
            $b = & $pruefe ('Finder mit Vorrang ' + $n) @{ Pfad = [System.IO.Path]::Combine($sp[$n], $name); Text = $zeile }
            Assert-WaechterGleichExakt 'Hoch' ([string]$b.Schwere) ($n + ': Vorrang Hoch')
            Assert-WaechterEnthaelt $b.Indikatoren 'python-finder-vorrang' ($n + ': Vorrang benannt')
        }
        $b = & $pruefe 'Finder fehlt' @{ Pfad = [System.IO.Path]::Combine($sp['sp4'], $name); Text = $zeile }
        Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) 'Finder fehlt: Niedrig'
        Assert-WaechterGleich 1 @($b.Gruende).Count 'Finder fehlt: Grund'
        $b = & $pruefe 'Finder mit Merkmal' @{ Pfad = [System.IO.Path]::Combine($sp['sp5'], $name); Text = $zeile }
        Assert-WaechterWahr ($null -eq $b.Schwere) 'Finder mit Merkmal: die Zeile bleibt Vorlage'
        Assert-WaechterGleich 1 @($b.Finder).Count 'ein Finder-Eintrag'
        Assert-WaechterEnthaelt $b.Finder[0].Indikatoren 'py-base64' 'Finder: Merkmal'
        $sha = [System.Security.Cryptography.SHA256]::Create()
        $erwartet = $null
        try { $erwartet = [System.BitConverter]::ToString($sha.ComputeHash([System.IO.File]::ReadAllBytes($f5))).Replace('-', '').ToLowerInvariant() } finally { $sha.Dispose() }
        Assert-WaechterGleichExakt $erwartet ([string]$b.Finder[0].Sha256) 'Finder: SHA-256'

        $netz = Get-WaechterTestFreiesLaufwerk
        function Test-WaechterNetzLaufwerk { param([Parameter(Mandatory = $true)][string]$Buchstabe) return [string]::Equals($Buchstabe.Substring(0, 1), $netz.Substring(0, 1), [System.StringComparison]::OrdinalIgnoreCase) }
        Clear-WaechterNetzwerkCache
        foreach ($fall in @(@('Netzlaufwerk', ($netz.Substring(0, 1) + ':\Python312\Lib\site-packages\' + $name), 'Netzwerkpfad'), @('relativ', ('site-packages\' + $name), ''))) {
            $b = & $pth -Pfad ([string]$fall[1]) -Text $zeile
            Assert-WaechterGleichExakt 'Niedrig' ([string]$b.Schwere) ([string]$fall[0] + ': Zeile nicht belegt')
            Assert-WaechterGleich 0 @($b.Fehler).Count ([string]$fall[0] + ': kein Zugriff, also kein Fehler')
            Assert-WaechterGleich 1 @($b.Gruende).Count ([string]$fall[0] + ': ein Grund')
            $g = [string]$b.Gruende[0]
            Assert-WaechterWahr ($g.Contains('wurde nicht geprueft: ') -and $g.Contains([string]$fall[2])) ([string]$fall[0] + ': Grund nennt die Sperre: ' + $g)
        }
    } finally {
        if ($null -ne $griff) { $griff.Dispose() }
        Clear-WaechterNetzwerkCache
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Get-WaechterPthBewertung: erklaerender Satz zu pytest-cov nur bei Indikatoren der echten Datei, Schwere und Indikatoren bleiben' -Skript {
    $pth = Get-SchutzPthCommon
    $o = [System.StringComparison]::Ordinal
    $nl = [string][char]13 + [char]10
    $satz = [string]$script:WaechterPthPytestCovHinweis
    Assert-WaechterWahr ($satz.Length -gt 0) 'Satz vorhanden'
    $nurAscii = $true
    foreach ($ch in $satz.ToCharArray()) { if ([int]$ch -gt 127) { $nurAscii = $false } }
    Assert-WaechterWahr $nurAscii 'Satz nur ASCII'
    Assert-WaechterWahr ($satz.IndexOf('Wenn du ', $o) -ge 0 -and $satz.IndexOf('Sie ', $o) -lt 0 -and $satz.IndexOf('Ihr', $o) -lt 0) 'Satz in Du-Form'
    $wort = ConvertFrom-WaechterPlatzhalter '{{UnterProz|k}}'
    $echt = @'
import os, sys;exec('if \'COV_CORE_SOURCE\' in os.environ:\n try:\n  from pytest_cov.embed import init\n  init()\n except Exception as exc:\n  sys.stderr.write(\n    "pytest-cov: Failed to setup WORT coverage. "\n    "Environ: {0!r} "\n    "Exception: {1!r}\\n".format(\n      dict((k, v) for k, v in os.environ.items() if k.startswith(\'COV_CORE\')),\n      exc\n    )\n  )\n')
'@
    $echt = $echt.Replace('WORT', $wort).Trim()
    $neutral = $echt.Replace('pytest_cov', 'demo_mod').Replace('COV_CORE_SOURCE', 'DEMO_VAR')
    $sp = 'C:\example\Lib\site-packages\'
    $lauf = { param([string]$Name, [string]$Text) return (& $pth -Pfad ($sp + $Name) -Text $Text -OhneFinder) }
    $zahl = {
        param($B)
        $n = 0
        foreach ($g in @($B.Gruende)) { if ([string]::Equals([string]$g, $satz, $o)) { $n++ } }
        return $n
    }

    $b = & $lauf 'pytest-cov.pth' ($echt + $nl)
    Assert-WaechterGleichExakt 'Hoch' ([string]$b.Schwere) 'echte Datei: Schwere bleibt Hoch'
    Assert-WaechterGleichExakt ('python-pth|py-exec|py-' + $wort) (@($b.Indikatoren) -join '|') 'echte Datei: Indikatoren'
    Assert-WaechterGleich 0 @($b.Vorlagen).Count 'echte Datei: keine Vorlage'
    Assert-WaechterGleich 1 $b.Unbekannt 'echte Datei: eine ungeklaerte Zeile'
    Assert-WaechterGleich 1 @($b.Gruende).Count 'echte Datei: nur der Satz'
    Assert-WaechterGleichExakt $satz ([string]@($b.Gruende)[0]) 'echte Datei: Satz'
    $bytes = [byte[]](@(0xEF, 0xBB, 0xBF) + [System.Text.UTF8Encoding]::new($false).GetBytes($echt + $nl))
    $b = & $pth -Pfad ($sp + 'pytest-cov.pth') -Bytes $bytes -OhneFinder
    Assert-WaechterGleichExakt 'UTF-8' ([string]$b.Kodierung) '-Bytes: Kodierung'
    Assert-WaechterWahr ([string]::Equals([string]$b.Schwere, 'Hoch', $o) -and (& $zahl $b) -eq 1) '-Bytes: Hoch mit Satz'

    $ohne = & $lauf 'anders.pth' ($neutral + $nl)
    $mit = & $lauf 'pytest-cov.pth' ($neutral + $nl)
    Assert-WaechterGleich 0 @($ohne.Gruende).Count 'ohne Kennzeichen: kein Satz'
    Assert-WaechterGleich 1 (& $zahl $mit) 'nur der Name: Satz'
    foreach ($feld in @('Schwere', 'Punkte', 'Zeile', 'Nummer', 'Unbekannt', 'Ausgefuehrt', 'Versteckt', 'Kodierung')) {
        Assert-WaechterGleichExakt ([string]$ohne.$feld) ([string]$mit.$feld) ('mit und ohne Satz gleich: ' + $feld)
    }
    foreach ($feld in @('Indikatoren', 'Texte', 'Vorlagen')) {
        Assert-WaechterGleichExakt (@($ohne.$feld) -join '|') (@($mit.$feld) -join '|') ('mit und ohne Satz gleich: ' + $feld)
    }

    $sys = 'os.' + 'system'
    $faelle = @(
        @('Name in Grossbuchstaben', 'PYTEST-COV.PTH', ($echt + $nl), 'Hoch', $true),
        @('Inhalt unter anderem Namen', 'anders.pth', ($echt + $nl), 'Hoch', $true),
        @('nur pytest_cov im Inhalt', 'anders.pth', ($echt.Replace('COV_CORE_SOURCE', 'DEMO_VAR') + $nl), 'Hoch', $true),
        @('nur COV_CORE_SOURCE im Inhalt', 'anders.pth', ($echt.Replace('pytest_cov', 'demo_mod') + $nl), 'Hoch', $true),
        @('nur der Name, Code aus Text', 'pytest-cov.pth', ("import os; exec('x = 1')" + $nl), 'Hoch', $true),
        @('nur der Name, ohne Merkmal', 'pytest-cov.pth', ('import os' + $nl), 'Niedrig', $true),
        @('anderer Name, ohne Kennzeichen', 'anders.pth', ("import os; exec('x = 1')" + $nl), 'Hoch', $false),
        @('weiteres Merkmal: Netz', 'pytest-cov.pth', ($echt + $nl + 'import urllib.request' + $nl), 'Hoch', $false),
        @('weiteres Merkmal: Base64', 'anders.pth', ($echt + $nl + 'import ' + 'base' + '64' + $nl), 'Hoch', $false),
        @('weiteres Merkmal: Konsole', 'pytest-cov.pth', ('import os; ' + $sys + "('" + (ConvertFrom-WaechterPlatzhalter '{{KonsHost}}.exe --{{KonsKopflos}} cmd.exe /c echo test') + "')" + $nl), 'Kritisch', $false),
        @('versteckte Zeile', 'pytest-cov.pth', ('C:\example\a' + [char]0x2028 + $echt + $nl), 'Hoch', $false),
        @('Kennzeichen nur im Kommentar', 'anders.pth', ('# pytest_cov COV_CORE_SOURCE' + $nl + "import os; exec('x = 1')" + $nl), 'Hoch', $false),
        @('Kennzeichen nur in einer Pfadzeile', 'anders.pth', ('C:\example\pytest_cov' + $nl + "import os; exec('x = 1')" + $nl), 'Hoch', $false),
        @('Kennzeichen hinter dem Kommentarzeichen', 'anders.pth', ("import os; exec('x = 1') # pytest_cov COV_CORE_SOURCE" + $nl), 'Hoch', $false),
        @('Kennzeichen in Zeichenkette mit #', 'anders.pth', ("import os; exec('x = 1'); y = '# pytest_cov'" + $nl), 'Hoch', $true),
        @('still: nur Pfadzeilen', 'pytest-cov.pth', ('C:\example\pfad' + $nl), $null, $false))
    foreach ($f in $faelle) {
        $b = & $lauf ([string]$f[1]) ([string]$f[2])
        if ($null -eq $f[3]) { Assert-WaechterWahr ($null -eq $b.Schwere) ([string]$f[0] + ': still') }
        else { Assert-WaechterGleichExakt ([string]$f[3]) ([string]$b.Schwere) ([string]$f[0] + ': Schwere') }
        $soll = 0
        if ([bool]$f[4]) { $soll = 1 }
        Assert-WaechterGleich $soll (& $zahl $b) ([string]$f[0] + ': Satz')
    }
}

function Get-SchutzBytesHash {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Bytes)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try { return [System.BitConverter]::ToString($sha.ComputeHash($Bytes)) } finally { $sha.Dispose() }
}

function Test-SchutzEintragDa {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    foreach ($f in [System.IO.Directory]::GetFiles([System.IO.Path]::GetDirectoryName($Pfad))) {
        if ([string]::Equals($f, $Pfad, [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

function Wait-SchutzEintragWeg {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    for ($i = 0; $i -lt 60; $i++) {
        if (-not (Test-SchutzEintragDa -Pfad $Pfad)) { return $true }
        Start-Sleep -Milliseconds 50
    }
    return $false
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Open-WaechterDateiAlleinig: bei offenem Strom aendert kein Dritter die Datei, geloescht wird erst mit Loeschmarke und Schliessen' -Skript {
    $ErrorActionPreference = 'Continue'
    $o = [System.StringComparison]::Ordinal
    $ordner = New-WaechterTestOrdner 'strom'
    $stroeme = [System.Collections.Generic.List[System.IDisposable]]::new()
    $datei = $null
    try {
        $inhalt = [byte[]]::new(70000)
        ([System.Random]::new(67)).NextBytes($inhalt)
        $soll = Get-SchutzBytesHash -Bytes $inhalt
        $datei = [System.IO.Path]::Combine($ordner, 'ziel.bin')
        [System.IO.File]::WriteAllBytes($datei, $inhalt)

        $g = $null
        $d = Open-WaechterDateiAlleinig -Pfad $datei -Grund ([ref]$g)
        Assert-WaechterWahr ($null -ne $d) ('geoeffnet: ' + $g)
        $stroeme.Add($d.Strom)
        Assert-WaechterGleichExakt ('\\?\' + $datei) ([string]$d.ExaktPfad) 'geoeffnet in exakter Form'
        Assert-WaechterWahr ($d.Strom.CanRead -and $d.Strom.CanSeek -and -not $d.Strom.CanWrite) 'Strom: lesen und suchen, nicht schreiben'
        Assert-WaechterGleich ([long]0) ([long]$d.Strom.Position) 'Position 0'
        Assert-WaechterGleich ([long]$inhalt.Length) ([long]$d.Groesse) 'Groesse ueber das Handle'
        Assert-WaechterGleich ([long]$inhalt.Length) ([long]$d.Strom.Length) 'Laenge des Stroms'
        Assert-WaechterGleich 1 ([int]$d.Links) 'ein harter Link'
        Assert-WaechterWahr ([uint64]$d.DateiIndex -ne 0) 'Dateiindex gelesen'
        Assert-WaechterGleich 0 (([long]$d.Attribute) -band 1040) 'kein Ordner, kein Reparse-Punkt'

        $neu = [System.IO.Path]::Combine($ordner, 'neu.bin')
        [System.IO.File]::WriteAllBytes($neu, [byte[]]@(1, 2, 3))
        $eingriffe = @(
            @('umbenennen', { [System.IO.File]::Move($datei, $datei + '.weg') }),
            @('ersetzen (File.Replace)', { [System.IO.File]::Replace($neu, $datei, $null) }),
            @('ueberschreiben (File.Copy)', { [System.IO.File]::Copy($neu, $datei, $true) }),
            @('loeschen', { [System.IO.File]::Delete($datei) }),
            @('zum Schreiben oeffnen', { [System.IO.File]::Open($datei, 'Open', 'Write', 'ReadWrite, Delete').Dispose() }),
            @('lesen ohne Freigabe Loeschen', { [System.IO.File]::Open($datei, 'Open', 'Read', 'Read').Dispose() }))
        foreach ($e in $eingriffe) {
            $fehler = $null
            try { & $e[1] } catch { $fehler = $_ }
            Assert-WaechterWahr ($null -ne $fehler) ([string]$e[0] + ': scheitert bei offenem Strom')
        }
        Assert-WaechterWahr ([System.IO.File]::Exists($neu) -and -not [System.IO.File]::Exists($datei + '.weg')) 'nichts umbenannt oder ersetzt'
        $leser = [System.IO.File]::Open($datei, 'Open', 'Read', 'ReadWrite, Delete')
        try { Assert-WaechterGleich ([long]$inhalt.Length) ([long]$leser.Length) 'Lesen mit voller Freigabe geht weiter (z.B. Virenscanner)' } finally { $leser.Dispose() }

        $sha = [System.Security.Cryptography.SHA256]::Create()
        $ist = $null
        try { $ist = [System.BitConverter]::ToString($sha.ComputeHash($d.Strom)) } finally { $sha.Dispose() }
        Assert-WaechterGleichExakt $soll $ist 'ueber den Strom gelesen: genau der Inhalt'
        $d.Strom.Dispose()
        Assert-WaechterGleichExakt $soll (Get-SchutzBytesHash -Bytes ([System.IO.File]::ReadAllBytes($datei))) 'ohne Loeschmarke geschlossen: Datei byte-gleich'

        $d = Open-WaechterDateiAlleinig -Pfad $datei -Grund ([ref]$g)
        Assert-WaechterWahr ($null -ne $d) ('erneut geoeffnet: ' + $g)
        $stroeme.Add($d.Strom)
        $m = Set-WaechterNativLoeschmarke -Strom $d.Strom
        Assert-WaechterWahr ([bool]$m.Ok) ('Loeschmarke gesetzt: ' + $m.Fehler)
        Assert-WaechterWahr (Test-SchutzEintragDa -Pfad $datei) 'mit Loeschmarke, Handle offen: Eintrag noch da'
        Assert-WaechterFehler { [System.IO.File]::Open($datei, 'Open', 'Read', 'ReadWrite, Delete').Dispose() } 'mit Loeschmarke: nicht mehr zu oeffnen'
        $d.Strom.Dispose()
        Assert-WaechterWahr (Wait-SchutzEintragWeg -Pfad $datei) 'erst nach dem Schliessen geloescht'

        [System.IO.File]::WriteAllBytes($datei, $inhalt)
        $d = Open-WaechterDateiAlleinig -Pfad $datei -Grund ([ref]$g)
        Assert-WaechterWahr ($null -ne $d) ('fuer die Fassade geoeffnet: ' + $g)
        $stroeme.Add($d.Strom)
        Assert-WaechterWahr (Remove-WaechterDateiUeberHandle -Strom $d.Strom -Grund ([ref]$g)) ('Fassade loescht: ' + $g)
        Assert-WaechterWahr ($null -eq $g) 'kein Grund bei Erfolg'
        Assert-WaechterFalsch $d.Strom.CanRead 'Strom danach geschlossen'
        Assert-WaechterWahr (Wait-SchutzEintragWeg -Pfad $datei) 'Fassade: Datei weg'
        Assert-WaechterFalsch (Remove-WaechterDateiUeberHandle -Strom $d.Strom -Grund ([ref]$g)) 'geschlossener Strom: $false'
        Assert-WaechterWahr (([string]$g).StartsWith('kein offener Strom', $o)) ('Grund: ' + $g)
        Assert-WaechterFalsch (Remove-WaechterDateiUeberHandle -Strom $null -Grund ([ref]$g)) 'ohne Strom: $false'

        [System.IO.File]::WriteAllBytes($datei, $inhalt)
        [System.IO.File]::SetAttributes($datei, [System.IO.FileAttributes]::ReadOnly)
        $d = Open-WaechterDateiAlleinig -Pfad $datei -Grund ([ref]$g)
        Assert-WaechterWahr ($null -ne $d) ('schreibgeschuetzt geoeffnet: ' + $g)
        $stroeme.Add($d.Strom)
        Assert-WaechterFalsch (Remove-WaechterDateiUeberHandle -Strom $d.Strom -Grund ([ref]$g)) 'schreibgeschuetzt: nicht geloescht'
        Assert-WaechterWahr (([string]$g).Contains('(Windows-Fehler 5)')) ('Grund nennt den Windows-Fehler: ' + $g)
        Assert-WaechterWahr $d.Strom.CanRead 'Strom bleibt offen (der Aufrufer schliesst ihn)'
        $d.Strom.Dispose()
        Assert-WaechterGleichExakt $soll (Get-SchutzBytesHash -Bytes ([System.IO.File]::ReadAllBytes($datei))) 'schreibgeschuetzt: Datei byte-gleich'
        [System.IO.File]::SetAttributes($datei, [System.IO.FileAttributes]::Normal)

        $echt = [System.IO.Path]::Combine($ordner, 'echt')
        [void][System.IO.Directory]::CreateDirectory($echt)
        $innen = [System.IO.Path]::Combine($echt, 'innen.txt')
        [System.IO.File]::WriteAllText($innen, 'test')
        $faelle = [System.Collections.Generic.List[object]]::new()
        $faelle.Add(@('Ordner', $echt, '(Windows-Fehler 5)'))
        $verbindung = [System.IO.Path]::Combine($ordner, 'verbindung')
        [void](New-SchutzTestVerweis -Link $verbindung -Ziel $echt -Art 'J')
        if ([System.IO.Directory]::Exists($verbindung)) { $faelle.Add(@('Junction', $verbindung, '(Windows-Fehler 5)')) }
        $faelle.Add(@('fehlt', [System.IO.Path]::Combine($ordner, 'fehlt.bin'), '(Windows-Fehler 2)'))
        foreach ($f in $faelle) {
            $g = $null
            $x = Open-WaechterDateiAlleinig -Pfad ([string]$f[1]) -Grund ([ref]$g)
            if ($null -ne $x) { $stroeme.Add($x.Strom) }
            Assert-WaechterWahr ($null -eq $x) ([string]$f[0] + ': abgelehnt')
            Assert-WaechterWahr (([string]$g).Contains([string]$f[2])) ([string]$f[0] + ': Grund ' + $g)
        }
        Assert-WaechterWahr ([System.IO.Directory]::Exists($echt) -and [System.IO.File]::Exists($innen)) 'Ordner und Ziel der Junction unberuehrt'
        $fremd = [System.IO.File]::Open($datei, 'Open', 'ReadWrite', 'ReadWrite, Delete')
        $stroeme.Add($fremd)
        $x = Open-WaechterDateiAlleinig -Pfad $datei -Grund ([ref]$g)
        if ($null -ne $x) { $stroeme.Add($x.Strom) }
        Assert-WaechterWahr ($null -eq $x) 'fremdes Schreib-Handle offen: nicht exklusiv zu haben'
        Assert-WaechterWahr (([string]$g).Contains('(Windows-Fehler 32)')) ('fremdes Schreib-Handle: Grund ' + $g)
        $fremd.Dispose()

        $netz = Get-WaechterTestFreiesLaufwerk
        function Test-WaechterNetzLaufwerk { param([Parameter(Mandatory = $true)][string]$Buchstabe) return [string]::Equals($Buchstabe.Substring(0, 1), $netz.Substring(0, 1), [System.StringComparison]::OrdinalIgnoreCase) }
        Clear-WaechterNetzwerkCache
        foreach ($p in @('', 'ziel.bin', '\\example.invalid\freigabe\ziel.bin', ($datei + ':strom'), [System.IO.Path]::Combine($ordner, 'ziel*.bin'), 'C:\', ($ordner + '\..\ziel.bin'), ($netz.Substring(0, 1) + ':\ordner\ziel.bin'))) {
            $g = $null
            $x = Open-WaechterDateiAlleinig -Pfad $p -Grund ([ref]$g)
            if ($null -ne $x) { $stroeme.Add($x.Strom) }
            Assert-WaechterWahr ($null -eq $x -and -not [string]::IsNullOrEmpty([string]$g)) ('abgelehnt: ' + $p + ' -> ' + $g)
            Assert-WaechterFalsch (([string]$g).Contains('Windows-Fehler')) ('ohne Zugriff abgelehnt: ' + $p + ' -> ' + $g)
        }
        Assert-WaechterGleichExakt $soll (Get-SchutzBytesHash -Bytes ([System.IO.File]::ReadAllBytes($datei))) 'Datei nach allen Ablehnungen byte-gleich'
    } finally {
        foreach ($s in $stroeme) { try { $s.Dispose() } catch { } }
        Clear-WaechterNetzwerkCache
        try { if ([System.IO.File]::Exists($datei)) { [System.IO.File]::SetAttributes($datei, [System.IO.FileAttributes]::Normal) } } catch { }
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Save-WaechterSicherung -Strom liest ab Position 0 aus dem exklusiven Strom; danach Loeschen ueber das Handle und Wiederherstellen byte-genau' -Skript {
    $ErrorActionPreference = 'Continue'
    $ordner = New-WaechterTestOrdner 'strom-sicherung'
    $stroeme = [System.Collections.Generic.List[System.IDisposable]]::new()
    try {
        Set-WaechterDatenOrdner -Pfad ([System.IO.Path]::Combine($ordner, 'daten'))
        $inhalt = [byte[]]::new(2 * 65536 + 5)
        ([System.Random]::new(671)).NextBytes($inhalt)
        $soll = Get-SchutzBytesHash -Bytes $inhalt
        $sollKlein = $soll.Replace('-', '').ToLowerInvariant()
        $quelle = [System.IO.Path]::Combine($ordner, 'projekt\probe.bin')
        [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($quelle))
        [System.IO.File]::WriteAllBytes($quelle, $inhalt)
        $g = $null
        $d = Open-WaechterDateiAlleinig -Pfad $quelle -Grund ([ref]$g)
        Assert-WaechterWahr ($null -ne $d) ('geoeffnet: ' + $g)
        $stroeme.Add($d.Strom)

        Assert-WaechterFehler { [void](Save-WaechterSicherung -Pfad $quelle -Grund 'Test') } 'ohne -Strom: zweites Oeffnen scheitert'
        [void]$d.Strom.Seek(0, [System.IO.SeekOrigin]::End)
        $s = Save-WaechterSicherung -Pfad $quelle -Grund 'Test' -FundId 'PROJ-0000000000000000' -Strom $d.Strom
        Assert-WaechterWahr ([bool]$s.Verschleiert) 'verschleiert'
        Assert-WaechterGleichExakt $sollKlein ([string]$s.Sha256) 'Sha256 des Klartexts'
        Assert-WaechterGleich ([long]$inhalt.Length) ([long]$s.Groesse) 'Groesse'
        Assert-WaechterGleichExakt $quelle ([string]$s.OriginalPfad) 'OriginalPfad'
        [void]$d.Strom.Seek(1000, [System.IO.SeekOrigin]::Begin)
        $k = Save-WaechterSicherung -Pfad $quelle -Grund 'Test' -Klartext -Strom $d.Strom
        Assert-WaechterFalsch ([bool]$k.Verschleiert) '-Klartext'
        Assert-WaechterGleich ([long]$inhalt.Length) ([long]$k.Groesse) '-Klartext: Groesse'
        Assert-WaechterGleichExakt $soll (Get-SchutzBytesHash -Bytes ([System.IO.File]::ReadAllBytes($k.KopiePfad))) '-Klartext: Kopie byte-gleich'
        $zu = [System.IO.MemoryStream]::new([byte[]]@(1, 2))
        $zu.Dispose()
        Assert-WaechterFehler { [void](Save-WaechterSicherung -Pfad $quelle -Grund 'Test' -Strom $zu) } 'geschlossener Strom'

        Assert-WaechterWahr (Remove-WaechterDateiUeberHandle -Strom $d.Strom -Grund ([ref]$g)) ('geloescht: ' + $g)
        Assert-WaechterWahr (Wait-SchutzEintragWeg -Pfad $quelle) 'Original weg'
        $r = Restore-WaechterSicherung -Id $s.Id
        Assert-WaechterWahr ([bool]$r.Erfolg) ('verschleierte Sicherung zurueck: ' + $r.Text)
        Assert-WaechterGleichExakt $soll (Get-SchutzBytesHash -Bytes ([System.IO.File]::ReadAllBytes($quelle))) 'verschleiert: byte-genau zurueck'
        [System.IO.File]::Delete($quelle)
        $r = Restore-WaechterSicherung -Id $k.Id
        Assert-WaechterWahr ([bool]$r.Erfolg) ('Klartext-Sicherung zurueck: ' + $r.Text)
        Assert-WaechterGleichExakt $soll (Get-SchutzBytesHash -Bytes ([System.IO.File]::ReadAllBytes($quelle))) 'Klartext: byte-genau zurueck'
    } finally {
        foreach ($x in $stroeme) { try { $x.Dispose() } catch { } }
        Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis)
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Remove-WaechterDateiUeberHandle -LinksDanach zaehlt einen harten Link mit, den ein Dritter bei offenem Strom anlegt; bei Fehlern -1' -Skript {
    $ErrorActionPreference = 'Continue'
    $ordner = New-WaechterTestOrdner 'links'
    $stroeme = [System.Collections.Generic.List[System.IDisposable]]::new()
    $datei = [System.IO.Path]::Combine($ordner, 'ziel.bin')
    try {
        $inhalt = [byte[]]::new(4096)
        ([System.Random]::new(73)).NextBytes($inhalt)
        $soll = Get-SchutzBytesHash -Bytes $inhalt
        $g = $null; $n = $null

        [System.IO.File]::WriteAllBytes($datei, $inhalt)
        $d = Open-WaechterDateiAlleinig -Pfad $datei -Grund ([ref]$g)
        Assert-WaechterWahr ($null -ne $d) ('geoeffnet: ' + $g)
        $stroeme.Add($d.Strom)
        Assert-WaechterGleich 1 ([int]$d.Links) 'beim Oeffnen ein Link'
        Assert-WaechterWahr (Remove-WaechterDateiUeberHandle -Strom $d.Strom -Grund ([ref]$g) -LinksDanach ([ref]$n)) ('geloescht: ' + $g)
        Assert-WaechterWahr ($null -eq $g) 'kein Grund bei Erfolg'
        Assert-WaechterWahr ($n -is [int]) 'LinksDanach ist [int]'
        Assert-WaechterGleich 0 $n 'ohne weiteren Namen: 0 verbleibende Links'
        Assert-WaechterFalsch $d.Strom.CanRead 'Strom geschlossen'
        Assert-WaechterWahr (Wait-SchutzEintragWeg -Pfad $datei) 'Datei weg'

        [System.IO.File]::WriteAllBytes($datei, $inhalt)
        $d = Open-WaechterDateiAlleinig -Pfad $datei -Grund ([ref]$g)
        Assert-WaechterWahr ($null -ne $d) ('erneut geoeffnet: ' + $g)
        $stroeme.Add($d.Strom)
        $zweit = [System.IO.Path]::Combine($ordner, 'zweit.bin')
        $aus = New-SchutzTestVerweis -Link $zweit -Ziel $datei -Art 'H'
        Assert-WaechterWahr ([System.IO.File]::Exists($zweit)) ('Vorbedingung: harter Link bei offenem Strom angelegt: ' + $aus)
        Assert-WaechterGleich 1 ([int]$d.Links) 'Links aus Open: Stand beim Oeffnen (veraltet)'
        Assert-WaechterWahr (Remove-WaechterDateiUeberHandle -Strom $d.Strom -Grund ([ref]$g) -LinksDanach ([ref]$n)) ('mit zweitem Namen geloescht: ' + $g)
        Assert-WaechterGleich 1 $n 'der neue Name zaehlt: 1 verbleibender Link'
        Assert-WaechterWahr (Wait-SchutzEintragWeg -Pfad $datei) 'der geoeffnete Name ist weg'
        Assert-WaechterGleichExakt $soll (Get-SchutzBytesHash -Bytes ([System.IO.File]::ReadAllBytes($zweit))) 'Inhalt unter dem anderen Namen weiter erreichbar (byte-gleich)'

        [System.IO.File]::WriteAllBytes($datei, $inhalt)
        $d = Open-WaechterDateiAlleinig -Pfad $datei -Grund ([ref]$g)
        Assert-WaechterWahr ($null -ne $d) ('fuer die Grundlage geoeffnet: ' + $g)
        $stroeme.Add($d.Strom)
        $m = Set-WaechterNativLoeschmarke -Strom $d.Strom
        Assert-WaechterWahr ([bool]$m.Ok) ('Loeschmarke gesetzt: ' + $m.Fehler)
        $dritt = [System.IO.Path]::Combine($ordner, 'dritt.bin')
        $aus = New-SchutzTestVerweis -Link $dritt -Ziel $datei -Art 'H'
        Assert-WaechterFalsch ([System.IO.File]::Exists($dritt)) ('nach der Marke kein neuer Link: ' + $aus)
        $l = Get-WaechterNativDateiLinks -Strom $d.Strom
        Assert-WaechterWahr ([bool]$l.Ok -and $null -eq $l.Fehler) ('Links nach der Marke gelesen: ' + $l.Fehler)
        Assert-WaechterGleich 0 ([int]$l.Links) 'der markierte Name zaehlt nicht mehr'
        $d.Strom.Dispose()
        Assert-WaechterWahr (Wait-SchutzEintragWeg -Pfad $datei) 'Grundlage: nach dem Schliessen weg'

        [System.IO.File]::WriteAllBytes($datei, $inhalt)
        [System.IO.File]::SetAttributes($datei, [System.IO.FileAttributes]::ReadOnly)
        $d = Open-WaechterDateiAlleinig -Pfad $datei -Grund ([ref]$g)
        Assert-WaechterWahr ($null -ne $d) ('schreibgeschuetzt geoeffnet: ' + $g)
        $stroeme.Add($d.Strom)
        $n = 7
        Assert-WaechterFalsch (Remove-WaechterDateiUeberHandle -Strom $d.Strom -Grund ([ref]$g) -LinksDanach ([ref]$n)) 'schreibgeschuetzt: nicht geloescht'
        Assert-WaechterWahr (([string]$g).Contains('(Windows-Fehler 5)')) ('Grund wie ohne -LinksDanach: ' + $g)
        Assert-WaechterGleich -1 $n 'Marke nicht gesetzt: -1'
        Assert-WaechterWahr $d.Strom.CanRead 'Strom bleibt offen'
        $d.Strom.Dispose()
        Assert-WaechterGleichExakt $soll (Get-SchutzBytesHash -Bytes ([System.IO.File]::ReadAllBytes($datei))) 'Datei byte-gleich'
        [System.IO.File]::SetAttributes($datei, [System.IO.FileAttributes]::Normal)

        $n = 7
        Assert-WaechterFalsch (Remove-WaechterDateiUeberHandle -Strom $null -Grund ([ref]$g) -LinksDanach ([ref]$n)) 'ohne Strom: $false'
        Assert-WaechterGleich -1 $n 'ohne Strom: -1'
        $n = 7
        Assert-WaechterFalsch (Remove-WaechterDateiUeberHandle -Strom $d.Strom -LinksDanach ([ref]$n)) 'geschlossener Strom: $false'
        Assert-WaechterGleich -1 $n 'geschlossener Strom: -1'

        foreach ($art in @('Fehler', 'Ausnahme')) {
            if ([string]::Equals($art, 'Fehler', [System.StringComparison]::Ordinal)) {
                function Get-WaechterNativDateiLinks { param([Parameter(Mandatory = $true)][System.IO.FileStream]$Strom) return [pscustomobject]@{ Ok = $false; Links = [uint32]0; Fehler = 'Test'; FehlerCode = 5 } }
            } else {
                function Get-WaechterNativDateiLinks { param([Parameter(Mandatory = $true)][System.IO.FileStream]$Strom) throw 'Test: Lesefehler nach der Marke' }
            }
            [System.IO.File]::WriteAllBytes($datei, $inhalt)
            $d = Open-WaechterDateiAlleinig -Pfad $datei -Grund ([ref]$g)
            Assert-WaechterWahr ($null -ne $d) ($art + ': geoeffnet: ' + $g)
            $stroeme.Add($d.Strom)
            $n = 7
            Assert-WaechterWahr (Remove-WaechterDateiUeberHandle -Strom $d.Strom -Grund ([ref]$g) -LinksDanach ([ref]$n)) ($art + ': geloescht')
            Assert-WaechterWahr ($null -eq $g) ($art + ': kein Grund')
            Assert-WaechterGleich -1 $n ($art + ': -1 (unbekannt)')
            Assert-WaechterFalsch $d.Strom.CanRead ($art + ': Strom geschlossen')
            Assert-WaechterWahr (Wait-SchutzEintragWeg -Pfad $datei) ($art + ': Datei weg')
        }
        Assert-WaechterWahr ($null -eq (Get-WaechterNativFehler)) ('Systemfunktionen weiter verfuegbar: ' + (Get-WaechterNativFehler))
    } finally {
        foreach ($s in $stroeme) { try { $s.Dispose() } catch { } }
        try { if ([System.IO.File]::Exists($datei)) { [System.IO.File]::SetAttributes($datei, [System.IO.FileAttributes]::Normal) } } catch { }
        Remove-WaechterTestOrdner $ordner
    }
}

function Set-SchutzOffline {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.Generic.List[string]]$Liste)
    if (-not $Pfad.StartsWith([System.IO.Path]::Combine($script:TestOrdner, 'fixtures') + '\', [System.StringComparison]::OrdinalIgnoreCase)) { throw ('OFFLINE nur unter tests\fixtures: ' + $Pfad) }
    $x = '\\?\' + $Pfad
    [System.IO.File]::SetAttributes($x, ([System.IO.File]::GetAttributes($x) -bor [System.IO.FileAttributes]::Offline))
    $Liste.Add($x)
}

function Reset-SchutzOffline {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][System.Collections.Generic.List[string]]$Liste)
    foreach ($x in $Liste) { try { [System.IO.File]::SetAttributes($x, ([System.IO.File]::GetAttributes($x) -band (-bnot [System.IO.FileAttributes]::Offline))) } catch { } }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'OFFLINE allein ist kein "nur online": Datei wird gelesen und geloescht, Ordner durchsucht, Junction nicht verfolgt; nur RECALL-Bits gelten' -Skript {
    $ErrorActionPreference = 'Continue'
    $o = [System.StringComparison]::Ordinal
    Assert-WaechterGleich 0x440000 ([int]$script:WaechterNurOnlineMaske) 'Maske: nur die RECALL-Bits'
    Assert-WaechterWahr (Import-WaechterNativ) ('Systemfunktionen geladen: ' + (Get-WaechterNativFehler))
    foreach ($fall in @(@(0x1000, $false), @(0x1020, $false), @(0x1410, $false), @(0x80000, $false), @(0x100000, $false), @(0, $false),
            @(0x40000, $true), @(0x400000, $true), @(0x400420, $true), @(0x441000, $true))) {
        $a = [int]$fall[0]
        $name = '0x' + $a.ToString('X')
        Assert-WaechterGleich ([bool]$fall[1]) (Test-WaechterNurOnline $a) ('Test-WaechterNurOnline ' + $name)
        $nativ = Get-WaechterNativDateiArtFehler -Attribute ([uint32]($a -band (-bnot 0x410)))
        Assert-WaechterGleich ([bool]$fall[1]) ($null -ne $nativ) ('Nativ wie Common: ' + $name)
        $me = New-WaechterMehrdeutigEintrag -Pfad 'C:\WaechterTest\gibt-es-nicht\x.' -Name 'x.' -IstOrdner $false -Attribute $a
        Assert-WaechterGleich ([bool]$fall[1]) $me.NurOnline ('Mehrdeutig-Eintrag NurOnline: ' + $name)
    }
    $ordner = New-WaechterTestOrdner 'attrib'
    $offline = [System.Collections.Generic.List[string]]::new()
    $stroeme = [System.Collections.Generic.List[System.IDisposable]]::new()
    try {
        $wurzel = [System.IO.Path]::Combine($ordner, 'w')
        $ziel = [System.IO.Path]::Combine($ordner, 'ziel')
        foreach ($p in @($wurzel, $ziel, [System.IO.Path]::Combine($wurzel, 'off'))) { [void][System.IO.Directory]::CreateDirectory($p) }
        $datei = [System.IO.Path]::Combine($wurzel, 'x.pth'); [System.IO.File]::WriteAllText($datei, 'import os')
        [System.IO.File]::WriteAllText([System.IO.Path]::Combine($wurzel, 'off\innen.pth'), 'import sys')
        [System.IO.File]::WriteAllText([System.IO.Path]::Combine($ziel, 'j.pth'), 'import json')
        $j = [System.IO.Path]::Combine($wurzel, 'jOff')
        $aus = New-SchutzTestVerweis -Link $j -Ziel $ziel -Art 'J'
        if (-not [System.IO.Directory]::Exists($j)) { Skip-WaechterTest ('Junction konnte nicht angelegt werden: ' + $aus) }
        foreach ($p in @($datei, [System.IO.Path]::Combine($wurzel, 'off'), $j)) {
            Set-SchutzOffline -Pfad $p -Liste $offline
            Assert-WaechterWahr (([int][System.IO.File]::GetAttributes('\\?\' + $p) -band 0x1000) -ne 0) ('Vorbedingung OFFLINE: ' + $p)
        }
        Clear-WaechterNetzwerkCache
        $erg = Get-WaechterDateien -Wurzeln @($wurzel) -Erweiterungen @('.pth')
        $namen = [System.Collections.Generic.List[string]]::new()
        foreach ($f in $erg.Dateien) { $namen.Add($f.FullName.Substring($wurzel.Length + 1)) }
        $namen.Sort([System.StringComparer]::Ordinal)
        Assert-WaechterGleichExakt 'off\innen.pth|x.pth' ($namen.ToArray() -join '|') 'Datei und Ordner mit OFFLINE geliefert bzw. durchsucht, das Ziel der Junction nicht'
        Assert-WaechterGleich 0 $erg.NurOnline 'nichts als nur online gezaehlt'
        Assert-WaechterGleich 0 $erg.NichtDurchsucht.Count 'nichts in NichtDurchsucht'
        Assert-WaechterGleich 1 $erg.Links.Count 'Junction mit OFFLINE in Links'
        Assert-WaechterGleichExakt $j ([string]$erg.Links[0].Pfad) 'Links: die Junction'
        Assert-WaechterGleichExakt 'Junction' ([string]$erg.Links[0].Typ) 'Links: Typ Junction'
        $pr = Get-WaechterNetzwerkPruefung -Pfad $datei
        Assert-WaechterWahr ($pr.Ok -and -not $pr.NurOnline) 'Netzwerkpruefung der Datei: lokal, nicht nur online'
        $t = Read-WaechterTextDatei -Pfad $datei
        Assert-WaechterWahr ((-not $t.NichtGeprueft) -and [string]::Equals([string]$t.Text, 'import os', $o)) ('Read-WaechterTextDatei liest die Datei mit OFFLINE: ' + $t.Grund)
        $g = $null
        $d = Open-WaechterDateiAlleinig -Pfad $datei -Grund ([ref]$g)
        Assert-WaechterWahr ($null -ne $d) ('Datei mit OFFLINE exklusiv geoeffnet: ' + $g)
        if ($null -ne $d) {
            $stroeme.Add($d.Strom)
            Assert-WaechterWahr (Remove-WaechterDateiUeberHandle -Strom $d.Strom -Grund ([ref]$g)) ('ueber das Handle geloescht: ' + $g)
            Assert-WaechterWahr (Wait-SchutzEintragWeg -Pfad $datei) 'Datei mit OFFLINE geloescht'
        }
    } finally {
        foreach ($x in $stroeme) { try { $x.Dispose() } catch { } }
        Reset-SchutzOffline -Liste $offline
        Clear-WaechterNetzwerkCache
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'Wurzeln: OFFLINE hebelt die Link-Pruefung nicht aus; eine echte Nur-online-Wurzel (RECALL-Bit) wird nicht durchsucht und sichtbar gemeldet' -Skript {
    $ErrorActionPreference = 'Continue'
    $o = [System.StringComparison]::Ordinal
    $ordner = New-WaechterTestOrdner 'wurzel'
    $offline = [System.Collections.Generic.List[string]]::new()
    $meldungen = [System.Collections.Generic.List[string]]::new()
    try {
        $ziel = [System.IO.Path]::Combine($ordner, 'ziel')
        [void][System.IO.Directory]::CreateDirectory($ziel)
        [System.IO.File]::WriteAllText([System.IO.Path]::Combine($ziel, 'r.pth'), 'import os')
        $jr = [System.IO.Path]::Combine($ordner, 'jroot')
        $aus = New-SchutzTestVerweis -Link $jr -Ziel $ziel -Art 'J'
        if (-not [System.IO.Directory]::Exists($jr)) { Skip-WaechterTest ('Junction konnte nicht angelegt werden: ' + $aus) }
        Set-SchutzOffline -Pfad $jr -Liste $offline
        $gelesen = [System.Collections.Generic.List[string]]::new()
        $origLink = ${function:Get-WaechterLinkDaten}
        $netzStub = $null
        function Get-WaechterLinkDaten { param([Parameter(Mandatory = $true)][string]$Pfad)
            $gelesen.Add($Pfad)
            if ($null -ne $netzStub -and [string]::Equals($Pfad.TrimEnd('\'), $netzStub, [System.StringComparison]::OrdinalIgnoreCase)) {
                return [pscustomobject]@{ Pfad = $Pfad; IstLink = $true; Typ = 'SymbolicLink'; Ziel = 'UNC\server.example.invalid\freigabe'; Fehler = $null; Tag = $null; TagName = $null }
            }
            return (& $origLink -Pfad $Pfad)
        }
        function Write-WaechterStatus { param([Parameter(Position = 0)][AllowEmptyString()][string]$Text, [Parameter(Position = 1)][string]$Typ = 'Info', $Prozent, [switch]$Erzwingen)
            if (-not [string]::Equals($Typ, 'Fortschritt', [System.StringComparison]::Ordinal)) { $meldungen.Add($Typ + ': ' + $Text) }
        }
        Clear-WaechterNetzwerkCache
        $pr = Get-WaechterNetzwerkPruefung -Pfad $jr
        Assert-WaechterWahr ($pr.Ok -and -not $pr.NurOnline) ('Junction-Wurzel mit OFFLINE: lokal geprueft, nicht nur online: ' + $pr.Grund)
        Assert-WaechterWahr (Test-SchutzTextIn $jr @($gelesen)) 'Link-Daten der Wurzel gelesen'
        $erg = Get-WaechterDateien -Wurzeln @($jr) -Erweiterungen @('.pth')
        Assert-WaechterGleich 1 $erg.Dateien.Count 'lokales Ziel durchsucht wie ohne OFFLINE'
        Assert-WaechterGleich 0 $erg.UebersprungeneWurzeln.Count 'nicht uebersprungen'
        $kette = [System.IO.Path]::Combine($ordner, 'kette')
        [void][System.IO.Directory]::CreateDirectory($kette)
        $naechstes = $ziel
        for ($i = 10; $i -ge 1; $i--) {
            $l = [System.IO.Path]::Combine($kette, ('k' + $i.ToString('00')))
            $aus = New-SchutzTestVerweis -Link $l -Ziel $naechstes -Art 'J'
            if (-not [System.IO.Directory]::Exists($l)) { Skip-WaechterTest ('Junction konnte nicht angelegt werden: ' + $aus) }
            $naechstes = $l
        }
        $k1 = [System.IO.Path]::Combine($kette, 'k01')
        Set-SchutzOffline -Pfad $k1 -Liste $offline
        Clear-WaechterNetzwerkCache
        $pr = Get-WaechterNetzwerkPruefung -Pfad $k1
        Assert-WaechterWahr ((-not $pr.Ok) -and [string]::Equals([string]$pr.Art, 'Tiefe', $o)) ('Kette mit OFFLINE am ersten Glied: Art Tiefe, nicht ' + $pr.Art)
        $erg = Get-WaechterDateien -Wurzeln @($k1) -Erweiterungen @('.pth')
        Assert-WaechterGleich 0 $erg.Dateien.Count 'Kette: nichts durchsucht'
        Assert-WaechterGleich 1 $erg.UebersprungeneWurzeln.Count 'Kette: Wurzel uebersprungen'
        $netzStub = $jr
        Clear-WaechterNetzwerkCache
        $pr = Get-WaechterNetzwerkPruefung -Pfad $jr
        Assert-WaechterWahr ((-not $pr.Ok) -and $pr.IstNetzwerk) 'Wurzel-Link ins Netz mit OFFLINE erkannt'
        $erg = Get-WaechterDateien -Wurzeln @($jr) -Erweiterungen @('.pth')
        Assert-WaechterGleich 0 $erg.Dateien.Count 'Link ins Netz: nichts durchsucht'
        Assert-WaechterWahr ($erg.UebersprungeneWurzeln.Count -eq 1 -and [bool]$erg.UebersprungeneWurzeln[0].IstNetzwerk) 'Link ins Netz: als Netzwerk uebersprungen'
        $netzStub = $null
        $online = [System.IO.Path]::Combine($ordner, 'online')
        [void][System.IO.Directory]::CreateDirectory($online)
        [System.IO.File]::WriteAllText([System.IO.Path]::Combine($online, 'o.pth'), 'import os')
        $origAttr = ${function:Get-WaechterPfadAttribute}
        function Get-WaechterPfadAttribute { param([Parameter(Mandatory = $true)][string]$Pfad)
            $a = & $origAttr -Pfad $Pfad
            if ($null -ne $a -and [string]::Equals($Pfad.TrimEnd('\'), $online, [System.StringComparison]::OrdinalIgnoreCase)) { return [System.Enum]::ToObject([System.IO.FileAttributes], ([int]$a -bor 0x400000)) }
            return $a
        }
        Clear-WaechterNetzwerkCache
        $pr = Get-WaechterNetzwerkPruefung -Pfad ([System.IO.Path]::Combine($online, 'o.pth'))
        Assert-WaechterWahr ($pr.Ok -and -not $pr.NurOnline) 'Datei darunter: ihr eigenes Attribut zaehlt'
        $pr = Get-WaechterNetzwerkPruefung -Pfad $online
        Assert-WaechterWahr ($pr.Ok -and $pr.NurOnline) 'Wurzel laut Pruefung nur online (auch nach gemerktem Ordner)'
        $meldungen.Clear()
        $erg = Get-WaechterDateien -Wurzeln @($online) -Erweiterungen @('.pth')
        Assert-WaechterGleich 0 $erg.Dateien.Count 'Nur-online-Wurzel nicht durchsucht'
        Assert-WaechterGleich 1 $erg.UebersprungeneWurzeln.Count 'Nur-online-Wurzel gemeldet'
        $u = $erg.UebersprungeneWurzeln[0]
        Assert-WaechterWahr ((-not [bool]$u.Ok) -and [bool]$u.NurOnline -and -not [bool]$u.IstNetzwerk -and [bool]$u.Pruefbar) 'Eintrag: Ok $false, NurOnline, kein Netz, pruefbar'
        Assert-WaechterGleichExakt 'NurOnline' ([string]$u.Art) 'Eintrag: Art'
        Assert-WaechterGleichExakt $script:WaechterNichtDurchsuchtNurOnlineText ([string]$u.Grund) 'Eintrag: Grund'
        Assert-WaechterGleichExakt $online ([string]$u.Pfad) 'Eintrag: Pfad'
        Assert-WaechterGleichExakt $script:WaechterNichtDurchsuchtNurOnlineText (Get-WaechterSperrGrund $u) 'Sperrgrund wie Grund'
        Assert-WaechterGleich 1 @($meldungen | Where-Object { $_.StartsWith('Warnung: ' + $script:WaechterNichtDurchsuchtNurOnlineText, $o) -and $_.EndsWith($online, $o) }).Count ('sichtbar als Warnung: ' + ($meldungen.ToArray() -join ' / '))
    } finally {
        Reset-SchutzOffline -Liste $offline
        Clear-WaechterNetzwerkCache
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Schutz' -Name 'ConvertTo-WaechterPsRegPfad: endet der Unterpfad auf ASCII-Leerraum, steht ein \ dahinter; Rundlauf ueber Split-WaechterRegPfad exakt' -Skript {
    $leer = [char[]]@([char]9, [char]10, [char]11, [char]12, [char]13, [char]32)
    $namen = [System.Collections.Generic.List[string]]::new()
    foreach ($n in @('Run', 'Run ', 'Run  ', ' ', 'a b', ('Run' + [char]0xA0), ('Run' + [char]0x85), ('Run' + [char]0x3000))) { $namen.Add($n) }
    foreach ($c in $leer) { $namen.Add('Run' + $c) }
    $faelle = 0
    foreach ($h in @(@('HKEY_CURRENT_USER', 'HKCU'), @('HKEY_LOCAL_MACHINE', 'HKLM'), @('HKEY_USERS', 'HKU'), @('HKEY_CLASSES_ROOT', 'HKCR'))) {
        foreach ($n in $namen) {
            $unter = 'Software\X\' + $n
            $soll = $h[1] + ':\' + $unter
            if ($n.TrimEnd($leer).Length -ne $n.Length) { $soll += '\' }
            foreach ($ein in @(($h[0] + '\' + $unter), ($h[1] + ':\' + $unter), ('Registry::' + $h[0] + '\' + $unter), ($h[1] + '\' + $unter + '\'))) {
                $faelle++
                $anzeige = ConvertTo-WaechterAnzeigeText $ein
                $ps = ConvertTo-WaechterPsRegPfad $ein
                Assert-WaechterGleichExakt $soll $ps ('PS-Form: ' + $anzeige)
                $t = Split-WaechterRegPfad $ps
                Assert-WaechterWahr ($null -ne $t -and [bool]$t.Exakt -and -not [bool]$t.Gekuerzt -and -not [bool]$t.Relativ) ('Rundlauf exakt: ' + $anzeige)
                Assert-WaechterGleichExakt $h[1] ([string]$t.Hive) ('Rundlauf Hive: ' + $anzeige)
                Assert-WaechterGleichExakt $unter ([string]$t.Unterpfad) ('Rundlauf Unterpfad: ' + $anzeige)
                Assert-WaechterGleichExakt $ps (ConvertTo-WaechterPsRegPfad $ps) ('zweimal angewandt gleich: ' + $anzeige)
            }
        }
    }
    Assert-WaechterGleich (4 * $namen.Count * 4) $faelle 'alle Faelle geprueft'
    Assert-WaechterFalsch ([bool](Split-WaechterRegPfad 'HKCU:\Software\X\Run ').Exakt) 'Vorbedingung: Leerraum am Textende ist mehrdeutig'
    Assert-WaechterGleichExakt 'HKCU:\' (ConvertTo-WaechterPsRegPfad 'HKEY_CURRENT_USER') 'Wurzel allein unveraendert'
    Assert-WaechterGleichExakt 'HKCU:\\Software' (ConvertTo-WaechterPsRegPfad 'HKCU:\\Software') 'fuehrender Trenner unveraendert'
    Assert-WaechterWahr ($null -eq (ConvertTo-WaechterPsRegPfad $null) -and $null -eq (ConvertTo-WaechterPsRegPfad '')) 'kein Pfad: $null'
}
