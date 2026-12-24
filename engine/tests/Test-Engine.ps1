function New-EngineTestDoubles {
    param([Parameter(Mandatory = $true)][string]$Ordner, [switch]$OhneWurzelFunktion, [switch]$OhneBibliotheken,
          [string]$NetzLaufwerk, [string]$WurzelHinweis, [string]$StandardProjektPfad, [string[]]$KontextHinweise)
    if (-not (Test-WaechterTestTextIn 'Bibliotheken' ([string[]]$script:WaechterModulDateien))) {
        throw 'lib\Common.ps1: Bibliotheken fehlt in $script:WaechterModulDateien.'
    }
    $kopie = New-WaechterEngineKopie -Ordner $Ordner -ModulPlatzhalter
    $marker = Join-Path $Ordner 'aufrufe.txt'
    $m = $marker.Replace("'", "''")
    $bib = Join-Path $Ordner 'bibliothekswurzel'
    [void][System.IO.Directory]::CreateDirectory($bib)
    $b = $bib.Replace("'", "''")
    $standard = '[string[]]@()'
    if (-not [string]::IsNullOrEmpty($StandardProjektPfad)) { $standard = '[string[]]@(''' + $StandardProjektPfad.Replace("'", "''") + ''')' }
    $spion = "`r`n# Testkopie: Spion fuer die Standard-Projektordner (Test-Engine)`r`n" +
        'function Get-WaechterStandardProjektPfade { [System.IO.File]::AppendAllText(''' + $m + ''', ''STANDARD-PROJEKTORDNER-GELESEN ''); return ' + $standard + ' }' + "`r`n"
    if (-not [string]::IsNullOrEmpty($NetzLaufwerk)) {
        $nl = $NetzLaufwerk.Substring(0, 1)
        if ($nl -cnotmatch '^[A-Za-z]\z') { throw 'New-EngineTestDoubles: -NetzLaufwerk muss ein Laufwerksbuchstabe sein.' }
        $spion += (@(
            ('# Testkopie: Laufwerk ' + $nl + ': gilt als Netzlaufwerk; Pfadzugriffe werden protokolliert (Test-Engine)')
            ('function Test-WaechterNetzLaufwerk { param([Parameter(Mandatory = $true)][string]$Buchstabe) return [string]::Equals($Buchstabe.Substring(0, 1), ''' + $nl + ''', [System.StringComparison]::OrdinalIgnoreCase) }')
            'function Test-WaechterTestKopieLokal {'
            '    param([AllowNull()][string]$Pfad)'
            '    if ([string]::IsNullOrEmpty($Pfad)) { return $false }'
            '    $lw = [regex]::Match($Pfad, ''^(?:\\\\\?\\)?([A-Za-z]):\\'')'
            ('    return ($lw.Success -and -not [string]::Equals($lw.Groups[1].Value, ''' + $nl + ''', [System.StringComparison]::OrdinalIgnoreCase))')
            '}'
            ('function Test-WaechterOrdnerVorhanden { param([AllowNull()][string]$Pfad) [System.IO.File]::AppendAllText(''' + $m + ''', (''ORDNER:'' + $Pfad + '' '')); if (-not (Test-WaechterTestKopieLokal $Pfad)) { return $false }; try { return [System.IO.Directory]::Exists($Pfad) } catch { return $false } }')
            ('function Test-WaechterDateiVorhanden { param([AllowNull()][string]$Pfad) [System.IO.File]::AppendAllText(''' + $m + ''', (''DATEI:'' + $Pfad + '' '')); if (-not (Test-WaechterTestKopieLokal $Pfad)) { return $false }; try { return [System.IO.File]::Exists($Pfad) } catch { return $false } }')
            '$script:TestKopieOrigAttribut = ${function:Get-WaechterPfadAttribute}'
            '$script:TestKopieOrigLink = ${function:Get-WaechterLinkDaten}'
            ('function Get-WaechterPfadAttribute { param([Parameter(Mandatory = $true)][string]$Pfad) if (-not (Test-WaechterTestKopieLokal $Pfad)) { [System.IO.File]::AppendAllText(''' + $m + ''', (''NETZZUGRIFF:'' + $Pfad + '' '')); throw (''Test-Stub: kein Zugriff auf '' + $Pfad) }; return (& $script:TestKopieOrigAttribut -Pfad $Pfad) }')
            ('function Get-WaechterLinkDaten { param([Parameter(Mandatory = $true)][string]$Pfad) if (-not (Test-WaechterTestKopieLokal $Pfad)) { [System.IO.File]::AppendAllText(''' + $m + ''', (''NETZZUGRIFF:'' + $Pfad + '' '')); throw (''Test-Stub: kein Zugriff auf '' + $Pfad) }; return (& $script:TestKopieOrigLink -Pfad $Pfad) }')
            ''
        ) -join "`r`n")
    }
    if ($null -ne $KontextHinweise) {
        $texte = [System.Collections.Generic.List[string]]::new()
        foreach ($h in $KontextHinweise) { $texte.Add('''' + ([string]$h).Replace("'", "''") + '''') }
        $spion += (@(
            '# Testkopie: Kontext.Hinweise fest vorgegeben (Test-Engine, Hinweise aus New-WaechterKontext)'
            '$script:TestKopieOrigKontext = ${function:New-WaechterKontext}'
            ('$script:TestKopieKontextHinweise = [string[]]@(' + ($texte.ToArray() -join ', ') + ')')
            '${function:New-WaechterKontext} = [scriptblock]::Create($script:TestKopieOrigKontext.Ast.Body.ParamBlock.Extent.Text + "`r`n" + ''$k = & $script:TestKopieOrigKontext @PSBoundParameters; Add-Member -InputObject $k -NotePropertyName Hinweise -NotePropertyValue $script:TestKopieKontextHinweise -Force; return $k'')'
            ''
        ) -join "`r`n")
    }
    [System.IO.File]::AppendAllText((Join-Path $kopie 'lib\Schutz.ps1'), $spion, [System.Text.UTF8Encoding]::new($false))
    $mod = Join-Path $kopie 'modules'
    foreach ($name in @('Persistenz', 'System', 'Projekte')) {
        Write-WaechterTestDatei -Pfad (Join-Path $mod ($name + '.ps1')) -Inhalt ('function Invoke-Waechter' + $name + ' { param($Kontext) [System.IO.File]::AppendAllText(''' + $m + ''', (''' + $name.ToUpperInvariant() + ':'' + ($Kontext.ProjektPfade -join '';'') + '' '')) }')
    }
    $zeilen = [System.Collections.Generic.List[string]]::new()
    $zeilen.Add('# Test-Double fuer modules\Bibliotheken.ps1 (Test-Engine)')
    if (-not $OhneWurzelFunktion) {
        $hinweise = '[string[]]@()'
        if (-not [string]::IsNullOrEmpty($WurzelHinweis)) { $hinweise = '[string[]]@(''' + $WurzelHinweis.Replace("'", "''") + ''')' }
        $zeilen.Add('function Get-WaechterKomplettScanWurzeln {')
        $zeilen.Add('    param([string[]]$ProjektPfade)')
        $zeilen.Add('    $projekt = [string[]]@(); if ($null -ne $ProjektPfade) { $projekt = [string[]]$ProjektPfade }')
        $zeilen.Add('    [System.IO.File]::AppendAllText(''' + $m + ''', (''WURZELN:'' + ($projekt -join '';'') + '' ''))')
        $zeilen.Add('    return [pscustomobject]@{ Projektwurzeln = $projekt; Bibliothekswurzeln = [string[]]@(''' + $b + '''); Alle = [string[]]($projekt + @(''' + $b + ''')); Hinweise = ' + $hinweise + ' }')
        $zeilen.Add('}')
    }
    if (-not $OhneBibliotheken) {
        $zeilen.Add('function Invoke-WaechterBibliotheken { param($Kontext) [System.IO.File]::AppendAllText(''' + $m + ''', (''BIBLIOTHEKEN:'' + ($Kontext.BibliotheksWurzeln -join '';'') + ''|DEFENDER:'' + [string]$Kontext.MitDefender + ''|MODUS:'' + $Kontext.Modus + '' '')) }')
    }
    Write-WaechterTestDatei -Pfad (Join-Path $mod 'Bibliotheken.ps1') -Inhalt ($zeilen.ToArray() -join "`r`n")
    return @{ Skript = (Join-Path $kopie 'Waechter.ps1'); Marker = $marker; BibWurzel = $bib }
}

function Get-EngineTestDateiHash {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try { $b = $sha.ComputeHash([System.IO.File]::ReadAllBytes($Pfad)) } finally { $sha.Dispose() }
    return ([System.BitConverter]::ToString($b).Replace('-', '').ToLowerInvariant())
}

function Get-EngineTestRegBild {
    param([Parameter(Mandatory = $true)][string]$Unterpfad)
    $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($Unterpfad, $false)
    if ($null -eq $k) { return $null }
    try {
        $namen = [string[]]$k.GetValueNames()
        [System.Array]::Sort($namen, [System.StringComparer]::Ordinal)
        $teile = [System.Collections.Generic.List[string]]::new()
        foreach ($n in $namen) {
            $w = $k.GetValue($n, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            $d = $null
            if ($w -is [byte[]]) { $d = 'B:' + [Convert]::ToBase64String($w) }
            elseif ($w -is [string[]]) { $d = 'M:' + [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes(($w -join [string][char]0))) }
            elseif ($w -is [string]) { $d = 'S:' + [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($w)) }
            else { $d = 'Z:' + [System.Convert]::ToString($w, [System.Globalization.CultureInfo]::InvariantCulture) }
            $teile.Add($n + '|' + [string]$k.GetValueKind($n) + '|' + $d)
        }
        return ($teile.ToArray() -join "`n")
    } finally { $k.Close() }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Scan JsonStream: start/modul/ende, nur gueltige Ereigniszeilen, Exitcode 0' -Skript {
    $daten = New-WaechterTestOrdner 'daten-scan'
    try {
        $lauf = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-Schnell', '-ProjektPfade', $daten)
        Assert-WaechterGleich 0 $lauf.ExitCode ('Exitcode, stderr: ' + $lauf.Stderr)
        Assert-WaechterEreignisseGueltig $lauf 'Scan'
        $e = @($lauf.Ereignisse)
        Assert-WaechterGleichExakt 'Persistenz|System|Projekte' (@($e[0].module) -join '|') 'start.module'
        foreach ($m in @('Persistenz', 'System', 'Projekte')) {
            $mods = @(Get-WaechterTestEreignisse $lauf 'modul' -Name $m)
            Assert-WaechterGleich 2 $mods.Count ('zwei modul-Ereignisse fuer ' + $m)
            Assert-WaechterGleichExakt 'laeuft' $mods[0].status 'erst laeuft'
            Assert-WaechterWahr (Test-WaechterTestTextIn $mods[1].status @('fertig', 'fehler')) 'dann fertig/fehler'
            Assert-WaechterWahr ($mods[1].dauerMs -ge 0) 'dauerMs'
        }
        $ende = $e[$e.Count - 1]
        Assert-WaechterWahr ([System.IO.File]::Exists($ende.berichtJson)) 'Bericht-JSON existiert'
        Assert-WaechterWahr (([string]$ende.berichtJson).StartsWith($daten + '\', [System.StringComparison]::OrdinalIgnoreCase)) 'Bericht im Datenordner'
        $fundEreignisse = @(Get-WaechterTestEreignisse $lauf 'fund')
        Assert-WaechterGleich $ende.anzahlFunde $fundEreignisse.Count 'jeder Fund live gemeldet'
        foreach ($s in @('Kritisch', 'Hoch', 'Mittel', 'Niedrig', 'Info')) { Assert-WaechterWahr ($null -ne $ende.zaehlung.PSObject.Properties[$s]) ('zaehlung.' + $s) }
        foreach ($fe in $fundEreignisse) { Assert-WaechterWahr (Test-WaechterFundIdFormat ([string]$fe.fund.Id)) ('Id-Zeichensatz: ' + $fe.fund.Id) }
        $bericht = Import-WaechterBerichtJson -Pfad $ende.berichtJson
        Assert-WaechterGleich $ende.anzahlFunde @($bericht.Funde).Count 'Bericht = Live-Funde'
    } finally { Remove-WaechterTestOrdner $daten }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Status JsonStream: status-Ereignis mit allen Feldern' -Skript {
    $daten = New-WaechterTestOrdner 'daten-status'
    try {
        $lauf = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Status')
        Assert-WaechterGleich 0 $lauf.ExitCode ('Exitcode, stderr: ' + $lauf.Stderr)
        Assert-WaechterEreignisseGueltig $lauf 'Status'
        $st = @(Get-WaechterTestEreignisse $lauf 'status')
        Assert-WaechterGleich 1 $st.Count 'genau ein status-Ereignis'
        foreach ($feld in @('istAdmin', 'defender', 'letzterScan', 'letzterScanFunde', 'quarantaeneAnzahl', 'engineVersion', 'letzterKomplettScan', 'letzterKomplettScanFunde')) {
            Assert-WaechterWahr ($null -ne $st[0].PSObject.Properties[$feld]) ('status.' + $feld)
        }
        foreach ($feld in @('echtzeit', 'verhalten', 'manipulationsschutz', 'cloud', 'pua', 'probenUebermittlung', 'signaturVersion', 'signaturAlterTage', 'letzterSchnellscan', 'letzterVollscan', 'aktiveBedrohungen')) {
            Assert-WaechterWahr ($null -ne $st[0].defender.PSObject.Properties[$feld]) ('status.defender.' + $feld)
        }
        Assert-WaechterWahr ($null -eq $st[0].letzterScan -and $null -eq $st[0].letzterKomplettScan) 'ohne Berichte: null'
        Assert-WaechterWahr ($null -eq $st[0].letzterScanFunde -and $null -eq $st[0].letzterKomplettScanFunde) 'ohne Berichte: Funde null'
        Assert-WaechterGleich 0 @(@($lauf.Ereignisse)[0].module).Count 'start.module leer'
    } finally { Remove-WaechterTestOrdner $daten }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Status: letzter Scan (sonst ProjektScan), KomplettScan getrennt' -Skript {
    $ordner = New-WaechterTestOrdner 'status-berichte'
    try {
        $daten = Join-Path $ordner 'daten'
        $jetzt = Get-Date
        $neuerBericht = {
            param([string]$Modus, [int]$MinutenZurueck, [string]$Schwere, [string]$Name)
            $k = New-WaechterKontext -Modus $Modus -DatenOrdner $daten -KeineFragen -ProjektPfade @($ordner)
            $k.Startzeit = $jetzt.AddMinutes(-1 * $MinutenZurueck)
            $f = New-WaechterFund -Modul Projekte -Kategorie 'Test' -Schwere $Schwere -Titel 'Testfund' -Beschreibung 'B' -Ort (Join-Path $ordner ($Name + '.txt')) -Wert 'Write-Output test'
            $null = Export-WaechterBerichtJson -Funde @($f) -Kontext $k -DauerMs 1
            return (Get-WaechterZeitText $k.Startzeit)
        }
        $zeitProjekt = & $neuerBericht 'ProjektScan' 30 'Hoch' 'projekt'
        $zeitKomplett = & $neuerBericht 'KomplettScan' 5 'Niedrig' 'komplett'
        Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis)
        $st = @(Get-WaechterTestEreignisse (Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Status')) 'status')[0]
        Assert-WaechterGleichExakt $zeitProjekt $st.letzterScan 'ohne Scan-Bericht: neuester ProjektScan'
        Assert-WaechterGleich 1 ([int]$st.letzterScanFunde.Hoch) 'Funde des ProjektScans'
        Assert-WaechterGleichExakt $zeitKomplett $st.letzterKomplettScan 'letzterKomplettScan'
        Assert-WaechterGleich 1 ([int]$st.letzterKomplettScanFunde.Niedrig) 'letzterKomplettScanFunde.Niedrig'
        Assert-WaechterGleich 0 ([int]$st.letzterKomplettScanFunde.Hoch) 'letzterKomplettScanFunde.Hoch'

        $zeitScan = & $neuerBericht 'Scan' 60 'Mittel' 'scan'
        Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis)
        $lauf = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Status')
        Assert-WaechterGleich 0 $lauf.ExitCode ('Exitcode, stderr: ' + $lauf.Stderr)
        Assert-WaechterEreignisseGueltig $lauf 'Status'
        $st = @(Get-WaechterTestEreignisse $lauf 'status')[0]
        Assert-WaechterGleichExakt $zeitScan $st.letzterScan 'letzterScan = Scan, auch wenn aelter'
        Assert-WaechterGleich 1 ([int]$st.letzterScanFunde.Mittel) 'Funde des Scans'
        Assert-WaechterGleich 0 ([int]$st.letzterScanFunde.Hoch) 'nicht die Funde des ProjektScans'
        Assert-WaechterGleichExakt $zeitKomplett $st.letzterKomplettScan 'letzterKomplettScan unveraendert'
    } finally { Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis); Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Fund-Ereignis wird sofort und je Id nur einmal gesendet' -Skript {
    $ordner = New-WaechterTestOrdner 'fundereignis'
    try {
        $skript = Join-Path $ordner 'fund.ps1'
        $common = Join-Path (Get-WaechterPfad -Art Lib) 'Common.ps1'
        Write-WaechterTestDatei -Pfad $skript -Inhalt (@(
            ('. ''' + $common.Replace("'", "''") + '''')
            'Set-WaechterAusgabe -Ausgabe JsonStream'
            '$f = New-WaechterFund -Modul Persistenz -Kategorie Test -Schwere Hoch -Titel ''Testfund'' -Beschreibung ''B'' -Ort ''HKCU:\Software\WaechterTest'' -Name ''W'' -Wert ''Write-Output test'' -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel ''HKCU:\Software\WaechterTest'' -Name ''W'')'
            '$g = New-WaechterFund -Modul Persistenz -Kategorie Test -Schwere Hoch -Titel ''Testfund'' -Beschreibung ''B'' -Ort ''HKCU:\Software\WaechterTest'' -Name ''W'' -Wert ''Write-Output test'''
            'Write-WaechterStatus -Typ Fortschritt -Text ''x'' -Prozent 0'
            'Write-WaechterStatus -Typ Fortschritt -Text ''y'' -Prozent 50'
            'Write-WaechterStatus -Typ Fortschritt -Text ''z'' -Prozent 100'
            'Write-WaechterStatus -Typ Warnung -Text ''Warnung'''
        ) -join "`r`n")
        $lauf = Invoke-WaechterEngineProzess -Skript $skript -Argumente @() -ZeitlimitSek 60
        Assert-WaechterGleich 0 @($lauf.Fremdzeilen).Count ('nur Ereigniszeilen: ' + (@($lauf.Fremdzeilen) -join ' / ') + ' ' + $lauf.Stderr)
        $funde = @(Get-WaechterTestEreignisse $lauf 'fund')
        Assert-WaechterGleich 1 $funde.Count 'gleiche Id nur einmal'
        $f = $funde[0].fund
        Assert-WaechterWahr ([string]$f.Id -cmatch '^PERS-[0-9a-f]{16}(-[0-9]{1,3})?\z') 'fund.id'
        Assert-WaechterGleichExakt 'RegistryWert' $f.Aktion.Typ 'fund.aktion.typ'
        Assert-WaechterGleichExakt 'Hoch' $f.Schwere 'fund.schwere'
        Assert-WaechterWahr ($null -ne $f.PSObject.Properties['Zeile']) 'fund.zeile vorhanden (null)'
        Assert-WaechterGleich 2 @(Get-WaechterTestEreignisse $lauf 'fortschritt').Count 'Fortschritt (Randwert + gedrosselt)'
        Assert-WaechterGleichExakt 'warnung' @(Get-WaechterTestEreignisse $lauf 'log')[0].stufe 'log.stufe'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Fund-Sammlung: gleicher Inhalt zusammengefuehrt, anderer Inhalt mit Suffix, ungueltige verworfen' -Skript {
    $daten = New-WaechterTestOrdner 'sammlung'
    try {
        $null = New-WaechterKontext -Modus Scan -DatenOrdner $daten -KeineFragen -ProjektPfade @($daten)
        $ort = 'HKCU:\Software\WaechterTest\Sammlung'
        $neuerFund = {
            param([string]$Schwere, [string]$Ort, [string[]]$Indikatoren)
            New-WaechterFund -Modul Persistenz -Kategorie 'Test' -Schwere $Schwere -Titel 'Testfund' -Beschreibung 'B' -Ort $Ort -Name 'W' -Wert 'Write-Output test' -Indikatoren $Indikatoren
        }
        $s = New-WaechterFundSammlung
        $a = & $neuerFund 'Mittel' $ort @('eins', 'zwei')
        Assert-WaechterGleichExakt 'neu' (Add-WaechterFundSammlung -Sammlung $s -Fund $a) 'erster Fund'
        $b = & $neuerFund 'Hoch' $ort @('drei', 'eins')
        Assert-WaechterGleichExakt $a.Id $b.Id 'gleiches Material -> gleiche Id'
        Assert-WaechterGleichExakt 'doppelt' (Add-WaechterFundSammlung -Sammlung $s -Fund $b) 'gleicher Inhalt, hoehere Schwere'
        Assert-WaechterGleich 1 $s.Liste.Count 'ein Eintrag'
        Assert-WaechterGleichExakt 'Hoch' $s.Liste[0].Schwere 'hoehere Schwere bleibt'
        Assert-WaechterGleichExakt 'drei|eins|zwei' ($s.Liste[0].Indikatoren -join '|') 'Indikatoren vereint'
        $c = & $neuerFund 'Niedrig' $ort @('vier')
        Assert-WaechterGleichExakt 'doppelt' (Add-WaechterFundSammlung -Sammlung $s -Fund $c) 'gleicher Inhalt, niedrigere Schwere'
        Assert-WaechterGleichExakt 'Hoch' $s.Liste[0].Schwere 'niedrigere Schwere ersetzt nicht'
        Assert-WaechterGleichExakt 'drei|eins|zwei|vier' ($s.Liste[0].Indikatoren -join '|') 'Indikatoren auch dann vereint'

        $d = & $neuerFund 'Mittel' ($ort + '\D') @()
        $d.Id = $a.Id
        Assert-WaechterGleichExakt 'umbenannt' (Add-WaechterFundSammlung -Sammlung $s -Fund $d) 'anderer Inhalt'
        Assert-WaechterGleichExakt ($a.Id + '-2') $d.Id 'Suffix -2'
        $e = & $neuerFund 'Kritisch' ($ort + '\D') @()
        $e.Id = $a.Id
        Assert-WaechterGleichExakt 'doppelt' (Add-WaechterFundSammlung -Sammlung $s -Fund $e) 'gleicher Inhalt wie der umbenannte Fund'
        Assert-WaechterGleich 2 $s.Liste.Count 'zwei Eintraege'
        Assert-WaechterGleichExakt ($a.Id + '-2') $s.Liste[1].Id 'Id des umbenannten Funds bleibt'
        Assert-WaechterGleichExakt 'Kritisch' $s.Liste[1].Schwere 'Zusammenfuehrung beim umbenannten Fund'
        $x = & $neuerFund 'Kritisch' $ort @()
        $x.Id = $a.Id.ToUpperInvariant()
        Assert-WaechterGleichExakt 'doppelt' (Add-WaechterFundSammlung -Sammlung $s -Fund $x) 'Id in Grossbuchstaben'
        Assert-WaechterGleichExakt $a.Id $s.Liste[0].Id 'Schreibweise der gemeldeten Id bleibt'
        Assert-WaechterGleichExakt 'Kritisch' $s.Liste[0].Schwere 'hoehere Schwere uebernommen'
        Assert-WaechterGleich 2 $s.Liste.Count 'weiter zwei Eintraege'
        $u = & $neuerFund 'Mittel' ($ort + '\D' + [char]0x202E) @()
        $u.Id = $a.Id
        Assert-WaechterGleichExakt 'umbenannt' (Add-WaechterFundSammlung -Sammlung $s -Fund $u) 'Ort mit U+202E ist anderer Inhalt'
        Assert-WaechterGleichExakt ($a.Id + '-3') $u.Id 'eigene Id fuer den Fund mit U+202E'
        $script:WaechterIdMaterial[($a.Id + '-4')] = 'im-test-reserviert'
        $g = & $neuerFund 'Mittel' ($ort + '\G') @()
        $g.Id = $a.Id
        Assert-WaechterGleichExakt 'umbenannt' (Add-WaechterFundSammlung -Sammlung $s -Fund $g) 'weiterer Inhalt'
        Assert-WaechterGleichExakt ($a.Id + '-5') $g.Id 'reservierte -4 uebersprungen'
        $h = & $neuerFund 'Mittel' ($ort + '\H') @()
        $h.Id = ($a.Id + '-2')
        Assert-WaechterGleichExakt 'umbenannt' (Add-WaechterFundSammlung -Sammlung $s -Fund $h) 'noch ein Inhalt'
        Assert-WaechterGleichExakt ($a.Id + '-6') $h.Id 'naechste Nummer der Basis'
        $lang = 'PERS-' + ('b' * 75)
        $i1 = & $neuerFund 'Mittel' ($ort + '\L1') @(); $i1.Id = $lang
        Assert-WaechterGleichExakt 'neu' (Add-WaechterFundSammlung -Sammlung $s -Fund $i1) '80 Zeichen erlaubt'
        $i2 = & $neuerFund 'Mittel' ($ort + '\L2') @(); $i2.Id = $lang
        Assert-WaechterGleichExakt 'umbenannt' (Add-WaechterFundSammlung -Sammlung $s -Fund $i2) 'Konflikt bei 80 Zeichen'
        Assert-WaechterGleichExakt ($lang.Substring(0, 78) + '-2') $i2.Id 'auf 80 Zeichen gekuerzt'
        Assert-WaechterWahr (Test-WaechterFundIdFormat $i2.Id) 'gekuerzte Id gueltig'

        $anzahl = $s.Liste.Count
        Assert-WaechterGleichExakt 'ungueltig' (Add-WaechterFundSammlung -Sammlung $s -Fund $null) 'null'
        Assert-WaechterGleichExakt 'ungueltig' (Add-WaechterFundSammlung -Sammlung $s -Fund 'kein Fund') 'Text'
        Assert-WaechterGleichExakt 'ungueltig' (Add-WaechterFundSammlung -Sammlung $s -Fund ([pscustomobject]@{ Id = 'PERS-0'; Modul = 'Persistenz' })) 'unvollstaendiges Objekt'
        foreach ($schlecht in @('PERS-1;x', ('PERS-' + ('a' * 76)), 'PERS 1', ('PERS-1' + [char]10), ('PERS-' + [char]0xE4), 'PERS-1|x', ('PERS-1' + [char]0x202E))) {
            $j = & $neuerFund 'Mittel' ($ort + '\J') @()
            $j.Id = $schlecht
            Assert-WaechterGleichExakt 'ungueltig' (Add-WaechterFundSammlung -Sammlung $s -Fund $j) ('Id ' + $schlecht)
        }
        $k1 = & $neuerFund 'Mittel' ($ort + '\K1') @(); $k1.Modul = 'Persistenz' + [char]0x202E
        Assert-WaechterGleichExakt 'ungueltig' (Add-WaechterFundSammlung -Sammlung $s -Fund $k1) 'Modul mit U+202E'
        $k2 = & $neuerFund 'Mittel' ($ort + '\K2') @(); $k2.Schwere = 'Hoch' + [char]0x2066
        Assert-WaechterGleichExakt 'ungueltig' (Add-WaechterFundSammlung -Sammlung $s -Fund $k2) 'Schwere mit U+2066'
        Assert-WaechterGleich $anzahl $s.Liste.Count 'nichts Ungueltiges aufgenommen'

        foreach ($gut in @('PERS-0123456789abcdef', 'PERS-0123456789abcdef-2', 'q-20261206-0001', 'A', ('x' * 80))) { Assert-WaechterWahr (Test-WaechterFundIdFormat $gut) ('gueltig: ' + $gut) }
        foreach ($schlecht in @('', ' ', 'a b', 'a;b', 'a|b', 'a_b', '"a"', ('x' * 81), ('a' + [char]10), ('a' + [char]0xE4), ('a' + [char]0x202E), ([string][char]0x212A))) { Assert-WaechterFalsch (Test-WaechterFundIdFormat $schlecht) ('ungueltig: ' + $schlecht) }
        Assert-WaechterFalsch (Test-WaechterFundIdFormat $null) 'ungueltig: null'
    } finally { Remove-WaechterTestOrdner $daten }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Fund-Sammlung: umbenannter Fund wird mit neuer Id gemeldet, zusammengefuehrter gar nicht erneut' -Skript {
    $ordner = New-WaechterTestOrdner 'fundumbenannt'
    try {
        $skript = Join-Path $ordner 'sammlung.ps1'
        $lib = Get-WaechterPfad -Art Lib
        Write-WaechterTestDatei -Pfad $skript -Inhalt (@(
            ('. ''' + (Join-Path $lib 'Common.ps1').Replace("'", "''") + '''')
            ('. ''' + (Join-Path $lib 'Schutz.ps1').Replace("'", "''") + '''')
            'Set-WaechterAusgabe -Ausgabe JsonStream'
            '$s = New-WaechterFundSammlung'
            '$a = New-WaechterFund -Modul Persistenz -Kategorie Test -Schwere Mittel -Titel ''A'' -Beschreibung ''B'' -Ort ''HKCU:\Software\WaechterTest\A'' -Name ''W'' -Wert ''Write-Output test'''
            '$r1 = Add-WaechterFundSammlung -Sammlung $s -Fund $a'
            '$b = New-WaechterFund -Modul Persistenz -Kategorie Test -Schwere Hoch -Titel ''B'' -Beschreibung ''B'' -Ort ''HKCU:\Software\WaechterTest\B'' -Name ''W'' -Wert ''Write-Output test'' -OhneEreignis'
            '$b.Id = $a.Id'
            '$r2 = Add-WaechterFundSammlung -Sammlung $s -Fund $b'
            '$c = New-WaechterFund -Modul Persistenz -Kategorie Test -Schwere Kritisch -Titel ''A'' -Beschreibung ''B'' -Ort ''HKCU:\Software\WaechterTest\A'' -Name ''W'' -Wert ''Write-Output test'''
            '$r3 = Add-WaechterFundSammlung -Sammlung $s -Fund $c'
            'Write-WaechterStatus -Typ Info -Text (''ERGEBNIS='' + $r1 + '','' + $r2 + '','' + $r3 + ''|'' + (($s.Liste.ToArray() | ForEach-Object { $_.Id + ''/'' + $_.Schwere }) -join '',''))'
        ) -join "`r`n")
        $lauf = Invoke-WaechterEngineProzess -Skript $skript -Argumente @() -ZeitlimitSek 60
        Assert-WaechterGleich 0 @($lauf.Fremdzeilen).Count ('nur Ereigniszeilen: ' + (@($lauf.Fremdzeilen) -join ' / ') + ' ' + $lauf.Stderr)
        $funde = @(Get-WaechterTestEreignisse $lauf 'fund')
        Assert-WaechterGleich 2 $funde.Count 'zwei fund-Ereignisse (A und der umbenannte B)'
        $idA = [string]$funde[0].fund.Id
        Assert-WaechterWahr ($idA -cmatch '^PERS-[0-9a-f]{16}\z') ('Id A: ' + $idA)
        Assert-WaechterGleichExakt 'HKCU:\Software\WaechterTest\A' $funde[0].fund.Ort 'erstes Ereignis = A'
        Assert-WaechterGleichExakt ($idA + '-2') ([string]$funde[1].fund.Id) 'B nur mit neuer Id gemeldet'
        Assert-WaechterGleichExakt 'HKCU:\Software\WaechterTest\B' $funde[1].fund.Ort 'zweites Ereignis = B'
        $logs = @(Get-WaechterTestEreignisse $lauf 'log')
        $text = (@($logs | ForEach-Object { [string]$_.text }) -join "`n")
        Assert-WaechterWahr ($text.Contains('ERGEBNIS=neu,umbenannt,doppelt|' + $idA + '/Kritisch,' + $idA + '-2/Hoch')) ('Sammlung: ' + $text)
        $warnungen = @($logs | Where-Object { (Test-WaechterTestTextIn $_.stufe @('warnung')) -and ([string]$_.text).Contains($idA + '-2') })
        Assert-WaechterGleich 1 $warnungen.Count 'Warnung zur Umbenennung'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'ENG-Funde in Waechter.ps1 immer mit -OhneWhitelist' -Skript {
    $tok = $null; $err = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path (Get-WaechterPfad -Art Basis) 'Waechter.ps1'), [ref]$tok, [ref]$err)
    Assert-WaechterGleich 0 @($err).Count 'Waechter.ps1 ohne Syntaxfehler'
    $anzahl = 0
    foreach ($c in $ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.CommandAst] -and [string]::Equals($x.GetCommandName(), 'New-WaechterFund', [System.StringComparison]::OrdinalIgnoreCase) }, $true)) {
        $elemente = $c.CommandElements
        $modul = $null; $ohne = $false
        for ($i = 1; $i -lt $elemente.Count; $i++) {
            $el = $elemente[$i]
            if ($el -isnot [System.Management.Automation.Language.CommandParameterAst]) { continue }
            if ([string]::Equals($el.ParameterName, 'OhneWhitelist', [System.StringComparison]::OrdinalIgnoreCase)) { $ohne = $true }
            if ([string]::Equals($el.ParameterName, 'Modul', [System.StringComparison]::OrdinalIgnoreCase)) {
                if ($null -ne $el.Argument) { $modul = $el.Argument.Extent.Text } elseif ($i + 1 -lt $elemente.Count) { $modul = $elemente[$i + 1].Extent.Text }
            }
        }
        if ($null -ne $modul -and [string]::Equals($modul.Trim([char[]]@([char]39, [char]34)), 'Engine', [System.StringComparison]::OrdinalIgnoreCase)) {
            $anzahl++
            Assert-WaechterWahr $ohne ('Zeile ' + $c.Extent.StartLineNumber + ': New-WaechterFund -Modul Engine ohne -OhneWhitelist')
        }
    }
    Assert-WaechterWahr ($anzahl -ge 4) ('Engine-Funde gefunden: ' + $anzahl)
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Aktionsmodi: Fund-Suche per Id ordinal (unsichtbare Zeichen, Schreibweise, mehrdeutige Ids)' -Skript {
    $rlo = [string][char]0x202E
    $funde = @(
        [pscustomobject]@{ Id = 'PERS-00000000000000a1'; Titel = 'echt' }
        [pscustomobject]@{ Id = ('PERS-00000000000000a1' + $rlo); Titel = 'untergeschoben' }
        [pscustomobject]@{ Id = 'SYS-00000000000000b2'; Titel = 'b-klein' }
        [pscustomobject]@{ Id = 'SYS-00000000000000B2'; Titel = 'b-gross' }
        [pscustomobject]@{ Id = 'NET-00000000000000c3'; Titel = 'c' }
        $null
        [pscustomobject]@{ Id = 'x;y'; Titel = 'ungueltig' }
    )
    $g = Find-WaechterFundExakt -Funde $funde -Ids @('PERS-00000000000000A1', 'SYS-00000000000000b2', 'net-00000000000000C3', 'PROJ-ffffffffffffffff', ('NET-00000000000000c3' + $rlo), 'x;y')
    Assert-WaechterWahr ($g -is [System.Collections.Hashtable]) 'Rueckgabe ist eine Hashtable'
    Assert-WaechterGleich 2 $g.Count 'nur eindeutig gefundene, gueltige Ids'
    Assert-WaechterGleichExakt 'echt' $g['PERS-00000000000000A1'].Titel 'Schreibweise egal, der Fund mit U+202E wird nie getroffen'
    Assert-WaechterGleichExakt 'c' $g['net-00000000000000C3'].Titel 'Schreibweise der Anfrage egal'
    Assert-WaechterWahr ($null -eq $g['SYS-00000000000000b2']) 'mehrdeutige Id (nur Schreibweise verschieden) wird nicht aufgeloest'
    Assert-WaechterWahr ($null -eq $g[('NET-00000000000000c3' + $rlo)]) 'Schluesselvergleich ordinal'
    Assert-WaechterGleich 2 @($g.Values).Count 'Values lesbar'
    $nurFalsch = Find-WaechterFundExakt -Funde @([pscustomobject]@{ Id = ('PERS-00000000000000a1' + $rlo); Titel = 'untergeschoben' }) -Ids @('PERS-00000000000000a1')
    Assert-WaechterGleich 0 $nurFalsch.Count 'nur ein Fund mit U+202E: die echte Id wird nicht gefunden'
    $leer = Find-WaechterFundExakt -Funde @() -Ids @('PERS-1')
    Assert-WaechterGleich 0 $leer.Count 'leerer Bericht'
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Vorschau/Quarantaene/Liste/Wiederherstellen im JsonStream' -Skript {
    $ordner = New-WaechterTestOrdner 'daten-aktion'
    try {
        $daten = Join-Path $ordner 'daten'
        $testdatei = Join-Path $ordner 'harmlos.txt'
        [System.IO.File]::WriteAllText($testdatei, 'Write-Output test')
        Set-WaechterDatenOrdner -Pfad $daten
        $k = New-WaechterKontext -Modus Scan -DatenOrdner $daten -KeineFragen -ProjektPfade @($ordner)
        $f = New-WaechterFund -Modul System -Kategorie 'Test' -Schwere Mittel -Titel 'Harmlose Testdatei' -Beschreibung 'B' -Ort $testdatei -Wert 'Write-Output test' -Aktion (New-WaechterAktion -Typ Datei -Pfad $testdatei)
        $bericht = Export-WaechterBerichtJson -Funde @($f) -Kontext $k -DauerMs 1
        Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis)

        $v = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Vorschau', '-Ids', ($f.Id + '|SYS-ffffffff'), '-BerichtPfad', $bericht)
        Assert-WaechterGleich 0 $v.ExitCode ('Vorschau Exitcode: ' + $v.Stderr)
        Assert-WaechterEreignisseGueltig $v 'Vorschau'
        $vs = @(Get-WaechterTestEreignisse $v 'vorschau')
        Assert-WaechterGleich 2 $vs.Count 'zwei vorschau-Ereignisse'
        Assert-WaechterGleichExakt $f.Id $vs[0].id 'vorschau.id'
        Assert-WaechterGleichExakt 'Datei' $vs[0].aktionTyp 'vorschau.aktionTyp'
        Assert-WaechterGleichExakt 'Harmlose Testdatei' $vs[0].titel 'vorschau.titel'
        Assert-WaechterWahr ($null -eq $vs[1].text -and -not [string]::IsNullOrEmpty($vs[1].fehler)) 'unbekannte Id: text null, fehler gesetzt'

        $zweite = Join-Path $ordner 'harmlos2.txt'
        [System.IO.File]::WriteAllText($zweite, 'Write-Output test2')
        $roh = [System.IO.File]::ReadAllText($bericht, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
        $kopie = ($roh.Funde[0] | ConvertTo-Json -Depth 20 -Compress) | ConvertFrom-Json
        $kopie.Id = $f.Id + [char]0x202E
        $kopie.Titel = 'Untergeschobener Fund'
        $kopie.Ort = $zweite
        $kopie.Aktion.Pfad = $zweite
        $roh.Funde = @($roh.Funde[0], $kopie)
        $manipuliert = Join-Path $ordner 'bericht-manipuliert.json'
        [System.IO.File]::WriteAllText($manipuliert, ($roh | ConvertTo-Json -Depth 20), [System.Text.UTF8Encoding]::new($false))
        $vm = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Vorschau', '-Ids', $f.Id, '-BerichtPfad', $manipuliert)
        Assert-WaechterGleich 0 $vm.ExitCode ('Vorschau (manipuliert) Exitcode: ' + $vm.Stderr)
        Assert-WaechterEreignisseGueltig $vm 'Vorschau'
        $vms = @(Get-WaechterTestEreignisse $vm 'vorschau')
        Assert-WaechterGleich 1 $vms.Count 'ein vorschau-Ereignis (manipuliert)'
        Assert-WaechterGleichExakt $f.Id $vms[0].id 'vorschau.id (manipuliert)'
        Assert-WaechterGleichExakt 'Harmlose Testdatei' $vms[0].titel 'echter Fund, nicht der mit U+202E'
        Assert-WaechterGleichExakt $testdatei $vms[0].ort 'Ziel des echten Funds'

        $ohne = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Quarantaene', '-Ids', $f.Id)
        Assert-WaechterGleich 2 $ohne.ExitCode 'Quarantaene ohne -Bestaetigt -> 2'

        $q = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Quarantaene', '-Ids', $f.Id, '-Bestaetigt')
        Assert-WaechterGleich 0 $q.ExitCode ('Quarantaene Exitcode: ' + $q.Stderr)
        Assert-WaechterEreignisseGueltig $q 'Quarantaene'
        $a = @(Get-WaechterTestEreignisse $q 'aktion')
        Assert-WaechterGleich 1 $a.Count 'ein aktion-Ereignis'
        Assert-WaechterGleichExakt $f.Id $a[0].id 'aktion.id'
        Assert-WaechterWahr (Test-WaechterTestTextIn $a[0].ergebnis @('ok', 'fehler', 'uebersprungen')) ('aktion.ergebnis ' + $a[0].ergebnis)

        $l = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'QuarantaeneListe')
        Assert-WaechterGleich 0 $l.ExitCode ('Liste Exitcode: ' + $l.Stderr)
        Assert-WaechterEreignisseGueltig $l 'QuarantaeneListe'
        $eintraege = @(Get-WaechterTestEreignisse $l 'quarantaeneEintrag')
        if (Test-WaechterTestTextIn $a[0].ergebnis @('ok')) {
            Assert-WaechterWahr ($eintraege.Count -ge 1) 'Eintrag nach erfolgreicher Quarantaene'
            $w = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Wiederherstellen', '-Ids', $a[0].quarantaeneId, '-Bestaetigt')
            Assert-WaechterGleich 0 $w.ExitCode 'Wiederherstellen Exitcode'
            Assert-WaechterGleichExakt 'ok' @(Get-WaechterTestEreignisse $w 'aktion')[0].ergebnis 'Wiederherstellung ok'
            Assert-WaechterWahr ([System.IO.File]::Exists($testdatei)) 'Datei wieder da'
        }
        $w2 = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Wiederherstellen', '-Ids', 'q-19990101-9999', '-Bestaetigt')
        Assert-WaechterGleich 0 $w2.ExitCode 'Wiederherstellen unbekannt Exitcode'
        $wa = @(Get-WaechterTestEreignisse $w2 'aktion')
        Assert-WaechterGleich 1 $wa.Count 'aktion fuer unbekannte Quarantaene-Id'
        Assert-WaechterGleichExakt 'fehler' $wa[0].ergebnis 'unbekannte Quarantaene-Id -> fehler'
        Assert-WaechterGleichExakt 'q-19990101-9999' $wa[0].quarantaeneId 'quarantaeneId zurueckgemeldet'
    } finally { Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis); Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Vorschau und Quarantaene ohne -Ids (Konsole) listen mehrdeutige Namen mit gueltigem ExaktPfad (Aktion Keine), Ordner und ungueltige nicht' -Skript {
    $ordner = New-WaechterTestOrdner 'aktionen'
    try {
        $t = New-EngineTestDoubles -Ordner $ordner
        $m = $t.Marker.Replace("'", "''")
        $qb = @(
            '# Test-Double fuer modules\QuarantaeneBericht.ps1 (Test-Engine)'
            ('function Get-WaechterVorschau { param($Fund, $Kontext) [System.IO.File]::AppendAllText(''' + $m + ''', (''VORSCHAU:'' + [string]$Fund.Id + '' '')); return [pscustomobject]@{ Machbar = $true; Text = ''Test-Vorschau''; Fehler = $null } }')
            ('function Invoke-WaechterQuarantaene { param($Kontext, [object[]]$Funde) foreach ($f in $Funde) { [System.IO.File]::AppendAllText(''' + $m + ''', (''QUARANTAENE:'' + [string]$f.Id + '' '')) } }')
        ) -join "`r`n"
        Write-WaechterTestDatei -Pfad ([System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($t.Skript), 'modules\QuarantaeneBericht.ps1')) -Inhalt $qb

        $nb = [string][char]0xA0
        $daten = Join-Path $ordner 'daten'
        Set-WaechterDatenOrdner -Pfad $daten
        $k = New-WaechterKontext -Modus Scan -DatenOrdner $daten -KeineFragen -ProjektPfade @($ordner)
        $neu = {
            param([string]$Titel, [string]$Ort, [AllowNull()][hashtable]$Aktion, [string[]]$Indikatoren, [hashtable]$Daten)
            New-WaechterFund -Modul Persistenz -Kategorie 'Test mehrdeutiger Name' -Schwere Hoch -Titel $Titel -Beschreibung 'B' -Ort $Ort -Wert 'Write-Output test' -Aktion $Aktion -Indikatoren $Indikatoren -Daten $Daten -OhneWhitelist
        }
        $md = [string[]]@('mehrdeutiger-name')
        $punkt  = & $neu 'Mehrdeutig Punkt' ($ordner + '\upd.exe.') $null $md @{ ExaktPfad = ('\\?\' + $ordner + '\upd.exe.'); IstOrdner = $false }
        $nbsp   = & $neu 'Mehrdeutig NBSP' ($ordner + '\upd2.exe' + $nb) $null $md @{ ExaktPfad = ('\\?\' + $ordner + '\upd2.exe' + $nb) }
        $datei  = & $neu 'Datei-Aktion' ($ordner + '\harmlos.txt') (New-WaechterAktion -Typ Datei -Pfad ($ordner + '\harmlos.txt')) ([string[]]@()) @{}
        $keine  = & $neu 'Keine Aktion' ($ordner + '\c.txt') $null ([string[]]@()) @{ ExaktPfad = ('\\?\' + $ordner + '\c.txt.') }
        $normal = & $neu 'Mehrdeutig ohne exakte Form' ($ordner + '\upd3.exe.') $null $md @{ ExaktPfad = ($ordner + '\upd3.exe.') }
        $weg    = & $neu 'Mehrdeutig auf dem Weg' ($ordner + '\a.\upd4.exe.') $null $md @{ ExaktPfad = ('\\?\' + $ordner + '\a.\upd4.exe.') }
        $mdOrd  = & $neu 'Mehrdeutiger Ordner' ($ordner + '\proj.') $null $md @{ ExaktPfad = ('\\?\' + $ordner + '\proj.'); IstOrdner = $true }
        $bericht = Export-WaechterBerichtJson -Funde @($punkt, $nbsp, $datei, $keine, $normal, $weg, $mdOrd) -Kontext $k -DauerMs 1
        Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis)
        $rein = @($punkt, $nbsp, $datei)
        $raus = @($keine, $normal, $weg, $mdOrd)
        $u = Get-WaechterSaubereUmgebung

        $v = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-DatenOrdner', $daten, '-Modus', 'Vorschau', '-BerichtPfad', $bericht, '-KeineFragen') -Umgebung $u
        Assert-WaechterGleich 0 $v.ExitCode ('Vorschau Exitcode, stderr: ' + $v.Stderr)
        $mk = Get-WaechterMarkerText $t.Marker
        foreach ($f in $rein) { Assert-WaechterWahr $mk.Contains('VORSCHAU:' + $f.Id + ' ') ('Vorschau ohne -Ids listet ' + $f.Titel + ': ' + $mk) }
        foreach ($f in $raus) { Assert-WaechterFalsch $mk.Contains('VORSCHAU:' + $f.Id + ' ') ('Vorschau ohne -Ids laesst weg: ' + $f.Titel) }
        $ausgabe = [string]::Join("`n", [string[]]@($v.Zeilen))
        Assert-WaechterWahr $ausgabe.Contains($punkt.Id + ': Mehrdeutig Punkt') ('Konsole zeigt den mehrdeutigen Fund: ' + $ausgabe)
        Assert-WaechterWahr $ausgabe.Contains('Test-Vorschau') 'Konsole zeigt den Vorschautext'

        [System.IO.File]::Delete($t.Marker)
        $q = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-DatenOrdner', $daten, '-Modus', 'Quarantaene', '-BerichtPfad', $bericht, '-KeineFragen') -Umgebung $u
        Assert-WaechterGleich 0 $q.ExitCode ('Quarantaene Exitcode, stderr: ' + $q.Stderr)
        $mk = Get-WaechterMarkerText $t.Marker
        foreach ($f in $rein) { Assert-WaechterWahr $mk.Contains('QUARANTAENE:' + $f.Id + ' ') ('Quarantaene ohne -Ids bietet an: ' + $f.Titel + ': ' + $mk) }
        foreach ($f in $raus) { Assert-WaechterFalsch $mk.Contains('QUARANTAENE:' + $f.Id + ' ') ('Quarantaene ohne -Ids laesst weg: ' + $f.Titel) }
        Assert-WaechterFalsch $mk.Contains('VORSCHAU:') 'Quarantaene-Modus ruft keine Vorschau'
    } finally { Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis); Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Ende-zu-Ende mit den echten Modulen: Quarantaene und Wiederherstellen einer Testdatei und eines HKCU-Testwerts - exakt zurueck, danach alles entfernt' -Skript {
    $ordner = New-WaechterTestOrdner 'e2e-quarantaene'
    $unterpfad = $null
    try {
        $daten = Join-Path $ordner 'daten'
        [void][System.IO.Directory]::CreateDirectory($daten)
        $datei = Join-Path $ordner 'e2e-testdatei.txt'
        [System.IO.File]::WriteAllText($datei, ('Harmlose Testdatei fuer Quarantaene und Wiederherstellung.' + "`r`n"), [System.Text.UTF8Encoding]::new($false))
        $dateiHash = Get-EngineTestDateiHash -Pfad $datei
        $schluessel = New-WaechterTestRegistrySchluessel -Name ('e2e-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
        $unterpfad = $schluessel.Substring(6)
        Assert-WaechterWahr $unterpfad.StartsWith($script:TestRegistryWurzel + '\', [System.StringComparison]::OrdinalIgnoreCase) ('Testschluessel unter der Testwurzel: ' + $schluessel)
        $wertName = 'WaechterE2E'
        $wertDaten = 'notepad.exe'
        Set-WaechterTestRegistryWert -Schluessel $schluessel -Name $wertName -Wert $wertDaten -Art 'String'
        Set-WaechterTestRegistryWert -Schluessel $schluessel -Name 'Kontrolle' -Wert 'bleibt' -Art 'String'
        $bildVorher = Get-EngineTestRegBild -Unterpfad $unterpfad
        $nurKontrolle = @(([string]$bildVorher).Split([char]10) | Where-Object { $_.StartsWith('Kontrolle|', [System.StringComparison]::Ordinal) }) -join "`n"
        Assert-WaechterWahr ($nurKontrolle.Length -gt 0) ('Kontrollwert gesetzt: ' + $bildVorher)

        Set-WaechterDatenOrdner -Pfad $daten
        $kontext = New-WaechterKontext -Modus Scan -DatenOrdner $daten -KeineFragen -OhneStandardProjekte
        $fDatei = New-WaechterFund -Modul System -Kategorie 'Test' -Schwere Mittel -Titel 'E2E-Testdatei' -Beschreibung 'Harmlose Testdatei.' -Ort $datei `
            -Aktion (New-WaechterAktion -Typ Datei -Pfad $datei) -Daten @{ DateiHash = $dateiHash } -OhneWhitelist -OhneEreignis
        $regText = [string](ConvertTo-WaechterRegText $wertDaten)
        $fReg = New-WaechterFund -Modul Persistenz -Kategorie 'Test' -Schwere Mittel -Titel 'E2E-Testwert' -Beschreibung 'Harmloser Testwert.' -Ort $schluessel `
            -Name $wertName -Wert $regText -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $schluessel -Name $wertName) `
            -Daten @{ WertHash = (Get-WaechterHash $regText) } -OhneWhitelist -OhneEreignis
        [void](Export-WaechterBerichtJson -Funde @($fDatei, $fReg) -Kontext $kontext -DauerMs 1)
        Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis)
        $ids = [string[]]@([string]$fDatei.Id, [string]$fReg.Id)
        $typen = [string[]]@('Datei', 'RegistryWert')
        $basis = @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten)
        $umgebung = Get-WaechterSaubereUmgebung
        $laeufe = [System.Collections.Generic.List[object]]::new()

        $v = Invoke-WaechterEngineProzess -Argumente ($basis + @('-Modus', 'Vorschau', '-Ids', ($ids -join '|'))) -Umgebung $umgebung
        $laeufe.Add($v)
        Assert-WaechterGleich 0 $v.ExitCode ('Vorschau Exitcode: ' + $v.Stderr)
        Assert-WaechterEreignisseGueltig $v 'Vorschau'
        $vs = @(Get-WaechterTestEreignisse $v 'vorschau')
        Assert-WaechterGleich 2 $vs.Count 'zwei vorschau-Ereignisse'
        for ($i = 0; $i -lt 2; $i++) {
            Assert-WaechterGleichExakt $ids[$i] ([string]$vs[$i].id) ('Vorschau ' + $typen[$i] + ': id')
            Assert-WaechterGleichExakt $typen[$i] ([string]$vs[$i].aktionTyp) ('Vorschau ' + $typen[$i] + ': aktionTyp')
            Assert-WaechterWahr ($null -eq $vs[$i].fehler -and -not [string]::IsNullOrEmpty([string]$vs[$i].text)) ('Vorschau ' + $typen[$i] + ' machbar: ' + [string]$vs[$i].fehler)
        }
        Assert-WaechterGleichExakt $dateiHash (Get-EngineTestDateiHash -Pfad $datei) 'Vorschau aendert die Testdatei nicht'
        Assert-WaechterGleichExakt $bildVorher (Get-EngineTestRegBild -Unterpfad $unterpfad) 'Vorschau aendert den Testschluessel nicht'

        $q = Invoke-WaechterEngineProzess -Argumente ($basis + @('-Modus', 'Quarantaene', '-Ids', ($ids -join '|'), '-Bestaetigt')) -Umgebung $umgebung
        $laeufe.Add($q)
        Assert-WaechterGleich 0 $q.ExitCode ('Quarantaene Exitcode: ' + $q.Stderr)
        Assert-WaechterEreignisseGueltig $q 'Quarantaene'
        $qa = @(Get-WaechterTestEreignisse $q 'aktion')
        Assert-WaechterGleich 2 $qa.Count 'zwei aktion-Ereignisse (Quarantaene)'
        $qids = [System.Collections.Generic.List[string]]::new()
        for ($i = 0; $i -lt 2; $i++) {
            Assert-WaechterGleichExakt $ids[$i] ([string]$qa[$i].id) ('Quarantaene ' + $typen[$i] + ': id')
            Assert-WaechterGleichExakt 'ok' ([string]$qa[$i].ergebnis) ('Quarantaene ' + $typen[$i] + ': ' + [string]$qa[$i].text)
            Assert-WaechterWahr ([string]$qa[$i].quarantaeneId -cmatch '^q-[0-9]{8}-[0-9]{4}\z') ('Quarantaene ' + $typen[$i] + ': quarantaeneId ' + [string]$qa[$i].quarantaeneId)
            $qids.Add([string]$qa[$i].quarantaeneId)
            Assert-WaechterWahr ([System.IO.File]::Exists((Join-Path $daten ('Quarantaene\' + $qids[$i] + '\eintrag.json')))) ('Ablage ' + $qids[$i] + ' im Datenordner')
        }
        Assert-WaechterFalsch ([string]::Equals($qids[0], $qids[1], [System.StringComparison]::Ordinal)) 'zwei verschiedene Quarantaene-Ids'
        Assert-WaechterFalsch ([System.IO.File]::Exists($datei)) 'Testdatei liegt nicht mehr am Ort'
        Assert-WaechterGleichExakt $nurKontrolle (Get-EngineTestRegBild -Unterpfad $unterpfad) 'Testwert entfernt, Kontrollwert und Schluessel unveraendert'

        $l = Invoke-WaechterEngineProzess -Argumente ($basis + @('-Modus', 'QuarantaeneListe')) -Umgebung $umgebung
        $laeufe.Add($l)
        Assert-WaechterGleich 0 $l.ExitCode ('Liste Exitcode: ' + $l.Stderr)
        Assert-WaechterEreignisseGueltig $l 'QuarantaeneListe'
        $le = @(Get-WaechterTestEreignisse $l 'quarantaeneEintrag')
        Assert-WaechterGleich 2 $le.Count 'zwei Eintraege in der Liste'
        for ($i = 0; $i -lt 2; $i++) {
            $qid = $qids[$i]
            $treffer = @($le | Where-Object { [string]::Equals([string]$_.quarantaeneId, $qid, [System.StringComparison]::Ordinal) })
            Assert-WaechterGleich 1 $treffer.Count ('Listeneintrag ' + $qid)
            Assert-WaechterGleichExakt $ids[$i] ([string]$treffer[0].fundId) ('Listeneintrag ' + $qid + ': fundId')
            Assert-WaechterGleichExakt $typen[$i] ([string]$treffer[0].aktionTyp) ('Listeneintrag ' + $qid + ': aktionTyp')
            Assert-WaechterWahr ([bool]$treffer[0].wiederherstellbar) ('Listeneintrag ' + $qid + ': wiederherstellbar')
        }

        $w = Invoke-WaechterEngineProzess -Argumente ($basis + @('-Modus', 'Wiederherstellen', '-Ids', ($qids.ToArray() -join '|'), '-Bestaetigt')) -Umgebung $umgebung
        $laeufe.Add($w)
        Assert-WaechterGleich 0 $w.ExitCode ('Wiederherstellen Exitcode: ' + $w.Stderr)
        Assert-WaechterEreignisseGueltig $w 'Wiederherstellen'
        $wa = @(Get-WaechterTestEreignisse $w 'aktion')
        Assert-WaechterGleich 2 $wa.Count 'zwei aktion-Ereignisse (Wiederherstellen)'
        for ($i = 0; $i -lt 2; $i++) {
            Assert-WaechterGleichExakt $qids[$i] ([string]$wa[$i].quarantaeneId) ('Wiederherstellen ' + $typen[$i] + ': quarantaeneId')
            Assert-WaechterGleichExakt $ids[$i] ([string]$wa[$i].id) ('Wiederherstellen ' + $typen[$i] + ': Fund-Id')
            Assert-WaechterGleichExakt 'ok' ([string]$wa[$i].ergebnis) ('Wiederherstellen ' + $typen[$i] + ': ' + [string]$wa[$i].text)
        }
        Assert-WaechterWahr ([System.IO.File]::Exists($datei)) 'Testdatei wieder am Ort'
        Assert-WaechterGleichExakt $dateiHash (Get-EngineTestDateiHash -Pfad $datei) 'Testdatei exakt wie vorher (SHA256)'
        Assert-WaechterGleichExakt $bildVorher (Get-EngineTestRegBild -Unterpfad $unterpfad) 'Testschluessel exakt wie vorher (Namen, Arten, Daten)'

        $l2 = Invoke-WaechterEngineProzess -Argumente ($basis + @('-Modus', 'QuarantaeneListe')) -Umgebung $umgebung
        $laeufe.Add($l2)
        Assert-WaechterGleich 0 $l2.ExitCode ('Liste danach Exitcode: ' + $l2.Stderr)
        Assert-WaechterEreignisseGueltig $l2 'QuarantaeneListe'
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $l2 'quarantaeneEintrag').Count 'keine aktiven Eintraege mehr'
        foreach ($lauf in $laeufe) { Assert-WaechterGleich 0 ([string]$lauf.Stderr).Trim().Length ('nichts auf stderr: ' + $lauf.Stderr) }

        [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($unterpfad, $false)
        Assert-WaechterWahr ($null -eq (Get-EngineTestRegBild -Unterpfad $unterpfad)) 'Testschluessel entfernt'
        [System.IO.File]::Delete($datei)
        Assert-WaechterFalsch ([System.IO.File]::Exists($datei)) 'Testdatei entfernt'
    } finally {
        if ($null -ne $unterpfad -and $unterpfad.StartsWith($script:TestRegistryWurzel + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
            try { [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKeyTree($unterpfad, $false) } catch { }
        }
        Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis)
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Ungueltige Parameter -> Exitcode 2' -Skript {
    $daten = New-WaechterTestOrdner 'daten-param'
    $relativ = 'fixtures\relativ-' + [guid]::NewGuid().ToString('N').Substring(0, 8)
    try {
        $faelle = @(
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Unsinn'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', ('Scan' + [char]0x202E)),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-Tage', 'abc'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-Unbekannt', 'x'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Vorschau'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Wiederherstellen', '-Ids', 'q-1'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'ProjektScan', '-ProjektPfade', 'Z:\gibt\es\nicht\waechter'),
            @('-Ausgabe', 'Bunt', '-Modus', 'Status'),
            @('-Ausgabe', ('Konsole' + [char]0xFEFF), '-Modus', 'Status'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $relativ, '-Modus', 'Status'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-Ausschluesse', 'relativ\ordner'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Vorschau', '-Ids', 'PERS-1;x'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Vorschau', '-Ids', ('PERS-' + ('a' * 76))),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Vorschau', '-Ids', ('PERS-1' + [char]0x202E)),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Vorschau', '-Ids', 'PERS-1', '-BerichtPfad', (Join-Path $daten 'fehlt.json')),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-MitDefender'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'ProjektScan', '-MitDefender', '-ProjektPfade', $daten),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-OhneProjekte', '-ProjektPfade', $daten),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'ProjektScan', '-OhneProjekte'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'KomplettScan', '-OhneProjekte'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', (Join-Path $daten '100%'), '-Modus', 'Status'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-Ausschluesse', 'C:\waechtertest\100%'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Vorschau', '-Ids', 'PERS-1', '-BerichtPfad', '%WAECHTERTEST_GIBTESNICHT%\Bericht.json'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'ProjektScan', '-ProjektPfade', (Join-Path $daten '%WAECHTERTEST_GIBTESNICHT%'))
        )
        foreach ($argumente in $faelle) {
            $lauf = Invoke-WaechterEngineProzess -Argumente $argumente
            Assert-WaechterGleich 2 $lauf.ExitCode ('Exitcode fuer: ' + ($argumente -join ' ') + ' / stderr: ' + $lauf.Stderr)
            Assert-WaechterWahr (-not [string]::IsNullOrWhiteSpace($lauf.Stderr)) 'Fehlertext auf stderr'
            Assert-WaechterGleich 0 @($lauf.Fremdzeilen).Count 'keine Fremdzeilen'
        }
        Assert-WaechterFalsch ([System.IO.Directory]::Exists((Join-Path $script:TestOrdner $relativ))) 'relativer Datenordner nicht angelegt'
        Assert-WaechterFalsch ([System.IO.Directory]::Exists((Join-Path $daten '100%'))) 'Datenordner mit % nicht angelegt'
        foreach ($n in @('daten3', 'daten4')) { [void][System.IO.Directory]::CreateDirectory((Join-Path $daten $n)) }
        $mehrdeutig = @(
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', (Join-Path $daten 'unter.'), '-Modus', 'Status'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Vorschau', '-Ids', 'PERS-1', '-BerichtPfad', ($daten + '\Berichte.\Bericht.json')),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-Ausschluesse', ($daten + '\aus' + [char]0xA0)),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'ProjektScan', '-ProjektPfade', ($daten + '\proj \')),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', ($daten + '\daten3 \x'), '-Modus', 'Status'),
            @('-Ausgabe', 'JsonStream', '-DatenOrdner', ($daten + '\daten4..\x'), '-Modus', 'Status')
        )
        foreach ($argumente in $mehrdeutig) {
            $lauf = Invoke-WaechterEngineProzess -Argumente $argumente
            Assert-WaechterGleich 2 $lauf.ExitCode ('Exitcode fuer: ' + ($argumente -join ' ') + ' / stderr: ' + $lauf.Stderr)
            Assert-WaechterWahr ([string]$lauf.Stderr).Contains('Name nicht eindeutig') ('Grund auf stderr: ' + $lauf.Stderr)
            Assert-WaechterGleich 0 @($lauf.Fremdzeilen).Count 'keine Fremdzeilen'
        }
        Assert-WaechterFalsch ([System.IO.Directory]::Exists((Join-Path $daten 'unter'))) 'mehrdeutiger Datenordner: auch der Nachbar nicht angelegt'
        foreach ($n in @('daten3', 'daten4')) {
            Assert-WaechterFalsch ([System.IO.Directory]::Exists('\\?\' + $daten + '\' + $n + '\x')) ('beim Nachbarn ' + $n + ' nichts angelegt')
            Assert-WaechterGleich 0 ([System.IO.Directory]::GetFileSystemEntries('\\?\' + $daten + '\' + $n)).Length ('Nachbar ' + $n + ' leer')
        }
        foreach ($n in @('daten3 ', 'daten4..')) { Assert-WaechterFalsch ([System.IO.Directory]::Exists('\\?\' + $daten + '\' + $n)) ('Ordner mit dem Zeichen nicht angelegt: ' + $n) }
    } finally { Remove-WaechterTestOrdner $daten }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Nicht ladbare Moduldatei im Scan: modul fehler mit Grund, log fehler, Mittel-Fund; kann kein Modul arbeiten, Exitcode 1 ohne Bericht und ende' -Skript {
    $ordner = New-WaechterTestOrdner 'modulfehlt'
    try {
        $t = New-EngineTestDoubles -Ordner (Join-Path $ordner 'a')
        $mod = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($t.Skript), 'modules')
        $leer = Join-Path $ordner 'leer'; [void][System.IO.Directory]::CreateDirectory($leer)
        $daten = Join-Path $ordner 'daten'
        [System.IO.File]::Delete((Join-Path $mod 'System.ps1'))
        $lauf = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-ProjektPfade', $leer) -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $lauf.ExitCode ('ein Modul fehlt, die anderen laufen: Exitcode 0, stderr: ' + $lauf.Stderr)
        Assert-WaechterEreignisseGueltig $lauf 'Scan'
        $sys = @(Get-WaechterTestEreignisse $lauf 'modul' -Name 'System')
        Assert-WaechterGleich 1 $sys.Count 'genau ein modul-Ereignis fuer System (es laeuft nie)'
        Assert-WaechterGleichExakt 'fehler' ([string]$sys[0].status) 'modul.status'
        Assert-WaechterGleichExakt 'Moduldatei nicht geladen: modules\System.ps1 - Datei fehlt.' ([string]$sys[0].fehler) 'modul.fehler nennt Datei und Grund'
        $logFehler = @(Get-WaechterTestEreignisse $lauf 'log' | Where-Object { (Test-WaechterTestTextIn $_.stufe @('fehler')) -and ([string]$_.text).Contains('System.ps1') })
        Assert-WaechterWahr ($logFehler.Count -ge 1) 'log fehler fuer die Datei'
        $eng = @(Get-WaechterTestEreignisse $lauf 'fund' | Where-Object { (Test-WaechterTestTextIn $_.fund.Kategorie @('Engine-Fehler')) -and ([string]$_.fund.Ort).EndsWith('\modules\System.ps1', [System.StringComparison]::OrdinalIgnoreCase) })
        Assert-WaechterGleich 1 $eng.Count 'ENG-Fund fuer die Datei'
        Assert-WaechterGleichExakt 'Mittel' ([string]$eng[0].fund.Schwere) 'Schwere mindestens Mittel'
        foreach ($m in @('Persistenz', 'Projekte')) {
            $ev = @(Get-WaechterTestEreignisse $lauf 'modul' -Name $m)
            Assert-WaechterGleichExakt 'fertig' ([string]$ev[-1].status) ('Modul ' + $m + ' laeuft weiter')
        }
        $marker = Get-WaechterMarkerText $t.Marker
        Assert-WaechterWahr ($marker.Contains('PERSISTENZ:') -and $marker.Contains('PROJEKTE:') -and -not $marker.Contains('SYSTEM:')) ('aufgerufen: ' + $marker)
        $ende = @(Get-WaechterTestEreignisse $lauf 'ende')
        $bericht = Import-WaechterBerichtJson -Pfad ([string]$ende[0].berichtJson)
        $bModul = @($bericht.Module | Where-Object { Test-WaechterTestTextIn $_.Name @('System') })
        Assert-WaechterGleich 1 $bModul.Count 'Bericht: Modul System in der Modulliste'
        Assert-WaechterGleichExakt 'fehler' ([string]$bModul[0].Status) 'Bericht: Modul System mit Status fehler'
        Assert-WaechterWahr ([int]$ende[0].zaehlung.Mittel -ge 1) 'Zaehlung: mindestens ein Mittel-Fund'

        [System.IO.File]::Delete((Join-Path $mod 'Projekte.ps1'))
        $daten2 = Join-Path $ordner 'daten2'
        $lauf = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten2, '-Modus', 'ProjektScan', '-ProjektPfade', $leer) -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 1 $lauf.ExitCode ('ProjektScan ohne Modul Projekte: Exitcode 1, stderr: ' + $lauf.Stderr)
        Assert-WaechterWahr ([string]$lauf.Stderr).Contains('Kein Modul dieses Scans konnte geladen werden') ('stderr: ' + $lauf.Stderr)
        Assert-WaechterGleich 0 @($lauf.Fremdzeilen).Count 'keine Fremdzeilen'
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $lauf 'ende').Count 'kein ende (Exitcode 1)'
        $proj = @(Get-WaechterTestEreignisse $lauf 'modul' -Name 'Projekte')
        Assert-WaechterWahr ($proj.Count -eq 1 -and (Test-WaechterTestTextIn $proj[0].status @('fehler'))) 'modul Projekte fehler'
        Assert-WaechterFalsch ([System.IO.Directory]::Exists((Join-Path $daten2 'Berichte')) -and @([System.IO.Directory]::GetFiles((Join-Path $daten2 'Berichte'), '*.json')).Count -gt 0) 'kein Bericht'

        foreach ($n in $script:WaechterModulDateien) { $d = Join-Path $mod ($n + '.ps1'); if ([System.IO.File]::Exists($d)) { [System.IO.File]::Delete($d) } }
        $daten3 = Join-Path $ordner 'daten3'
        $lauf = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten3, '-Modus', 'Scan', '-ProjektPfade', $leer) -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 1 $lauf.ExitCode ('ohne Module: Exitcode 1, stderr: ' + $lauf.Stderr)
        Assert-WaechterWahr ([string]$lauf.Stderr).Contains('Kein Modul dieses Scans konnte geladen werden (Persistenz, System, Projekte)') ('stderr: ' + $lauf.Stderr)
        Assert-WaechterGleich 0 @($lauf.Fremdzeilen).Count 'keine Fremdzeilen'
        $e = @($lauf.Ereignisse)
        Assert-WaechterGleichExakt 'start' ([string]$e[0].typ) 'start zuerst'
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $lauf 'ende').Count 'kein ende'
        foreach ($m in @('Persistenz', 'System', 'Projekte')) {
            $ev = @(Get-WaechterTestEreignisse $lauf 'modul' -Name $m)
            Assert-WaechterGleich 1 $ev.Count ('ein modul-Ereignis fuer ' + $m)
            Assert-WaechterWahr ((Test-WaechterTestTextIn $ev[0].status @('fehler')) -and ([string]$ev[0].fehler).StartsWith('Moduldatei nicht geladen: modules\' + $m + '.ps1 - ', [System.StringComparison]::Ordinal)) ('modul ' + $m + ': ' + $ev[0].fehler)
        }
        $logFehler = @(Get-WaechterTestEreignisse $lauf 'log' | Where-Object { Test-WaechterTestTextIn $_.stufe @('fehler') })
        Assert-WaechterWahr ($logFehler.Count -ge 7) ('log fehler je Datei und zum Abbruch: ' + $logFehler.Count)
        Assert-WaechterFalsch ([System.IO.Directory]::Exists((Join-Path $daten3 'Berichte')) -and @([System.IO.Directory]::GetFiles((Join-Path $daten3 'Berichte'), '*.json')).Count -gt 0) 'kein Bericht'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Fehlende Einstiegsfunktion einer Moduldatei zaehlt wie ein Ladefehler: ein modul fehler, log fehler, Mittel-Fund; fehlt sie ueberall, Exitcode 1' -Skript {
    $ordner = New-WaechterTestOrdner 'einstieg'
    try {
        $t = New-EngineTestDoubles -Ordner (Join-Path $ordner 'a')
        $mod = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($t.Skript), 'modules')
        $m = $t.Marker.Replace("'", "''")
        $leer = Join-Path $ordner 'leer'; [void][System.IO.Directory]::CreateDirectory($leer)
        Write-WaechterTestDatei -Pfad (Join-Path $mod 'System.ps1') -Inhalt ('function Invoke-WaechterSystemAlt { param($Kontext) [System.IO.File]::AppendAllText(''' + $m + ''', ''SYSTEM-FALSCH '') }')
        Write-WaechterTestDatei -Pfad (Join-Path $mod 'Persistenz.ps1') -Inhalt "throw 'Testfehler beim Laden (harmlos)'"
        $grund = 'Einstiegsfunktion Invoke-WaechterSystem fehlt.'
        $daten = Join-Path $ordner 'daten'
        $lauf = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-ProjektPfade', $leer) -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $lauf.ExitCode ('Projekte laeuft, also Exitcode 0, stderr: ' + $lauf.Stderr)
        Assert-WaechterEreignisseGueltig $lauf 'Scan'
        $sys = @(Get-WaechterTestEreignisse $lauf 'modul' -Name 'System')
        Assert-WaechterGleich 1 $sys.Count 'genau ein modul-Ereignis fuer System (kein laeuft)'
        Assert-WaechterGleichExakt 'fehler' ([string]$sys[0].status) 'modul.status'
        Assert-WaechterGleichExakt ('Moduldatei nicht geladen: modules\System.ps1 - ' + $grund) ([string]$sys[0].fehler) 'modul.fehler wie beim Ladefehler'
        Assert-WaechterWahr ($null -ne $sys[0].dauerMs -and [long]$sys[0].dauerMs -eq 0) ('dauerMs 0: ' + $sys[0].dauerMs)
        Assert-WaechterWahr ($null -ne $sys[0].anzahl -and [long]$sys[0].anzahl -eq 0) ('anzahl 0: ' + $sys[0].anzahl)
        $eng = @(Get-WaechterTestEreignisse $lauf 'fund' | Where-Object { Test-WaechterTestTextIn $_.fund.Kategorie @('Engine-Fehler') })
        $engSys = @($eng | Where-Object { ([string]$_.fund.Ort).EndsWith('\modules\System.ps1', [System.StringComparison]::OrdinalIgnoreCase) })
        Assert-WaechterGleich 1 $engSys.Count 'ein ENG-Fund fuer System.ps1'
        Assert-WaechterGleichExakt 'Mittel' ([string]$engSys[0].fund.Schwere) 'Schwere Mittel wie beim Ladefehler'
        Assert-WaechterGleichExakt 'Moduldatei konnte nicht geladen werden: System.ps1' ([string]$engSys[0].fund.Titel) 'Titel wie beim Ladefehler'
        Assert-WaechterGleichExakt $grund ([string]$engSys[0].fund.Wert) 'Grund im Fund'
        Assert-WaechterGleich 0 @($eng | Where-Object { ([string]$_.fund.Ort).StartsWith('Engine:Modul:', [System.StringComparison]::Ordinal) }).Count 'kein Laufzeitfehler-Fund (Info) mehr'
        $logEinstieg = @(Get-WaechterTestEreignisse $lauf 'log' | Where-Object { ([string]$_.text).Contains('Einstiegsfunktion') })
        Assert-WaechterGleich 1 $logEinstieg.Count ('ein log zur Einstiegsfunktion: ' + (@($logEinstieg | ForEach-Object { [string]$_.text }) -join ' | '))
        Assert-WaechterGleichExakt 'fehler' ([string]$logEinstieg[0].stufe) 'log-Stufe fehler'
        $logText = [string]$logEinstieg[0].text
        Assert-WaechterWahr ($logText.StartsWith('Moduldatei nicht geladen: ', [System.StringComparison]::Ordinal) -and $logText.EndsWith('\modules\System.ps1 - ' + $grund, [System.StringComparison]::Ordinal)) ('log-Text: ' + $logText)
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $lauf 'log' | Where-Object { ([string]$_.text).StartsWith('Modul System', [System.StringComparison]::Ordinal) }).Count 'System laeuft nie (keine Modulzeilen)'
        $engPers = @($eng | Where-Object { ([string]$_.fund.Ort).EndsWith('\modules\Persistenz.ps1', [System.StringComparison]::OrdinalIgnoreCase) })
        Assert-WaechterGleich 1 $engPers.Count 'Persistenz.ps1: nur ein Fund'
        Assert-WaechterWahr (([string]$engPers[0].fund.Wert).Contains('Testfehler beim Laden')) ('erster Grund bleibt: ' + $engPers[0].fund.Wert)
        $pers = @(Get-WaechterTestEreignisse $lauf 'modul' -Name 'Persistenz')
        Assert-WaechterGleich 1 $pers.Count 'ein modul-Ereignis fuer Persistenz'
        Assert-WaechterWahr (([string]$pers[0].fehler).StartsWith('Moduldatei nicht geladen: modules\Persistenz.ps1 - ', [System.StringComparison]::Ordinal) -and ([string]$pers[0].fehler).Contains('Testfehler beim Laden')) ('modul Persistenz: ' + $pers[0].fehler)
        $proj = @(Get-WaechterTestEreignisse $lauf 'modul' -Name 'Projekte')
        Assert-WaechterGleichExakt 'fertig' ([string]$proj[-1].status) 'Projekte laeuft weiter'
        $marker = Get-WaechterMarkerText $t.Marker
        Assert-WaechterWahr ($marker.Contains('PROJEKTE:') -and -not $marker.Contains('SYSTEM') -and -not $marker.Contains('PERSISTENZ')) ('aufgerufen: ' + $marker)
        $ende = @(Get-WaechterTestEreignisse $lauf 'ende')
        Assert-WaechterGleich 1 $ende.Count 'ende'
        $alleEv = @($lauf.Ereignisse)
        Assert-WaechterGleichExakt 'Scan unvollstaendig: nicht geladen: Persistenz, System' ([string]$alleEv[$alleEv.Count - 2].text) 'Abschlusszeile direkt vor ende (beide nie gelaufen)'
        $bericht = Import-WaechterBerichtJson -Pfad ([string]$ende[0].berichtJson)
        $bModul = @($bericht.Module | Where-Object { Test-WaechterTestTextIn $_.Name @('System') })
        Assert-WaechterGleich 1 $bModul.Count 'Bericht: Modul System in der Modulliste'
        Assert-WaechterGleichExakt 'fehler' ([string]$bModul[0].Status) 'Bericht: Status fehler'
        Assert-WaechterGleich 0 ([long]$bModul[0].DauerMs) 'Bericht: DauerMs 0'
        Assert-WaechterGleichExakt ('Moduldatei nicht geladen: modules\System.ps1 - ' + $grund) ([string]$bModul[0].Fehler) 'Bericht: Grund'

        $st = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Status') -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $st.ExitCode ('Status-Exitcode, stderr: ' + $st.Stderr)
        Assert-WaechterEreignisseGueltig $st 'Status'
        $stLog = @(Get-WaechterTestEreignisse $st 'log' | Where-Object { (Test-WaechterTestTextIn $_.stufe @('fehler')) -and ([string]$_.text).EndsWith('\modules\System.ps1 - ' + $grund, [System.StringComparison]::Ordinal) })
        Assert-WaechterGleich 1 $stLog.Count 'Status: log fehler fuer die Datei ohne Einstiegsfunktion'

        foreach ($n in @('Persistenz', 'System', 'Projekte')) { Write-WaechterTestDatei -Pfad (Join-Path $mod ($n + '.ps1')) -Inhalt ('# Test-Double ohne Einstiegsfunktion (' + $n + ')') }
        $daten2 = Join-Path $ordner 'daten2'
        $lauf = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten2, '-Modus', 'Scan', '-ProjektPfade', $leer) -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 1 $lauf.ExitCode ('ohne Einstiegsfunktionen: Exitcode 1, stderr: ' + $lauf.Stderr)
        Assert-WaechterWahr ([string]$lauf.Stderr).Contains('Kein Modul dieses Scans konnte geladen werden (Persistenz, System, Projekte)') ('stderr: ' + $lauf.Stderr)
        Assert-WaechterGleich 0 @($lauf.Fremdzeilen).Count 'keine Fremdzeilen'
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $lauf 'ende').Count 'kein ende'
        $eng = @(Get-WaechterTestEreignisse $lauf 'fund' | Where-Object { Test-WaechterTestTextIn $_.fund.Kategorie @('Engine-Fehler') })
        foreach ($n in @('Persistenz', 'System', 'Projekte')) {
            $ev = @(Get-WaechterTestEreignisse $lauf 'modul' -Name $n)
            Assert-WaechterGleich 1 $ev.Count ('ein modul-Ereignis fuer ' + $n)
            Assert-WaechterGleichExakt ('Moduldatei nicht geladen: modules\' + $n + '.ps1 - Einstiegsfunktion Invoke-Waechter' + $n + ' fehlt.') ([string]$ev[0].fehler) ('modul ' + $n)
            Assert-WaechterWahr ($null -ne $ev[0].dauerMs -and [long]$ev[0].dauerMs -eq 0) ('dauerMs 0 fuer ' + $n)
            $f = @($eng | Where-Object { ([string]$_.fund.Ort).EndsWith('\modules\' + $n + '.ps1', [System.StringComparison]::OrdinalIgnoreCase) })
            Assert-WaechterWahr ($f.Count -eq 1 -and (Test-WaechterTestTextIn $f[0].fund.Schwere @('Mittel'))) ('Mittel-Fund fuer ' + $n + '.ps1')
        }
        Assert-WaechterFalsch ([System.IO.Directory]::Exists((Join-Path $daten2 'Berichte')) -and @([System.IO.Directory]::GetFiles((Join-Path $daten2 'Berichte'), '*.json')).Count -gt 0) 'kein Bericht'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'break/continue auf oberster Ebene einer Moduldatei ist nur fuer diese Datei ein Ladefehler, alle anderen laden normal und der Lauf endet mit ende' -Skript {
    $ordner = New-WaechterTestOrdner 'vorzeitig'
    try {
        $t = New-EngineTestDoubles -Ordner (Join-Path $ordner 'a')
        $mod = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($t.Skript), 'modules')
        $m = $t.Marker.Replace("'", "''")
        $leer = Join-Path $ordner 'leer'; [void][System.IO.Directory]::CreateDirectory($leer)
        Write-WaechterTestDatei -Pfad (Join-Path $mod 'Persistenz.ps1') -Inhalt ("break`r`nfunction Invoke-WaechterPersistenz { param(`$Kontext) [System.IO.File]::AppendAllText('" + $m + "', 'PERSISTENZ ') }")
        Write-WaechterTestDatei -Pfad (Join-Path $mod 'System.ps1') -Inhalt ("continue`r`nfunction Invoke-WaechterSystem { param(`$Kontext) [System.IO.File]::AppendAllText('" + $m + "', 'SYSTEM ') }")
        Write-WaechterTestDatei -Pfad (Join-Path $mod 'Bibliotheken.ps1') -Inhalt "break WaechterTestFremd"
        Write-WaechterTestDatei -Pfad (Join-Path $mod 'Bericht.ps1') -Inhalt ("[System.IO.File]::AppendAllText('" + $m + "', 'BERICHT-GELADEN ')")
        $vorzeitig = 'Datei beendet das Laden vorzeitig (break oder continue auf oberster Ebene).'
        $daten = Join-Path $ordner 'daten'
        $lauf = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-ProjektPfade', $leer) -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $lauf.ExitCode ('Projekte laeuft, also Exitcode 0, stderr: ' + $lauf.Stderr)
        Assert-WaechterEreignisseGueltig $lauf 'Scan'
        Assert-WaechterGleich 0 @($lauf.Fremdzeilen).Count 'keine Fremdzeilen'
        $e = @($lauf.Ereignisse)
        Assert-WaechterGleichExakt 'ende' ([string]$e[$e.Count - 1].typ) 'der Lauf endet mit ende'
        foreach ($n in @('Persistenz', 'System')) {
            $ev = @(Get-WaechterTestEreignisse $lauf 'modul' -Name $n)
            Assert-WaechterGleich 1 $ev.Count ('genau ein modul-Ereignis fuer ' + $n + ' (kein laeuft)')
            Assert-WaechterGleichExakt ('Moduldatei nicht geladen: modules\' + $n + '.ps1 - ' + $vorzeitig) ([string]$ev[0].fehler) ('modul ' + $n)
            Assert-WaechterWahr ((Test-WaechterTestTextIn $ev[0].status @('fehler')) -and $null -ne $ev[0].dauerMs -and [long]$ev[0].dauerMs -eq 0) ('fehler mit dauerMs 0: ' + $n)
        }
        $proj = @(Get-WaechterTestEreignisse $lauf 'modul' -Name 'Projekte')
        Assert-WaechterGleichExakt 'laeuft|fertig' (@($proj | ForEach-Object { [string]$_.status }) -join '|') 'Projekte laeuft normal'
        $eng = @(Get-WaechterTestEreignisse $lauf 'fund' | Where-Object { Test-WaechterTestTextIn $_.fund.Kategorie @('Engine-Fehler') })
        foreach ($n in @('Persistenz', 'System', 'Bibliotheken')) {
            $f = @($eng | Where-Object { ([string]$_.fund.Ort).EndsWith('\modules\' + $n + '.ps1', [System.StringComparison]::OrdinalIgnoreCase) })
            Assert-WaechterWahr ($f.Count -eq 1 -and (Test-WaechterTestTextIn $f[0].fund.Schwere @('Mittel'))) ('ein Mittel-Fund fuer ' + $n + '.ps1')
            Assert-WaechterGleichExakt $vorzeitig ([string]$f[0].fund.Wert) ('Grund im Fund fuer ' + $n + '.ps1')
        }
        Assert-WaechterGleich 3 $eng.Count ('nur diese drei Ladefehler: ' + (@($eng | ForEach-Object { [string]$_.fund.Ort }) -join ' | '))
        $logs = @(Get-WaechterTestEreignisse $lauf 'log')
        Assert-WaechterGleich 3 @($logs | Where-Object { (Test-WaechterTestTextIn $_.stufe @('fehler')) -and ([string]$_.text).EndsWith($vorzeitig, [System.StringComparison]::Ordinal) }).Count 'ein log fehler je Datei'
        Assert-WaechterGleich 0 @($logs | Where-Object { ([string]$_.text).Contains('Unbekannte Datei') }).Count ('keine Datei der festen Liste gilt als unbekannt: ' + (@($logs | ForEach-Object { [string]$_.text }) -join ' | '))
        $marker = Get-WaechterMarkerText $t.Marker
        Assert-WaechterWahr ($marker.Contains('PROJEKTE:') -and $marker.Contains('BERICHT-GELADEN')) ('Dateien nach den Abbruechen laden normal: ' + $marker)
        Assert-WaechterFalsch ($marker.Contains('PERSISTENZ') -or $marker.Contains('SYSTEM')) ('Code hinter break/continue laeuft nie: ' + $marker)
        Assert-WaechterWahr ((Test-WaechterTestTextIn $e[$e.Count - 2].typ @('log')) -and (Test-WaechterTestTextIn $e[$e.Count - 2].stufe @('warnung'))) 'direkt vor ende ein log warnung'
        Assert-WaechterGleichExakt 'Scan unvollstaendig: nicht geladen: Persistenz, System' ([string]$e[$e.Count - 2].text) 'Abschlusszeile'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Abschlusszeile: ein Scan mit Modul fehler meldet direkt vor ende genau einmal "Scan unvollstaendig", ohne Modul fehler gibt es keine Zeile' -Skript {
    $ordner = New-WaechterTestOrdner 'abschluss'
    try {
        $t = New-EngineTestDoubles -Ordner (Join-Path $ordner 'a')
        $mod = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($t.Skript), 'modules')
        $leer = Join-Path $ordner 'leer'; [void][System.IO.Directory]::CreateDirectory($leer)
        $daten = Join-Path $ordner 'daten'
        Write-WaechterTestDatei -Pfad (Join-Path $mod 'Persistenz.ps1') -Inhalt "throw 'Testfehler beim Laden (harmlos)'"
        Write-WaechterTestDatei -Pfad (Join-Path $mod 'System.ps1') -Inhalt "function Invoke-WaechterSystem { param(`$Kontext) throw 'Testfehler zur Laufzeit (harmlos)' }"
        $zeile = 'Scan unvollstaendig: nicht geladen: Persistenz; abgebrochen: System'
        $istZeile = { param($Ereignis) return ([string]$Ereignis.text).StartsWith('Scan unvollstaendig', [System.StringComparison]::Ordinal) }

        $lauf = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-ProjektPfade', $leer, '-OhneBericht') -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $lauf.ExitCode ('Exitcode 0, stderr: ' + $lauf.Stderr)
        Assert-WaechterEreignisseGueltig $lauf 'Scan'
        Assert-WaechterGleichExakt 'fehler' ([string]@(Get-WaechterTestEreignisse $lauf 'modul' -Name 'Persistenz')[-1].status) 'Vorbedingung: Persistenz fehler'
        Assert-WaechterGleichExakt 'laeuft|fehler' (@(Get-WaechterTestEreignisse $lauf 'modul' -Name 'System' | ForEach-Object { [string]$_.status }) -join '|') 'Vorbedingung: System laeuft, dann fehler'
        Assert-WaechterGleichExakt 'laeuft|fertig' (@(Get-WaechterTestEreignisse $lauf 'modul' -Name 'Projekte' | ForEach-Object { [string]$_.status }) -join '|') 'Vorbedingung: Projekte fertig'
        $e = @($lauf.Ereignisse)
        $vor = $e[$e.Count - 2]
        Assert-WaechterWahr ((Test-WaechterTestTextIn $vor.typ @('log')) -and (Test-WaechterTestTextIn $vor.stufe @('warnung'))) ('direkt vor ende ein log warnung: ' + (ConvertTo-Json -InputObject $vor -Compress))
        Assert-WaechterGleichExakt $zeile ([string]$vor.text) 'Text der Abschlusszeile'
        Assert-WaechterGleich 1 @(Get-WaechterTestEreignisse $lauf 'log' | Where-Object { & $istZeile $_ }).Count 'genau eine Abschlusszeile'
        $logs = @(Get-WaechterTestEreignisse $lauf 'log')
        $sysZeile = @($logs | Where-Object { ([string]$_.text).StartsWith('Modul System: 0 Fund(e) in ', [System.StringComparison]::Ordinal) })
        Assert-WaechterWahr ($sysZeile.Count -eq 1 -and (Test-WaechterTestTextIn $sysZeile[0].stufe @('warnung'))) ('Modulzeile System als log warnung: ' + (ConvertTo-Json -InputObject $sysZeile -Compress))
        $sysFehler = [string[]]@($logs | Where-Object { (Test-WaechterTestTextIn $_.stufe @('fehler')) -and ([string]$_.text).StartsWith('Modul System: ', [System.StringComparison]::Ordinal) } | ForEach-Object { [string]$_.text })
        Assert-WaechterWahr ($sysFehler.Length -eq 1 -and $sysFehler[0].StartsWith('Modul System: Testfehler zur Laufzeit (harmlos)', [System.StringComparison]::Ordinal)) ('genau ein log fehler fuer System, der Fehler selbst: ' + ($sysFehler -join ' / '))
        $projZeile = @($logs | Where-Object { ([string]$_.text).StartsWith('Modul Projekte: ', [System.StringComparison]::Ordinal) -and ([string]$_.text).Contains(' Fund(e) in ') })
        Assert-WaechterWahr ($projZeile.Count -eq 1 -and (Test-WaechterTestTextIn $projZeile[0].stufe @('info'))) ('Modulzeile Projekte (fertig) bleibt info: ' + (ConvertTo-Json -InputObject $projZeile -Compress))

        $kon = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Modus', 'Scan', '-OhneBericht', '-KeineFragen', '-DatenOrdner', $daten, '-ProjektPfade', $leer) -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $kon.ExitCode ('Konsole: Exitcode 0, stderr: ' + $kon.Stderr)
        $zeilen = [string[]]@($kon.Zeilen)
        $stelleWarn = -1; $stelleZus = -1; $anzahlWarn = 0; $modulWarn = 0; $modulFehl = 0
        for ($i = 0; $i -lt $zeilen.Length; $i++) {
            if ([string]::Equals($zeilen[$i], '[WARN] ' + $zeile, [System.StringComparison]::Ordinal)) { $anzahlWarn++; $stelleWarn = $i }
            if ($stelleZus -lt 0 -and $zeilen[$i].Contains('Zusammenfassung')) { $stelleZus = $i }
            if ($zeilen[$i].StartsWith('[WARN] Modul System: 0 Fund(e) in ', [System.StringComparison]::Ordinal)) { $modulWarn++ }
            if ($zeilen[$i].StartsWith('[FEHL] Modul System: 0 Fund(e) in ', [System.StringComparison]::Ordinal)) { $modulFehl++ }
        }
        Assert-WaechterGleich 1 $anzahlWarn ('Konsole: genau eine Zeile [WARN] ' + $zeile + ': ' + ($zeilen -join ' / '))
        Assert-WaechterWahr ($stelleZus -ge 0 -and $stelleWarn -gt $stelleZus) ('Konsole: nach der Zusammenfassung (' + $stelleZus + ' < ' + $stelleWarn + ')')
        Assert-WaechterWahr ($modulWarn -eq 1 -and $modulFehl -eq 0) ('Konsole: Modulzeile System als [WARN] (' + $modulWarn + '), nicht [FEHL] (' + $modulFehl + ')')

        $pl = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'ProjektScan', '-ProjektPfade', $leer, '-OhneBericht') -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $pl.ExitCode ('ProjektScan: Exitcode 0, stderr: ' + $pl.Stderr)
        Assert-WaechterEreignisseGueltig $pl 'ProjektScan'
        Assert-WaechterWahr (@(Get-WaechterTestEreignisse $pl 'log' | Where-Object { (Test-WaechterTestTextIn $_.stufe @('fehler')) -and ([string]$_.text).Contains('Persistenz.ps1') }).Count -eq 1) 'Vorbedingung: Ladefehler von Persistenz.ps1 gemeldet'
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $pl 'log' | Where-Object { & $istZeile $_ }).Count 'ProjektScan ohne Modul fehler: keine Abschlusszeile'

        Write-WaechterTestDatei -Pfad (Join-Path $mod 'System.ps1') -Inhalt "throw 'Testfehler beim Laden (harmlos)'"
        Write-WaechterTestDatei -Pfad (Join-Path $mod 'Projekte.ps1') -Inhalt "throw 'Testfehler beim Laden (harmlos)'"
        $keins = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-ProjektPfade', $leer, '-OhneBericht') -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 1 $keins.ExitCode ('kein Modul nutzbar: Exitcode 1, stderr: ' + $keins.Stderr)
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $keins 'ende').Count 'kein ende'
        Assert-WaechterGleich 3 @(Get-WaechterTestEreignisse $keins 'modul').Count 'Vorbedingung: je Modul ein modul fehler'
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $keins 'log' | Where-Object { & $istZeile $_ }).Count 'keine Abschlusszeile ohne ende'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Konsole: Scan -OhneBericht laeuft fehlerfrei' -Skript {
    $daten = New-WaechterTestOrdner 'daten-konsole'
    try {
        $lauf = Invoke-WaechterEngineProzess -Argumente @('-Modus', 'Scan', '-OhneBericht', '-Schnell', '-KeineFragen', '-DatenOrdner', $daten, '-ProjektPfade', $daten)
        Assert-WaechterGleich 0 $lauf.ExitCode ('Exitcode, stderr: ' + $lauf.Stderr)
        Assert-WaechterWahr (($lauf.Zeilen -join "`n").Contains('Zusammenfassung')) 'Zusammenfassung ausgegeben'
        Assert-WaechterGleich 0 @($lauf.Ereignisse).Count 'keine Ereignisse im Konsolenmodus'
        Assert-WaechterFalsch ([System.IO.Directory]::Exists((Join-Path $daten 'Berichte'))) 'kein Bericht mit -OhneBericht'
    } finally { Remove-WaechterTestOrdner $daten }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Nicht abbrechende Fehler im Modulcode als log warnung (erster mit Datei/Zeile, weitere gezaehlt), Funde unveraendert' -Skript {
    $ordner = New-WaechterTestOrdner 'fehlerstrom'
    try {
        $t = New-EngineTestDoubles -Ordner $ordner
        $fehlt = Join-Path $ordner 'fehlt\nicht-da.txt'
        $fund = { param([string]$N) ('    New-WaechterFund -Modul System -Kategorie Test -Schwere Mittel -Titel ''Fehlerstrom ' + $N + ''' -Beschreibung ''B'' -Ort ''HKCU:\Software\WaechterTest\Fehlerstrom' + $N + ''' -Name ''W'' -Wert ''Write-Output test''') }
        Write-WaechterTestDatei -Pfad (Join-Path (Split-Path -Parent $t.Skript) 'modules\System.ps1') -Inhalt ((@(
            'function Invoke-WaechterSystem {'
            '    param($Kontext)'
            (& $fund 'A')
            '    Write-Error ''WAECHTERTEST-FEHLERSTROM-1'''
            ('    $null = Get-Item -LiteralPath ''' + $fehlt.Replace("'", "''") + '''')
            '    Invoke-WaechterPruefung -Pruefung ''Fehlerstrom-Test'' -Block { Write-Error ''WAECHTERTEST-FEHLERSTROM-3'' }'
            (& $fund 'B')
            '}'
        ) -join "`r`n"))
        $daten = Join-Path $ordner 'daten'
        $lauf = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-Schnell', '-OhneProjekte') -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $lauf.ExitCode ('Exitcode, stderr: ' + $lauf.Stderr)
        Assert-WaechterEreignisseGueltig $lauf 'Scan'
        $mods = @(Get-WaechterTestEreignisse $lauf 'modul' -Name 'System')
        Assert-WaechterGleichExakt 'fertig' $mods[$mods.Count - 1].status 'Modul laeuft durch (nicht abbrechende Fehler)'
        Assert-WaechterGleich 2 $mods[$mods.Count - 1].anzahl 'beide Funde gezaehlt'
        $funde = @(Get-WaechterTestEreignisse $lauf 'fund' | Where-Object { ([string]$_.fund.Ort).StartsWith('HKCU:\Software\WaechterTest\Fehlerstrom', [System.StringComparison]::Ordinal) })
        Assert-WaechterGleichExakt 'HKCU:\Software\WaechterTest\FehlerstromA|HKCU:\Software\WaechterTest\FehlerstromB' (@($funde | ForEach-Object { [string]$_.fund.Ort }) -join '|') 'Funde unveraendert und in Reihenfolge'
        $warnungen = @(Get-WaechterTestEreignisse $lauf 'log' | Where-Object { Test-WaechterTestTextIn $_.stufe @('warnung') } | ForEach-Object { [string]$_.text })
        $alle = $warnungen -join ' / '
        $erste = @($warnungen | Where-Object { $_.StartsWith('Modul System: ', [System.StringComparison]::Ordinal) -and $_.Contains('WAECHTERTEST-FEHLERSTROM-1 (System.ps1, Zeile 4)') -and -not $_.Contains('insgesamt') })
        Assert-WaechterGleich 1 $erste.Count ('erster Fehler sofort mit Meldung, Datei und Zeile im Modul: ' + $alle)
        $summe = @($warnungen | Where-Object { $_.StartsWith('Modul System: ', [System.StringComparison]::Ordinal) -and $_.Contains('insgesamt 2 ') })
        Assert-WaechterGleich 1 $summe.Count ('weitere gezaehlt (ohne den Fehler in Invoke-WaechterPruefung): ' + $alle)
        Assert-WaechterFalsch ($alle.Contains('nicht-da.txt')) ('weitere Fehler nur gezaehlt, nicht einzeln: ' + $alle)
        Assert-WaechterGleich 1 @($warnungen | Where-Object { $_.Contains('WAECHTERTEST-FEHLERSTROM-3') }).Count ('Fehler in Invoke-WaechterPruefung genau einmal gemeldet: ' + $alle)
        Assert-WaechterFalsch ([string]$lauf.Stderr).Contains('WAECHTERTEST-FEHLERSTROM') ('nicht mehr nur auf stderr: ' + $lauf.Stderr)
        $e = @($lauf.Ereignisse)
        $bericht = Import-WaechterJson -Pfad $e[$e.Count - 1].berichtJson
        $sys = @($bericht.Module | Where-Object { Test-WaechterTestTextIn $_.Name @('System') })
        Assert-WaechterGleich 1 $sys.Count 'Modul System im Bericht'
        Assert-WaechterGleich 2 ([int]$sys[0].PruefFehler) 'PruefFehler im Bericht'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Abbrechender Fehler im Modulcode ausserhalb von Invoke-WaechterPruefung: Warnung wie dort, PruefFehler, Modulstatus fehler, Funde davor bleiben' -Skript {
    $ordner = New-WaechterTestOrdner 'abbruch'
    try {
        $t = New-EngineTestDoubles -Ordner $ordner
        $fund = { param([string]$N) ('    New-WaechterFund -Modul System -Kategorie Test -Schwere Mittel -Titel ''Abbruch ' + $N + ''' -Beschreibung ''B'' -Ort ''HKCU:\Software\WaechterTest\Abbruch' + $N + ''' -Name ''W'' -Wert ''Write-Output test''') }
        Write-WaechterTestDatei -Pfad (Join-Path (Split-Path -Parent $t.Skript) 'modules\System.ps1') -Inhalt ((@(
            'function Invoke-WaechterSystem {'
            '    param($Kontext)'
            (& $fund 'A')
            '    Write-Error ''WAECHTERTEST-STROM'''
            '    throw ''WAECHTERTEST-ABBRUCH'''
            (& $fund 'B')
            '}'
        ) -join "`r`n"))
        $daten = Join-Path $ordner 'daten'
        $lauf = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-Schnell', '-OhneProjekte') -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $lauf.ExitCode ('Exitcode (ein Modulfehler beendet den Lauf nicht), stderr: ' + $lauf.Stderr)
        Assert-WaechterEreignisseGueltig $lauf 'Scan'
        $mods = @(Get-WaechterTestEreignisse $lauf 'modul' -Name 'System')
        $modEnde = $mods[$mods.Count - 1]
        Assert-WaechterGleichExakt 'fehler' $modEnde.status 'Modulstatus fehler'
        Assert-WaechterGleich 1 ([int]$modEnde.anzahl) 'Fund vor dem Abbruch gezaehlt'
        Assert-WaechterGleichExakt 'WAECHTERTEST-ABBRUCH (System.ps1, Zeile 5)' ([string]$modEnde.fehler) 'modul.fehler mit Datei und Zeile im Modul'
        $funde = @(Get-WaechterTestEreignisse $lauf 'fund' | Where-Object { ([string]$_.fund.Ort).StartsWith('HKCU:\Software\WaechterTest\Abbruch', [System.StringComparison]::Ordinal) })
        Assert-WaechterGleichExakt 'HKCU:\Software\WaechterTest\AbbruchA' (@($funde | ForEach-Object { [string]$_.fund.Ort }) -join '|') 'Fund davor bleibt, danach keiner'
        $logs = @(Get-WaechterTestEreignisse $lauf 'log')
        $warnungen = @($logs | Where-Object { Test-WaechterTestTextIn $_.stufe @('warnung') } | ForEach-Object { [string]$_.text })
        $alle = $warnungen -join ' / '
        $erwartet = "Pruefung 'Modul System' fehlgeschlagen: WAECHTERTEST-ABBRUCH (System.ps1, Zeile 5)"
        Assert-WaechterGleich 1 @($warnungen | Where-Object { [string]::Equals($_, $erwartet, [System.StringComparison]::Ordinal) }).Count ('Warnung im Text von Invoke-WaechterPruefung: ' + $alle)
        Assert-WaechterGleich 1 @($warnungen | Where-Object { $_.Contains('WAECHTERTEST-STROM (System.ps1, Zeile 4)') }).Count ('nicht abbrechender Fehler davor ebenfalls gemeldet: ' + $alle)
        $fehler = @($logs | Where-Object { Test-WaechterTestTextIn $_.stufe @('fehler') } | ForEach-Object { [string]$_.text })
        Assert-WaechterGleich 1 @($fehler | Where-Object { $_.StartsWith('Modul System: WAECHTERTEST-ABBRUCH', [System.StringComparison]::Ordinal) }).Count ('log fehler wie bisher: ' + ($fehler -join ' / '))
        Assert-WaechterGleich 1 @($fehler | Where-Object { $_.StartsWith('Modul System: ', [System.StringComparison]::Ordinal) }).Count ('genau ein log fehler fuer das Modul: ' + ($fehler -join ' / '))
        Assert-WaechterGleich 1 @($warnungen | Where-Object { $_.StartsWith('Modul System: 1 Fund(e) in ', [System.StringComparison]::Ordinal) }).Count ('Modulzeile als log warnung: ' + $alle)
        $eng = @(Get-WaechterTestEreignisse $lauf 'fund' | Where-Object { (Test-WaechterTestTextIn $_.fund.Ort @('Engine:Modul:System')) -and ([string]$_.fund.Wert).Contains('WAECHTERTEST-ABBRUCH') })
        Assert-WaechterGleich 1 $eng.Count 'ENG-Fund fuer den Abbruch'
        $e = @($lauf.Ereignisse)
        $bericht = Import-WaechterJson -Pfad $e[$e.Count - 1].berichtJson
        $sys = @($bericht.Module | Where-Object { Test-WaechterTestTextIn $_.Name @('System') })
        Assert-WaechterGleich 1 $sys.Count 'Modul System im Bericht'
        Assert-WaechterGleich 1 ([int]$sys[0].PruefFehler) 'PruefFehler: ein Eintrag fuer den Abbruch'
        Assert-WaechterGleichExakt 'fehler' ([string]$sys[0].Status) 'Status im Bericht'
        Assert-WaechterFalsch ([string]$lauf.Stderr).Contains('WAECHTERTEST-') ('nicht nur auf stderr: ' + $lauf.Stderr)
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Scan -OhneProjekte: kein Modul Projekte, Standard-Projektordner werden nicht gelesen' -Skript {
    $ordner = New-WaechterTestOrdner 'ohneprojekte'
    try {
        $t = New-EngineTestDoubles -Ordner $ordner
        $daten = Join-Path $ordner 'daten'
        $lauf = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-Schnell', '-OhneProjekte') -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $lauf.ExitCode ('Exitcode, stderr: ' + $lauf.Stderr)
        Assert-WaechterEreignisseGueltig $lauf 'Scan'
        $e = @($lauf.Ereignisse)
        Assert-WaechterGleichExakt 'Persistenz|System' (@($e[0].module) -join '|') 'start.module ohne Projekte'
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $lauf 'modul' -Name 'Projekte').Count 'kein modul-Ereignis fuer Projekte'
        $aufrufe = Get-WaechterMarkerText $t.Marker
        Assert-WaechterFalsch ($aufrufe.Contains('PROJEKTE:')) ('Invoke-WaechterProjekte aufgerufen: ' + $aufrufe)
        Assert-WaechterFalsch ($aufrufe.Contains('STANDARD-PROJEKTORDNER-GELESEN')) ('Standard-Projektordner ermittelt: ' + $aufrufe)
        Assert-WaechterWahr ($aufrufe.Contains('PERSISTENZ: ') -and $aufrufe.Contains('SYSTEM: ')) ('andere Module sehen keine Projektordner: ' + $aufrufe)
        $ende = $e[$e.Count - 1]
        $bericht = Import-WaechterJson -Pfad $ende.berichtJson
        Assert-WaechterGleich 0 @($bericht.ProjektPfade).Count 'Bericht ohne Projektordner'
        Assert-WaechterGleichExakt 'Scan' $bericht.Modus 'Bericht.Modus'

        [System.IO.File]::Delete($t.Marker)
        $mit = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-Schnell', '-OhneBericht') -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $mit.ExitCode ('Exitcode Gegenprobe, stderr: ' + $mit.Stderr)
        Assert-WaechterGleichExakt 'Persistenz|System|Projekte' (@(@($mit.Ereignisse)[0].module) -join '|') 'Gegenprobe start.module'
        $aufrufe = Get-WaechterMarkerText $t.Marker
        Assert-WaechterWahr ($aufrufe.Contains('STANDARD-PROJEKTORDNER-GELESEN') -and $aufrufe.Contains('PROJEKTE:')) ('Gegenprobe: ' + $aufrufe)
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'KomplettScan: nur Bibliothekswurzel - Projekte wird nicht aufgerufen, nur ein modul-Ereignis fertig' -Skript {
    $ordner = New-WaechterTestOrdner 'komplett-bib'
    try {
        $t = New-EngineTestDoubles -Ordner $ordner
        $daten = Join-Path $ordner 'daten'
        $lauf = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'KomplettScan', '-MitDefender') -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $lauf.ExitCode ('Exitcode, stderr: ' + $lauf.Stderr)
        Assert-WaechterEreignisseGueltig $lauf 'KomplettScan'
        $e = @($lauf.Ereignisse)
        Assert-WaechterGleichExakt 'Projekte|Bibliotheken' (@($e[0].module) -join '|') 'start.module'
        $proj = @(Get-WaechterTestEreignisse $lauf 'modul' -Name 'Projekte')
        Assert-WaechterGleich 1 $proj.Count 'genau ein modul-Ereignis fuer Projekte'
        Assert-WaechterGleichExakt 'fertig' $proj[0].status 'Projekte sofort fertig'
        Assert-WaechterGleich 0 ([int]$proj[0].anzahl) 'Projekte anzahl 0'
        $bibEreignisse = @(Get-WaechterTestEreignisse $lauf 'modul' -Name 'Bibliotheken')
        Assert-WaechterGleich 2 $bibEreignisse.Count 'Bibliotheken: laeuft und fertig'
        Assert-WaechterGleichExakt 'fertig' $bibEreignisse[1].status 'Bibliotheken fertig'
        $aufrufe = Get-WaechterMarkerText $t.Marker
        Assert-WaechterFalsch ($aufrufe.Contains('PROJEKTE:')) ('Invoke-WaechterProjekte aufgerufen: ' + $aufrufe)
        Assert-WaechterFalsch ($aufrufe.Contains('STANDARD-PROJEKTORDNER-GELESEN')) ('Standard-Projektordner ermittelt: ' + $aufrufe)
        Assert-WaechterWahr ($aufrufe.Contains('WURZELN: ')) ('Wurzeln ohne -ProjektPfade ermittelt: ' + $aufrufe)
        Assert-WaechterWahr ($aufrufe.Contains('BIBLIOTHEKEN:' + $t.BibWurzel + '|DEFENDER:True|MODUS:KomplettScan ')) ('Kontext fuer Bibliotheken: ' + $aufrufe)
        $ende = $e[$e.Count - 1]
        Assert-WaechterWahr ([System.IO.File]::Exists($ende.berichtJson)) 'Bericht wie bei Scan'
        $bericht = Import-WaechterJson -Pfad $ende.berichtJson
        Assert-WaechterGleichExakt 'KomplettScan' $bericht.Modus 'Bericht.Modus'
        Assert-WaechterGleich 0 @($bericht.ProjektPfade).Count 'keine Projektwurzel im Bericht'
        Assert-WaechterGleichExakt $t.BibWurzel (@($bericht.BibliotheksWurzeln) -join '|') 'Bericht.BibliotheksWurzeln'
        Assert-WaechterWahr ($bericht.MitDefender -is [bool] -and $bericht.MitDefender) 'Bericht.MitDefender'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'KomplettScan: Projektwurzeln - Projekte und Bibliotheken mit den Wurzeln, ohne -MitDefender' -Skript {
    $ordner = New-WaechterTestOrdner 'komplett-proj'
    try {
        $t = New-EngineTestDoubles -Ordner $ordner
        $daten = Join-Path $ordner 'daten'
        $p1 = Join-Path $ordner 'repo1'; $p2 = Join-Path $ordner 'repo2'
        foreach ($p in @($p1, $p2)) { [void][System.IO.Directory]::CreateDirectory($p) }
        $lauf = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'KomplettScan', '-ProjektPfade', ($p1 + '|' + $p2), '-OhneBericht') -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $lauf.ExitCode ('Exitcode, stderr: ' + $lauf.Stderr)
        Assert-WaechterEreignisseGueltig $lauf 'KomplettScan'
        foreach ($m in @('Projekte', 'Bibliotheken')) {
            $mods = @(Get-WaechterTestEreignisse $lauf 'modul' -Name $m)
            Assert-WaechterGleich 2 $mods.Count ('laeuft und fertig fuer ' + $m)
            Assert-WaechterGleichExakt 'fertig' $mods[1].status ($m + ' fertig')
        }
        $aufrufe = Get-WaechterMarkerText $t.Marker
        Assert-WaechterWahr ($aufrufe.Contains('WURZELN:' + $p1 + ';' + $p2 + ' ')) ('Wurzeln mit -ProjektPfade: ' + $aufrufe)
        Assert-WaechterWahr ($aufrufe.Contains('PROJEKTE:' + $p1 + ';' + $p2 + ' ')) ('Projekte mit den Projektwurzeln: ' + $aufrufe)
        Assert-WaechterWahr ($aufrufe.Contains('BIBLIOTHEKEN:' + $p1 + ';' + $p2 + ';' + $t.BibWurzel + '|DEFENDER:False|MODUS:KomplettScan ')) ('Bibliotheken mit allen Wurzeln: ' + $aufrufe)
        Assert-WaechterFalsch ($aufrufe.Contains('STANDARD-PROJEKTORDNER-GELESEN')) 'Standard-Projektordner nicht ermittelt'
        $ende = @($lauf.Ereignisse)[-1]
        Assert-WaechterWahr ($null -eq $ende.berichtJson -and $null -eq $ende.berichtHtml) '-OhneBericht: Berichtspfade null'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'KomplettScan: Bibliotheken.ps1 nicht ladbar - Projekte laeuft mit Ersatz-Wurzeln, Exitcode 0; auch Projekte nicht ladbar: Exitcode 1' -Skript {
    $ordner = New-WaechterTestOrdner 'komplett-fehlt'
    $teil = 'Moduldatei nicht geladen: modules\Bibliotheken.ps1 - '
    $folge = '; Bibliotheken, NuGet-Pakete und Erweiterungen werden nicht geprueft.'
    $warnungStandard = 'KomplettScan eingeschraenkt: modules\Bibliotheken.ps1 ist nicht nutzbar. Projekte prueft nur die Standard-Projektordner' + $folge
    $pruefe = {
        param($Lauf, [string]$Fall, [string]$Grund, [string]$Warnung, [string]$Marker, [string]$ProjekteMit)
        Assert-WaechterGleich 0 $Lauf.ExitCode ($Fall + ': Exitcode 0, stderr: ' + $Lauf.Stderr)
        Assert-WaechterEreignisseGueltig $Lauf 'KomplettScan'
        $e = @($Lauf.Ereignisse)
        Assert-WaechterGleichExakt 'start' ([string]$e[0].typ) ($Fall + ': start zuerst')
        Assert-WaechterGleichExakt 'Projekte|Bibliotheken' (@($e[0].module) -join '|') ($Fall + ': start.module')
        Assert-WaechterGleichExakt 'ende' ([string]$e[$e.Count - 1].typ) ($Fall + ': ende zuletzt')
        Assert-WaechterWahr ((Test-WaechterTestTextIn $e[$e.Count - 2].typ @('log')) -and (Test-WaechterTestTextIn $e[$e.Count - 2].stufe @('warnung'))) ($Fall + ': direkt vor ende ein log warnung')
        Assert-WaechterGleichExakt 'Scan unvollstaendig: nicht geladen: Bibliotheken' ([string]$e[$e.Count - 2].text) ($Fall + ': Abschlusszeile')
        $bib = @(Get-WaechterTestEreignisse $Lauf 'modul' -Name 'Bibliotheken')
        Assert-WaechterGleich 1 $bib.Count ($Fall + ': genau ein modul-Ereignis fuer Bibliotheken, kein laeuft')
        Assert-WaechterGleichExakt 'fehler' ([string]$bib[0].status) ($Fall + ': Bibliotheken fehler')
        if ([string]::IsNullOrEmpty($Grund)) {
            Assert-WaechterWahr (([string]$bib[0].fehler).StartsWith($teil, [System.StringComparison]::Ordinal)) ($Fall + ': Ladefehler-Text: ' + $bib[0].fehler)
        } else { Assert-WaechterGleichExakt ($teil + $Grund) ([string]$bib[0].fehler) ($Fall + ': Ladefehler-Text') }
        Assert-WaechterWahr ($null -ne $bib[0].dauerMs -and [long]$bib[0].dauerMs -eq 0 -and $null -ne $bib[0].anzahl -and [long]$bib[0].anzahl -eq 0) ($Fall + ': dauerMs und anzahl 0')
        $proj = @(Get-WaechterTestEreignisse $Lauf 'modul' -Name 'Projekte')
        Assert-WaechterGleichExakt 'laeuft|fertig' (@($proj | ForEach-Object { [string]$_.status }) -join '|') ($Fall + ': Projekte laeuft')
        $eng = @(Get-WaechterTestEreignisse $Lauf 'fund' | Where-Object { (Test-WaechterTestTextIn $_.fund.Kategorie @('Engine-Fehler')) -and ([string]$_.fund.Ort).EndsWith('\modules\Bibliotheken.ps1', [System.StringComparison]::OrdinalIgnoreCase) })
        Assert-WaechterWahr ($eng.Count -eq 1 -and (Test-WaechterTestTextIn $eng[0].fund.Schwere @('Mittel'))) ($Fall + ': ein Mittel-Fund fuer Bibliotheken.ps1')
        if (-not [string]::IsNullOrEmpty($Grund)) { Assert-WaechterGleichExakt $Grund ([string]$eng[0].fund.Wert) ($Fall + ': Grund im Fund') }
        $logs = @(Get-WaechterTestEreignisse $Lauf 'log')
        $ladeLog = @($logs | Where-Object { (Test-WaechterTestTextIn $_.stufe @('fehler')) -and ([string]$_.text).Contains('Bibliotheken.ps1') -and ([string]$_.text).Contains('nicht geladen') })
        Assert-WaechterGleich 1 $ladeLog.Count ($Fall + ': ein log fehler zur Datei')
        $wurzelLogs = @($logs | Where-Object { ([string]$_.text).StartsWith('KomplettScan eingeschraenkt', [System.StringComparison]::Ordinal) -or ([string]$_.text).StartsWith('Keine KomplettScan-Wurzel', [System.StringComparison]::Ordinal) })
        Assert-WaechterGleich 1 $wurzelLogs.Count ($Fall + ': genau ein log zu den Wurzeln: ' + (@($wurzelLogs | ForEach-Object { [string]$_.text }) -join ' | '))
        Assert-WaechterGleichExakt 'warnung' ([string]$wurzelLogs[0].stufe) ($Fall + ': Stufe warnung')
        Assert-WaechterGleichExakt $Warnung ([string]$wurzelLogs[0].text) ($Fall + ': Text der Warnung')
        Assert-WaechterFalsch ($Marker.Contains('WURZELN:') -or $Marker.Contains('BIBLIOTHEKEN:')) ($Fall + ': nichts aus Bibliotheken.ps1 aufgerufen: ' + $Marker)
        Assert-WaechterWahr ($Marker.Contains('PROJEKTE:' + $ProjekteMit + ' ')) ($Fall + ': Projekte mit den Ersatz-Wurzeln: ' + $Marker)
    }
    try {
        $std = Join-Path $ordner 'standard-projekte'
        [void][System.IO.Directory]::CreateDirectory($std)

        $a = New-EngineTestDoubles -Ordner (Join-Path $ordner 'a') -OhneWurzelFunktion -StandardProjektPfad $std
        $daten = Join-Path $ordner 'daten-a'
        $lauf = Invoke-WaechterEngineProzess -Skript $a.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'KomplettScan') -Umgebung (Get-WaechterSaubereUmgebung)
        $marker = Get-WaechterMarkerText $a.Marker
        & $pruefe $lauf 'ohne Wurzel-Funktion' 'Funktion Get-WaechterKomplettScanWurzeln fehlt.' $warnungStandard $marker $std
        Assert-WaechterWahr ($marker.Contains('STANDARD-PROJEKTORDNER-GELESEN')) ('Standard-Projektordner ermittelt: ' + $marker)
        $ende = @(Get-WaechterTestEreignisse $lauf 'ende')
        $bericht = Import-WaechterBerichtJson -Pfad ([string]$ende[0].berichtJson)
        Assert-WaechterGleichExakt 'KomplettScan' ([string]$bericht.Modus) 'Bericht.Modus'
        Assert-WaechterGleichExakt $std (@($bericht.ProjektPfade) -join '|') 'Bericht.ProjektPfade: die Standard-Projektordner'
        Assert-WaechterGleich 0 @($bericht.BibliotheksWurzeln).Count 'Bericht ohne Bibliothekswurzeln'
        $bModul = @($bericht.Module | Where-Object { Test-WaechterTestTextIn $_.Name @('Bibliotheken') })
        Assert-WaechterWahr ($bModul.Count -eq 1 -and (Test-WaechterTestTextIn $bModul[0].Status @('fehler'))) 'Bericht: Bibliotheken fehler'
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $lauf 'fund' | Where-Object { [string]::Equals([string]$_.fund.Ort, 'Engine:Modul:Bibliotheken', [System.StringComparison]::Ordinal) }).Count 'kein Laufzeitfehler-Fund'
        $scan = Invoke-WaechterEngineProzess -Skript $a.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Scan', '-Schnell', '-ProjektPfade', $std, '-OhneBericht') -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $scan.ExitCode ('Scan: Exitcode 0, stderr: ' + $scan.Stderr)
        $scanEng = @(Get-WaechterTestEreignisse $scan 'fund' | Where-Object { ([string]$_.fund.Ort).EndsWith('\modules\Bibliotheken.ps1', [System.StringComparison]::OrdinalIgnoreCase) })
        Assert-WaechterWahr ($scanEng.Count -eq 1 -and [string]::Equals([string]$scanEng[0].fund.Wert, 'Funktion Get-WaechterKomplettScanWurzeln fehlt.', [System.StringComparison]::Ordinal)) 'Scan: Mittel-Fund fuer die unvollstaendige Datei'
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $scan 'modul' -Name 'Bibliotheken').Count 'Scan: kein modul-Ereignis fuer Bibliotheken (nicht im Lauf)'

        $b = New-EngineTestDoubles -Ordner (Join-Path $ordner 'b') -OhneBibliotheken -StandardProjektPfad $std
        $lauf = Invoke-WaechterEngineProzess -Skript $b.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', (Join-Path $ordner 'daten-b'), '-Modus', 'KomplettScan', '-OhneBericht') -Umgebung (Get-WaechterSaubereUmgebung)
        & $pruefe $lauf 'ohne Einstiegsfunktion' 'Einstiegsfunktion Invoke-WaechterBibliotheken fehlt.' $warnungStandard (Get-WaechterMarkerText $b.Marker) $std

        $c = New-EngineTestDoubles -Ordner (Join-Path $ordner 'c') -StandardProjektPfad $std
        $cMod = [System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($c.Skript), 'modules')
        Write-WaechterTestDatei -Pfad (Join-Path $cMod 'Bibliotheken.ps1') -Inhalt ("function Invoke-WaechterBibliotheken {`r`n    'offen'`r`n")
        $p1 = Join-Path $ordner 'repo1'; $p2 = Join-Path $ordner 'repo2'
        foreach ($p in @($p1, $p2)) { [void][System.IO.Directory]::CreateDirectory($p) }
        $daten = Join-Path $ordner 'daten-c'
        $lauf = Invoke-WaechterEngineProzess -Skript $c.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'KomplettScan', '-ProjektPfade', ($p1 + '|' + $p2), '-MitDefender') -Umgebung (Get-WaechterSaubereUmgebung)
        $marker = Get-WaechterMarkerText $c.Marker
        $warnungPfade = 'KomplettScan eingeschraenkt: modules\Bibliotheken.ps1 ist nicht nutzbar. Projekte prueft nur die angegebenen Pfade' + $folge + ' Die Defender-Pruefung entfaellt.'
        & $pruefe $lauf 'Syntaxfehler mit Pfaden' $null $warnungPfade $marker ($p1 + ';' + $p2)
        Assert-WaechterFalsch ($marker.Contains('STANDARD-PROJEKTORDNER-GELESEN')) ('mit -ProjektPfade keine Standard-Projektordner: ' + $marker)
        $bericht = Import-WaechterBerichtJson -Pfad ([string]@(Get-WaechterTestEreignisse $lauf 'ende')[0].berichtJson)
        Assert-WaechterGleichExakt ($p1 + '|' + $p2) (@($bericht.ProjektPfade) -join '|') 'Bericht.ProjektPfade: die angegebenen Pfade'
        Assert-WaechterWahr ($bericht.MitDefender -is [bool] -and -not $bericht.MitDefender) 'Bericht.MitDefender: keine Defender-Pruefung ohne Bibliotheken'

        [System.IO.File]::Delete((Join-Path $cMod 'Projekte.ps1'))
        $lauf = Invoke-WaechterEngineProzess -Skript $c.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', (Join-Path $ordner 'daten-d'), '-Modus', 'KomplettScan', '-ProjektPfade', $p1) -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 1 $lauf.ExitCode ('kein Modul nutzbar: Exitcode 1, stderr: ' + $lauf.Stderr)
        Assert-WaechterWahr ([string]$lauf.Stderr).Contains('Kein Modul dieses Scans konnte geladen werden (Projekte, Bibliotheken)') ('stderr: ' + $lauf.Stderr)
        Assert-WaechterGleich 0 @($lauf.Fremdzeilen).Count 'keine Fremdzeilen'
        Assert-WaechterGleichExakt 'start' ([string]@($lauf.Ereignisse)[0].typ) 'start zuerst'
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $lauf 'ende').Count 'kein ende'
        foreach ($n in @('Projekte', 'Bibliotheken')) {
            $ev = @(Get-WaechterTestEreignisse $lauf 'modul' -Name $n)
            Assert-WaechterWahr ($ev.Count -eq 1 -and (Test-WaechterTestTextIn $ev[0].status @('fehler'))) ('ein modul fehler fuer ' + $n)
        }
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $lauf 'log' | Where-Object { ([string]$_.text).StartsWith('KomplettScan eingeschraenkt', [System.StringComparison]::Ordinal) }).Count 'keine Warnung zu Ersatz-Wurzeln, wenn auch Projekte fehlt'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'KomplettScan: Get-WaechterKomplettScanWurzeln scheitert oder liefert Unbrauchbares - Projekte laeuft mit Ersatz-Wurzeln, Bibliotheken meldet fehler' -Skript {
    $ordner = New-WaechterTestOrdner 'komplett-wurzeln'
    $folge = '; Bibliotheken, NuGet-Pakete und Erweiterungen werden nicht geprueft.'
    $warnungStandard = 'KomplettScan eingeschraenkt: modules\Bibliotheken.ps1 ist nicht nutzbar. Projekte prueft nur die Standard-Projektordner' + $folge
    $warnungPfade = 'KomplettScan eingeschraenkt: modules\Bibliotheken.ps1 ist nicht nutzbar. Projekte prueft nur die angegebenen Pfade' + $folge + ' Die Defender-Pruefung entfaellt.'
    $schreibeBib = {
        param([string]$Skript, [string]$Marker, [string]$Rumpf)
        $mk = $Marker.Replace("'", "''")
        $inhalt = @(
            '# Test-Double fuer modules\Bibliotheken.ps1 (Test-Engine, Rueckfall der KomplettScan-Wurzeln)'
            'function Get-WaechterKomplettScanWurzeln {'
            '    param([string[]]$ProjektPfade)'
            ('    [System.IO.File]::AppendAllText(''' + $mk + ''', ''WURZELN-AUFGERUFEN '')')
            ('    ' + $Rumpf)
            '}'
            ('function Invoke-WaechterBibliotheken { param($Kontext) [System.IO.File]::AppendAllText(''' + $mk + ''', ''BIBLIOTHEKEN-AUFGERUFEN '') }')
        ) -join "`r`n"
        Write-WaechterTestDatei -Pfad ([System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($Skript), 'modules\Bibliotheken.ps1')) -Inhalt $inhalt
    }
    $pruefe = {
        param($Lauf, [string]$Fall, [string]$Grund, [string]$Warnung, [string]$Marker, [string]$ProjekteMit)
        Assert-WaechterGleich 0 $Lauf.ExitCode ($Fall + ': Exitcode 0, stderr: ' + $Lauf.Stderr)
        Assert-WaechterEreignisseGueltig $Lauf 'KomplettScan'
        Assert-WaechterGleich 0 @($Lauf.Fremdzeilen).Count ($Fall + ': keine Fremdzeilen')
        $e = @($Lauf.Ereignisse)
        Assert-WaechterGleichExakt 'start' ([string]$e[0].typ) ($Fall + ': start zuerst')
        Assert-WaechterGleichExakt 'Projekte|Bibliotheken' (@($e[0].module) -join '|') ($Fall + ': start.module')
        Assert-WaechterGleichExakt 'ende' ([string]$e[$e.Count - 1].typ) ($Fall + ': ende zuletzt')
        Assert-WaechterWahr ((Test-WaechterTestTextIn $e[$e.Count - 2].typ @('log')) -and (Test-WaechterTestTextIn $e[$e.Count - 2].stufe @('warnung'))) ($Fall + ': direkt vor ende ein log warnung')
        Assert-WaechterGleichExakt 'Scan unvollstaendig: abgebrochen: Bibliotheken' ([string]$e[$e.Count - 2].text) ($Fall + ': Abschlusszeile (Datei hat geladen)')
        $bib = @(Get-WaechterTestEreignisse $Lauf 'modul' -Name 'Bibliotheken')
        Assert-WaechterGleich 1 $bib.Count ($Fall + ': genau ein modul-Ereignis fuer Bibliotheken, kein laeuft')
        Assert-WaechterGleichExakt 'fehler' ([string]$bib[0].status) ($Fall + ': Bibliotheken fehler')
        Assert-WaechterGleichExakt $Grund ([string]$bib[0].fehler) ($Fall + ': Grund nennt Wurzel-Funktion und Meldung')
        Assert-WaechterWahr ($null -ne $bib[0].dauerMs -and [long]$bib[0].dauerMs -eq 0 -and $null -ne $bib[0].anzahl -and [long]$bib[0].anzahl -eq 0) ($Fall + ': dauerMs und anzahl 0')
        $proj = @(Get-WaechterTestEreignisse $Lauf 'modul' -Name 'Projekte')
        Assert-WaechterGleichExakt 'laeuft|fertig' (@($proj | ForEach-Object { [string]$_.status }) -join '|') ($Fall + ': Projekte laeuft')
        $funde = @(Get-WaechterTestEreignisse $Lauf 'fund' | Where-Object { Test-WaechterTestTextIn $_.fund.Kategorie @('Engine-Fehler') })
        $lauff = @($funde | Where-Object { [string]::Equals([string]$_.fund.Ort, 'Engine:Modul:Bibliotheken', [System.StringComparison]::Ordinal) })
        Assert-WaechterWahr ($lauff.Count -eq 1 -and (Test-WaechterTestTextIn $lauff[0].fund.Schwere @('Info'))) ($Fall + ': ein ENG-Info-Fund Engine:Modul:Bibliotheken')
        Assert-WaechterGleichExakt $Grund ([string]$lauff[0].fund.Wert) ($Fall + ': Wert des Funds')
        Assert-WaechterGleichExakt 'Modul Bibliotheken wurde nicht vollstaendig ausgefuehrt' ([string]$lauff[0].fund.Titel) ($Fall + ': Titel des Funds')
        Assert-WaechterGleich 0 @($funde | Where-Object { ([string]$_.fund.Ort).EndsWith('\modules\Bibliotheken.ps1', [System.StringComparison]::OrdinalIgnoreCase) }).Count ($Fall + ': kein Ladefehler-Fund (die Datei hat geladen)')
        $logs = @(Get-WaechterTestEreignisse $Lauf 'log')
        $warnungen = [string[]]@($logs | Where-Object { Test-WaechterTestTextIn $_.stufe @('warnung') } | ForEach-Object { [string]$_.text })
        $fehler = [string[]]@($logs | Where-Object { Test-WaechterTestTextIn $_.stufe @('fehler') } | ForEach-Object { [string]$_.text })
        Assert-WaechterGleich 1 @($warnungen | Where-Object { [string]::Equals($_, ("Pruefung 'Modul Bibliotheken' fehlgeschlagen: " + $Grund), [System.StringComparison]::Ordinal) }).Count ($Fall + ': log warnung mit dem Text der Pruefung: ' + ($warnungen -join ' / '))
        Assert-WaechterGleich 1 @($fehler | Where-Object { [string]::Equals($_, ('Modul Bibliotheken: ' + $Grund), [System.StringComparison]::Ordinal) }).Count ($Fall + ': log fehler zum Abbruch: ' + ($fehler -join ' / '))
        Assert-WaechterGleich 0 @($fehler | Where-Object { $_.Contains('Bibliotheken.ps1') -and $_.Contains('nicht geladen') }).Count ($Fall + ': kein Ladefehler-log')
        Assert-WaechterGleich 1 @($warnungen | Where-Object { $_.StartsWith('Modul Bibliotheken: 0 Fund(e) in ', [System.StringComparison]::Ordinal) }).Count ($Fall + ': Modulzeile als log warnung')
        Assert-WaechterGleich 0 @($logs | Where-Object { [string]::Equals([string]$_.text, 'Modul Bibliotheken ...', [System.StringComparison]::Ordinal) }).Count ($Fall + ': kein Schritt "Modul Bibliotheken ..."')
        $wurzelLogs = @($logs | Where-Object { ([string]$_.text).StartsWith('KomplettScan eingeschraenkt', [System.StringComparison]::Ordinal) -or ([string]$_.text).StartsWith('Keine KomplettScan-Wurzel', [System.StringComparison]::Ordinal) })
        Assert-WaechterGleich 1 $wurzelLogs.Count ($Fall + ': genau ein log zu den Wurzeln: ' + (@($wurzelLogs | ForEach-Object { [string]$_.text }) -join ' | '))
        Assert-WaechterGleichExakt 'warnung' ([string]$wurzelLogs[0].stufe) ($Fall + ': Stufe warnung')
        Assert-WaechterGleichExakt $Warnung ([string]$wurzelLogs[0].text) ($Fall + ': Text der Warnung')
        Assert-WaechterWahr ($Marker.Contains('WURZELN-AUFGERUFEN')) ($Fall + ': Wurzel-Funktion aufgerufen: ' + $Marker)
        Assert-WaechterFalsch ($Marker.Contains('BIBLIOTHEKEN-AUFGERUFEN')) ($Fall + ': Invoke-WaechterBibliotheken nie aufgerufen: ' + $Marker)
        Assert-WaechterWahr ($Marker.Contains('PROJEKTE:' + $ProjekteMit + ' ')) ($Fall + ': Projekte mit den Ersatz-Wurzeln: ' + $Marker)
        $bericht = Import-WaechterBerichtJson -Pfad ([string]$e[$e.Count - 1].berichtJson)
        $bModul = @($bericht.Module | Where-Object { Test-WaechterTestTextIn $_.Name @('Bibliotheken') })
        Assert-WaechterWahr ($bModul.Count -eq 1 -and (Test-WaechterTestTextIn $bModul[0].Status @('fehler')) -and [int]$bModul[0].PruefFehler -eq 1) ($Fall + ': Bericht: Bibliotheken fehler, ein PruefFehler')
        Assert-WaechterGleich 0 @($bericht.BibliotheksWurzeln).Count ($Fall + ': Bericht ohne Bibliothekswurzeln')
        Assert-WaechterWahr ($bericht.MitDefender -is [bool] -and -not $bericht.MitDefender) ($Fall + ': Bericht.MitDefender false')
    }
    try {
        $std = Join-Path $ordner 'standard-projekte'
        [void][System.IO.Directory]::CreateDirectory($std)
        $p1 = Join-Path $ordner 'repo1'
        [void][System.IO.Directory]::CreateDirectory($p1)

        $a = New-EngineTestDoubles -Ordner (Join-Path $ordner 'a') -StandardProjektPfad $std
        & $schreibeBib $a.Skript $a.Marker "throw 'Testfehler Wurzeln (harmlos)'"
        $lauf = Invoke-WaechterEngineProzess -Skript $a.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', (Join-Path $ordner 'daten-a'), '-Modus', 'KomplettScan') -Umgebung (Get-WaechterSaubereUmgebung)
        $marker = Get-WaechterMarkerText $a.Marker
        & $pruefe $lauf 'wirft' 'Get-WaechterKomplettScanWurzeln: Testfehler Wurzeln (harmlos) (Bibliotheken.ps1, Zeile 5)' $warnungStandard $marker $std
        Assert-WaechterWahr ($marker.Contains('STANDARD-PROJEKTORDNER-GELESEN')) ('wirft: Standard-Projektordner ermittelt: ' + $marker)

        $b = New-EngineTestDoubles -Ordner (Join-Path $ordner 'b') -StandardProjektPfad $std
        & $schreibeBib $b.Skript $b.Marker 'return $null'
        $lauf = Invoke-WaechterEngineProzess -Skript $b.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', (Join-Path $ordner 'daten-b'), '-Modus', 'KomplettScan', '-ProjektPfade', $p1, '-MitDefender') -Umgebung (Get-WaechterSaubereUmgebung)
        $marker = Get-WaechterMarkerText $b.Marker
        & $pruefe $lauf 'liefert $null' 'Get-WaechterKomplettScanWurzeln: keine Rueckgabe.' $warnungPfade $marker $p1
        Assert-WaechterFalsch ($marker.Contains('STANDARD-PROJEKTORDNER-GELESEN')) ('liefert $null: mit -ProjektPfade keine Standard-Projektordner: ' + $marker)

        $c = New-EngineTestDoubles -Ordner (Join-Path $ordner 'c') -StandardProjektPfad $std
        & $schreibeBib $c.Skript $c.Marker "return 'kaputt'"
        $lauf = Invoke-WaechterEngineProzess -Skript $c.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', (Join-Path $ordner 'daten-c'), '-Modus', 'KomplettScan') -Umgebung (Get-WaechterSaubereUmgebung)
        & $pruefe $lauf 'Unbrauchbares' 'Get-WaechterKomplettScanWurzeln: Rueckgabe ist kein einzelnes Objekt mit Projektwurzeln und Alle.' $warnungStandard (Get-WaechterMarkerText $c.Marker) $std

        $d = New-EngineTestDoubles -Ordner (Join-Path $ordner 'd') -StandardProjektPfad $std
        & $schreibeBib $d.Skript $d.Marker 'break'
        $lauf = Invoke-WaechterEngineProzess -Skript $d.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', (Join-Path $ordner 'daten-d'), '-Modus', 'KomplettScan') -Umgebung (Get-WaechterSaubereUmgebung)
        & $pruefe $lauf 'break' 'Get-WaechterKomplettScanWurzeln: Aufruf endete vorzeitig (break, continue oder exit).' $warnungStandard (Get-WaechterMarkerText $d.Marker) $std

        [System.IO.File]::Delete([System.IO.Path]::Combine([System.IO.Path]::GetDirectoryName($a.Skript), 'modules\Projekte.ps1'))
        $lauf = Invoke-WaechterEngineProzess -Skript $a.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', (Join-Path $ordner 'daten-e'), '-Modus', 'KomplettScan', '-ProjektPfade', $p1) -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 1 $lauf.ExitCode ('kein Modul nutzbar: Exitcode 1, stderr: ' + $lauf.Stderr)
        Assert-WaechterWahr ([string]$lauf.Stderr).Contains('Kein Modul dieses Scans konnte geladen werden (Projekte, Bibliotheken)') ('stderr: ' + $lauf.Stderr)
        Assert-WaechterGleich 0 @($lauf.Fremdzeilen).Count 'kein Modul nutzbar: keine Fremdzeilen'
        Assert-WaechterGleichExakt 'start' ([string]@($lauf.Ereignisse)[0].typ) 'kein Modul nutzbar: start zuerst'
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $lauf 'ende').Count 'kein Modul nutzbar: kein ende'
        foreach ($n in @('Projekte', 'Bibliotheken')) {
            $ev = @(Get-WaechterTestEreignisse $lauf 'modul' -Name $n)
            Assert-WaechterWahr ($ev.Count -eq 1 -and (Test-WaechterTestTextIn $ev[0].status @('fehler'))) ('kein Modul nutzbar: ein modul fehler fuer ' + $n)
        }
        Assert-WaechterGleichExakt 'Get-WaechterKomplettScanWurzeln: Testfehler Wurzeln (harmlos) (Bibliotheken.ps1, Zeile 5)' ([string]@(Get-WaechterTestEreignisse $lauf 'modul' -Name 'Bibliotheken')[0].fehler) 'kein Modul nutzbar: Grund fuer Bibliotheken'
        Assert-WaechterGleich 0 @(Get-WaechterTestEreignisse $lauf 'log' | Where-Object { ([string]$_.text).StartsWith('KomplettScan eingeschraenkt', [System.StringComparison]::Ordinal) -or ([string]$_.text).StartsWith('Keine KomplettScan-Wurzel', [System.StringComparison]::Ordinal) }).Count 'kein Modul nutzbar: keine Warnung zu den Wurzeln'
        Assert-WaechterFalsch ((Get-WaechterMarkerText $a.Marker).Contains('BIBLIOTHEKEN-AUFGERUFEN')) 'kein Modul nutzbar: Invoke-WaechterBibliotheken nie aufgerufen'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'KomplettScan mit den echten Modulen ueber einen Testbaum mit harmlosen Dateien' -Skript {
    if ($null -eq (Get-Command -Name 'Get-WaechterKomplettScanWurzeln' -CommandType Function -ErrorAction SilentlyContinue)) {
        Skip-WaechterTest 'Get-WaechterKomplettScanWurzeln ist nicht geladen (modules\Bibliotheken.ps1 fehlt). Der Ablauf ist ueber Test-Doubles abgedeckt.'
    }
    $ordner = New-WaechterTestOrdner 'komplett-echt'
    try {
        $daten = Join-Path $ordner 'daten'
        $repo = Join-Path $ordner 'repos\App'
        [void][System.IO.Directory]::CreateDirectory((Join-Path $repo 'lib'))
        [System.IO.File]::WriteAllText((Join-Path $repo 'App.csproj'), '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><OutputType>Exe</OutputType></PropertyGroup></Project>')
        [System.IO.File]::WriteAllText((Join-Path $repo 'Program.cs'), '// Write-Output test')
        [System.IO.File]::WriteAllText((Join-Path $repo 'lib\harmlos.dll'), 'Write-Output test')
        $lauf = Invoke-WaechterEngineProzess -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'KomplettScan', '-ProjektPfade', (Join-Path $ordner 'repos')) -Umgebung (Get-WaechterSaubereUmgebung)
        Assert-WaechterGleich 0 $lauf.ExitCode ('Exitcode, stderr: ' + $lauf.Stderr)
        Assert-WaechterEreignisseGueltig $lauf 'KomplettScan'
        $e = @($lauf.Ereignisse)
        Assert-WaechterGleichExakt 'Projekte|Bibliotheken' (@($e[0].module) -join '|') 'start.module'
        foreach ($m in @('Projekte', 'Bibliotheken')) {
            $mods = @(Get-WaechterTestEreignisse $lauf 'modul' -Name $m)
            Assert-WaechterWahr ($mods.Count -ge 1 -and (Test-WaechterTestTextIn $mods[-1].status @('fertig', 'fehler'))) ('modul ' + $m + ' beendet')
        }
        foreach ($fe in @(Get-WaechterTestEreignisse $lauf 'fund')) {
            Assert-WaechterWahr (Test-WaechterFundIdFormat ([string]$fe.fund.Id)) ('Id-Zeichensatz: ' + $fe.fund.Id)
            Assert-WaechterWahr (Test-WaechterTestTextIn $fe.fund.Modul @('Projekte', 'Bibliotheken', 'Engine')) ('Modul im KomplettScan: ' + $fe.fund.Modul)
        }
        $ende = $e[$e.Count - 1]
        $bericht = Import-WaechterJson -Pfad $ende.berichtJson
        Assert-WaechterGleichExakt 'KomplettScan' $bericht.Modus 'Bericht.Modus'
        Assert-WaechterGleich $ende.anzahlFunde @($bericht.Funde).Count 'Bericht = Live-Funde'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Netzwerk-Projektpfade nie angefasst, Grund als warnung direkt nach start; -BerichtPfad/-DatenOrdner im Netz -> Exitcode 2' -Skript {
    $ordner = New-WaechterTestOrdner 'netzpfade'
    try {
        $netz = Get-WaechterTestFreiesLaufwerk
        $hinweis = 'Testhinweis der Wurzel-Ermittlung: Wurzel uebersprungen (Test-Double)'
        $t = New-EngineTestDoubles -Ordner $ordner -NetzLaufwerk $netz -WurzelHinweis $hinweis
        $daten = Join-Path $ordner 'daten'
        $lokal = Join-Path $ordner 'repo'
        [void][System.IO.Directory]::CreateDirectory($lokal)
        $netzRepo = $netz + ':\repo'
        $umgebung = Get-WaechterSaubereUmgebung
        foreach ($fall in @(@('Scan', '-Schnell'), @('ProjektScan'), @('KomplettScan'))) {
            $modus = [string]$fall[0]
            $komplett = [string]::Equals($modus, 'KomplettScan', [System.StringComparison]::Ordinal)
            if ([System.IO.File]::Exists($t.Marker)) { [System.IO.File]::Delete($t.Marker) }
            $argumente = [System.Collections.Generic.List[string]]::new()
            foreach ($a in @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', $modus, '-ProjektPfade', ($lokal + '|' + $netzRepo), '-OhneBericht')) { $argumente.Add($a) }
            for ($i = 1; $i -lt $fall.Count; $i++) { $argumente.Add([string]$fall[$i]) }
            $lauf = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente $argumente.ToArray() -Umgebung $umgebung
            Assert-WaechterGleich 0 $lauf.ExitCode ($modus + ': Exitcode, stderr: ' + $lauf.Stderr)
            Assert-WaechterEreignisseGueltig $lauf $modus
            $aufrufe = Get-WaechterMarkerText $t.Marker
            Assert-WaechterFalsch ($aufrufe.Contains('NETZZUGRIFF:')) ($modus + ': Attribute/Link-Daten eines Netzwerkpfads gelesen: ' + $aufrufe)
            Assert-WaechterFalsch ($aufrufe.IndexOf('ORDNER:' + $netz + ':', [System.StringComparison]::OrdinalIgnoreCase) -ge 0) ($modus + ': Existenzpruefung auf dem Netzlaufwerk: ' + $aufrufe)
            Assert-WaechterWahr ($aufrufe.Contains('ORDNER:' + $lokal + ' ')) ($modus + ': lokaler Projektpfad ueber Test-WaechterOrdnerVorhanden geprueft: ' + $aufrufe)
            Assert-WaechterWahr ($aufrufe.Contains('PROJEKTE:' + $lokal + ' ')) ($modus + ': Projekte nur mit dem lokalen Pfad: ' + $aufrufe)
            if ($komplett) { Assert-WaechterWahr ($aufrufe.Contains('WURZELN:' + $lokal + ' ')) ('KomplettScan: Wurzeln nur mit dem lokalen Pfad: ' + $aufrufe) }

            $e = @($lauf.Ereignisse)
            $erstesModul = -1
            for ($i = 0; $i -lt $e.Count; $i++) { if (Test-WaechterTestTextIn $e[$i].typ @('modul')) { $erstesModul = $i; break } }
            Assert-WaechterWahr ($erstesModul -gt 0) ($modus + ': modul-Ereignis vorhanden')
            $erwartet = [System.Collections.Generic.List[string]]::new()
            $erwartet.Add($netzRepo)
            if ($komplett) { $erwartet.Add($hinweis) }
            foreach ($text in $erwartet) {
                $stellen = [System.Collections.Generic.List[int]]::new()
                for ($i = 0; $i -lt $e.Count; $i++) {
                    if ((Test-WaechterTestTextIn $e[$i].typ @('log')) -and ([string]$e[$i].text).Contains($text)) { $stellen.Add($i) }
                }
                Assert-WaechterGleich 1 $stellen.Count ($modus + ': genau eine Meldung zu ' + $text)
                Assert-WaechterGleichExakt 'warnung' $e[$stellen[0]].stufe ($modus + ': stufe fuer ' + $text)
                Assert-WaechterWahr ($stellen[0] -gt 0 -and $stellen[0] -lt $erstesModul) ($modus + ': Meldung nach start und vor dem ersten modul-Ereignis: ' + $text)
                if ([string]::Equals($text, $netzRepo, [System.StringComparison]::Ordinal)) {
                    Assert-WaechterWahr ([string]$e[$stellen[0]].text).Contains('Netzwerkpfad, nicht geprueft') ($modus + ': Grund genannt: ' + $e[$stellen[0]].text)
                }
            }
        }

        $nurNetz = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'ProjektScan', '-ProjektPfade', $netzRepo) -Umgebung $umgebung
        Assert-WaechterGleich 2 $nurNetz.ExitCode ('nur Netzwerk-Projektpfade: Exitcode, stderr: ' + $nurNetz.Stderr)
        Assert-WaechterWahr ($nurNetz.Stderr.Contains($netzRepo) -and $nurNetz.Stderr.Contains('Netzwerkpfad, nicht geprueft')) ('klare Meldung: ' + $nurNetz.Stderr)
        Assert-WaechterGleich 0 @($nurNetz.Fremdzeilen).Count 'keine Fremdzeilen'

        if ([System.IO.File]::Exists($t.Marker)) { [System.IO.File]::Delete($t.Marker) }
        $r = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Vorschau', '-Ids', 'PERS-1', '-BerichtPfad', ($netz + ':\Berichte\Bericht_20261206_000000.json')) -Umgebung $umgebung
        Assert-WaechterGleich 2 $r.ExitCode ('-BerichtPfad im Netz: Exitcode, stderr: ' + $r.Stderr)
        Assert-WaechterWahr ($r.Stderr.Contains('-BerichtPfad wird nicht gelesen') -and $r.Stderr.Contains('Netzwerkpfad, nicht geprueft')) ('klare Meldung: ' + $r.Stderr)
        $aufrufe = Get-WaechterMarkerText $t.Marker
        Assert-WaechterFalsch ($aufrufe.Contains('NETZZUGRIFF:') -or $aufrufe.IndexOf('DATEI:' + $netz + ':', [System.StringComparison]::OrdinalIgnoreCase) -ge 0) ('Bericht im Netz angefasst: ' + $aufrufe)

        $r = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', ($netz + ':\daten'), '-Modus', 'Status') -Umgebung $umgebung
        Assert-WaechterGleich 2 $r.ExitCode ('-DatenOrdner im Netz: Exitcode, stderr: ' + $r.Stderr)
        Assert-WaechterWahr ($r.Stderr.Contains('-DatenOrdner wird nicht verwendet') -and $r.Stderr.Contains('Netzwerkpfad, nicht geprueft')) ('klare Meldung: ' + $r.Stderr)
        $aufrufe = Get-WaechterMarkerText $t.Marker
        Assert-WaechterFalsch ($aufrufe.Contains('NETZZUGRIFF:') -or $aufrufe.IndexOf('ORDNER:' + $netz + ':', [System.StringComparison]::OrdinalIgnoreCase) -ge 0) ('Datenordner im Netz angefasst: ' + $aufrufe)

        $bericht = Join-Path $ordner 'Bericht_20261206_000000.json'
        [System.IO.File]::WriteAllText($bericht, '{}')
        $r = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Status', '-BerichtPfad', $bericht) -Umgebung $umgebung
        Assert-WaechterGleich 0 $r.ExitCode ('lokaler -BerichtPfad: Exitcode, stderr: ' + $r.Stderr)
        Assert-WaechterWahr ((Get-WaechterMarkerText $t.Marker).Contains('DATEI:' + $bericht + ' ')) 'lokaler Bericht ueber Test-WaechterDateiVorhanden geprueft'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Engine' -Name 'Kontext.Hinweise: je Text genau ein log warnung direkt nach start, leere nie, kein Doppel mit schon gesammelten Meldungen (Scan, KomplettScan, Status)' -Skript {
    $ordner = New-WaechterTestOrdner 'kontexthinweise'
    try {
        $text1 = 'Testhinweis: Standard-Projektordner nicht ermittelbar (Test-Double)'
        $text2 = "Testhinweis mit 'Hochkomma' (Test-Double)"
        $wurzelText = 'Testhinweis der Wurzel-Ermittlung, auch in Kontext.Hinweise (Test-Double)'
        $t = New-EngineTestDoubles -Ordner $ordner -WurzelHinweis $wurzelText -KontextHinweise @($text1, $text1, '', '  ', $text2, $wurzelText)
        $daten = Join-Path $ordner 'daten'
        $leer = Join-Path $ordner 'leer'
        [void][System.IO.Directory]::CreateDirectory($leer)
        $umgebung = Get-WaechterSaubereUmgebung
        foreach ($fall in @(@('Scan', '-Schnell', '-ProjektPfade', $leer, '-OhneBericht'), @('KomplettScan', '-ProjektPfade', $leer, '-OhneBericht'), @('Status'))) {
            $modus = [string]$fall[0]
            $argumente = [System.Collections.Generic.List[string]]::new()
            foreach ($a in @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus')) { $argumente.Add($a) }
            foreach ($a in $fall) { $argumente.Add([string]$a) }
            $lauf = Invoke-WaechterEngineProzess -Skript $t.Skript -Argumente $argumente.ToArray() -Umgebung $umgebung
            Assert-WaechterGleich 0 $lauf.ExitCode ($modus + ': Exitcode, stderr: ' + $lauf.Stderr)
            Assert-WaechterWahr ([string]::IsNullOrEmpty($lauf.Stderr)) ($modus + ': stderr leer: ' + $lauf.Stderr)
            Assert-WaechterEreignisseGueltig $lauf $modus
            $e = @($lauf.Ereignisse)
            $grenze = -1
            for ($i = 1; $i -lt $e.Count; $i++) { if (-not (Test-WaechterTestTextIn $e[$i].typ @('log'))) { $grenze = $i; break } }
            Assert-WaechterWahr ($grenze -gt 1) ($modus + ': Ereignis nach den Meldungen vorhanden')
            $stellen = [System.Collections.Generic.List[int]]::new()
            foreach ($text in @($text1, $text2, $wurzelText)) {
                $treffer = [System.Collections.Generic.List[int]]::new()
                for ($i = 0; $i -lt $e.Count; $i++) {
                    if ((Test-WaechterTestTextIn $e[$i].typ @('log')) -and [string]::Equals([string]$e[$i].text, $text, [System.StringComparison]::Ordinal)) { $treffer.Add($i) }
                }
                Assert-WaechterGleich 1 $treffer.Count ($modus + ': genau eine Meldung zu ' + $text)
                Assert-WaechterGleichExakt 'warnung' $e[$treffer[0]].stufe ($modus + ': stufe fuer ' + $text)
                Assert-WaechterWahr ($treffer[0] -gt 0 -and $treffer[0] -lt $grenze) ($modus + ': Meldung nach start und vor dem ersten anderen Ereignis: ' + $text)
                $stellen.Add($treffer[0])
            }
            Assert-WaechterWahr ($stellen[0] -lt $stellen[1]) ($modus + ': Reihenfolge wie in Kontext.Hinweise')
            foreach ($ev in $e) {
                if ((Test-WaechterTestTextIn $ev.typ @('log')) -and [string]::IsNullOrWhiteSpace([string]$ev.text)) { throw ($modus + ': leere log-Meldung gesendet (stufe ' + [string]$ev.stufe + ')') }
            }
        }
    } finally { Remove-WaechterTestOrdner $ordner }
}
