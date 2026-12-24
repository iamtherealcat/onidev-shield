function New-TestPersistenzKontext {
    return (New-WaechterKontext -Modus Scan -KeineFragen)
}

function Get-TestPersistenzFunde {
    param([Parameter(Mandatory = $true)][scriptblock]$Pruefblock)
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($o in (& $Pruefblock)) { if ($null -ne $o -and $o.PSObject.TypeNames -contains 'Waechter.Fund') { $liste.Add($o) } }
    return , $liste
}

function Get-TestPersistenzFund {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object]$Funde, [Parameter(Mandatory = $true)][string]$Kategorie, [string]$Name)
    foreach ($f in $Funde) {
        if (-not [string]::Equals([string]$f.Kategorie, $Kategorie, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
        if ($PSBoundParameters.ContainsKey('Name') -and -not [string]::Equals([string]$f.Name, $Name, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
        return $f
    }
    $alle = New-Object System.Collections.Generic.List[string]
    foreach ($f in $Funde) { $alle.Add($f.Kategorie + '/' + $f.Name + '/' + $f.Schwere) }
    throw ('Fund fehlt: ' + $Kategorie + ' ' + $Name + ' (vorhanden: ' + ($alle -join '; ') + ')')
}

function Test-TestPersistenzAlleGueltig {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][AllowNull()][object]$Funde)
    foreach ($l in $Funde) { foreach ($f in $l) { if ($null -ne $f) { Assert-WaechterFund -Fund $f -Modul 'Persistenz' } } }
}

function New-TestPersistenzPe {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $bytes = New-Object byte[] 512
    $bytes[0] = 0x4D; $bytes[1] = 0x5A
    [BitConverter]::GetBytes([int]128).CopyTo($bytes, 0x3C)
    $bytes[128] = 0x50; $bytes[129] = 0x45
    [BitConverter]::GetBytes([uint16]0x8664).CopyTo($bytes, 132)
    [BitConverter]::GetBytes([uint16]0x2022).CopyTo($bytes, 150)
    [System.IO.File]::WriteAllBytes($Pfad, $bytes)
    return $Pfad
}

function Get-TestPersistenzBase64 {
    param([Parameter(Mandatory = $true)][string]$Text)
    return [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($Text))
}

function Get-TestPersistenzHexBlock {
    param([int]$Wiederholungen = 200)
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $Wiederholungen; $i++) { [void]$sb.Append('Write-Output test; ') }
    return [BitConverter]::ToString([System.Text.Encoding]::UTF8.GetBytes($sb.ToString())).Replace('-', '')
}

function Get-TestPersistenzTeile {
    return @{
        Ps        = (Join-WaechterTestText @('power', 'shell.exe'))
        Konsole   = (Join-WaechterTestText @('con', 'host.exe --head', 'less'))
        Versteckt = (Join-WaechterTestText @('-w', ' hid', 'den -nop -ep by', 'pass'))
        B64       = (Join-WaechterTestText @('[Convert]::From', 'Base64', 'String'))
        Block     = (Join-WaechterTestText @('[Script', 'Block]::Cre', 'ate'))
        Lesen     = (Join-WaechterTestText @('Get-Item', 'Property'))
        Ausfuehren = (Join-WaechterTestText @('i', 'ex'))
        Enc       = (Join-WaechterTestText @('-e', 'nc'))
    }
}

function Get-TestPersistenzLader {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [Parameter(Mandatory = $true)][string]$Name, [switch]$OhneKonsole)
    $t = Get-TestPersistenzTeile
    $kern = '&(' + $t.Block + '([Text.Encoding]::UTF8.GetString(' + $t.B64 + '((' + $t.Lesen + " -LiteralPath '" + $Schluessel + "')." + $Name + '))))'
    $befehl = $t.Ps + ' ' + $t.Versteckt + ' -c "' + $kern + '"'
    if (-not $OhneKonsole) { $befehl = $t.Konsole + ' ' + $befehl }
    return $befehl
}

function Get-TestPersistenzStufe2 {
    param([Parameter(Mandatory = $true)][string]$ClsidSchluessel)
    $t = Get-TestPersistenzTeile
    return ('$d = (' + $t.Lesen + " -LiteralPath '" + $ClsidSchluessel + "').CacheBlock_0; " + $t.Ausfuehren + ' ([Text.Encoding]::UTF8.GetString(' + $t.B64 + '($d))); Write-Output test')
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Hilfen: gefaelschte GUID, Schwere-Regeln, Dekodierung' -Skript {
    Assert-WaechterWahr (Get-PersistenzGuidGefaelscht '{A1B2C3D4-E5F6-7890-1234-567890ABCDEF}') 'Loader-CLSID gilt als ausgedacht'
    Assert-WaechterFalsch (Get-PersistenzGuidGefaelscht '{20D04FE0-3AEA-1069-A2D8-08002B30309D}') 'echte Windows-CLSID (Dieser PC)'
    Assert-WaechterFalsch (Get-PersistenzGuidGefaelscht ([guid]::NewGuid().ToString('B'))) 'zufaellige GUID'
    Assert-WaechterGleich 'Hoch' (Get-PersistenzSchwere -Basis 'Hoch' -Punkte 60) 'Hoch bleibt Hoch bei 60 Punkten'
    Assert-WaechterGleich 'Kritisch' (Get-PersistenzSchwere -Basis 'Mittel' -Punkte 90) 'ab 80 Punkten Kritisch'
    Assert-WaechterGleich 'Hoch' (Get-PersistenzSchwere -Basis 'Hoch' -Punkte 30 -Zuschlaege 1) 'Kritisch nur mit Erlaubnis'
    Assert-WaechterGleich 'Kritisch' (Get-PersistenzSchwere -Basis 'Hoch' -Punkte 30 -Zuschlaege 1 -KritischErlaubt) 'mit Erlaubnis Kritisch'
    Assert-WaechterGleich 'Kritisch' (Get-PersistenzSchwere -Basis 'Kritisch' -Punkte 0 -Abschlaege 2 -Loader) 'Loader-Boden'
    Assert-WaechterGleich 'Mittel' (Get-PersistenzSchwere -Basis 'Hoch' -Punkte 30 -Abschlaege 2) 'Boden bei 25 Punkten'
    Assert-WaechterGleich 'Niedrig' (Get-PersistenzSchwere -Basis 'Mittel' -Punkte 0 -Abschlaege 1) 'Abschlag ohne Boden'
    $d = Get-PersistenzDekodiert -Text (Get-TestPersistenzBase64 ('Write-Output test ' * 10))
    Assert-WaechterGleich 'Base64' $d.Art 'Base64 erkannt'
    Assert-WaechterWahr ($d.Text -like 'Write-Output test*') 'Text dekodiert'
    $hex = '4D5A' + ('00' * 100)
    $d2 = Get-PersistenzDekodiert -Text $hex
    Assert-WaechterWahr $d2.IstPE 'MZ-Kopf in Hex erkannt'
    Assert-WaechterGleich $null (Get-PersistenzDekodiert -Text 'C:\Windows\System32;C:\Program Files\Test') 'Pfadliste ist kein Blob'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Verweise: Registry, eigene SID, reg query, Umgebung, EncodedCommand' -Skript {
    $t = Get-TestPersistenzTeile
    $v = Get-PersistenzVerweise -Text (Get-TestPersistenzLader -Schluessel 'HKCU:\Environment' -Name 'UserCache')
    Assert-WaechterEnthaelt @($v.Schluessel) 'HKCU:\Environment' 'Schluessel aus Lader'
    Assert-WaechterWahr ($v.Namen.Contains('UserCache')) 'Wertname aus Lader'
    $sid = Get-PersistenzSid
    $v2 = Get-PersistenzVerweise -Text ($t.Lesen + ' "Registry::HKEY_USERS\' + $sid + '\Environment"')
    Assert-WaechterEnthaelt @($v2.Schluessel) 'HKCU:\Environment' 'eigene SID wird zu HKCU'
    $v3 = Get-PersistenzVerweise -Text 'reg query HKCU\Software\Testfirma /v Daten'
    Assert-WaechterEnthaelt @($v3.Schluessel) 'HKCU:\Software\Testfirma' 'reg query'
    Assert-WaechterWahr ($v3.Namen.Contains('Daten')) 'reg query /v'
    $v4 = Get-PersistenzVerweise -Text "[Environment]::GetEnvironmentVariable('TestCache', 'User')"
    Assert-WaechterWahr ($v4.Umgebung.Contains('TestCache')) 'Umgebungsvariable (API)'
    $roh = 'Write-Output test'
    $kodiert = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($roh))
    Assert-WaechterGleich $roh (Get-PersistenzEncText -Text ($t.Ps + ' ' + $t.Enc + ' ' + $kodiert)) 'EncodedCommand nur zur Analyse dekodiert'
    $profil = (Join-WaechterTestText @('oh-my-posh init pwsh | Invoke-', 'Expression')) + "`nWrite-Output test`n"
    $bereinigt = Get-PersistenzProfilBereinigt -Text $profil
    Assert-WaechterFalsch ($bereinigt -match 'oh-my-posh') 'bekannte Init-Zeile entfernt'
    Assert-WaechterWahr ($bereinigt -match 'Write-Output test') 'restlicher Inhalt bleibt'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Loader-Nachbau: Winlogon-Shell + UserCache + falsche CLSID -> alles Kritisch, korreliert' -Skript {
    $guid = '{A1B2C3D4-E5F6-7890-1234-567890ABCDEF}'
    $winlogon = New-WaechterTestRegistrySchluessel -Name 'Kette\Winlogon'
    $umgebung = New-WaechterTestRegistrySchluessel -Name 'Kette\Environment'
    $klassen = New-WaechterTestRegistrySchluessel -Name 'Kette\Classes\CLSID'
    $clsid = New-WaechterTestRegistrySchluessel -Name ('Kette\Classes\CLSID\' + $guid)
    $hex = Get-TestPersistenzHexBlock
    foreach ($i in 0..2) { Set-WaechterTestRegistryWert -Schluessel $clsid -Name ('CacheBlock_' + $i) -Wert $hex }
    Set-WaechterTestRegistryWert -Schluessel $umgebung -Name 'UserCache' -Wert (Get-TestPersistenzBase64 (Get-TestPersistenzStufe2 -ClsidSchluessel $clsid))
    Set-WaechterTestRegistryWert -Schluessel $winlogon -Name 'Shell' -Wert ('explorer.exe, ' + (Get-TestPersistenzLader -Schluessel $umgebung -Name 'UserCache'))
    $k = New-TestPersistenzKontext
    $eintraege = Get-PersistenzWinlogonEintraege -BenutzerSchluessel @($winlogon) -SystemSchluessel @() -SafeBootSchluessel ''
    Assert-WaechterGleich 1 $eintraege.Count 'ein Startbefehl'
    Find-PersistenzLadeketten -Kontext $k -Befehle $eintraege.ToArray()
    Assert-WaechterWahr (Get-PersistenzLiestNutzlast -Kontext $k -Ort $winlogon -Name 'Shell') 'Winlogon-Shell liest versteckte Nutzlast'
    $f1 = Get-TestPersistenzFunde { Find-PersistenzWinlogon -Kontext $k -BenutzerSchluessel @($winlogon) -SystemSchluessel @() -SafeBootSchluessel '' }
    $f2 = Get-TestPersistenzFunde { Find-PersistenzUmgebung -Kontext $k -BenutzerSchluessel $umgebung -SystemSchluessel '' -ClsidWurzeln @($klassen) }
    $f3 = Get-TestPersistenzFunde { Find-PersistenzClsidNutzlast -Kontext $k -Wurzeln @($klassen) }
    $f14 = Get-TestPersistenzFunde { Find-PersistenzKorrelation -Kontext $k }
    $w = Get-TestPersistenzFund $f1 'Winlogon' 'Shell'
    Assert-WaechterGleich 'Kritisch' $w.Schwere 'Winlogon-Shell-Zusatz'
    Assert-WaechterGleich 'RegistryWert' $w.Aktion.Typ 'Aktion Winlogon'
    Assert-WaechterGleich 'Shell' $w.Aktion.Name 'genau der Wert Shell'
    Assert-WaechterEnthaelt $w.Indikatoren 'kombi-conhost-shell' 'Indikator unsichtbare Konsole'
    Assert-WaechterEnthaelt $w.Indikatoren 'liest-registry-nutzlast' 'Korrelation im Winlogon-Fund'
    $u = Get-TestPersistenzFund $f2 'Registry-Nutzlast' 'UserCache'
    Assert-WaechterGleich 'Kritisch' $u.Schwere 'UserCache'
    Assert-WaechterEnthaelt $u.Indikatoren 'von-autostart-gelesen' 'UserCache wird vom Autostart gelesen'
    Assert-WaechterGleich 'RegistryWert' $u.Aktion.Typ 'Aktion UserCache'
    Assert-WaechterGleich 'UserCache' $u.Aktion.Name 'genau der Wert UserCache'
    $c = Get-TestPersistenzFund $f3 'Registry-Nutzlast'
    Assert-WaechterGleich 'Kritisch' $c.Schwere 'falsche CLSID'
    Assert-WaechterEnthaelt $c.Indikatoren 'loader-clsid' 'Loader-CLSID erkannt'
    Assert-WaechterEnthaelt $c.Indikatoren 'von-autostart-gelesen' 'CLSID wird gelesen'
    Assert-WaechterGleich 'RegistrySchluessel' $c.Aktion.Typ 'Aktion CLSID'
    Assert-WaechterGleich $clsid $c.Aktion.Schluessel 'CLSID-Schluessel'
    Assert-WaechterGleich 0 $f14.Count 'A14 meldet nichts doppelt'
    Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Registry -Schluessel ($umgebung + '\UserCache') -Schwere 'Kritisch') 'UserCache moduluebergreifend (als Kritisch) registriert'
    Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Registry -Schluessel $clsid -Schwere 'Kritisch') 'CLSID (als Kritisch) registriert'
    Test-TestPersistenzAlleGueltig $f1, $f2, $f3
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Loader-Varianten ohne Korrelation: UserCache allein, CLSID allein, Anmeldeskript' -Skript {
    $umgebung = New-WaechterTestRegistrySchluessel -Name 'Variante\Environment'
    $klassen = New-WaechterTestRegistrySchluessel -Name 'Variante\Classes\CLSID'
    $clsid = New-WaechterTestRegistrySchluessel -Name 'Variante\Classes\CLSID\{A1B2C3D4-E5F6-7890-1234-567890ABCDEF}'
    $andere = New-WaechterTestRegistrySchluessel -Name 'Variante\Classes\CLSID\{3F2504E0-4F89-11D3-9A0C-0305E82C3301}'
    Set-WaechterTestRegistryWert -Schluessel $clsid -Name 'Block1' -Wert (Get-TestPersistenzHexBlock 60)
    foreach ($i in 0..4) { Set-WaechterTestRegistryWert -Schluessel $andere -Name ('Data' + $i) -Wert (Get-TestPersistenzHexBlock 400) }
    Set-WaechterTestRegistryWert -Schluessel $umgebung -Name 'UserCache' -Wert (Get-TestPersistenzBase64 (Get-TestPersistenzStufe2 -ClsidSchluessel $clsid))
    Set-WaechterTestRegistryWert -Schluessel $umgebung -Name 'UserInitMprLogonScript' -Wert (Get-TestPersistenzLader -Schluessel $umgebung -Name 'UserCache' -OhneKonsole)
    Set-WaechterTestRegistryWert -Schluessel $umgebung -Name 'TEMP' -Wert '%USERPROFILE%\AppData\Local\Temp' -Art ExpandString
    Set-WaechterTestRegistryWert -Schluessel $umgebung -Name 'OneDrive' -Wert 'C:\Users\Test\OneDrive'
    $k = New-TestPersistenzKontext
    $f2 = Get-TestPersistenzFunde { Find-PersistenzUmgebung -Kontext $k -BenutzerSchluessel $umgebung -SystemSchluessel '' -ClsidWurzeln @($klassen) }
    $f3 = Get-TestPersistenzFunde { Find-PersistenzClsidNutzlast -Kontext $k -Wurzeln @($klassen) }
    Assert-WaechterGleich 'Kritisch' (Get-TestPersistenzFund $f2 'Registry-Nutzlast' 'UserCache').Schwere 'UserCache: dekodiert Registry-Lader'
    $a = Get-TestPersistenzFund $f2 'Anmeldeskript' 'UserInitMprLogonScript'
    Assert-WaechterGleich 'Kritisch' $a.Schwere 'Anmeldeskript mit Indikatoren'
    Assert-WaechterGleich 'RegistryWert' $a.Aktion.Typ 'Aktion Anmeldeskript'
    Assert-WaechterGleich 2 $f2.Count 'TEMP/OneDrive werden nicht gemeldet'
    Assert-WaechterGleich 2 $f3.Count 'beide CLSIDs gemeldet'
    foreach ($f in $f3) { Assert-WaechterGleich 'Kritisch' $f.Schwere ('CLSID ' + $f.Ort) }
    Test-TestPersistenzAlleGueltig $f2, $f3
    $u2 = New-WaechterTestRegistrySchluessel -Name 'Variante\Environment2'
    Set-WaechterTestRegistryWert -Schluessel $u2 -Name 'UserInitMprLogonScript' -Wert 'C:\Windows\System32\notepad.exe'
    $k2 = New-TestPersistenzKontext
    $f4 = Get-TestPersistenzFunde { Find-PersistenzUmgebung -Kontext $k2 -BenutzerSchluessel $u2 -SystemSchluessel '' }
    Assert-WaechterGleich 'Hoch' (Get-TestPersistenzFund $f4 'Anmeldeskript').Schwere 'Anmeldeskript ohne Indikatoren'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Loader-Variante SilentProcessExit: scharf und inaktiv -> Kritisch' -Skript {
    $exe = 'userinit.exe'
    $wert = Join-WaechterTestText @('Monitor', 'Process')
    $spe = New-WaechterTestRegistrySchluessel -Name 'Spe\Ueberwachung'
    $spe1 = New-WaechterTestRegistrySchluessel -Name ('Spe\Ueberwachung\' + $exe)
    $ifeo = New-WaechterTestRegistrySchluessel -Name 'Spe\Ifeo'
    $ifeo1 = New-WaechterTestRegistrySchluessel -Name ('Spe\Ifeo\' + $exe)
    $umgebung = New-WaechterTestRegistrySchluessel -Name 'Spe\Environment'
    Set-WaechterTestRegistryWert -Schluessel $spe1 -Name $wert -Wert (Get-TestPersistenzLader -Schluessel $umgebung -Name 'UserCache')
    Set-WaechterTestRegistryWert -Schluessel $spe1 -Name 'ReportingMode' -Wert 1 -Art DWord
    $k = New-TestPersistenzKontext
    $f = Get-TestPersistenzFunde { Find-PersistenzIfeo -Kontext $k -IfeoSchluessel @($ifeo) -SpeSchluessel @($spe) }
    $s = Get-TestPersistenzFund $f 'IFEO' $wert
    Assert-WaechterGleich 'Kritisch' $s.Schwere 'inaktive Ueberwachung mit Lader'
    Assert-WaechterEnthaelt $s.Indikatoren 'derzeit-inaktiv' 'inaktiv markiert'
    Assert-WaechterWahr ([bool]$s.Daten.Deaktiviert) 'Daten.Deaktiviert'
    Assert-WaechterGleich 'RegistryWert' $s.Aktion.Typ 'Aktion'
    Assert-WaechterGleich $wert $s.Aktion.Name 'genau dieser Wert'
    Set-WaechterTestRegistryWert -Schluessel $ifeo1 -Name 'GlobalFlag' -Wert 512 -Art DWord
    $k2 = New-TestPersistenzKontext
    $f2 = Get-TestPersistenzFunde { Find-PersistenzIfeo -Kontext $k2 -IfeoSchluessel @($ifeo) -SpeSchluessel @($spe) }
    $s2 = Get-TestPersistenzFund $f2 'IFEO' $wert
    Assert-WaechterGleich 'Kritisch' $s2.Schwere 'scharfe Ueberwachung'
    Assert-WaechterFalsch ([bool]$s2.Daten.Deaktiviert) 'scharf erkannt'
    Set-WaechterTestRegistryWert -Schluessel $spe1 -Name $wert -Wert 'C:\Windows\System32\notepad.exe'
    $k3 = New-TestPersistenzKontext
    Set-WaechterTestRegistryWert -Schluessel $ifeo1 -Name 'GlobalFlag' -Wert 0 -Art DWord
    $f3 = Get-TestPersistenzFunde { Find-PersistenzIfeo -Kontext $k3 -IfeoSchluessel @($ifeo) -SpeSchluessel @($spe) }
    Assert-WaechterGleich 'Niedrig' (Get-TestPersistenzFund $f3 'IFEO' $wert).Schwere 'harmlos und inaktiv'
    Test-TestPersistenzAlleGueltig $f, $f2, $f3
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Run-Schluessel: EncodedCommand-Lader, getarnte .jpeg (A4 + A14), harmlose Eintraege' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-run'
    try {
        $t = Get-TestPersistenzTeile
        $umgebung = New-WaechterTestRegistrySchluessel -Name 'Run\Environment'
        $run = New-WaechterTestRegistrySchluessel -Name 'Run\Run'
        $stufe = (Get-TestPersistenzStufe2 -ClsidSchluessel $umgebung)
        $kodiert = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($stufe))
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'Updater' -Wert ($t.Ps + ' -nop -w hidden ' + $t.Enc + ' ' + $kodiert)
        $bild = New-TestPersistenzPe -Pfad (Join-Path $ordner 'urlaub.jpeg')
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'Bild' -Wert ('rundll32.exe "' + $bild + '",Start')
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'Editor' -Wert '"C:\Windows\System32\notepad.exe"'
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'Verwaist' -Wert ('"' + (Join-Path $ordner 'fehlt\nicht-da.exe') + '"')
        $temp = Join-Path $ordner 'Temp'
        [void][System.IO.Directory]::CreateDirectory($temp)
        $tempExe = New-TestPersistenzPe -Pfad (Join-Path $temp 'helfer.exe')
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'TempProgramm' -Wert ('"' + $tempExe + '" /test')
        $k = New-TestPersistenzKontext
        Find-PersistenzLadeketten -Kontext $k -Befehle (Get-PersistenzRunEintraege -Schluessel @($run)).ToArray()
        $f = Get-TestPersistenzFunde { Find-PersistenzRunWerte -Kontext $k -Schluessel @($run) -FreigabeSchluessel '' }
        $f14 = Get-TestPersistenzFunde { Find-PersistenzKorrelation -Kontext $k }
        Assert-WaechterGleich 'Kritisch' (Get-TestPersistenzFund $f 'Autostart-Registry' 'Updater').Schwere 'EncodedCommand mit Registry-Lader'
        $b = Get-TestPersistenzFund $f 'Autostart-Registry' 'Bild'
        Assert-WaechterGleich 'Kritisch' $b.Schwere 'rundll32 mit getarnter .jpeg'
        Assert-WaechterEnthaelt $b.Indikatoren 'getarnte-programmdatei' 'Tarnung'
        $v = Get-TestPersistenzFund $f 'Autostart-Registry' 'Verwaist'
        Assert-WaechterGleich 'Niedrig' $v.Schwere 'verwaister Eintrag'
        $tp = Get-TestPersistenzFund $f 'Autostart-Registry' 'TempProgramm'
        Assert-WaechterGleich 'Mittel' $tp.Schwere 'unsigniertes Programm direkt in einem Temp-Ordner'
        Assert-WaechterEnthaelt $tp.Indikatoren 'appdata-wurzel' 'Temp-/AppData-Wurzel erkannt'
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $tempExe -Schwere 'Mittel') 'Ziel moduluebergreifend (als Mittel) registriert'
        Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $tempExe -Schwere 'Hoch') 'Ziel: ein spaeterer Hoch-Fund wird nicht unterdrueckt'
        foreach ($x in $f) { Assert-WaechterWahr ($x.Name -ne 'Editor') 'notepad aus System32 wird nicht gemeldet' }
        $z = Get-TestPersistenzFund $f14 'Autostart-Ziel'
        Assert-WaechterGleich 'Kritisch' $z.Schwere 'getarnte Datei als Autostart-Ziel'
        Assert-WaechterGleich 'Datei' $z.Aktion.Typ 'Aktion Datei'
        Assert-WaechterGleich (ConvertTo-WaechterNormPfad $bild) (ConvertTo-WaechterNormPfad $z.Aktion.Pfad) 'Pfad der getarnten Datei'
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $bild -Schwere 'Kritisch') 'Datei (als Kritisch) registriert'
        Test-TestPersistenzAlleGueltig $f, $f14
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Umgebung: windir/SystemRoot, .NET-Profiler mit CLSID, Startup-Hooks, COMPlus, PSModulePath' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-env'
    try {
        $benutzer = New-WaechterTestRegistrySchluessel -Name 'Env\Benutzer'
        $system = New-WaechterTestRegistrySchluessel -Name 'Env\System'
        $klassen = New-WaechterTestRegistrySchluessel -Name 'Env\Classes\CLSID'
        $profilerGuid = '{7B1A2C3D-0000-4E5F-9A8B-1C2D3E4F5A6B}'
        $inproc = New-WaechterTestRegistrySchluessel -Name ('Env\Classes\CLSID\' + $profilerGuid + '\InprocServer32')
        $dll = New-TestPersistenzPe -Pfad (Join-Path $ordner 'profiler.dll')
        Set-WaechterTestRegistryWert -Schluessel $inproc -Name '' -Wert $dll
        $etw = Join-WaechterTestText @('COMPlus_', 'ETW', 'Enabled')
        Set-WaechterTestRegistryWert -Schluessel $benutzer -Name 'windir' -Wert 'C:\Users\Public\Test'
        Set-WaechterTestRegistryWert -Schluessel $benutzer -Name 'COR_ENABLE_PROFILING' -Wert '1'
        Set-WaechterTestRegistryWert -Schluessel $benutzer -Name 'COR_PROFILER' -Wert $profilerGuid
        Set-WaechterTestRegistryWert -Schluessel $benutzer -Name 'DOTNET_STARTUP_HOOKS' -Wert (Join-Path $ordner 'hook.dll')
        Set-WaechterTestRegistryWert -Schluessel $benutzer -Name $etw -Wert '0'
        $dok = [Environment]::GetFolderPath('MyDocuments')
        Set-WaechterTestRegistryWert -Schluessel $benutzer -Name 'PSModulePath' -Wert ((Join-Path $dok 'WindowsPowerShell\Modules') + ';' + (Join-Path $ordner 'Module'))
        Set-WaechterTestRegistryWert -Schluessel $benutzer -Name 'Path' -Wert '%USERPROFILE%\AppData\Local\Microsoft\WindowsApps;' -Art ExpandString
        Set-WaechterTestRegistryWert -Schluessel $system -Name 'windir' -Wert '%SystemRoot%' -Art ExpandString
        Set-WaechterTestRegistryWert -Schluessel $system -Name 'SystemRoot' -Wert 'C:\Users\Public\FalschesWindows'
        $k = New-TestPersistenzKontext
        $f = Get-TestPersistenzFunde { Find-PersistenzUmgebung -Kontext $k -BenutzerSchluessel $benutzer -SystemSchluessel $system -ClsidWurzeln @($klassen) }
        $w = Get-TestPersistenzFund $f 'Shell-Hijacking' 'windir'
        Assert-WaechterGleich 'Kritisch' $w.Schwere 'windir in HKCU'
        Assert-WaechterGleich $benutzer $w.Ort 'windir aus dem Benutzerschluessel'
        Assert-WaechterGleich 'RegistryWert' $w.Aktion.Typ 'Aktion windir'
        Assert-WaechterGleich 'windir' $w.Aktion.Name 'genau dieser Wert'
        $sr = Get-TestPersistenzFund $f 'Shell-Hijacking' 'SystemRoot'
        Assert-WaechterGleich 'Kritisch' $sr.Schwere 'SystemRoot abweichend'
        Assert-WaechterGleich $system $sr.Ort 'SystemRoot aus dem Systemschluessel'
        $anzahlWindir = 0; foreach ($x in $f) { if ($x.Name -eq 'windir') { $anzahlWindir++ } }
        Assert-WaechterGleich 1 $anzahlWindir 'korrektes %SystemRoot% in HKLM ist kein Fund'
        $p = Get-TestPersistenzFund $f 'DLL-Injektion' 'COR_PROFILER'
        Assert-WaechterGleich 'Kritisch' $p.Schwere 'COR_PROFILER'
        Assert-WaechterWahr ($p.Beschreibung.IndexOf('profiler.dll', [System.StringComparison]::OrdinalIgnoreCase) -ge 0) 'DLL aus der CLSID im Fund genannt'
        Assert-WaechterGleich (ConvertTo-WaechterNormPfad $dll) (ConvertTo-WaechterNormPfad $p.Daten.Ziel) 'Daten.Ziel = Profiler-DLL'
        Assert-WaechterGleich 'Kritisch' (Get-TestPersistenzFund $f 'DLL-Injektion' 'COR_ENABLE_PROFILING').Schwere 'COR_ENABLE_PROFILING'
        Assert-WaechterGleich 'Kritisch' (Get-TestPersistenzFund $f 'DLL-Injektion' 'DOTNET_STARTUP_HOOKS').Schwere 'Startup-Hooks'
        $c = Get-TestPersistenzFund $f 'DLL-Injektion' $etw
        Assert-WaechterGleich 'Hoch' $c.Schwere 'COMPlus'
        $m = Get-TestPersistenzFund $f 'PowerShell-Profil' 'PSModulePath'
        Assert-WaechterGleich 'Mittel' $m.Schwere 'PSModulePath mit fremdem Ordner'
        foreach ($x in $f) {
            Assert-WaechterGleich 'RegistryWert' $x.Aktion.Typ ('Aktion bei ' + $x.Name)
            Assert-WaechterGleich $x.Name $x.Aktion.Name ('genau der Wert ' + $x.Name)
            Assert-WaechterWahr ($x.Name -ne 'Path') 'Path wird nicht gemeldet'
        }
        Test-TestPersistenzAlleGueltig $f
        $b2 = New-WaechterTestRegistrySchluessel -Name 'Env\Benutzer2'
        Set-WaechterTestRegistryWert -Schluessel $b2 -Name 'PSModulePath' -Wert (Join-Path $dok 'WindowsPowerShell\Modules')
        $k2 = New-TestPersistenzKontext
        $f2 = Get-TestPersistenzFunde { Find-PersistenzUmgebung -Kontext $k2 -BenutzerSchluessel $b2 -SystemSchluessel '' }
        Assert-WaechterGleich 0 $f2.Count 'Standard-PSModulePath'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Shell-/COM-Hijacking, IFEO-Bedienungshilfe, Konsolen-AutoRun' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-hijack'
    try {
        $ms = Join-WaechterTestText @('ms-set', 'tings')
        $de = Join-WaechterTestText @('Delegate', 'Execute')
        $wurzel = New-WaechterTestRegistrySchluessel -Name 'Hijack\Classes'
        $cmd1 = New-WaechterTestRegistrySchluessel -Name ('Hijack\Classes\' + $ms + '\shell\open\command')
        Set-WaechterTestRegistryWert -Schluessel $cmd1 -Name '' -Wert 'cmd.exe /c Write-Output test'
        Set-WaechterTestRegistryWert -Schluessel $cmd1 -Name $de -Wert ''
        $cmd2 = New-WaechterTestRegistrySchluessel -Name 'Hijack\Classes\txtfile\shell\open\command'
        Set-WaechterTestRegistryWert -Schluessel $cmd2 -Name '' -Wert 'C:\Windows\System32\notepad.exe "%1"'
        $cmd3 = New-WaechterTestRegistrySchluessel -Name 'Hijack\Classes\Directory\shell\TestEditor\command'
        Set-WaechterTestRegistryWert -Schluessel $cmd3 -Name '' -Wert 'C:\Windows\System32\notepad.exe "%V"'
        $k = New-TestPersistenzKontext
        $f = Get-TestPersistenzFunde { Find-PersistenzShellHijacking -Kontext $k -KlassenWurzel $wurzel }
        Assert-WaechterGleich 2 $f.Count 'zwei Shell-Funde (Kontextmenue eines Programms ist normal)'
        foreach ($x in $f) {
            if ($x.Ort -eq $cmd1) { Assert-WaechterGleich 'Kritisch' $x.Schwere 'UAC-Umgehung ueber ms-settings' }
            elseif ($x.Ort -eq $cmd2) { Assert-WaechterGleich 'Hoch' $x.Schwere 'txtfile umgeleitet' }
            else { throw ('unerwarteter Fund ' + $x.Ort) }
            Assert-WaechterGleich 'RegistrySchluessel' $x.Aktion.Typ 'Aktion Shell'
            Assert-WaechterGleich $x.Ort $x.Aktion.Schluessel 'command-Schluessel'
        }
        $guid = '{6C1F0D2E-3B4A-4C5D-8E9F-0A1B2C3D4E5F}'
        $com = New-WaechterTestRegistrySchluessel -Name 'Hijack\HKCU-CLSID'
        $inproc = New-WaechterTestRegistrySchluessel -Name ('Hijack\HKCU-CLSID\' + $guid + '\InprocServer32')
        $hklm = New-WaechterTestRegistrySchluessel -Name 'Hijack\HKLM-CLSID'
        [void](New-WaechterTestRegistrySchluessel -Name ('Hijack\HKLM-CLSID\' + $guid))
        Set-WaechterTestRegistryWert -Schluessel $inproc -Name '' -Wert (New-TestPersistenzPe -Pfad (Join-Path $ordner 'komponente.dll'))
        $fc = Get-TestPersistenzFunde { Find-PersistenzComHijacking -Kontext $k -Wurzeln @($com) -HklmWurzel $hklm }
        $c = Get-TestPersistenzFund $fc 'COM-Hijacking'
        Assert-WaechterGleich 'Kritisch' $c.Schwere 'unsignierte DLL im Benutzerordner + Ueberschreibung'
        Assert-WaechterEnthaelt $c.Indikatoren 'com-ueberschreibung' 'Ueberschreibung erkannt'
        Assert-WaechterGleich 'RegistrySchluessel' $c.Aktion.Typ 'Aktion COM'
        $ifeo = New-WaechterTestRegistrySchluessel -Name 'Hijack\Ifeo'
        $bed = New-WaechterTestRegistrySchluessel -Name ('Hijack\Ifeo\' + (Join-WaechterTestText @('set', 'hc.exe')))
        Set-WaechterTestRegistryWert -Schluessel $bed -Name 'Debugger' -Wert 'cmd.exe'
        $fi = Get-TestPersistenzFunde { Find-PersistenzIfeo -Kontext $k -IfeoSchluessel @($ifeo) -SpeSchluessel @() }
        $i = Get-TestPersistenzFund $fi 'IFEO' 'Debugger'
        Assert-WaechterGleich 'Kritisch' $i.Schwere 'Bedienungshilfe umgeleitet'
        Assert-WaechterGleich 'Debugger' $i.Aktion.Name 'Aktion Debugger-Wert'
        $ar1 = New-WaechterTestRegistrySchluessel -Name 'Hijack\CmdA'
        $ar2 = New-WaechterTestRegistrySchluessel -Name 'Hijack\CmdB'
        Set-WaechterTestRegistryWert -Schluessel $ar1 -Name 'AutoRun' -Wert (Get-TestPersistenzLader -Schluessel $ar1 -Name 'Nichts' -OhneKonsole)
        Set-WaechterTestRegistryWert -Schluessel $ar2 -Name 'AutoRun' -Wert '"C:\Program Files (x86)\clink\clink.bat" inject --autorun'
        $fa = Get-TestPersistenzFunde { Find-PersistenzKonsolenAutoRun -Kontext $k -Schluessel @($ar1, $ar2) }
        foreach ($x in $fa) {
            if ($x.Ort -eq $ar1) { Assert-WaechterGleich 'Kritisch' $x.Schwere 'AutoRun mit Lader' }
            else { Assert-WaechterGleich 'Niedrig' $x.Schwere 'Clink' }
        }
        Assert-WaechterGleich 2 $fa.Count 'zwei AutoRun-Funde'
        Test-TestPersistenzAlleGueltig $f, $fc, $fi, $fa
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'PowerShell-Profile und Autostart-Ordner (Testordner)' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-ordner'
    try {
        $t = Get-TestPersistenzTeile
        $p1 = Join-Path $ordner 'profil-a.ps1'
        $p2 = Join-Path $ordner 'profil-b.ps1'
        $laden = Join-WaechterTestText @('Invoke-Web', 'Request -Uri ''http://example.invalid/test.txt'' -OutFile "$env:TEMP\test.txt"')
        $b64 = $t.B64 + '(''V3JpdGUtT3V0cHV0IHRlc3Q='')'
        [System.IO.File]::WriteAllText($p1, ("Write-Output test`r`n" + $laden + "`r`n`$d = " + $b64 + "`r`n"))
        [System.IO.File]::WriteAllText($p2, ((Join-WaechterTestText @('oh-my-posh init powershell | Invoke-', 'Expression')) + "`r`nSet-Alias ll Get-ChildItem`r`nWrite-Output test`r`n"))
        $k = New-TestPersistenzKontext
        $fp = Get-TestPersistenzFunde { Find-PersistenzProfile -Kontext $k -Pfade @($p1, $p2) }
        Assert-WaechterGleich 1 $fp.Count 'nur das Profil mit Download und Base64'
        $pf = Get-TestPersistenzFund $fp 'PowerShell-Profil'
        Assert-WaechterGleich 'Hoch' $pf.Schwere 'Profil mit Download und Base64'
        Assert-WaechterGleich 'Datei' $pf.Aktion.Typ 'Aktion Profil'
        Assert-WaechterGleich $p1 $pf.Aktion.Pfad 'Profilpfad'
        $start = Join-Path $ordner 'Startup'
        [void][System.IO.Directory]::CreateDirectory($start)
        $ini = Join-Path $start 'desktop.ini'
        [System.IO.File]::WriteAllText($ini, "[.ShellClassInfo]`r`n")
        [System.IO.File]::SetAttributes($ini, ([System.IO.FileAttributes]::Hidden -bor [System.IO.FileAttributes]::System))
        [System.IO.File]::WriteAllText((Join-Path $start 'start.bat'), "@echo test`r`n")
        [System.IO.File]::WriteAllText((Join-Path $start 'notiz.txt'), "Write-Output test`r`n")
        $bild = New-TestPersistenzPe -Pfad (Join-Path $start 'bild.png')
        $k2 = New-TestPersistenzKontext
        $fo = Get-TestPersistenzFunde { Find-PersistenzAutostartOrdner -Kontext $k2 -Ordner @($start) -FreigabeSchluessel '' }
        Assert-WaechterGleich 3 $fo.Count 'Textdatei, Skript und getarntes Programm (desktop.ini mit Versteckt+System still)'
        foreach ($x in $fo) { Assert-WaechterFalsch ([string]::Equals([string]$x.Name, 'desktop.ini', [System.StringComparison]::OrdinalIgnoreCase)) 'desktop.ini mit Versteckt+System bleibt still' }
        $n = Get-TestPersistenzFund $fo 'Autostart-Ordner' 'notiz.txt'
        Assert-WaechterGleich 'Niedrig' $n.Schwere 'Textdatei im Autostart-Ordner (Windows oeffnet sie beim Anmelden)'
        Assert-WaechterEnthaelt $n.Indikatoren 'datei-im-autostart' 'Indikator Textdatei'
        Assert-WaechterGleichExakt 'Datei im Autostart-Ordner: notiz.txt' $n.Titel 'Titel Textdatei'
        Assert-WaechterWahr ($n.Beschreibung.IndexOf('bei jeder Anmeldung', [System.StringComparison]::Ordinal) -ge 0) ('Text sagt, dass Windows sie bei jeder Anmeldung oeffnet: ' + $n.Beschreibung)
        Assert-WaechterGleich 'Mittel' (Get-TestPersistenzFund $fo 'Autostart-Ordner' 'start.bat').Schwere 'Skript im Autostart-Ordner'
        $b = Get-TestPersistenzFund $fo 'Autostart-Ordner' 'bild.png'
        Assert-WaechterGleich 'Kritisch' $b.Schwere 'getarntes Programm im Autostart-Ordner'
        Assert-WaechterEnthaelt $b.Indikatoren 'getarnte-programmdatei' 'Tarnung'
        Assert-WaechterGleich 'Datei' $b.Aktion.Typ 'Aktion Datei'
        Assert-WaechterWahr ([string]$b.Daten.DateiHash) 'DateiHash bei Aktion Datei'
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k2 -Art Datei -Schluessel $bild -Schwere 'Kritisch') 'Datei (als Kritisch) registriert'
        foreach ($attr in @([System.IO.FileAttributes]::Normal, [System.IO.FileAttributes]::Hidden)) {
            $start2 = Join-Path $ordner ('Startup-' + [int]$attr)
            [void][System.IO.Directory]::CreateDirectory($start2)
            $ini2 = Join-Path $start2 'desktop.ini'
            [System.IO.File]::WriteAllText($ini2, "[.ShellClassInfo]`r`n")
            [System.IO.File]::SetAttributes($ini2, $attr)
            $fo2 = Get-TestPersistenzFunde { Find-PersistenzAutostartOrdner -Kontext (New-TestPersistenzKontext) -Ordner @($start2) -FreigabeSchluessel '' }
            Assert-WaechterGleich 1 $fo2.Count ('desktop.ini mit Attributen ' + $attr + ' wird gemeldet')
            $d = Get-TestPersistenzFund $fo2 'Autostart-Ordner' 'desktop.ini'
            Assert-WaechterWahr ((Get-WaechterSchwereRang $d.Schwere) -ge (Get-WaechterSchwereRang 'Niedrig')) ('desktop.ini (' + $attr + ') mindestens Niedrig, ist ' + $d.Schwere)
            if ($attr -eq [System.IO.FileAttributes]::Normal) {
                Assert-WaechterGleich 'Niedrig' $d.Schwere 'desktop.ini ohne Attribute: Niedrig'
                Assert-WaechterWahr ($d.Beschreibung.IndexOf('bei jeder Anmeldung', [System.StringComparison]::Ordinal) -ge 0) 'desktop.ini ohne Attribute: Text wie bei jeder Datei'
            }
            Test-TestPersistenzAlleGueltig $fo2
        }
        $start3 = Join-Path $ordner 'Startup-thumbs'
        [void][System.IO.Directory]::CreateDirectory($start3)
        $tdb = Join-Path $start3 'Thumbs.db'
        [System.IO.File]::WriteAllText($tdb, "test`r`n")
        [System.IO.File]::SetAttributes($tdb, ([System.IO.FileAttributes]::Hidden -bor [System.IO.FileAttributes]::System))
        $fo3 = Get-TestPersistenzFunde { Find-PersistenzAutostartOrdner -Kontext (New-TestPersistenzKontext) -Ordner @($start3) -FreigabeSchluessel '' }
        Assert-WaechterGleich 1 $fo3.Count 'Thumbs.db mit Versteckt+System wird gemeldet'
        $tf = Get-TestPersistenzFund $fo3 'Autostart-Ordner' 'Thumbs.db'
        Assert-WaechterWahr ((Get-WaechterSchwereRang $tf.Schwere) -ge (Get-WaechterSchwereRang 'Niedrig')) ('Thumbs.db mindestens Niedrig, ist ' + $tf.Schwere)
        Assert-WaechterEnthaelt $tf.Indikatoren 'versteckte-datei' 'Thumbs.db: versteckt'
        Test-TestPersistenzAlleGueltig $fo3
        Test-TestPersistenzAlleGueltig $fp, $fo
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Geplante Aufgaben (vorbereitete Objekte): versteckter Lader Kritisch, Windows-Aufgabe still' -Skript {
    $umgebung = New-WaechterTestRegistrySchluessel -Name 'Aufgabe\Environment'
    $anmeldung = [pscustomobject]@{ CimClass = [pscustomobject]@{ CimClassName = 'MSFT_TaskLogonTrigger' } }
    $lader = [pscustomobject]@{
        TaskPath = '\'; TaskName = 'TestAufgabeLader'; State = 'Ready'; Author = 'Test'
        Settings = [pscustomobject]@{ Hidden = $true }; Principal = [pscustomobject]@{ RunLevel = 'Highest' }
        Actions = @([pscustomobject]@{ Execute = 'conhost.exe'; Arguments = ('--head' + 'less ' + (Get-TestPersistenzLader -Schluessel $umgebung -Name 'UserCache' -OhneKonsole)) })
        Triggers = @($anmeldung)
    }
    $windows = [pscustomobject]@{
        TaskPath = '\Microsoft\Windows\TestOrdner\'; TaskName = 'TestSystemAufgabe'; State = 'Ready'; Author = 'Microsoft Corporation'
        Settings = [pscustomobject]@{ Hidden = $true }; Principal = [pscustomobject]@{ RunLevel = 'Limited' }
        Actions = @([pscustomobject]@{ Execute = '%windir%\system32\notepad.exe'; Arguments = '' })
        Triggers = @($anmeldung)
    }
    $k = New-TestPersistenzKontext
    $f = Get-TestPersistenzFunde { Find-PersistenzAufgaben -Kontext $k -Aufgaben @($lader, $windows) -OhneTaskCache }
    Assert-WaechterGleich 1 $f.Count 'nur die versteckte Lader-Aufgabe'
    $a = Get-TestPersistenzFund $f 'Geplante Aufgabe' 'TestAufgabeLader'
    Assert-WaechterGleich 'Kritisch' $a.Schwere 'versteckte Aufgabe mit Lader'
    Assert-WaechterEnthaelt $a.Indikatoren 'versteckte-aufgabe' 'versteckt markiert'
    Assert-WaechterEnthaelt $a.Indikatoren 'kombi-conhost-shell' 'unsichtbare Konsole'
    Assert-WaechterGleich 'GeplanteAufgabe' $a.Aktion.Typ 'Aktion Aufgabe'
    Assert-WaechterGleich '\' $a.Aktion.Pfad 'Aufgabenordner'
    Assert-WaechterGleich 'TestAufgabeLader' $a.Aktion.Name 'Aufgabenname'
    Assert-WaechterWahr ([string]$a.Daten.Ausloeser -eq 'Anmeldung') 'Ausloeser Anmeldung'
    Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Aufgabe -Schluessel '\TestAufgabeLader' -Schwere 'Kritisch') 'Aufgabe (als Kritisch) registriert'
    Test-TestPersistenzAlleGueltig $f
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Dienste, Treiber, WMI (vorbereitete Objekte) und Active Setup (Test-Schluessel)' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-dienste'
    try {
        $umgebung = New-WaechterTestRegistrySchluessel -Name 'Dienst\Environment'
        $exe = New-TestPersistenzPe -Pfad (Join-Path $ordner 'dienst.exe')
        $dll = New-TestPersistenzPe -Pfad (Join-Path $ordner 'dienst.dll')
        $sys = New-TestPersistenzPe -Pfad (Join-Path $ordner 'treiber.sys')
        $d1 = [pscustomobject]@{ Name = 'xk7q2zt9'; DisplayName = 'Test'; PathName = ('"' + $exe + '"'); StartMode = 'Auto'; State = 'Stopped'; StartName = 'LocalSystem' }
        $d2 = [pscustomobject]@{ Name = 'TestDienstSkript'; DisplayName = 'Test'; PathName = (Get-TestPersistenzLader -Schluessel $umgebung -Name 'UserCache' -OhneKonsole); StartMode = 'Auto'; State = 'Stopped'; StartName = 'LocalSystem' }
        $t1 = [pscustomobject]@{ Name = 'TestTreiber'; ImagePath = $sys; Start = 3; Typ = 1 }
        $t2 = [pscustomobject]@{ Name = 'TestTreiberSystem'; ImagePath = 'System32\drivers\null.sys'; Start = 1; Typ = 1 }
        $k = New-TestPersistenzKontext
        $fd = Get-TestPersistenzFunde { Find-PersistenzDienste -Kontext $k -Dienste @($d1, $d2) -Treiber @($t1, $t2) }
        $x = Get-TestPersistenzFund $fd 'Dienst' 'xk7q2zt9'
        Assert-WaechterGleich 'Hoch' $x.Schwere 'unsigniertes Programm im Benutzerordner'
        Assert-WaechterEnthaelt $x.Indikatoren 'zufallsname' 'Zufallsname'
        Assert-WaechterGleich 'Dienst' $x.Aktion.Typ 'Aktion Dienst'
        Assert-WaechterGleich 'xk7q2zt9' $x.Aktion.Name 'Dienstname'
        Assert-WaechterGleich 'Kritisch' (Get-TestPersistenzFund $fd 'Dienst' 'TestDienstSkript').Schwere 'Dienst startet Lader im Skript-Host'
        Assert-WaechterGleich 'Hoch' (Get-TestPersistenzFund $fd 'Dienst' 'TestTreiber').Schwere 'unsignierter Treiber ausserhalb des Treiberordners'
        foreach ($y in $fd) { Assert-WaechterWahr ($y.Name -ne 'TestTreiberSystem') 'Treiber im Treiberordner wird nicht gemeldet' }
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Dienst -Schluessel 'xk7q2zt9' -Schwere 'Hoch') 'Dienst (als Hoch) registriert'
        Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Dienst -Schluessel 'xk7q2zt9' -Schwere 'Kritisch') 'Dienst: ein spaeterer Kritisch-Fund wird nicht unterdrueckt'
        $d3 = [pscustomobject]@{ Name = 'TestDienstDll'; DisplayName = 'Test'; PathName = 'C:\Windows\system32\svchost.exe -k netsvcs -p'; StartMode = 'Auto'; State = 'Running'; StartName = 'LocalSystem' }
        $fs = Get-TestPersistenzFunde { Find-PersistenzDienstVerdacht -Kontext $k -Dienst $d3 -ServiceDll $dll }
        Assert-WaechterGleich 'Hoch' (Get-TestPersistenzFund $fs 'Dienst' 'TestDienstDll').Schwere 'ServiceDll im Benutzerordner'
        $wmi = [pscustomobject]@{
            Filter = @([pscustomobject]@{ Name = 'TestFilter'; Query = 'SELECT * FROM __InstanceModificationEvent WITHIN 60' })
            CommandLine = @([pscustomobject]@{ Name = 'TestVerbraucher'; CommandLineTemplate = (Get-TestPersistenzLader -Schluessel $umgebung -Name 'UserCache'); ExecutablePath = $null })
            ActiveScript = @()
            Bindungen = @([pscustomobject]@{ Consumer = [pscustomobject]@{ Name = 'TestVerbraucher' }; Filter = [pscustomobject]@{ Name = 'TestFilter' } })
            Fehler = $null
        }
        $fw = Get-TestPersistenzFunde { Find-PersistenzWmi -Kontext $k -Objekte $wmi }
        $w = Get-TestPersistenzFund $fw 'WMI-Abonnement' 'TestVerbraucher'
        Assert-WaechterGleich 'Kritisch' $w.Schwere 'WMI-Lader'
        Assert-WaechterGleich 'Keine' $w.Aktion.Typ 'WMI nur mit Anleitung'
        Assert-WaechterGleich 'TestFilter' $w.Daten.Filter 'Filter verknuepft'
        Assert-WaechterWahr ($w.Empfehlung.IndexOf('__FilterToConsumerBinding', [System.StringComparison]::Ordinal) -ge 0) 'Empfehlung beschreibt das Entfernen'
        $o = [System.StringComparison]::Ordinal
        $namen = @('TestVerbraucher$(Write-Output test)', "Test'Verbraucher; Write-Output test; '", ('Test' + [char]0x2019 + 'Verbraucher $(Write-Output test)'))
        foreach ($boeserName in $namen) {
            $wmi2 = [pscustomobject]@{
                Filter = @(); ActiveScript = @(); Bindungen = @(); Fehler = $null
                CommandLine = @([pscustomobject]@{ Name = $boeserName; CommandLineTemplate = 'C:\Windows\System32\notepad.exe'; ExecutablePath = $null })
            }
            $fw2 = Get-TestPersistenzFunde { Find-PersistenzWmi -Kontext (New-TestPersistenzKontext) -Objekte $wmi2 }
            $w2 = Get-TestPersistenzFund $fw2 'WMI-Abonnement' $boeserName
            $empf = [string]$w2.Empfehlung
            $lit = ConvertTo-WaechterPsLiteral $boeserName
            Assert-WaechterWahr ($null -ne $lit) ('Literal moeglich: ' + $boeserName)
            Assert-WaechterWahr ($empf.IndexOf('Get-CimInstance', $o) -ge 0) ('kopierbarer Befehl vorhanden: ' + $empf)
            Assert-WaechterWahr ($empf.IndexOf($lit, $o) -ge 0) ('Name als Literal im Befehl: ' + $empf)
            $rest = $empf.Replace($lit, '')
            Assert-WaechterWahr ($rest.IndexOf($boeserName, $o) -lt 0) ('roher Name ausserhalb des Literals: ' + $empf)
            Assert-WaechterWahr ($rest.IndexOf('$(', $o) -lt 0) ('$( ausserhalb des Literals: ' + $empf)
            Test-TestPersistenzAlleGueltig $fw2
        }
        $zeilenName = "TestVerbraucher`nWrite-Output test"
        $wmi3 = [pscustomobject]@{
            Filter = @(); ActiveScript = @(); Bindungen = @(); Fehler = $null
            CommandLine = @([pscustomobject]@{ Name = $zeilenName; CommandLineTemplate = 'C:\Windows\System32\notepad.exe'; ExecutablePath = $null })
        }
        $fw3 = Get-TestPersistenzFunde { Find-PersistenzWmi -Kontext (New-TestPersistenzKontext) -Objekte $wmi3 }
        $w3 = Get-TestPersistenzFund $fw3 'WMI-Abonnement' $zeilenName
        Assert-WaechterWahr (([string]$w3.Empfehlung).IndexOf('Get-CimInstance', $o) -lt 0) ('kein Befehl bei Zeilenumbruch im Namen: ' + $w3.Empfehlung)
        Assert-WaechterWahr (([string]$w3.Empfehlung).IndexOf($zeilenName, $o) -lt 0) 'roher Name nicht in der Empfehlung'
        Test-TestPersistenzAlleGueltig $fw3
        $as = New-WaechterTestRegistrySchluessel -Name 'ActiveSetup\Installed Components'
        $as1 = New-WaechterTestRegistrySchluessel -Name 'ActiveSetup\Installed Components\{3C5B1F2A-7D4E-4B6A-9C8D-2E1F0A3B4C5D}'
        $as2 = New-WaechterTestRegistrySchluessel -Name 'ActiveSetup\Installed Components\{8E0D2C4B-1A3F-4E5D-B6C7-9F8E7D6C5B4A}'
        Set-WaechterTestRegistryWert -Schluessel $as1 -Name 'StubPath' -Wert (Get-TestPersistenzLader -Schluessel $umgebung -Name 'UserCache')
        Set-WaechterTestRegistryWert -Schluessel $as2 -Name 'StubPath' -Wert '"C:\Windows\System32\notepad.exe"'
        $fa = Get-TestPersistenzFunde { Find-PersistenzActiveSetup -Kontext $k -Schluessel @($as) }
        Assert-WaechterGleich 1 $fa.Count 'nur der Lader'
        $a = Get-TestPersistenzFund $fa 'Active Setup' 'StubPath'
        Assert-WaechterGleich 'Kritisch' $a.Schwere 'Active-Setup-Lader'
        Assert-WaechterGleich $as1 $a.Aktion.Schluessel 'Aktion am Komponenten-Schluessel'
        Assert-WaechterGleich 'StubPath' $a.Aktion.Name 'genau der Wert StubPath'
        Test-TestPersistenzAlleGueltig $fd, $fs, $fw, $fa
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'DLL-Einschleusung und Systemerweiterungen (Test-Schluessel)' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-erweiterung'
    try {
        $appinit = Join-WaechterTestText @('AppInit', '_DLLs')
        $win1 = New-WaechterTestRegistrySchluessel -Name 'Erweiterung\Windows1'
        $win2 = New-WaechterTestRegistrySchluessel -Name 'Erweiterung\Windows2'
        $cert = New-WaechterTestRegistrySchluessel -Name ('Erweiterung\' + (Join-WaechterTestText @('App', 'CertDlls')))
        Set-WaechterTestRegistryWert -Schluessel $win1 -Name $appinit -Wert (Join-Path $ordner 'erweiterung.dll')
        Set-WaechterTestRegistryWert -Schluessel $win1 -Name ('Load' + $appinit) -Wert 1 -Art DWord
        Set-WaechterTestRegistryWert -Schluessel $win2 -Name $appinit -Wert (Join-Path $ordner 'erweiterung.dll')
        Set-WaechterTestRegistryWert -Schluessel $cert -Name 'Test' -Wert (Join-Path $ordner 'zertifikat.dll')
        $k = New-TestPersistenzKontext
        $fd = Get-TestPersistenzFunde { Find-PersistenzDllInjektion -Kontext $k -WindowsSchluessel @($win1, $win2) -AppCertSchluessel $cert }
        Assert-WaechterGleich 3 $fd.Count 'zwei AppInit-Orte und ein AppCert-Eintrag'
        foreach ($x in $fd) {
            if ($x.Ort -eq $win1) { Assert-WaechterGleich 'Hoch' $x.Schwere 'AppInit eingeschaltet' }
            elseif ($x.Ort -eq $win2) { Assert-WaechterGleich 'Mittel' $x.Schwere 'AppInit ausgeschaltet' }
            else { Assert-WaechterGleich 'Hoch' $x.Schwere 'AppCert'; Assert-WaechterGleich 'Test' $x.Aktion.Name 'AppCert-Wert' }
        }
        $lsa = New-WaechterTestRegistrySchluessel -Name 'Erweiterung\Lsa'
        $sm = New-WaechterTestRegistrySchluessel -Name 'Erweiterung\SessionManager'
        $mon = New-WaechterTestRegistrySchluessel -Name 'Erweiterung\Monitors'
        $mon1 = New-WaechterTestRegistrySchluessel -Name 'Erweiterung\Monitors\Local Port'
        $mon2 = New-WaechterTestRegistrySchluessel -Name 'Erweiterung\Monitors\Testmonitor'
        $netsh = New-WaechterTestRegistrySchluessel -Name 'Erweiterung\NetSh'
        Set-WaechterTestRegistryWert -Schluessel $lsa -Name 'Security Packages' -Wert ([string[]]@('kerberos', 'msv1_0', 'schannel', 'wdigest', 'tspkg', 'pku2u', '""')) -Art MultiString
        Set-WaechterTestRegistryWert -Schluessel $lsa -Name 'Authentication Packages' -Wert ([string[]]@('msv1_0')) -Art MultiString
        Set-WaechterTestRegistryWert -Schluessel $lsa -Name 'Notification Packages' -Wert ([string[]]@('scecli', 'testpaket')) -Art MultiString
        Set-WaechterTestRegistryWert -Schluessel $sm -Name 'BootExecute' -Wert ([string[]]@('autocheck autochk *', 'testboot')) -Art MultiString
        Set-WaechterTestRegistryWert -Schluessel $mon1 -Name 'Driver' -Wert 'localspl.dll'
        Set-WaechterTestRegistryWert -Schluessel $mon2 -Name 'Driver' -Wert (New-TestPersistenzPe -Pfad (Join-Path $ordner 'monitor.dll'))
        Set-WaechterTestRegistryWert -Schluessel $netsh -Name 'ifmon' -Wert 'ifmon.dll'
        Set-WaechterTestRegistryWert -Schluessel $netsh -Name 'testhelfer' -Wert (New-TestPersistenzPe -Pfad (Join-Path $ordner 'helfer.dll'))
        $fs = Get-TestPersistenzFunde { Find-PersistenzSystemerweiterungen -Kontext $k -LsaSchluessel $lsa -SessionSchluessel $sm -MonitorSchluessel $mon -NetShSchluessel $netsh }
        Assert-WaechterGleich 4 $fs.Count 'LSA-Zusatz, BootExecute-Zusatz, Druckmonitor, NetSh-Helfer'
        $l = Get-TestPersistenzFund $fs 'Systemerweiterung' 'Notification Packages'
        Assert-WaechterGleich 'Mittel' $l.Schwere 'fehlende Paket-DLL'
        Assert-WaechterEnthaelt @($l.Aktion.Sollwert) 'scecli' 'Sollwert behaelt das Standardpaket'
        Assert-WaechterFalsch (@($l.Aktion.Sollwert) -contains 'testpaket') 'Sollwert ohne fremdes Paket'
        Assert-WaechterGleich 'Mittel' (Get-TestPersistenzFund $fs 'Systemerweiterung' 'BootExecute').Schwere 'BootExecute-Zusatz'
        $m = Get-TestPersistenzFund $fs 'Systemerweiterung' 'Driver'
        Assert-WaechterGleich 'Hoch' $m.Schwere 'unsignierter Druckmonitor'
        Assert-WaechterGleich $mon2 $m.Ort 'nur der fremde Monitor'
        Assert-WaechterGleich 'Hoch' (Get-TestPersistenzFund $fs 'Systemerweiterung' 'testhelfer').Schwere 'unsignierter NetSh-Helfer'
        Test-TestPersistenzAlleGueltig $fd, $fs
    } finally { Remove-WaechterTestOrdner $ordner }
}

function Test-TestPersistenzMindestensHoch {
    param([Parameter(Mandatory = $true)][psobject]$Fund)
    return ((Get-WaechterSchwereRang $Fund.Schwere) -ge (Get-WaechterSchwereRang 'Hoch'))
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Ordinal: Run-Eintrag mit U+200B im System32-Pfad wird gemeldet, nicht als bekannt eingestuft' -Skript {
    $run = New-WaechterTestRegistrySchluessel -Name 'Ordinal\Run'
    $namen = New-Object System.Collections.Generic.List[string]
    foreach ($c in @(0x200B, 0x200D, 0x202E, 0xFEFF, 0x00AD, 0x2060)) {
        $z = [string][char]$c
        $n1 = 'System32Dienst-{0:X4}' -f $c
        $n2 = 'WindowsExplorer-{0:X4}' -f $c
        Set-WaechterTestRegistryWert -Schluessel $run -Name $n1 -Wert ('"C:\Win' + $z + 'dows\System32\svchost.exe" -k netsvcs')
        Set-WaechterTestRegistryWert -Schluessel $run -Name $n2 -Wert ('"C:\Win' + $z + 'dows\explorer.exe"')
        $namen.Add($n1); $namen.Add($n2)
    }
    Set-WaechterTestRegistryWert -Schluessel $run -Name 'EchtEditor' -Wert '"C:\Windows\System32\notepad.exe"'
    Set-WaechterTestRegistryWert -Schluessel $run -Name 'EchtExplorer' -Wert '"C:\Windows\explorer.exe"'
    $k = New-TestPersistenzKontext
    $echt = Get-PersistenzBefehlInfo -Kontext $k -Befehl '"C:\Windows\explorer.exe"'
    Assert-WaechterWahr $echt.ZielWindowsPfad 'echter explorer.exe gilt als Windows-eigen'
    Assert-WaechterGleich 0 @($echt.Unsichtbar).Count 'echter Pfad ohne unsichtbare Zeichen'
    [void](Get-PersistenzBefehlInfo -Kontext $k -Befehl '"C:\Windows\System32\svchost.exe" -k netsvcs')
    $f = Get-TestPersistenzFunde { Find-PersistenzRunWerte -Kontext $k -Schluessel @($run) -FreigabeSchluessel '' }
    Assert-WaechterGleich $namen.Count $f.Count 'genau die getarnten Eintraege (echte Windows-Pfade bleiben still)'
    foreach ($n in $namen) {
        $x = Get-TestPersistenzFund $f 'Autostart-Registry' $n
        Assert-WaechterWahr (Test-TestPersistenzMindestensHoch $x) ($n + ': mindestens Hoch, ist ' + $x.Schwere)
        Assert-WaechterEnthaelt $x.Indikatoren 'unsichtbare-zeichen-pfad' ($n + ': Indikator')
        Assert-WaechterEnthaelt $x.Indikatoren 'nachahmung' ($n + ': ahmt eine Windows-Datei nach')
        Assert-WaechterWahr ([string]::IsNullOrEmpty([string]$x.Whitelist)) ($n + ': nicht ueber die Whitelist als bekannt eingestuft')
        Assert-WaechterWahr ($x.Beschreibung.IndexOf('<U+', [System.StringComparison]::Ordinal) -ge 0) ($n + ': Zeichen im Text sichtbar gemacht')
        Assert-WaechterGleich 'RegistryWert' $x.Aktion.Typ ($n + ': Aktion')
        Assert-WaechterGleich $n $x.Aktion.Name ($n + ': genau dieser Wert')
    }
    $i = Get-PersistenzBefehlInfo -Kontext $k -Befehl ('"C:\Win' + [char]0x200B + 'dows\System32\svchost.exe" -k netsvcs')
    Assert-WaechterFalsch $i.ZielWindowsPfad 'U+200B-Pfad gilt nicht als Windows-Pfad'
    Assert-WaechterEnthaelt $i.Unsichtbar 'U+200B' 'U+200B erkannt'
    $j = Get-PersistenzBefehlInfo -Kontext $k -Befehl ('"C:\Win' + [char]0x200D + 'dows\explorer.exe"')
    Assert-WaechterFalsch $j.ZielWindowsPfad 'U+200D-Pfad gilt nicht als Windows-Ordner'
    Assert-WaechterFalsch ([object]::ReferenceEquals($echt, $j)) 'eigener Cache-Eintrag fuer den getarnten Befehl'
    Test-TestPersistenzAlleGueltig $f
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Ordinal: Winlogon-Sollwerte, windir und IFEO-Namen mit unsichtbaren Zeichen gelten als Abweichung' -Skript {
    $wl = New-WaechterTestRegistrySchluessel -Name 'OrdinalWinlogon\Winlogon'
    Set-WaechterTestRegistryWert -Schluessel $wl -Name 'Shell' -Wert ('explorer' + [char]0xFEFF + '.exe')
    Set-WaechterTestRegistryWert -Schluessel $wl -Name 'Userinit' -Wert (([Environment]::GetFolderPath('Windows')).TrimEnd('\') + '\system32\userinit.exe,')
    $k = New-TestPersistenzKontext
    $f = Get-TestPersistenzFunde { Find-PersistenzWinlogon -Kontext $k -BenutzerSchluessel @() -SystemSchluessel @($wl) -SafeBootSchluessel '' }
    Assert-WaechterGleich 1 $f.Count 'nur Shell weicht ab, Userinit ist der Windows-Standard'
    $s = Get-TestPersistenzFund $f 'Winlogon' 'Shell'
    Assert-WaechterWahr (Test-TestPersistenzMindestensHoch $s) ('Shell mindestens Hoch, ist ' + $s.Schwere)
    Assert-WaechterEnthaelt $s.Indikatoren 'winlogon-abweichung' 'Abweichung vom Sollwert'
    Assert-WaechterEnthaelt $s.Indikatoren 'unsichtbare-zeichen-pfad' 'unsichtbares Zeichen erkannt'
    Assert-WaechterGleichExakt 'explorer.exe' $s.Aktion.Sollwert 'Aktion setzt den Windows-Standard'
    Set-WaechterTestRegistryWert -Schluessel $wl -Name 'Shell' -Wert 'explorer.exe'
    Set-WaechterTestRegistryWert -Schluessel $wl -Name 'Userinit' -Wert ('C:\Win' + [char]0x200D + 'dows\system32\userinit.exe,')
    $k2 = New-TestPersistenzKontext
    $f2 = Get-TestPersistenzFunde { Find-PersistenzWinlogon -Kontext $k2 -BenutzerSchluessel @() -SystemSchluessel @($wl) -SafeBootSchluessel '' }
    Assert-WaechterGleich 1 $f2.Count 'nur Userinit weicht ab, Shell ist der Windows-Standard'
    $u = Get-TestPersistenzFund $f2 'Winlogon' 'Userinit'
    Assert-WaechterWahr (Test-TestPersistenzMindestensHoch $u) ('Userinit mindestens Hoch, ist ' + $u.Schwere)
    Assert-WaechterEnthaelt $u.Indikatoren 'unsichtbare-zeichen-pfad' 'Userinit: unsichtbares Zeichen'
    $benutzer = New-WaechterTestRegistrySchluessel -Name 'OrdinalWinlogon\BenutzerUmgebung'
    $system = New-WaechterTestRegistrySchluessel -Name 'OrdinalWinlogon\SystemUmgebung'
    $win = ([Environment]::GetFolderPath('Windows')).TrimEnd('\')
    Set-WaechterTestRegistryWert -Schluessel $system -Name 'windir' -Wert ($win.Substring(0, 6) + [char]0x200D + $win.Substring(6))
    Set-WaechterTestRegistryWert -Schluessel $system -Name 'SystemRoot' -Wert $win
    $k3 = New-TestPersistenzKontext
    $fu = Get-TestPersistenzFunde { Find-PersistenzUmgebung -Kontext $k3 -BenutzerSchluessel $benutzer -SystemSchluessel $system }
    Assert-WaechterGleich 1 $fu.Count 'nur windir (SystemRoot ist echt)'
    $w = Get-TestPersistenzFund $fu 'Shell-Hijacking' 'windir'
    Assert-WaechterGleich 'Kritisch' $w.Schwere 'windir mit unsichtbarem Zeichen'
    Assert-WaechterEnthaelt $w.Indikatoren 'unsichtbare-zeichen-pfad' 'windir: Indikator'
    $ifeo = New-WaechterTestRegistrySchluessel -Name 'OrdinalWinlogon\Ifeo'
    $getarnt = New-WaechterTestRegistrySchluessel -Name ('OrdinalWinlogon\Ifeo\' + (Join-WaechterTestText @('set', 'hc')) + [char]0x200D + '.exe')
    Set-WaechterTestRegistryWert -Schluessel $getarnt -Name 'Debugger' -Wert 'cmd.exe'
    $k4 = New-TestPersistenzKontext
    $fi = Get-TestPersistenzFunde { Find-PersistenzIfeo -Kontext $k4 -IfeoSchluessel @($ifeo) -SpeSchluessel @() }
    $d = Get-TestPersistenzFund $fi 'IFEO' 'Debugger'
    Assert-WaechterGleich 'Hoch' $d.Schwere 'getarnter Name: Hoch, aber keine Bedienungshilfe'
    Assert-WaechterFalsch (@($d.Indikatoren) -contains 'bedienungshilfe-hintertuer') 'nicht als echte Bedienungshilfe gewertet'
    Assert-WaechterEnthaelt $d.Indikatoren 'unsichtbare-zeichen-name' 'getarnter Programmname'
    Assert-WaechterWahr ($d.Titel.IndexOf('<U+200D>', [System.StringComparison]::Ordinal) -ge 0) ('Titel macht das Zeichen sichtbar: ' + $d.Titel)
    Test-TestPersistenzAlleGueltig $f, $f2, $fu, $fi
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Ordinal: Erkennung unsichtbarer Zeichen ohne Fehlalarm (Umlaute, Emoji, CJK)' -Skript {
    foreach ($c in @(0x200B, 0x200D, 0x200E, 0x202E, 0x2066, 0xFEFF, 0x00AD, 0x00A0, 0x2060, 0x180E, 0x3164, 0x034F)) {
        $code = 'U+{0:X4}' -f $c
        $u = Get-PersistenzUnsichtbar ('C:\Win' + [char]$c + 'dows\x.exe')
        Assert-WaechterEnthaelt $u.Codes $code ($code + ' erkannt')
        Assert-WaechterGleichExakt 'C:\Windows\x.exe' $u.Bereinigt ($code + ' bereinigt')
        Assert-WaechterGleichExakt ('C:\Win<' + $code + '>dows\x.exe') $u.Anzeige ($code + ' sichtbar gemacht')
    }
    Assert-WaechterEnthaelt (Get-PersistenzUnsichtbar ('C:\Win' + [char]::ConvertFromUtf32(0xE0041) + 'dows\x.exe')).Codes 'U+E0041' 'Tag-Zeichen (Ersatzpaar)'
    Assert-WaechterEnthaelt (Get-PersistenzUnsichtbar ('C:\Win' + [char]0 + 'dows\x.exe')).Codes 'U+0000' 'NUL mitten im Pfad'
    Assert-WaechterGleich 0 @((Get-PersistenzUnsichtbar ('C:\Windows\x.exe' + [char]0)).Codes).Count 'NUL am Ende (Registry-Rest) zaehlt nicht'
    $emoji = [char]::ConvertFromUtf32(0x1F469) + [char]0x200D + [char]::ConvertFromUtf32(0x1F4BB)
    $normal = @(
        ('C:\Program Files\M' + [char]0xFC + 'ller Software\app.exe'),
        ('C:\Users\Test\' + [char]0x30C6 + [char]0x30B9 + [char]0x30C8 + '\app.exe'),
        ('C:\Users\Test\Bilder ' + $emoji + '\app.exe'),
        ('C:\Users\Test\Ordner' + [char]0x3000 + 'Zwei\app.exe'),
        'C:\Program Files (x86)\Test\app.exe'
    )
    $k = New-TestPersistenzKontext
    foreach ($p in $normal) {
        Assert-WaechterGleich 0 @((Get-PersistenzUnsichtbar $p).Codes).Count ('kein Fehlalarm: ' + $p)
        $i = Get-PersistenzBefehlInfo -Kontext $k -Befehl ('"' + $p + '" --start')
        Assert-WaechterGleich 0 @($i.Unsichtbar).Count ('Befehl ohne Fehlalarm: ' + $p)
        Assert-WaechterFalsch (@($i.Indikatoren) -contains 'unsichtbare-zeichen-pfad') ('kein Indikator: ' + $p)
    }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Analyse-Cache trennt Werte mit gleicher Laenge und gleichem Hashcode' -Skript {
    $boese = Get-TestPersistenzLader -Schluessel 'HKCU:\Software\WaechterTest\Leer' -Name 'Leer'
    $harmlos = ('Write-Output test ' * ([int]($boese.Length / 18) + 1)).Substring(0, $boese.Length)
    $a = 'x' + [char]0 + $harmlos
    $b = 'x' + [char]0 + $boese
    Assert-WaechterGleich $a.Length $b.Length 'gleiche Laenge'
    $alteKollision = ($a.GetHashCode() -eq $b.GetHashCode())
    $k = New-TestPersistenzKontext
    $erstA = Get-PersistenzNutzlastAnalyse -Kontext $k -Wert $a
    $dannB = Get-PersistenzNutzlastAnalyse -Kontext $k -Wert $b
    $nurB = Get-PersistenzNutzlastAnalyse -Kontext (New-TestPersistenzKontext) -Wert $b
    Assert-WaechterFalsch $erstA.IstNutzlast 'harmloser Wert'
    Assert-WaechterWahr $nurB.IstNutzlast 'Lader allein ist eine Nutzlast'
    Assert-WaechterFalsch ([object]::ReferenceEquals($erstA, $dannB)) ('eigener Cache-Eintrag (alte Schluessel-Kollision: ' + $alteKollision + ')')
    Assert-WaechterWahr $dannB.IstNutzlast 'Nutzlast erbt nicht das Urteil des harmlosen Werts'
    Assert-WaechterGleich $nurB.Punkte $dannB.Punkte 'gleiches Urteil wie ohne Vorgaenger'
    Assert-WaechterWahr ([object]::ReferenceEquals($erstA, (Get-PersistenzNutzlastAnalyse -Kontext $k -Wert $a))) 'gleicher Wert nutzt den Cache'
    $lang = 'A' * 5000
    $s1 = Get-PersistenzAnalyseSchluessel ($lang + '1')
    Assert-WaechterFalsch ([string]::Equals($s1, (Get-PersistenzAnalyseSchluessel ($lang + '2')), [System.StringComparison]::Ordinal)) 'langer Wert: ein Zeichen Unterschied'
    Assert-WaechterFalsch ([string]::Equals($s1, (Get-PersistenzAnalyseSchluessel ($lang + [char]0x200D + '1')), [System.StringComparison]::Ordinal)) 'langer Wert: unsichtbares Zeichen'
    Assert-WaechterGleichExakt $s1 (Get-PersistenzAnalyseSchluessel ($lang + '1')) 'langer Wert: gleicher Schluessel'
    Assert-WaechterWahr ($s1.Length -lt 100) 'langer Wert wird nicht als Ganzes gespeichert'
}

function Remove-TestPersistenzExakt {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $fixtures = (Join-Path $script:TestOrdner 'fixtures').TrimEnd('\') + '\'
    $voll = [System.IO.Path]::GetFullPath($Pfad)
    if (-not $voll.StartsWith($fixtures, [System.StringComparison]::OrdinalIgnoreCase) -or -not [string]::Equals($voll, $Pfad, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw ('Remove-TestPersistenzExakt: verweigert ausserhalb von tests\fixtures: ' + $Pfad)
    }
    $x = '\\?\' + $voll
    if ([System.IO.Directory]::Exists($x)) {
        $stapel = [System.Collections.Generic.Stack[string]]::new()
        $reihe = [System.Collections.Generic.List[string]]::new()
        $stapel.Push($x)
        while ($stapel.Count -gt 0) {
            $d = $stapel.Pop()
            $reihe.Add($d)
            if (([int][System.IO.File]::GetAttributes($d) -band 0x400) -ne 0) { continue }
            foreach ($datei in [System.IO.Directory]::GetFiles($d)) { [System.IO.File]::SetAttributes($datei, [System.IO.FileAttributes]::Normal); [System.IO.File]::Delete($datei) }
            foreach ($u in [System.IO.Directory]::GetDirectories($d)) { $stapel.Push($u) }
        }
        for ($i = $reihe.Count - 1; $i -ge 1; $i--) { [System.IO.Directory]::Delete($reihe[$i], $false) }
    }
    Remove-WaechterTestOrdner -Pfad $voll
}

$script:TestPersistenzDateiStubs = {
    $t77DateiAufrufe = [System.Collections.Generic.List[string]]::new()
    $t77OrigSig = ${function:Get-WaechterSignatur}
    $t77OrigPe = ${function:Get-WaechterPEInfo}
    $t77OrigLesen = ${function:Read-WaechterTextDatei}
    $t77OrigHash = ${function:Get-WaechterDateiHash}
    function Get-WaechterSignatur { param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad, [switch]$AuchSkripte) $t77DateiAufrufe.Add('SIG:' + $Pfad); & $t77OrigSig @PSBoundParameters }
    function Get-WaechterPEInfo { param([Parameter(Mandatory = $true)][string]$Pfad) $t77DateiAufrufe.Add('PE:' + $Pfad); & $t77OrigPe @PSBoundParameters }
    function Read-WaechterTextDatei { param([Parameter(Mandatory = $true)][string]$Pfad, [long]$MaxBytes) $t77DateiAufrufe.Add('LESEN:' + $Pfad); & $t77OrigLesen @PSBoundParameters }
    function Get-WaechterDateiHash { param([Parameter(Mandatory = $true)][string]$Pfad) $t77DateiAufrufe.Add('HASH:' + $Pfad); & $t77OrigHash @PSBoundParameters }
}

function Get-TestPersistenzAufrufeIn {
    param([AllowEmptyCollection()][System.Collections.Generic.List[string]]$Aufrufe, [Parameter(Mandatory = $true)][string]$Ordner)
    $praefix = $Ordner.TrimEnd('\') + '\'
    $treffer = [System.Collections.Generic.List[string]]::new()
    foreach ($a in $Aufrufe) {
        $p = $a.Substring($a.IndexOf([char]':') + 1)
        if ($p.StartsWith('\\?\', [System.StringComparison]::Ordinal) -or $p.StartsWith('\??\', [System.StringComparison]::Ordinal)) { $p = $p.Substring(4) }
        if ($p.StartsWith($praefix, [System.StringComparison]::OrdinalIgnoreCase)) { $treffer.Add($a) }
    }
    return ($treffer -join '; ')
}

function Test-TestPersistenzHatIndikator {
    param([Parameter(Mandatory = $true)][psobject]$Fund, [Parameter(Mandatory = $true)][string]$Indikator)
    foreach ($i in $Fund.Indikatoren) { if ([string]::Equals([string]$i, $Indikator, [System.StringComparison]::Ordinal)) { return $true } }
    return $false
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Run-Wert auf "upd.exe." neben echter upd.exe-Attrappe: Hoch, mehrdeutiger-name, ExaktPfad; die Attrappe wird weder geprueft noch Ziel' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-mehrdeutig'
    . $script:TestPersistenzDateiStubs
    try {
        $o = [System.StringComparison]::Ordinal
        $attrappe = New-TestPersistenzPe -Pfad (Join-Path $ordner 'upd.exe')
        $roh = $attrappe + '.'
        $exakt = '\\?\' + $roh
        $run = New-WaechterTestRegistrySchluessel -Name 'Mehrdeutig\Run'
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'Updater' -Wert ('"' + $roh + '"')
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'UpdaterArgument' -Wert ($roh + ' /test')
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'UpdaterExpand' -Wert ('"' + $roh + '"') -Art ExpandString
        $namen = @('Updater', 'UpdaterArgument', 'UpdaterExpand')
        foreach ($runde in @('nur Attrappe', 'mit upd.exe.')) {
            if ([string]::Equals($runde, 'mit upd.exe.', $o)) { [void](New-TestPersistenzPe -Pfad $exakt) }
            $t77DateiAufrufe.Clear()
            $k = New-TestPersistenzKontext
            Find-PersistenzLadeketten -Kontext $k -Befehle (Get-PersistenzRunEintraege -Schluessel @($run)).ToArray()
            $f = Get-TestPersistenzFunde { Find-PersistenzRunWerte -Kontext $k -Schluessel @($run) -FreigabeSchluessel '' }
            $f14 = Get-TestPersistenzFunde { Find-PersistenzKorrelation -Kontext $k }
            Assert-WaechterGleich $namen.Count $f.Count ($runde + ': jeder Wert ist ein Fund (nie still uebersprungen)')
            foreach ($n in $namen) {
                $x = Get-TestPersistenzFund $f 'Autostart-Registry' $n
                $was = $runde + ', ' + $n + ': '
                Assert-WaechterWahr (Test-TestPersistenzMindestensHoch $x) ($was + 'mindestens Hoch, ist ' + $x.Schwere)
                Assert-WaechterEnthaelt $x.Indikatoren 'mehrdeutiger-name' ($was + 'Indikator')
                Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $x 'ziel-fehlt') ($was + 'nie "nicht gefunden"')
                Assert-WaechterGleichExakt $exakt ([string]$x.Daten.ExaktPfad) ($was + 'ExaktPfad')
                Assert-WaechterEnthaelt $x.Daten.MehrdeutigePfade $roh ($was + 'Rohpfad in den Daten')
                Assert-WaechterFalsch ([bool]$x.Daten.DateiHash) ($was + 'kein Datei-Hash')
                Assert-WaechterWahr (-not [string]::IsNullOrEmpty([string]$x.Daten.NichtGeprueft)) ($was + 'Grund in Daten.NichtGeprueft')
                Assert-WaechterWahr ($x.Beschreibung.IndexOf('U+002E', $o) -ge 0) ($was + 'Zeichen als U+XXXX genannt: ' + $x.Beschreibung)
                Assert-WaechterGleich 'RegistryWert' $x.Aktion.Typ ($was + 'Aktion entfernt nur den Wert')
            }
            Assert-WaechterGleich '' (Get-TestPersistenzAufrufeIn $t77DateiAufrufe $ordner) ($runde + ': kein Datei-Helfer hat die Attrappe oder upd.exe. angefasst')
            Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $attrappe -Schwere 'Info') ($runde + ': die Attrappe ist nicht als Ziel registriert')
            Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $roh -Schwere 'Hoch') ($runde + ': upd.exe. ist (exakt, mindestens als Hoch) als gemeldet registriert')
            Assert-WaechterGleich 0 $f14.Count ($runde + ': A14 meldet upd.exe. nicht noch einmal')
            Test-TestPersistenzAlleGueltig $f
        }
        $run2 = New-WaechterTestRegistrySchluessel -Name 'Mehrdeutig\Run2'
        Set-WaechterTestRegistryWert -Schluessel $run2 -Name 'Kontrolle' -Wert ('"' + $attrappe + '"')
        $t77DateiAufrufe.Clear()
        $f2 = Get-TestPersistenzFunde { Find-PersistenzRunWerte -Kontext (New-TestPersistenzKontext) -Schluessel @($run2) -FreigabeSchluessel '' }
        foreach ($x in $f2) { Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $x 'mehrdeutiger-name') 'Kontrolle: eindeutiger Name' }
        Assert-WaechterWahr ((Get-TestPersistenzAufrufeIn $t77DateiAufrufe $ordner).Length -gt 0) 'Kontrolle: die echte Datei wird geprueft (die Stubs greifen)'
        Test-TestPersistenzAlleGueltig $f2
    } finally { Remove-TestPersistenzExakt $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Autostart-Ordner mit mehrdeutigen Namen (Punkt, Leerzeichen, U+00A0, U+0085, Ordner): Hoch, mehrdeutiger-name, ExaktPfad, Aktion Keine, nie geoeffnet' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-a5-mehrdeutig'
    . $script:TestPersistenzDateiStubs
    try {
        $o = [System.StringComparison]::Ordinal
        $start = Join-Path $ordner 'Startup'
        [void][System.IO.Directory]::CreateDirectory($start)
        $namen = @('x.exe.', 'x.exe ', ('x.exe' + [char]0xA0), ('x.exe' + [char]0x85), 'Desktop.INI.')
        foreach ($n in $namen) { [void](New-TestPersistenzPe -Pfad ('\\?\' + $start + '\' + $n)) }
        $unter = '\\?\' + $start + '\ordner.'
        [void][System.IO.Directory]::CreateDirectory($unter)
        [System.IO.File]::WriteAllText(($unter + '\start.bat'), "@echo test`r`n")
        $k = New-TestPersistenzKontext
        $f = Get-TestPersistenzFunde { Find-PersistenzAutostartOrdner -Kontext $k -Ordner @($start) -FreigabeSchluessel '' }
        $alle = [System.Collections.Generic.List[string]]::new(); foreach ($x in $f) { $alle.Add((ConvertTo-WaechterAnzeigeText ([string]$x.Name))) }
        Assert-WaechterGleich ($namen.Count + 1) $f.Count ('jeder mehrdeutige Name ist ein Fund, der Ordner wird nicht durchsucht: ' + ($alle -join ' | '))
        foreach ($n in (@($namen) + 'ordner.')) {
            $x = Get-TestPersistenzFund $f 'Autostart-Ordner' $n
            $anzeige = ConvertTo-WaechterAnzeigeText $n
            Assert-WaechterWahr (Test-TestPersistenzMindestensHoch $x) ($anzeige + ': mindestens Hoch, ist ' + $x.Schwere)
            Assert-WaechterEnthaelt $x.Indikatoren 'mehrdeutiger-name' ($anzeige + ': Indikator')
            Assert-WaechterGleich 'Keine' $x.Aktion.Typ ($anzeige + ': Aktion Keine (nur nach Bestaetigung ueber ExaktPfad)')
            Assert-WaechterGleichExakt ('\\?\' + $start + '\' + $n) ([string]$x.Daten.ExaktPfad) ($anzeige + ': ExaktPfad')
            Assert-WaechterGleichExakt $n ([string]$x.Name) ($anzeige + ': Name roh')
            Assert-WaechterFalsch ([bool]$x.Daten.DateiHash) ($anzeige + ': kein Datei-Hash')
            Assert-WaechterWahr ($x.Titel.IndexOf($anzeige, $o) -ge 0) ($anzeige + ': Titel in Anzeigeform: ' + $x.Titel)
        }
        Assert-WaechterWahr ((Get-TestPersistenzFund $f 'Autostart-Ordner' ('x.exe' + [char]0xA0)).Titel.IndexOf('<U+00A0>', $o) -ge 0) 'U+00A0 im Titel sichtbar'
        Assert-WaechterWahr ([bool](Get-TestPersistenzFund $f 'Autostart-Ordner' 'ordner.').Daten.IstOrdner) 'Ordner als Ordner gemeldet'
        Assert-WaechterGleich '' (Get-TestPersistenzAufrufeIn $t77DateiAufrufe $start) 'kein Datei-Helfer hat etwas im Autostart-Ordner geoeffnet'
        foreach ($n in $namen) { Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel ($start + '\' + $n) -Schwere 'Hoch') ('exakt (mindestens als Hoch) registriert: ' + (ConvertTo-WaechterAnzeigeText $n)) }
        Test-TestPersistenzAlleGueltig $f
    } finally { Remove-TestPersistenzExakt $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Mehrdeutige Namen: Hilfen (ExaktPfad, Rand), DLL-Namen mit Punkt am Ende (LSA, NetSh, AppInit), U+00A0 am Ende nicht doppelt gezaehlt' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-md-hilfen'
    try {
        $o = [System.StringComparison]::Ordinal
        $nb = [string][char]0xA0
        Assert-WaechterGleichExakt '\\?\C:\Test\upd.exe.' (Get-PersistenzExaktPfad 'C:\Test\upd.exe.') 'ExaktPfad'
        Assert-WaechterGleichExakt '\\?\C:\Test\upd.exe.' (Get-PersistenzExaktPfad ' "C:\Test\upd.exe." ') 'ExaktPfad ohne Rand und Anfuehrungszeichen'
        Assert-WaechterGleichExakt '\\?\C:\Test\upd.exe.' (Get-PersistenzExaktPfad 'C:/Test/./Unter/../upd.exe.') 'ExaktPfad: / . .. aufgeloest, Name unveraendert'
        Assert-WaechterGleichExakt '\\?\C:\Test\upd.exe ' (Get-PersistenzExaktPfad '"\\?\C:\Test\upd.exe "') 'exakte Form: Leerzeichen am Ende gehoert zum Namen'
        Assert-WaechterGleichExakt '\\?\C:\Test\upd.exe.' (Get-PersistenzExaktPfad '\??\C:\Test\upd.exe.') '\??\ wird \\?\'
        Assert-WaechterGleich $null (Get-PersistenzExaktPfad 'upd.exe.') 'ohne Ordner kein ExaktPfad'
        Assert-WaechterGleich $null (Get-PersistenzExaktPfad '\\server.example.invalid\f\upd.exe.') 'UNC: kein ExaktPfad'
        Assert-WaechterGleichExakt 'C:\Test\a.exe' (Get-PersistenzPfadRand '  "C:\Test\a.exe"  ') 'Rand: Leerraum und Anfuehrungszeichen'
        Assert-WaechterGleichExakt ('C:\Test\a.exe' + $nb) (Get-PersistenzPfadRand ('"C:\Test\a.exe' + $nb + '"')) 'U+00A0 gehoert zum Namen'
        Assert-WaechterGleichExakt "C:\Test\a.exe'" (Get-PersistenzPfadRand "C:\Test\a.exe'") "' gehoert zum Namen"
        foreach ($n in @('a.dll.', 'a.dll ', ('a.dll' + $nb), ('a.dll' + [char]0x85))) { Assert-WaechterWahr (Test-PersistenzNameMehrdeutig $n) ('mehrdeutig: ' + (ConvertTo-WaechterAnzeigeText $n)) }
        foreach ($n in @('a.dll', "a.dll'", 'a')) { Assert-WaechterFalsch (Test-PersistenzNameMehrdeutig $n) ('eindeutig: ' + $n) }
        $sys = ([Environment]::SystemDirectory).TrimEnd('\')
        $d = Find-PersistenzErweiterungDll -Name 'waechtertest.dll.'
        Assert-WaechterGleich 'Hoch' $d.Schwere 'DLL-Name mit Punkt am Ende: Hoch'
        Assert-WaechterWahr ($d.Mehrdeutig -eq $true) 'als mehrdeutig erkannt'
        Assert-WaechterGleichExakt ('\\?\' + $sys + '\waechtertest.dll.') ([string]$d.ExaktPfad) 'ExaktPfad in System32'
        Assert-WaechterWahr ($d.Text.IndexOf('nicht gefunden', $o) -lt 0) ('nie "nicht gefunden": ' + $d.Text)
        $k = New-TestPersistenzKontext
        $lsa = New-WaechterTestRegistrySchluessel -Name 'MdErweiterung\Lsa'
        $sm = New-WaechterTestRegistrySchluessel -Name 'MdErweiterung\SessionManager'
        $mon = New-WaechterTestRegistrySchluessel -Name 'MdErweiterung\Monitors'
        $netsh = New-WaechterTestRegistrySchluessel -Name 'MdErweiterung\NetSh'
        Set-WaechterTestRegistryWert -Schluessel $lsa -Name 'Notification Packages' -Wert ([string[]]@('scecli', 'scecli.')) -Art MultiString
        Set-WaechterTestRegistryWert -Schluessel $netsh -Name 'ifmon' -Wert 'ifmon.'
        $fs = Get-TestPersistenzFunde { Find-PersistenzSystemerweiterungen -Kontext $k -LsaSchluessel $lsa -SessionSchluessel $sm -MonitorSchluessel $mon -NetShSchluessel $netsh }
        Assert-WaechterGleich 2 $fs.Count 'LSA-Paket und NetSh-Helfer mit Punkt am Ende'
        $l = Get-TestPersistenzFund $fs 'Systemerweiterung' 'Notification Packages'
        Assert-WaechterWahr (Test-TestPersistenzMindestensHoch $l) ('LSA: mindestens Hoch, ist ' + $l.Schwere)
        Assert-WaechterEnthaelt $l.Indikatoren 'mehrdeutiger-name' 'LSA: Indikator'
        Assert-WaechterGleichExakt ('\\?\' + $sys + '\scecli.') ([string]$l.Daten.ExaktPfad) 'LSA: ExaktPfad'
        Assert-WaechterEnthaelt @($l.Aktion.Sollwert) 'scecli' 'LSA: Sollwert behaelt das Standardpaket'
        Assert-WaechterFalsch ([Array]::IndexOf([string[]]@($l.Aktion.Sollwert), 'scecli.') -ge 0) 'LSA: Sollwert ohne scecli.'
        $h = Get-TestPersistenzFund $fs 'Systemerweiterung' 'ifmon'
        Assert-WaechterWahr (Test-TestPersistenzMindestensHoch $h) ('NetSh: mindestens Hoch, ist ' + $h.Schwere)
        Assert-WaechterEnthaelt $h.Indikatoren 'mehrdeutiger-name' 'NetSh: Indikator'
        Assert-WaechterGleichExakt ('\\?\' + $sys + '\ifmon.') ([string]$h.Daten.ExaktPfad) 'NetSh: ExaktPfad'
        Test-TestPersistenzAlleGueltig $fs
        $win = New-WaechterTestRegistrySchluessel -Name 'MdErweiterung\Windows'
        $cert = New-WaechterTestRegistrySchluessel -Name 'MdErweiterung\Zertifikat'
        Set-WaechterTestRegistryWert -Schluessel $win -Name (Join-WaechterTestText @('AppInit', '_DLLs')) -Wert ((Join-Path $ordner 'a.dll') + ' ' + (Join-Path $ordner 'b.dll.'))
        $fd = Get-TestPersistenzFunde { Find-PersistenzDllInjektion -Kontext $k -WindowsSchluessel @($win) -AppCertSchluessel $cert }
        Assert-WaechterGleich 1 $fd.Count 'ein AppInit-Fund'
        Assert-WaechterWahr (Test-TestPersistenzMindestensHoch $fd[0]) ('AppInit: mindestens Hoch, ist ' + $fd[0].Schwere)
        Assert-WaechterEnthaelt $fd[0].Indikatoren 'mehrdeutiger-name' 'AppInit: Indikator'
        Assert-WaechterGleichExakt ('\\?\' + $ordner + '\b.dll.') ([string]$fd[0].Daten.ExaktPfad) 'AppInit: ExaktPfad'
        Test-TestPersistenzAlleGueltig $fd
        $i = Get-PersistenzBefehlInfo -Kontext $k -Befehl ('"' + $ordner + '\upd.exe' + $nb + '"') -Ersetzen Nein
        Assert-WaechterEnthaelt $i.Indikatoren 'mehrdeutiger-name' 'U+00A0: mehrdeutig'
        Assert-WaechterEnthaelt $i.Indikatoren 'unsichtbare-zeichen-pfad' 'U+00A0: unsichtbar'
        Assert-WaechterWahr ($i.Punkte -lt 80) ('U+00A0 nicht doppelt gezaehlt: ' + $i.Punkte + ' Punkte')
        Assert-WaechterGleich 'Hoch' (Get-PersistenzAutostartUrteil -Info $i).Schwere 'U+00A0: Urteil Hoch'
    } finally { Remove-TestPersistenzExakt $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Run-Eintraege auf einem Netzlaufwerk (Stub, freier Buchstabe): mindestens Hoch, startet-aus-netz, nie verwaist, kein Zugriff' -Skript {
    $t30Netz = Get-WaechterTestFreiesLaufwerk
    $t30Zugriffe = [System.Collections.Generic.List[string]]::new()
    $t30OrigAttr = ${function:Get-WaechterPfadAttribute}
    $t30OrigLink = ${function:Get-WaechterLinkDaten}
    . $script:TestPersistenzDateiStubs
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
    Clear-WaechterNetzwerkCache
    try {
        $run = New-WaechterTestRegistrySchluessel -Name 'Netz\Run'
        $werte = [ordered]@{
            NetzProgramm    = ('"' + $t30Netz + ':\Werkzeuge\upd.exe" /test')
            NetzOhneZeichen = ($t30Netz + ':\Werkzeuge\upd.exe')
            NetzSkript      = ('wscript.exe "' + $t30Netz + ':\Werkzeuge\start.vbs"')
            NetzDll         = ('rundll32.exe ' + $t30Netz + ':\Werkzeuge\helfer.dll,Start')
        }
        foreach ($n in $werte.Keys) { Set-WaechterTestRegistryWert -Schluessel $run -Name $n -Wert $werte[$n] }
        $k = New-TestPersistenzKontext
        Find-PersistenzLadeketten -Kontext $k -Befehle (Get-PersistenzRunEintraege -Schluessel @($run)).ToArray()
        $f = Get-TestPersistenzFunde { Find-PersistenzRunWerte -Kontext $k -Schluessel @($run) -FreigabeSchluessel '' }
        $f14 = Get-TestPersistenzFunde { Find-PersistenzKorrelation -Kontext $k }
        foreach ($n in $werte.Keys) {
            $x = Get-TestPersistenzFund $f 'Autostart-Registry' $n
            Assert-WaechterWahr (Test-TestPersistenzMindestensHoch $x) ($n + ': mindestens Hoch, ist ' + $x.Schwere)
            Assert-WaechterEnthaelt $x.Indikatoren 'startet-aus-netz' ($n + ': Indikator')
            Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $x 'ziel-fehlt') ($n + ': nie verwaist')
            Assert-WaechterWahr (@($x.Daten.NetzPfade).Count -gt 0) ($n + ': Netzwerkpfad als Text in den Daten')
        }
        Assert-WaechterGleich 0 $f14.Count 'A14 meldet die Netz-Dateien nicht noch einmal'
        foreach ($a in $t77DateiAufrufe) { Assert-WaechterWahr (Test-WaechterTestLokalerPfad ($a.Substring($a.IndexOf([char]':') + 1)) $t30Netz) ('Datei-Helfer mit Netzwerkpfad: ' + $a) }
        foreach ($a in $t30Zugriffe) { Assert-WaechterWahr (Test-WaechterTestLokalerPfad ($a.Substring($a.IndexOf([char]':') + 1)) $t30Netz) ('Zugriff auf einen Netzwerkpfad: ' + $a) }
        Test-TestPersistenzAlleGueltig $f
    } finally { Clear-WaechterNetzwerkCache }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Netz-Formen nur als Text: URL-Schemata, file:-Adressen, UNC im Befehl' -Skript {
    $faelle = @(
        @('https://example.invalid/x.exe', 'Netz'), @('ftp://203.0.113.5/x', 'Netz'), @('search-ms:query=test', 'Suche'),
        @((Join-WaechterTestText @('ms-', 'msdt:/id test')), 'Gefahr'), @('file:///C:/Test/app.exe', 'Datei'), @('mailto:test@example.invalid', 'Protokoll'))
    foreach ($fa in $faelle) { Assert-WaechterGleichExakt $fa[1] ([string](Get-PersistenzUrlArt $fa[0]).Art) ('Art von ' + $fa[0]) }
    Assert-WaechterGleich $null (Get-PersistenzUrlArt 'C:\Test\app.exe').Art 'Laufwerk ist keine Adresse'
    Assert-WaechterGleich $null (Get-PersistenzUrlArt 'app.exe:strom').Art 'Datenstrom ist keine Adresse'
    Assert-WaechterGleichExakt 'C:\Test\app.exe' ([string](Get-PersistenzUrlArt 'file:///C:/Test/app.exe').Pfad) 'file: -> lokaler Pfad als Text'
    Assert-WaechterGleichExakt '\\server.example.invalid\f\x.exe' ([string](Get-PersistenzUrlArt 'file://server.example.invalid/f/x.exe').Pfad) 'file: mit Rechner -> UNC als Text'
    Assert-WaechterGleichExakt "C:\Test\upd.exe'" ([string](Get-PersistenzUrlArt "file:///C:/Test/upd.exe'").Pfad) "file: ' gehoert zum Namen"
    $t = Get-PersistenzNetzTokens -Text 'rundll32.exe \\server.example.invalid\f\x.dll,Start'
    Assert-WaechterEnthaelt $t '\\server.example.invalid\f\x.dll' 'UNC hinter rundll32 (nur Text)'
    Assert-WaechterGleich 0 (Get-PersistenzNetzTokens -Text 'C:\\Windows\\notepad.exe').Count 'doppelter Trenner im lokalen Pfad ist kein UNC'
    $w = Get-PersistenzNetzTokens -Text ((Join-WaechterTestText @('ms', 'hta.exe')) + ' https://example.invalid/a.hta') -MitWeb
    Assert-WaechterEnthaelt $w 'https://example.invalid/a.hta' 'Web-Adresse hinter einem Starter (nur Text)'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Umgebungsvariablen genau einmal ersetzt: verschachtelt mindestens Mittel, REG_SZ beide Lesarten, Dateinamen nie ersetzt' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-umgebung'
    $t47Namen = @('WAECHTERTEST_INNEN', 'WAECHTERTEST_AUSSEN')
    try {
        $innen = Join-Path $ordner 'innen'
        [void][System.IO.Directory]::CreateDirectory($innen)
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_INNEN', $innen, [System.EnvironmentVariableTarget]::Process)
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_AUSSEN', '%WAECHTERTEST_INNEN%', [System.EnvironmentVariableTarget]::Process)
        foreach ($m in @(@('ExpandString', 'Ja'), @('String', 'Unklar'), @('MultiString', 'Unklar'), @('Aufgabe', 'Ja'), @('Dienst', 'Ersetzt'), @('Datei', 'Nein'))) {
            Assert-WaechterGleichExakt $m[1] (Get-PersistenzEintragModus (Get-PersistenzEintrag -Quelle 'Test' -Ort 'Test' -Befehl 'x' -WertArt $m[0])) ('Modus fuer ' + $m[0])
        }
        $e = Expand-WaechterUmgebung -Text '%WAECHTERTEST_AUSSEN%\helfer.exe'
        Assert-WaechterGleichExakt '%WAECHTERTEST_INNEN%\helfer.exe' ([string]$e.Text) 'genau eine Ersetzung'
        Assert-WaechterWahr $e.Verschachtelt 'verschachtelt erkannt'
        $k = New-TestPersistenzKontext
        $ja = Get-PersistenzBefehlInfo -Kontext $k -Befehl '"%WAECHTERTEST_AUSSEN%\helfer.exe"' -Ersetzen Ja
        Assert-WaechterGleichExakt '"%WAECHTERTEST_INNEN%\helfer.exe"' ([string]$ja.Befehl) 'bewertet wird der einmal ersetzte Befehl'
        Assert-WaechterEnthaelt $ja.Indikatoren 'verschachtelte-variable' 'Indikator verschachtelte-variable'
        $nein = Get-PersistenzBefehlInfo -Kontext $k -Befehl '"%WAECHTERTEST_AUSSEN%\helfer.exe"' -Ersetzen Nein
        Assert-WaechterGleichExakt '"%WAECHTERTEST_AUSSEN%\helfer.exe"' ([string]$nein.Befehl) 'Quelle ohne Ersetzung: woertlich'
        Assert-WaechterFalsch ([Array]::IndexOf([string[]]$nein.Indikatoren, 'verschachtelte-variable') -ge 0) 'woertlich: nicht verschachtelt'
        $unklar = Get-PersistenzBefehlInfo -Kontext $k -Befehl '"%WAECHTERTEST_INNEN%\helfer.exe"' -Ersetzen Unklar
        Assert-WaechterWahr ($unklar.LesartUnklar -eq $true) 'REG_SZ: beide Lesarten bewertet'
        $run = New-WaechterTestRegistrySchluessel -Name 'Umgebung\Run'
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'Verschachtelt' -Wert '"%WAECHTERTEST_AUSSEN%\helfer.exe"' -Art ExpandString
        $f = Get-TestPersistenzFunde { Find-PersistenzRunWerte -Kontext $k -Schluessel @($run) -FreigabeSchluessel '' }
        $v = Get-TestPersistenzFund $f 'Autostart-Registry' 'Verschachtelt'
        Assert-WaechterEnthaelt $v.Indikatoren 'verschachtelte-variable' 'Run-Wert: Indikator'
        Assert-WaechterWahr ((Get-WaechterSchwereRang $v.Schwere) -ge (Get-WaechterSchwereRang 'Mittel')) ('Run-Wert: mindestens Mittel, ist ' + $v.Schwere)
        Test-TestPersistenzAlleGueltig $f
        $start = Join-Path $ordner 'Startup'
        [void][System.IO.Directory]::CreateDirectory($start)
        $datei = Join-Path $start '%WAECHTERTEST_INNEN%.bat'
        [System.IO.File]::WriteAllText($datei, "@echo test`r`n")
        $fo = Get-TestPersistenzFunde { Find-PersistenzAutostartOrdner -Kontext (New-TestPersistenzKontext) -Ordner @($start) -FreigabeSchluessel '' }
        $s = Get-TestPersistenzFund $fo 'Autostart-Ordner' '%WAECHTERTEST_INNEN%.bat'
        Assert-WaechterGleich 'Datei' $s.Aktion.Typ 'Aktion Datei'
        Assert-WaechterGleichExakt $datei ([string]$s.Aktion.Pfad) 'Aktion trifft genau die Datei mit dem woertlichen Namen'
        Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $s 'verschachtelte-variable') 'Dateiname wird nicht ersetzt'
        Test-TestPersistenzAlleGueltig $fo
    } finally {
        foreach ($n in $t47Namen) { [Environment]::SetEnvironmentVariable($n, $null, [System.EnvironmentVariableTarget]::Process) }
        Remove-WaechterTestOrdner $ordner
    }
}

$script:TestPersistenzOhneCommonErsetzung = {
    $t47Ersatz = [string][char]0xE000
    $t47CommonAufrufe = [System.Collections.Generic.List[string]]::new()
    $t47OrigPfade = ${function:Get-WaechterPfadeAusBefehl}
    $t47OrigResolve = ${function:Resolve-WaechterProgrammPfad}
    function Get-WaechterPfadeAusBefehl {
        param([AllowNull()][string]$Befehl)
        $t47CommonAufrufe.Add('PFADE:' + $Befehl)
        $t47Ein = ([string]$Befehl).Replace('%', $t47Ersatz)
        $t47Liste = [System.Collections.Generic.List[string]]::new()
        foreach ($t47P in (& $t47OrigPfade -Befehl $t47Ein)) { $t47Liste.Add(([string]$t47P).Replace($t47Ersatz, '%')) }
        return [string[]]$t47Liste.ToArray()
    }
    function Resolve-WaechterProgrammPfad {
        param([AllowNull()][string]$Pfad, [switch]$NurWennExistiert)
        $t47CommonAufrufe.Add('RESOLVE:' + $Pfad)
        $t47Ein = ([string]$Pfad).Replace('%', $t47Ersatz)
        $t47R = & $t47OrigResolve -Pfad $t47Ein -NurWennExistiert:$NurWennExistiert
        if ($null -eq $t47R) { return $null }
        return ([string]$t47R).Replace($t47Ersatz, '%')
    }
}

$script:TestPersistenzSystemUmgebung = {
    $t61Werte = [System.Collections.Generic.Dictionary[string,string]]::new((Get-WaechterSystemUmgebung).Werte, [System.StringComparer]::OrdinalIgnoreCase)
    $t61Stand = [pscustomobject]@{ Werte = $t61Werte; Fehler = [string[]]@() }
    function Get-WaechterSystemUmgebungStand { return $t61Stand }
}

function Get-TestPersistenzKettenDateien {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    $liste = [System.Collections.Generic.List[string]]::new()
    foreach ($e in (Get-PersistenzZustand -Kontext $Kontext).Dateien.Values) { $liste.Add([string]$e.Schluessel) }
    return , $liste
}

function Test-TestPersistenzTextIn {
    param([AllowNull()][AllowEmptyCollection()][object]$Liste, [Parameter(Mandatory = $true)][string]$Text)
    if ($null -eq $Liste) { return $false }
    foreach ($l in $Liste) { if ([string]::Equals([string]$l, $Text, [System.StringComparison]::OrdinalIgnoreCase)) { return $true } }
    return $false
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Verweise ab Tiefe 1: Persistenz ersetzt selbst genau einmal (Skript mit %APPDATA%\x.exe, dekodierter Text, gelesener Registry-Wert), nie doppelt' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-kette-umgebung'
    $t47Namen = @('WAECHTERTEST_K_INNEN', 'WAECHTERTEST_K_AUSSEN')
    . $script:TestPersistenzOhneCommonErsetzung
    try {
        $o = [System.StringComparison]::Ordinal
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_K_INNEN', 'innen', [System.EnvironmentVariableTarget]::Process)
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_K_AUSSEN', '%WAECHTERTEST_K_INNEN%', [System.EnvironmentVariableTarget]::Process)
        $appdata = [Environment]::GetEnvironmentVariable('APPDATA', [System.EnvironmentVariableTarget]::Process)
        Assert-WaechterWahr (-not [string]::IsNullOrEmpty($appdata)) 'APPDATA ist gesetzt'
        $appdata = $appdata.TrimEnd('\')
        $roh = $ordner + '\%WAECHTERTEST_K_AUSSEN%\z.exe'
        $einmal = $ordner + '\%WAECHTERTEST_K_INNEN%\z.exe'
        $doppelt = $ordner + '\innen\z.exe'
        $verweis = '"' + $roh + '"'
        Assert-WaechterEnthaelt (Get-WaechterPfadeAusBefehl -Befehl ('"' + $einmal + '"')) $einmal 'Gegenprobe: mit den Stubs ersetzt Common nichts'
        $leser = [pscustomobject]@{ Quelle = 'Test'; Ort = 'HKCU:\Software\WaechterTest\Kette47'; Name = 'Start' }
        $bat = [System.IO.Path]::Combine($ordner, 'start.cmd')
        [System.IO.File]::WriteAllText($bat, ("@echo off`r`nstart `"`" `"%APPDATA%\x.exe`"`r`nstart `"`" " + $verweis + "`r`n"))
        $k = New-TestPersistenzKontext
        $t47CommonAufrufe.Clear()
        Get-PersistenzKetteVerfolgen -Kontext $k -Leser $leser -Text ('"' + $bat + '"') -Tiefe 0
        $d = Get-TestPersistenzKettenDateien $k
        $x = $appdata + '\x.exe'
        Assert-WaechterEnthaelt $d $x 'Batch-Skript: %APPDATA%\x.exe in Tiefe 1 gefunden'
        Assert-WaechterGleich 1 (Get-PersistenzLeser -Kontext $k -Art Datei -Schluessel $x).Count 'der Startbefehl ist als Leser von x.exe eingetragen'
        Assert-WaechterEnthaelt $d $einmal 'Batch-Skript: woertliches %X% genau einmal ersetzt'
        Assert-WaechterFalsch (Test-TestPersistenzTextIn $d $doppelt) 'Batch-Skript: nie doppelt ersetzt'
        Assert-WaechterFalsch (Test-TestPersistenzTextIn $d $roh) 'Batch-Skript: keine woertliche Lesart (cmd ersetzt immer)'
        foreach ($a in $t47CommonAufrufe) { Assert-WaechterFalsch ($a.IndexOf('%APPDATA%', $o) -ge 0) ('Batch-Skript: Common bekommt nur die ersetzte Lesart: ' + $a) }
        $ps1 = [System.IO.Path]::Combine($ordner, 'start.ps1')
        [System.IO.File]::WriteAllText($ps1, ("Write-Output test`r`n& `"%APPDATA%\x.exe`"`r`n& " + $verweis + "`r`n"))
        $k2 = New-TestPersistenzKontext
        Get-PersistenzKetteVerfolgen -Kontext $k2 -Leser $leser -Text ('"' + $ps1 + '"') -Tiefe 0
        $d2 = Get-TestPersistenzKettenDateien $k2
        Assert-WaechterEnthaelt $d2 $x 'PowerShell-Skript: %APPDATA%\x.exe gefunden'
        Assert-WaechterEnthaelt $d2 $roh 'PowerShell-Skript: woertliche Lesart'
        Assert-WaechterEnthaelt $d2 $einmal 'PowerShell-Skript: einmal ersetzte Lesart'
        Assert-WaechterFalsch (Test-TestPersistenzTextIn $d2 $doppelt) 'PowerShell-Skript: nie doppelt ersetzt'
        $kodiert = Get-TestPersistenzBase64 ('Write-Output test; "%APPDATA%\y.exe"; ' + $verweis)
        $w3 = [pscustomobject]@{ Schluessel = 'HKCU:\Software\WaechterTest\Kette47'; Name = 'Daten'; Art = 'String'; Wert = $kodiert; Laenge = $kodiert.Length }
        $k3 = New-TestPersistenzKontext
        Get-PersistenzWertVerfolgen -Kontext $k3 -Leser $leser -RegWert $w3 -Tiefe 0
        $d3 = Get-TestPersistenzKettenDateien $k3
        Assert-WaechterEnthaelt $d3 ($appdata + '\y.exe') 'dekodierter Text: %APPDATA%\y.exe gefunden'
        Assert-WaechterEnthaelt $d3 $roh 'dekodierter Text: woertliche Lesart'
        Assert-WaechterEnthaelt $d3 $einmal 'dekodierter Text: einmal ersetzte Lesart'
        Assert-WaechterFalsch (Test-TestPersistenzTextIn $d3 $doppelt) 'dekodierter Text: nie doppelt ersetzt'
        $t4 = '$w = 1 -bxor 2; "%APPDATA%\w.exe"; ' + $verweis
        $w4 = [pscustomobject]@{ Schluessel = 'HKCU:\Software\WaechterTest\Kette47'; Name = 'Text'; Art = 'ExpandString'; Wert = $t4; Laenge = $t4.Length }
        $k4 = New-TestPersistenzKontext
        Assert-WaechterWahr ((Get-PersistenzNutzlastAnalyse -Kontext $k4 -Wert $t4 -MinKodiert 100).RohPunkte -ge 10) 'Voraussetzung: der Wert ist auffaellig genug, um ihm zu folgen'
        Get-PersistenzWertVerfolgen -Kontext $k4 -Leser $leser -RegWert $w4 -Tiefe 0
        $d4 = Get-TestPersistenzKettenDateien $k4
        Assert-WaechterEnthaelt $d4 ($appdata + '\w.exe') 'Registry-Wert: %APPDATA%\w.exe gefunden'
        Assert-WaechterEnthaelt $d4 $roh 'Registry-Wert: woertliche Lesart'
        Assert-WaechterEnthaelt $d4 $einmal 'Registry-Wert: einmal ersetzte Lesart'
        Assert-WaechterFalsch (Test-TestPersistenzTextIn $d4 $doppelt) 'Registry-Wert: nie doppelt ersetzt'
        $k5 = New-TestPersistenzKontext
        Get-PersistenzKetteVerfolgen -Kontext $k5 -Leser $leser -Text ('"' + $einmal + '"') -Tiefe 0
        $d5 = Get-TestPersistenzKettenDateien $k5
        Assert-WaechterEnthaelt $d5 $einmal 'Tiefe 0: fertige Lesart unveraendert'
        Assert-WaechterFalsch (Test-TestPersistenzTextIn $d5 ($ordner + '\innen\z.exe')) 'Tiefe 0: nicht noch einmal ersetzt'
        $l = Get-PersistenzLesarten -Text $roh -Ersetzen Unklar
        Assert-WaechterGleichExakt ($roh + '|' + $einmal) ($l -join '|') 'Unklar: woertlich, dann einmal ersetzt'
        Assert-WaechterGleichExakt $einmal ((Get-PersistenzLesarten -Text $roh -Ersetzen Ja) -join '|') 'Ja: nur einmal ersetzt'
        Assert-WaechterGleichExakt $roh ((Get-PersistenzLesarten -Text $roh -Ersetzen Nein) -join '|') 'Nein: woertlich'
        Assert-WaechterGleich 1 (Get-PersistenzLesarten -Text ($ordner + '\a.exe') -Ersetzen Unklar).Count 'ohne Prozentzeichen nur eine Lesart'
    } finally {
        foreach ($n in $t47Namen) { [Environment]::SetEnvironmentVariable($n, $null, [System.EnvironmentVariableTarget]::Process) }
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'AppInit_DLLs und AppCertDlls: REG_EXPAND_SZ genau einmal ersetzt, REG_SZ beide Lesarten, woertliches %X% nicht doppelt; VerifierDlls ohne Ersetzung' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-dllliste-umgebung'
    $t47Namen = @('WAECHTERTEST_D_ORDNER', 'WAECHTERTEST_D_INNEN', 'WAECHTERTEST_D_AUSSEN', 'WAECHTERTEST_D_NAME')
    . $script:TestPersistenzOhneCommonErsetzung
    . $script:TestPersistenzSystemUmgebung
    try {
        $o = [System.StringComparison]::Ordinal
        $unter = $ordner + '\unter.'
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_D_ORDNER', $unter, [System.EnvironmentVariableTarget]::Process)
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_D_INNEN', $unter, [System.EnvironmentVariableTarget]::Process)
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_D_AUSSEN', '%WAECHTERTEST_D_INNEN%', [System.EnvironmentVariableTarget]::Process)
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_D_NAME', 'name.', [System.EnvironmentVariableTarget]::Process)
        foreach ($n in $t47Namen) { $t61Werte[$n] = [Environment]::GetEnvironmentVariable($n, [System.EnvironmentVariableTarget]::Process) }
        $appInit = Join-WaechterTestText @('AppInit', '_DLLs')
        $k = New-TestPersistenzKontext
        foreach ($art in @('ExpandString', 'String')) {
            $win = New-WaechterTestRegistrySchluessel -Name ('Dll47\Windows' + $art)
            $cert = New-WaechterTestRegistrySchluessel -Name ('Dll47\AppCert' + $art)
            Set-WaechterTestRegistryWert -Schluessel $win -Name $appInit -Wert ('%WAECHTERTEST_D_ORDNER%\a.dll ' + $ordner + '\b.dll') -Art $art
            Set-WaechterTestRegistryWert -Schluessel $cert -Name 'Test47' -Wert '%WAECHTERTEST_D_ORDNER%\c.dll' -Art $art
            $t47CommonAufrufe.Clear()
            $f = Get-TestPersistenzFunde { Find-PersistenzDllInjektion -Kontext $k -WindowsSchluessel @($win) -AppCertSchluessel $cert }
            Assert-WaechterGleich 2 $f.Count ($art + ': ein AppInit- und ein AppCert-Fund')
            $ai = Get-TestPersistenzFund $f 'DLL-Injektion' $appInit
            $ac = Get-TestPersistenzFund $f 'DLL-Injektion' 'Test47'
            Assert-WaechterEnthaelt $ai.Indikatoren 'mehrdeutiger-name' ($art + ': AppInit - die einmal ersetzte Lesart wird geprueft')
            Assert-WaechterGleichExakt ('\\?\' + $unter + '\a.dll') ([string]$ai.Daten.ExaktPfad) ($art + ': AppInit ExaktPfad aus der ersetzten Lesart')
            Assert-WaechterGleich 'Hoch' $ai.Schwere ($art + ': AppInit mit mehrdeutigem Namen Hoch')
            Assert-WaechterEnthaelt $ac.Indikatoren 'mehrdeutiger-name' ($art + ': AppCert - die einmal ersetzte Lesart wird geprueft')
            Assert-WaechterGleichExakt ('\\?\' + $unter + '\c.dll') ([string]$ac.Daten.ExaktPfad) ($art + ': AppCert ExaktPfad')
            $woertlich = $false
            foreach ($a in $t47CommonAufrufe) { if ($a.IndexOf('%WAECHTERTEST_D_ORDNER%', $o) -ge 0) { $woertlich = $true } }
            if ([string]::Equals($art, 'ExpandString', $o)) { Assert-WaechterFalsch $woertlich 'REG_EXPAND_SZ: Common bekommt nur die einmal ersetzte Lesart' }
            else { Assert-WaechterWahr $woertlich 'REG_SZ: auch die woertliche Lesart wird geprueft' }
            Test-TestPersistenzAlleGueltig $f
        }
        foreach ($art in @('ExpandString', 'String')) {
            $win = New-WaechterTestRegistrySchluessel -Name ('Dll47\Doppelt' + $art)
            $cert = New-WaechterTestRegistrySchluessel -Name ('Dll47\DoppeltCert' + $art)
            Set-WaechterTestRegistryWert -Schluessel $win -Name $appInit -Wert '%WAECHTERTEST_D_AUSSEN%\a.dll' -Art $art
            $t47CommonAufrufe.Clear()
            $f = Get-TestPersistenzFunde { Find-PersistenzDllInjektion -Kontext (New-TestPersistenzKontext) -WindowsSchluessel @($win) -AppCertSchluessel $cert }
            Assert-WaechterGleich 1 $f.Count ($art + ': ein AppInit-Fund')
            Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $f[0] 'mehrdeutiger-name') ($art + ': nicht doppelt ersetzt (sonst mehrdeutig)')
            Assert-WaechterEnthaelt $t47CommonAufrufe 'RESOLVE:%WAECHTERTEST_D_INNEN%\a.dll' ($art + ': geprueft wird die einmal ersetzte Lesart')
            foreach ($a in $t47CommonAufrufe) { Assert-WaechterFalsch ($a.IndexOf($unter, $o) -ge 0) ($art + ': nie doppelt ersetzt: ' + $a) }
            Test-TestPersistenzAlleGueltig $f
        }
        $ifeo = New-WaechterTestRegistrySchluessel -Name 'Dll47\Ifeo'
        $exe = New-WaechterTestRegistrySchluessel -Name 'Dll47\Ifeo\waechtertest47.exe'
        $verifier = $ordner + '\%WAECHTERTEST_D_NAME%\v.dll'
        Set-WaechterTestRegistryWert -Schluessel $exe -Name 'VerifierDlls' -Wert $verifier
        $t47CommonAufrufe.Clear()
        $fi = Get-TestPersistenzFunde { Find-PersistenzIfeo -Kontext (New-TestPersistenzKontext) -IfeoSchluessel @($ifeo) -SpeSchluessel @() }
        $v = Get-TestPersistenzFund $fi 'DLL-Injektion' 'VerifierDlls'
        Assert-WaechterGleichExakt $verifier ([string]$v.Daten.Ziel) 'VerifierDlls: Ziel woertlich'
        Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $v 'mehrdeutiger-name') 'VerifierDlls: nicht ersetzt (sonst mehrdeutig)'
        Assert-WaechterEnthaelt $t47CommonAufrufe ('RESOLVE:' + $verifier) 'VerifierDlls: Common bekommt den Text, wie er dasteht'
        Test-TestPersistenzAlleGueltig $fi
    } finally {
        foreach ($n in $t47Namen) { [Environment]::SetEnvironmentVariable($n, $null, [System.EnvironmentVariableTarget]::Process) }
        Remove-WaechterTestOrdner $ordner
    }
}

$script:TestPersistenzV14Namen = @('WAECHTERTEST_NEST_AUSSEN', 'WAECHTERTEST_NEST_INNEN')

function Set-TestPersistenzV14Umgebung {
    [Environment]::SetEnvironmentVariable('WAECHTERTEST_NEST_INNEN', 'innen', [System.EnvironmentVariableTarget]::Process)
    [Environment]::SetEnvironmentVariable('WAECHTERTEST_NEST_AUSSEN', '%WAECHTERTEST_NEST_INNEN%', [System.EnvironmentVariableTarget]::Process)
}

function Remove-TestPersistenzV14Umgebung {
    foreach ($n in $script:TestPersistenzV14Namen) { [Environment]::SetEnvironmentVariable($n, $null, [System.EnvironmentVariableTarget]::Process) }
}

function Get-TestPersistenzRunFunde {
    param([Parameter(Mandatory = $true)][string]$Befehl, [string]$Art = 'ExpandString', [string]$Name = 'Rva14')
    $e = Get-PersistenzEintrag -Quelle 'Run-Eintrag' -Ort 'HKCU:\Software\WaechterTest\Rva14\Run' -Name $Name -Befehl $Befehl -Art $Art
    return , (Get-TestPersistenzBewertungFunde 'Find-PersistenzRunWertBewertung' $e -Zusatz @{ FreigabeSchluessel = ''; FreigabeFest = $true })
}

function Get-TestPersistenzTextAnzahl {
    param([AllowNull()][string]$Text, [Parameter(Mandatory = $true)][string]$Teil)
    $n = 0; $i = 0
    if ([string]::IsNullOrEmpty($Text)) { return 0 }
    while (($i = $Text.IndexOf($Teil, $i, [System.StringComparison]::Ordinal)) -ge 0) { $n++; $i += $Teil.Length }
    return $n
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Verschachtelte Variable im Datei-Argument des Editors Niedrig, im DLL-Argument des Laders und im Skript des Skripthosts Mittel (Run-Werte nur im Speicher)' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-nest'
    try {
        $o = [System.StringComparison]::Ordinal
        Set-TestPersistenzV14Umgebung
        $sys = ([Environment]::GetFolderPath('System')).TrimEnd('\')
        Assert-WaechterWahr ([System.IO.File]::Exists($sys + '\notepad.exe')) 'Voraussetzung: der Editor liegt in System32'
        $nach = $ordner + '\%WAECHTERTEST_NEST_AUSSEN%'
        $einmal = $ordner + '\%WAECHTERTEST_NEST_INNEN%'
        $faelle = @(
            @{ Name = 'Editor'; Befehl = ('%SystemRoot%\System32\notepad.exe ' + $nach + '\notiz.txt'); Kontrolle = ('%SystemRoot%\System32\notepad.exe ' + $ordner + '\notiz.txt')
               Schwere = 'Niedrig'; Zuschlag = 0; Ort = 'Argument'; Weitere = @() }
            @{ Name = 'Lader-DLL'; Befehl = ('%SystemRoot%\System32\rundll32.exe ' + $nach + '\helfer.dll,Start'); Kontrolle = ('%SystemRoot%\System32\rundll32.exe ' + $ordner + '\helfer.dll,Start')
               Schwere = 'Mittel'; Zuschlag = 10; Ort = 'Ladepfad'; Weitere = @() }
            @{ Name = 'Skripthost'; Befehl = ('%SystemRoot%\System32\wscript.exe ' + $nach + '\helfer.vbs'); Kontrolle = ('%SystemRoot%\System32\wscript.exe ' + $ordner + '\helfer.vbs')
               Schwere = 'Mittel'; Zuschlag = 10; Ort = 'Ladepfad'; Weitere = @('skripthost') }
        )
        Assert-WaechterGleich 3 $faelle.Count 'Voraussetzung: drei Faelle'
        foreach ($fall in $faelle) {
            $p0 = [int](Get-PersistenzBefehlInfo -Kontext (New-TestPersistenzKontext) -Befehl $fall.Kontrolle -Ersetzen Ja).Punkte
            $f = Get-TestPersistenzRunFunde -Befehl $fall.Befehl -Name $fall.Name
            Assert-WaechterGleich 1 $f.Count ($fall.Name + ': genau ein Fund')
            $x = $f[0]
            Assert-WaechterGleichExakt $fall.Schwere ([string]$x.Schwere) ($fall.Name + ': Schwere')
            Assert-WaechterGleich ($p0 + $fall.Zuschlag) ([int]$x.Punkte) ($fall.Name + ': Punkte = ohne Variable + ' + $fall.Zuschlag)
            Assert-WaechterEnthaelt $x.Indikatoren 'verschachtelte-variable' ($fall.Name + ': Indikator verschachtelte-variable')
            foreach ($w in $fall.Weitere) { Assert-WaechterEnthaelt $x.Indikatoren $w ($fall.Name + ': Indikator ' + $w) }
            Assert-WaechterGleichExakt $fall.Ort ([string]$x.Daten.VerschachteltOrt) ($fall.Name + ': Ort der Variable')
            Assert-WaechterWahr (([string]$x.Daten.BefehlErsetzt).IndexOf($einmal, $o) -ge 0) ($fall.Name + ': bewertet wird der einmal ersetzte Befehl')
            $soll = 0; if ([string]::Equals($fall.Ort, 'Argument', $o)) { $soll = 1 }
            Assert-WaechterGleich $soll (Get-TestPersistenzTextAnzahl $x.Beschreibung $script:PersistenzVerschachteltArgText) ($fall.Name + ': Grund fuer das Argument ' + $soll + ' mal im Text')
        }
        Assert-WaechterGleich 0 (Get-TestPersistenzRunFunde -Befehl $faelle[0].Kontrolle -Name 'Kontrolle').Count 'ohne verschachtelte Variable kein Fund'
    } finally {
        Remove-TestPersistenzV14Umgebung
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Ort der verschachtelten Variable bestimmt die Schwere (Ziel, startbare Datei, Interpreter, unklarer Programmteil), Untergrenzen gelten trotz Abschlag' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-nest-ort'
    try {
        $o = [System.StringComparison]::Ordinal
        Set-TestPersistenzV14Umgebung
        $var = '%WAECHTERTEST_NEST_AUSSEN%'
        $nach = $ordner + '\' + $var
        $editor = '%SystemRoot%\System32\notepad.exe'
        $orte = @(
            @(('"' + $nach + '\helfer.exe"'), 'Ziel', 'Ziel in Anfuehrungszeichen'),
            @(($nach + '\helfer.exe'), 'Ziel', 'Ziel ohne Anfuehrungszeichen'),
            @(('"' + $nach + '\helfer.exe" ' + $nach + '\notiz.txt'), 'Ziel', 'Ziel und Argument'),
            @(($ordner + '\fehlt ' + $nach + '\notiz.txt'), 'Ziel', 'Programmteil ohne Anfuehrungszeichen, an keiner Grenze eine Datei (fail-closed)'),
            @(('"' + $editor + '" "' + $nach + '\notiz.txt"'), 'Argument', 'Datei-Argument in Anfuehrungszeichen'),
            @(($editor + ' /x:' + $var), 'Argument', 'Schalter ohne Pfad'),
            @(($editor + ' ' + $nach + '\helfer.exe'), 'Ladepfad', 'startbare Datei als Argument'),
            @(($editor + ' "' + $nach + '\mit leerzeichen\helfer.cmd"'), 'Ladepfad', 'Skript in Anfuehrungszeichen, Pfad mit Leerzeichen'),
            @(($editor + ' ' + $nach + '\helfer.exe,x'), 'Ladepfad', 'startbare Datei vor einem Komma'),
            @(('%SystemRoot%\System32\rundll32.exe ' + $var + '\helfer.dll,Start'), 'Ladepfad', 'Lader: Pfad ohne Laufwerk (keine genannte Datei)'),
            @(('%SystemRoot%\System32\cmd.exe /c echo ' + $var), 'Ladepfad', 'Interpreter: jedes Argument')
        )
        Assert-WaechterGleich 11 $orte.Count 'Voraussetzung: 11 Faelle'
        foreach ($t in $orte) {
            $i = Get-PersistenzBefehlInfo -Kontext (New-TestPersistenzKontext) -Befehl $t[0] -Ersetzen Ja
            Assert-WaechterWahr ($i.Verschachtelt -eq $true) ($t[2] + ': verschachtelt')
            Assert-WaechterGleichExakt $t[1] ([string]$i.VerschachteltOrt) ($t[2] + ': Ort')
            Assert-WaechterEnthaelt $i.Indikatoren 'verschachtelte-variable' ($t[2] + ': Indikator')
        }
        $iArg = Get-PersistenzBefehlInfo -Kontext (New-TestPersistenzKontext) -Befehl ('"' + $editor + '" "' + $nach + '\notiz.txt"') -Ersetzen Ja
        Assert-WaechterGleichExakt 'Niedrig' ([string](Get-PersistenzAutostartUrteil -Info $iArg -Deaktiviert).Schwere) 'Argument, deaktiviert: Niedrig'
        $iZiel = Get-PersistenzBefehlInfo -Kontext (New-TestPersistenzKontext) -Befehl ('"' + $nach + '\helfer.exe"') -Ersetzen Ja
        Assert-WaechterGleichExakt 'Mittel' ([string](Get-PersistenzAutostartUrteil -Info $iZiel -Deaktiviert).Schwere) 'Ziel, deaktiviert: Mittel'
        $sz = Get-TestPersistenzRunFunde -Befehl ($editor + ' ' + $nach + '\notiz.txt') -Art 'String' -Name 'Rva14Sz'
        Assert-WaechterGleich 1 $sz.Count 'REG_SZ: ein Fund'
        Assert-WaechterGleichExakt 'Niedrig' ([string]$sz[0].Schwere) 'REG_SZ: Niedrig'
        Assert-WaechterGleichExakt 'Argument' ([string]$sz[0].Daten.VerschachteltOrt) 'REG_SZ: Ort Argument'
        $anmeldung = [pscustomobject]@{ CimClass = [pscustomobject]@{ CimClassName = 'MSFT_TaskLogonTrigger' } }
        $aufgaben = [System.Collections.Generic.List[object]]::new()
        $aktionen = @{
            Rva14Argument = @([pscustomobject]@{ Execute = $editor; Arguments = ($nach + '\notiz.txt') })
            Rva14Gemischt = @([pscustomobject]@{ Execute = $editor; Arguments = ($nach + '\notiz.txt') }, [pscustomobject]@{ Execute = ($nach + '\helfer.exe'); Arguments = '' })
            Rva14ErstOhne = @([pscustomobject]@{ Execute = ($ordner + '\fehlt.exe'); Arguments = '' }, [pscustomobject]@{ Execute = $editor; Arguments = ($nach + '\notiz.txt') })
        }
        foreach ($n in @('Rva14Argument', 'Rva14Gemischt', 'Rva14ErstOhne')) {
            $aufgaben.Add([pscustomobject]@{
                TaskPath = '\WaechterTest\'; TaskName = $n; State = 'Ready'; Author = 'Test'
                Settings = [pscustomobject]@{ Hidden = $false }; Principal = [pscustomobject]@{ RunLevel = 'Limited' }
                Actions = $aktionen[$n]; Triggers = @($anmeldung)
            })
        }
        $k6 = New-TestPersistenzKontext
        $f6 = Get-TestPersistenzFunde { Find-PersistenzAufgaben -Kontext $k6 -Aufgaben $aufgaben.ToArray() -OhneTaskCache }
        Test-TestPersistenzAlleGueltig $f6
        Assert-WaechterGleich 3 $f6.Count 'drei Aufgaben, drei Funde'
        foreach ($soll in @(@('Rva14Argument', 'Niedrig', 'Argument'), @('Rva14Gemischt', 'Mittel', 'Ziel'), @('Rva14ErstOhne', 'Niedrig', 'Argument'))) {
            $x = Get-TestPersistenzFund $f6 'Geplante Aufgabe' $soll[0]
            Assert-WaechterGleichExakt $soll[1] ([string]$x.Schwere) ($soll[0] + ': Schwere')
            Assert-WaechterGleichExakt $soll[2] ([string]$x.Daten.VerschachteltOrt) ($soll[0] + ': Ort ueber alle Aktionen')
            Assert-WaechterEnthaelt $x.Indikatoren 'verschachtelte-variable' ($soll[0] + ': Indikator')
            Assert-WaechterGleich 1 (Get-TestPersistenzTextAnzahl $x.Beschreibung $script:PersistenzVerschachteltArgText) ($soll[0] + ': Grund fuer das Argument genau einmal im Text')
        }
        $ar = New-PersistenzAutoRunEintrag -Ort 'HKCU:\Software\WaechterTest\Rva14\Command Processor' -Befehl ('"' + $editor + '" "' + $nach + '\notiz.txt"') -Art 'ExpandString'
        $fa = Get-TestPersistenzBewertungFunde 'Find-PersistenzKonsolenAutoRunBewertung' $ar
        Assert-WaechterGleich 1 $fa.Count 'AutoRun: ein Fund'
        Assert-WaechterGleichExakt 'Kritisch' ([string]$fa[0].Schwere) 'AutoRun: Kritisch wie bisher'
        Assert-WaechterGleichExakt 'Ladepfad' ([string]$fa[0].Daten.VerschachteltOrt) 'AutoRun: Ort Ladepfad'
        $nr = 0
        foreach ($t in @(
                @('Info', @('verschachtelte-variable'), @{ VerschachteltOrt = 'Argument' }, 'Niedrig', 1),
                @('Info', @('verschachtelte-variable'), @{ VerschachteltOrt = 'Ladepfad' }, 'Mittel', 0),
                @('Info', @('verschachtelte-variable'), @{}, 'Mittel', 0),
                @('Info', @('verschachtelte-variable'), $null, 'Mittel', 0),
                @('Info', @('verschachtelte-variable', 'startet-aus-netz'), @{ VerschachteltOrt = 'Argument' }, 'Hoch', 1),
                @('Hoch', @('verschachtelte-variable'), @{ VerschachteltOrt = 'Argument' }, 'Hoch', 1),
                @('Info', @('anderes'), @{ VerschachteltOrt = 'Argument' }, 'Info', 0))) {
            $nr++
            $x = Get-PersistenzNeuerFund -Kontext (New-TestPersistenzKontext) -Kategorie 'Autostart-Registry' -Schwere $t[0] -Titel 'Test' -Beschreibung 'Test.' `
                -Ort 'HKCU:\Software\WaechterTest\Rva14\Run' -Name ('Rva14Fund' + $nr) -Aktion (New-WaechterAktion -Typ Keine) -Indikatoren ([string[]]$t[1]) -Daten $t[2]
            Assert-WaechterGleichExakt $t[3] ([string]$x.Schwere) ('NeuerFund ' + $nr + ': Schwere')
            Assert-WaechterGleich $t[4] (Get-TestPersistenzTextAnzahl $x.Beschreibung $script:PersistenzVerschachteltArgText) ('NeuerFund ' + $nr + ': Grund ' + $t[4] + ' mal')
        }
    } finally {
        Remove-TestPersistenzV14Umgebung
        Remove-WaechterTestOrdner $ordner
    }
}

$script:TestPersistenzA7Namen = @('WAECHTERTEST_A7', 'WAECHTERTEST_A7_DLL')

function New-TestPersistenzDienst {
    param([Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][string]$PathName)
    return [pscustomobject]@{ Name = $Name; DisplayName = 'Test'; PathName = $PathName; StartMode = 'Auto'; State = 'Stopped'; StartName = 'LocalSystem' }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'A7 Dienste: Win32_Service.PathName wird nie ein zweites Mal ersetzt, eine Prozessvariable lenkt die Bewertung nicht um' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-a7'
    try {
        $sys = ([Environment]::SystemDirectory).TrimEnd('\')
        Assert-WaechterWahr ([System.IO.File]::Exists($sys + '\winver.exe')) 'Voraussetzung: winver.exe liegt im Systemordner'
        $lit = $ordner + '\%WAECHTERTEST_A7%'
        [void][System.IO.Directory]::CreateDirectory($lit)
        $exe = New-TestPersistenzPe -Pfad ($lit + '\winver.exe')
        $kontrolle = $ordner + '\kontrolle'
        [void][System.IO.Directory]::CreateDirectory($kontrolle)
        $kexe = New-TestPersistenzPe -Pfad ($kontrolle + '\winver.exe')
        $umweg = ('..\' * 20) + $sys.Substring(([System.IO.Path]::GetPathRoot($sys)).Length)
        $faelle = @(
            @{ Fall = 'mit Prozessvariable'; Pfad = $exe; Var = $umweg; Verschachtelt = $true },
            @{ Fall = 'ohne Variable'; Pfad = $exe; Var = $null; Verschachtelt = $false },
            @{ Fall = 'Kontrolle ohne Prozentzeichen'; Pfad = $kexe; Var = $umweg; Verschachtelt = $false }
        )
        Assert-WaechterGleich 3 $faelle.Count 'Voraussetzung: drei Faelle'
        foreach ($fall in $faelle) {
            [Environment]::SetEnvironmentVariable('WAECHTERTEST_A7', $fall.Var, [System.EnvironmentVariableTarget]::Process)
            $dienst = New-TestPersistenzDienst -Name 'TestDienstA7' -PathName ('"' + $fall.Pfad + '" --dienst')
            $f = Get-TestPersistenzFunde { Find-PersistenzDienstVerdacht -Kontext (New-TestPersistenzKontext) -Dienst $dienst }
            Assert-WaechterGleich 1 $f.Count ($fall.Fall + ': genau ein Fund')
            $x = $f[0]
            Assert-WaechterGleichExakt 'Hoch' ([string]$x.Schwere) ($fall.Fall + ': Hoch wie ohne Variable')
            Assert-WaechterEnthaelt $x.Indikatoren 'dienst-benutzerpfad' ($fall.Fall + ': Programm im Benutzerordner')
            Assert-WaechterGleichExakt $fall.Pfad ([string]$x.Daten.Ziel) ($fall.Fall + ': bewertet wird die Datei, die Windows startet')
            Assert-WaechterWahr ($null -eq $x.Daten.BefehlErsetzt) ($fall.Fall + ': PathName nicht noch einmal ersetzt')
            Assert-WaechterGleich $fall.Verschachtelt ([Array]::IndexOf([string[]]$x.Indikatoren, 'verschachtelte-variable') -ge 0) ($fall.Fall + ': Indikator verschachtelte-variable')
            if ($fall.Verschachtelt) { Assert-WaechterGleichExakt 'Ziel' ([string]$x.Daten.VerschachteltOrt) ($fall.Fall + ': Variable im gestarteten Programm') }
            Test-TestPersistenzAlleGueltig $f
        }
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_A7', $sys, [System.EnvironmentVariableTarget]::Process)
        $gruppe = ' -k netsvcs -p'
        Assert-WaechterWahr (Test-PersistenzEchterSvchost ($sys + '\svchost.exe' + $gruppe)) 'Kontrolle: echter svchost erkannt'
        Assert-WaechterWahr (-not (Test-PersistenzEchterSvchost ('%WAECHTERTEST_A7%\svchost.exe' + $gruppe))) 'Variable im PathName: kein echter svchost'
        $dllOrdner = $ordner + '\dll'
        [void][System.IO.Directory]::CreateDirectory($dllOrdner)
        $dll = New-TestPersistenzPe -Pfad ($dllOrdner + '\dienst.dll')
        $pnVar = '%WAECHTERTEST_A7%\svchost.exe' + $gruppe
        $f = Get-TestPersistenzFunde { Find-PersistenzDienstVerdacht -Kontext (New-TestPersistenzKontext) -Dienst (New-TestPersistenzDienst -Name 'TestDienstA7Svc' -PathName $pnVar) -ServiceDll $dll }
        Assert-WaechterGleich 1 $f.Count 'svchost mit Variable: genau ein Fund'
        Assert-WaechterGleichExakt $pnVar ([string]$f[0].Wert) 'svchost mit Variable: bewertet wird der PathName, nicht die ServiceDll'
        Assert-WaechterGleichExakt 'Mittel' ([string]$f[0].Schwere) 'svchost mit Variable: verschachtelt im Ziel mindestens Mittel'
        Assert-WaechterEnthaelt $f[0].Indikatoren 'verschachtelte-variable' 'svchost mit Variable: Indikator verschachtelte-variable'
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_A7_DLL', $dllOrdner, [System.EnvironmentVariableTarget]::Process)
        $f = Get-TestPersistenzFunde { Find-PersistenzDienstVerdacht -Kontext (New-TestPersistenzKontext) -Dienst (New-TestPersistenzDienst -Name 'TestDienstA7Dll' -PathName ($sys + '\svchost.exe' + $gruppe)) -ServiceDll '%WAECHTERTEST_A7_DLL%\dienst.dll' }
        Assert-WaechterGleich 1 $f.Count 'ServiceDll: genau ein Fund'
        Assert-WaechterGleichExakt 'Hoch' ([string]$f[0].Schwere) 'ServiceDll im Benutzerordner'
        Assert-WaechterGleichExakt $dll ([string]$f[0].Daten.Ziel) 'ServiceDll genau einmal ersetzt'
        $e = Get-PersistenzEintrag -Quelle 'Dienst' -Ort 'HKLM:\SYSTEM\CurrentControlSet\Services\TestDienstA7' -Name '' -Befehl ('"' + $exe + '" --dienst') -WertArt 'Dienst'
        $l = Get-PersistenzLesarten -Text $e.Befehl -Ersetzen (Get-PersistenzEintragModus $e)
        Assert-WaechterGleich 1 $l.Count 'A0: genau eine Lesart'
        Assert-WaechterGleichExakt $e.Befehl ([string]$l[0]) 'A0: PathName woertlich'
    } finally {
        foreach ($n in $script:TestPersistenzA7Namen) { [Environment]::SetEnvironmentVariable($n, $null, [System.EnvironmentVariableTarget]::Process) }
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Lesarten des Systemkontos (nur Text): Systemkonto vor Scanner, eine dem Systemkonto unbekannte Variable bleibt dort woertlich' -Skript {
    . $script:TestPersistenzSystemUmgebung
    try {
        $roh = '%WAECHTERTEST_LESART%\a.exe'
        $t61Werte['WAECHTERTEST_LESART'] = 'Q:\Lesart\System'
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_LESART', 'Q:\Lesart\Prozess', [System.EnvironmentVariableTarget]::Process)
        Assert-WaechterGleichExakt 'Q:\Lesart\System\a.exe|Q:\Lesart\Prozess\a.exe' ((Get-PersistenzLesarten -Text $roh -Ersetzen System) -join '|') 'System: Systemkonto, dann Scanner'
        Assert-WaechterGleichExakt ($roh + '|Q:\Lesart\System\a.exe|Q:\Lesart\Prozess\a.exe') ((Get-PersistenzLesarten -Text $roh -Ersetzen UnklarSystem) -join '|') 'UnklarSystem: woertlich, Systemkonto, Scanner'
        Assert-WaechterGleichExakt 'Q:\Lesart\Prozess\a.exe' ((Get-PersistenzLesarten -Text $roh -Ersetzen Ja) -join '|') 'Ja: nur die Lesart des Scanners (wie bisher)'
        [void]$t61Werte.Remove('WAECHTERTEST_LESART')
        Assert-WaechterGleichExakt ($roh + '|Q:\Lesart\Prozess\a.exe') ((Get-PersistenzLesarten -Text $roh -Ersetzen System) -join '|') 'dem Systemkonto unbekannt: dort woertlich, nie mit dem Wert des Scanners'
        $t61Werte['WAECHTERTEST_LESART'] = 'Q:\Lesart\Prozess'
        Assert-WaechterGleich 1 (Get-PersistenzLesarten -Text $roh -Ersetzen System).Count 'gleiche Lesarten nur einmal'
        Assert-WaechterGleichExakt 'System' (Get-PersistenzErsetzModus 'ExpandString' -Systemkonto) 'REG_EXPAND_SZ im Systemkonto'
        Assert-WaechterGleichExakt 'UnklarSystem' (Get-PersistenzErsetzModus 'String' -Systemkonto) 'REG_SZ im Systemkonto'
        Assert-WaechterGleichExakt 'Ja' (Get-PersistenzErsetzModus 'ExpandString') 'REG_EXPAND_SZ sonst'
        Assert-WaechterGleichExakt 'Unklar' (Get-PersistenzErsetzModus 'String') 'REG_SZ sonst'
        foreach ($paar in @(@('AufgabeSystem', 'System'), @('WmiBefehl', 'UnklarSystem'), @('Aufgabe', 'Ja'), @('Dienst', 'Ersetzt'))) {
            $e = Get-PersistenzEintrag -Quelle 'Test' -Ort 'HKCU:\Software\WaechterTest\Lesart' -Name 'x' -Befehl $roh -WertArt $paar[0]
            Assert-WaechterGleichExakt $paar[1] (Get-PersistenzEintragModus $e) ('Eintragsart ' + $paar[0])
        }
        $aufgabe = { param($UserId, $LogonType) [pscustomobject]@{ Principal = [pscustomobject]@{ UserId = $UserId; LogonType = $LogonType; RunLevel = 'Highest' } } }
        foreach ($fall in @(@('SYSTEM', 'ServiceAccount'), @('NT AUTHORITY\SYSTEM', ''), @('S-1-5-18', ''), @('LOCAL SERVICE', ''), @('NT AUTHORITY\NETWORK SERVICE', ''), @('', 'ServiceAccount'), @('', 5))) {
            Assert-WaechterWahr (Test-PersistenzAufgabeSystemkonto (& $aufgabe $fall[0] $fall[1])) ('Systemkonto: ' + $fall[0] + ' / ' + $fall[1])
        }
        foreach ($fall in @(@('anna', 'Interactive'), @('DOMAENE\SYSTEMS', 'Password'), @('', ''))) {
            Assert-WaechterFalsch (Test-PersistenzAufgabeSystemkonto (& $aufgabe $fall[0] $fall[1])) ('kein Systemkonto: ' + $fall[0] + ' / ' + $fall[1])
        }
        Assert-WaechterFalsch (Test-PersistenzAufgabeSystemkonto ([pscustomobject]@{ Principal = [pscustomobject]@{ RunLevel = 'Highest' } })) 'nur RunLevel: kein Systemkonto'
        Assert-WaechterFalsch (Test-PersistenzAufgabeSystemkonto $null) 'ohne Aufgabe'
    } finally {
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_LESART', $null, [System.EnvironmentVariableTarget]::Process)
    }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Ziele im Systemkonto werden mit der Umgebung des Systemkontos gelesen; die schwerere Lesart zaehlt, bei Gleichstand die des Systemkontos' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-sys'
    $t61Namen = @('WAECHTERTEST_LESART', 'WAECHTERTEST_LESART_M')
    . $script:TestPersistenzSystemUmgebung
    try {
        $sysOrdner = $ordner + '\system'; $procOrdner = $ordner + '\prozess'
        [void][System.IO.Directory]::CreateDirectory($sysOrdner); [void][System.IO.Directory]::CreateDirectory($procOrdner)
        $t61Werte['WAECHTERTEST_LESART'] = $sysOrdner
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_LESART', $procOrdner, [System.EnvironmentVariableTarget]::Process)
        foreach ($n in @('dienst.dll', 'aufgabe.exe', 'treiber.sys', 'wmi.exe', 'paket.dll')) { [void](New-TestPersistenzPe -Pfad ($sysOrdner + '\' + $n)) }
        $sys = ([Environment]::SystemDirectory).TrimEnd('\')
        $svc = New-TestPersistenzDienst -Name 'TestDienstLesart' -PathName ($sys + '\svchost.exe -k netsvcs -p')
        $f = Get-TestPersistenzFunde { Find-PersistenzDienstVerdacht -Kontext (New-TestPersistenzKontext) -Dienst $svc -ServiceDll '%WAECHTERTEST_LESART%\dienst.dll' }
        Assert-WaechterGleich 1 $f.Count 'ServiceDll: genau ein Fund'
        Assert-WaechterGleichExakt 'Hoch' ([string]$f[0].Schwere) 'ServiceDll: Datei des Systemkontos im Benutzerordner'
        Assert-WaechterGleichExakt ($sysOrdner + '\dienst.dll') ([string]$f[0].Daten.Ziel) 'ServiceDll: bewertet wird die Datei des Systemkontos'
        Assert-WaechterGleichExakt 'Systemkonto' ([string]$f[0].Daten.Lesart) 'ServiceDll: Lesart in den Funddaten'
        Assert-WaechterGleichExakt ($procOrdner + '\dienst.dll') ([string]$f[0].Daten.LesartAndere) 'ServiceDll: die andere Lesart wird genannt'
        Test-TestPersistenzAlleGueltig $f
        $k0 = New-TestPersistenzKontext
        $i0 = Get-PersistenzBefehlInfo -Kontext $k0 -Befehl '%WAECHTERTEST_LESART%\dienst.dll' -Ersetzen Ja
        Assert-WaechterWahr ($null -eq (Get-PersistenzDienstUrteil -Kontext $k0 -Name 'TestDienstLesart' -Ort 'HKLM:\SYSTEM\CurrentControlSet\Services\TestDienstLesart' -Info $i0)) 'Gegenprobe: die Lesart des Scanners allein bleibt still (so war es vorher)'
        $anmeldung = [pscustomobject]@{ CimClass = [pscustomobject]@{ CimClassName = 'MSFT_TaskLogonTrigger' } }
        $neueAufgabe = {
            param([string]$Name, [object]$Principal)
            [pscustomobject]@{ TaskPath = '\'; TaskName = $Name; State = 'Ready'; Author = 'Test'; Settings = [pscustomobject]@{ Hidden = $false }; Principal = $Principal
                Actions = @([pscustomobject]@{ Execute = '%WAECHTERTEST_LESART%\aufgabe.exe'; Arguments = '' }); Triggers = @($anmeldung) }
        }
        $aSys = & $neueAufgabe 'TestAufgabeLesartSystem' ([pscustomobject]@{ UserId = 'SYSTEM'; LogonType = 'ServiceAccount'; RunLevel = 'Highest' })
        $aPers = & $neueAufgabe 'TestAufgabeLesartPerson' ([pscustomobject]@{ UserId = 'anna'; LogonType = 'Interactive'; RunLevel = 'Limited' })
        $fa = Get-TestPersistenzFunde { Find-PersistenzAufgaben -Kontext (New-TestPersistenzKontext) -Aufgaben @($aSys, $aPers) -OhneTaskCache }
        $x = Get-TestPersistenzFund $fa 'Geplante Aufgabe' 'TestAufgabeLesartSystem'
        Assert-WaechterGleichExakt ($sysOrdner + '\aufgabe.exe') ([string]$x.Daten.Ziel) 'Aufgabe als SYSTEM: bewertet wird die Datei des Systemkontos'
        Assert-WaechterGleichExakt 'Systemkonto' ([string]$x.Daten.Lesart) 'Aufgabe als SYSTEM: Lesart in den Funddaten'
        Assert-WaechterWahr ((Get-WaechterSchwereRang $x.Schwere) -ge (Get-WaechterSchwereRang 'Hoch')) ('Aufgabe als SYSTEM: unsigniert im Benutzerordner mindestens Hoch (' + $x.Schwere + ')')
        foreach ($y in $fa) {
            if (-not [string]::Equals([string]$y.Name, 'TestAufgabeLesartPerson', [System.StringComparison]::Ordinal)) { continue }
            Assert-WaechterFalsch ([string]::Equals([string]$y.Daten.Ziel, ($sysOrdner + '\aufgabe.exe'), [System.StringComparison]::OrdinalIgnoreCase)) 'Aufgabe der Person: nur die Lesart des Scanners'
        }
        Test-TestPersistenzAlleGueltig $fa
        $cid = '{6D1B6F3A-61B6-4C61-9B61-0000000B0061}'
        $clsid = New-WaechterTestRegistrySchluessel -Name 'Lesart\CLSID'
        $inproc = New-WaechterTestRegistrySchluessel -Name ('Lesart\CLSID\' + $cid + '\InprocServer32')
        Set-WaechterTestRegistryWert -Schluessel $inproc -Name '' -Wert '%WAECHTERTEST_LESART%\dienst.dll' -Art 'ExpandString'
        $s1 = Get-PersistenzClsidServer -Clsid $cid -Wurzeln @($clsid) -Systemkonto
        Assert-WaechterGleichExakt (($sysOrdner + '\dienst.dll') + '|' + ($procOrdner + '\dienst.dll')) ($s1.Pfade -join '|') 'COM-Server im Systemkonto: beide Lesarten, das Systemkonto zuerst'
        Assert-WaechterGleichExakt ($sysOrdner + '\dienst.dll') ([string]$s1.Pfad) 'COM-Server: Pfad ist die erste Lesart'
        Assert-WaechterGleichExakt ($procOrdner + '\dienst.dll') ((Get-PersistenzClsidServer -Clsid $cid -Wurzeln @($clsid)).Pfade -join '|') 'COM-Server ohne -Systemkonto: nur die Lesart des Scanners'
        $tr = [pscustomobject]@{ Name = 'TestTreiberLesart'; ImagePath = '%WAECHTERTEST_LESART%\treiber.sys'; Start = 3; Typ = 1 }
        $ft = Get-TestPersistenzFunde { Find-PersistenzTreiberVerdacht -Kontext (New-TestPersistenzKontext) -Treiber $tr }
        Assert-WaechterGleich 1 $ft.Count 'Treiber: genau ein Fund'
        Assert-WaechterGleichExakt 'Hoch' ([string]$ft[0].Schwere) 'Treiber: unsigniert ausserhalb des Treiberordners'
        Assert-WaechterGleichExakt ($sysOrdner + '\treiber.sys') ([string]$ft[0].Daten.Ziel) 'Treiber: Datei des Systemkontos'
        Assert-WaechterGleichExakt 'Systemkonto' ([string]$ft[0].Daten.Lesart) 'Treiber: Lesart in den Funddaten'
        Assert-WaechterGleichExakt '%WAECHTERTEST_LESART%\treiber.sys' ([string]$ft[0].Wert) 'Treiber: Wert roh'
        Test-TestPersistenzAlleGueltig $ft
        [void](New-TestPersistenzPe -Pfad ($procOrdner + '\treiber.sys'))
        $ft2 = Get-TestPersistenzFunde { Find-PersistenzTreiberVerdacht -Kontext (New-TestPersistenzKontext) -Treiber $tr }
        Assert-WaechterGleichExakt ($sysOrdner + '\treiber.sys') ([string]$ft2[0].Daten.Ziel) 'Treiber, Gleichstand: die Lesart des Systemkontos'
        [System.IO.File]::Delete($sysOrdner + '\treiber.sys')
        $ft3 = Get-TestPersistenzFunde { Find-PersistenzTreiberVerdacht -Kontext (New-TestPersistenzKontext) -Treiber $tr }
        Assert-WaechterGleichExakt ($procOrdner + '\treiber.sys') ([string]$ft3[0].Daten.Ziel) 'Treiber: die schwerere Lesart zaehlt, auch die des Scanners'
        Assert-WaechterGleichExakt 'Prozess' ([string]$ft3[0].Daten.Lesart) 'Treiber: Lesart des Scanners'
        Test-TestPersistenzAlleGueltig $ft2, $ft3
        $wmi = [pscustomobject]@{ Filter = @(); ActiveScript = @(); Bindungen = @(); Fehler = $null
            CommandLine = @([pscustomobject]@{ Name = 'TestVerbraucherLesart'; CommandLineTemplate = '%WAECHTERTEST_LESART%\wmi.exe'; ExecutablePath = $null }) }
        $fw = Get-TestPersistenzFunde { Find-PersistenzWmi -Kontext (New-TestPersistenzKontext) -Objekte $wmi }
        $w = Get-TestPersistenzFund $fw 'WMI-Abonnement' 'TestVerbraucherLesart'
        Assert-WaechterGleichExakt ($sysOrdner + '\wmi.exe') ([string]$w.Daten.Ziel) 'WMI: die schwerere Lesart ist die des Systemkontos'
        Assert-WaechterGleichExakt 'Systemkonto' ([string]$w.Daten.Lesart) 'WMI: Lesart in den Funddaten'
        Test-TestPersistenzAlleGueltig $fw
        $d = Find-PersistenzErweiterungDll -Name '%WAECHTERTEST_LESART%\paket.dll' -Art 'ExpandString' -Systemkonto
        Assert-WaechterGleichExakt 'Hoch' ([string]$d.Schwere) 'Erweiterungs-DLL: die unsignierte Datei des Systemkontos zaehlt'
        Assert-WaechterGleichExakt ($sysOrdner + '\paket.dll') ([string]$d.Pfad) 'Erweiterungs-DLL: Datei des Systemkontos'
        Assert-WaechterGleichExakt 'Mittel' ([string](Find-PersistenzErweiterungDll -Name '%WAECHTERTEST_LESART%\paket.dll' -Art 'ExpandString').Schwere) 'Gegenprobe ohne -Systemkonto: nur die Lesart des Scanners (Datei fehlt)'
        $lsa = New-PersistenzRegWertEintrag -Schluessel 'HKCU:\Software\WaechterTest\Lesart\Lsa' -Name 'Notification Packages' -Wert 'scecli %WAECHTERTEST_LESART%\paket.dll' -Art 'ExpandString'
        $fl = Get-TestPersistenzFunde { Find-PersistenzLsaBewertung -Kontext (New-TestPersistenzKontext) -Eintrag $lsa }
        Assert-WaechterGleich 1 $fl.Count 'LSA: genau ein Fund'
        Assert-WaechterGleichExakt 'Hoch' ([string]$fl[0].Schwere) 'LSA: unsignierte DLL des Systemkontos Hoch'
        Assert-WaechterGleichExakt 'scecli' (@($fl[0].Aktion.Sollwert) -join '|') 'LSA: der Sollwert behaelt das Standardpaket'
        Test-TestPersistenzAlleGueltig $fl
        $unter = $ordner + '\unter.'
        $t61Werte['WAECHTERTEST_LESART_M'] = $unter
        [Environment]::SetEnvironmentVariable('WAECHTERTEST_LESART_M', $procOrdner, [System.EnvironmentVariableTarget]::Process)
        $appInit = Join-WaechterTestText @('AppInit', '_DLLs')
        $winSchl = 'HKCU:\Software\WaechterTest\Lesart\Windows'
        $t61Liste = New-PersistenzRegWertEintrag -Schluessel $winSchl -Name $appInit -Wert '%WAECHTERTEST_LESART_M%\a.dll' -Art 'ExpandString'
        $fi = Get-TestPersistenzFunde { Find-PersistenzAppInitBewertung -Kontext (New-TestPersistenzKontext) -Eintrag (New-PersistenzAppInitEintrag -Schluessel $winSchl -Liste $t61Liste -Schalter $null) }
        Assert-WaechterGleich 1 $fi.Count 'AppInit: ein Fund'
        Assert-WaechterEnthaelt $fi[0].Indikatoren 'mehrdeutiger-name' 'AppInit: die Lesart des Systemkontos ist mehrdeutig'
        Assert-WaechterGleichExakt 'Hoch' ([string]$fi[0].Schwere) 'AppInit: mehrdeutiger Name hebt auf Hoch (ausgeschaltet sonst Mittel)'
        Assert-WaechterGleichExakt ('\\?\' + $unter + '\a.dll') ([string]$fi[0].Daten.ExaktPfad) 'AppInit: ExaktPfad aus der Lesart des Systemkontos'
        Assert-WaechterWahr ($null -eq (Get-PersistenzListeMehrdeutig -Kontext (New-TestPersistenzKontext) -Text '%WAECHTERTEST_LESART_M%\a.dll' -Art 'ExpandString' -Teilen)) 'Gegenprobe ohne -Systemkonto: die Lesart des Scanners ist nicht mehrdeutig'
        $certSchl = 'HKCU:\Software\WaechterTest\Lesart\AppCertDlls'
        $cert = New-PersistenzRegWertEintrag -Schluessel $certSchl -Name 'TestLesart' -Wert '%WAECHTERTEST_LESART_M%\c.dll' -Art 'ExpandString'
        $fc = Get-TestPersistenzFunde { Find-PersistenzAppCertBewertung -Kontext (New-TestPersistenzKontext) -Eintrag (New-PersistenzAppCertEintrag -Schluessel $certSchl -Wert $cert) }
        Assert-WaechterGleich 1 $fc.Count 'AppCert: ein Fund'
        Assert-WaechterEnthaelt $fc[0].Indikatoren 'mehrdeutiger-name' 'AppCert: die Lesart des Systemkontos ist mehrdeutig'
        Assert-WaechterGleichExakt ('\\?\' + $unter + '\c.dll') ([string]$fc[0].Daten.ExaktPfad) 'AppCert: ExaktPfad'
        Test-TestPersistenzAlleGueltig $fi, $fc
        $pd = Get-WaechterGemeinsamerOrdner -Art ProgramData
        Assert-WaechterWahr (-not [string]::IsNullOrEmpty($pd)) 'Voraussetzung: ProgramData aus ProfileList'
        $hk = New-WaechterTestRegistrySchluessel -Name 'Lesart\HklmShellFolders'
        Set-WaechterTestRegistryWert -Schluessel $hk -Name 'Common Startup' -Wert '%ProgramData%\Microsoft\Windows\Start Menu\Programs\Startup' -Art 'ExpandString'
        $fu = Get-TestPersistenzFunde { Find-PersistenzOrdnerUmleitung -Kontext (New-TestPersistenzKontext) -BenutzerSchluessel '' -SystemSchluessel $hk }
        Assert-WaechterGleich 0 $fu.Count 'Common Startup unter ProgramData: kein Fund'
        Set-WaechterTestRegistryWert -Schluessel $hk -Name 'Common Startup' -Wert ($ordner + '\Umgeleitet') -Art 'String'
        $fu = Get-TestPersistenzFunde { Find-PersistenzOrdnerUmleitung -Kontext (New-TestPersistenzKontext) -BenutzerSchluessel '' -SystemSchluessel $hk }
        Assert-WaechterGleich 1 $fu.Count 'umgeleitet: ein Fund'
        Assert-WaechterGleichExakt 'Mittel' ([string]$fu[0].Schwere) 'umgeleitet: Mittel'
        Assert-WaechterWahr ($fu[0].Beschreibung.IndexOf(('Normal ist ein Ordner unter "' + $pd.TrimEnd('\') + '"'), [System.StringComparison]::Ordinal) -ge 0) 'Vergleichsordner aus ProfileList'
        Test-TestPersistenzAlleGueltig $fu
    } finally {
        foreach ($n in $t61Namen) { [Environment]::SetEnvironmentVariable($n, $null, [System.EnvironmentVariableTarget]::Process) }
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Ordner je Benutzer aus GetFolderPath und aus der Registry: weichen sie ab, zaehlen beide; Entlastungen kommen nur aus der Registry' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-sys-ordner'
    $t61AppDataAlt = $script:PersistenzAppDataOrdner
    $t61MusterAlt = $script:PersistenzMusterCache
    try {
        $o = [System.StringComparison]::Ordinal
        $freigabe = '\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'
        $t61Person = $null; $t61Alle = $null; $t61Wirf = $false
        $t61Stubs = {
            function Get-WaechterBenutzerOrdner { param([string]$Art) if ($t61Wirf) { throw 'Testfehler Benutzerordner' }; if ($Art -ne 'Startup') { throw ('unerwartete Art ' + $Art) }; return $t61Person }
            function Get-WaechterGemeinsamerOrdner { param([string]$Art) if ($Art -ne 'CommonStartup') { throw ('unerwartete Art ' + $Art) }; return $t61Alle }
        }
        $gu = [Environment]::GetFolderPath('Startup', 'DoNotVerify'); $ga = [Environment]::GetFolderPath('CommonStartup', 'DoNotVerify')
        $ohne = & { . $t61Stubs; Get-PersistenzAutostartOrdner }
        $namen = [System.Collections.Generic.List[string]]::new()
        foreach ($x in $ohne) { $namen.Add([string]$x.Ordner) }
        Assert-WaechterGleichExakt ($gu + '|' + $ga) ($namen -join '|') 'ohne Ordner aus der Registry: GetFolderPath fuer die Person und fuer alle'
        Assert-WaechterGleichExakt ('HKCU:' + $freigabe) ([string]$ohne[0].Freigabe) 'Freigabe der Person'
        Assert-WaechterGleichExakt ('HKLM:' + $freigabe) ([string]$ohne[1].Freigabe) 'Freigabe fuer alle'
        $t61Person = $ordner + '\PersonStart'; $t61Alle = $ordner + '\AlleStart'
        $mit = & { . $t61Stubs; Get-PersistenzAutostartOrdner }
        Assert-WaechterGleich ($ohne.Count + 2) $mit.Count 'abweichende Ordner aus der Registry kommen dazu'
        $p = $null; $a = $null
        foreach ($x in $mit) {
            if ([string]::Equals([string]$x.Ordner, $t61Person, $o)) { $p = $x }
            if ([string]::Equals([string]$x.Ordner, $t61Alle, $o)) { $a = $x }
        }
        Assert-WaechterWahr ($null -ne $p -and $p.Alle -eq $false) 'Autostart-Ordner der Person aus der Registry'
        Assert-WaechterGleichExakt ('HKCU:' + $freigabe) ([string]$p.Freigabe) 'Registry-Ordner der Person: Freigabe der Person'
        Assert-WaechterWahr ($null -ne $a -and $a.Alle -eq $true) 'Autostart-Ordner fuer alle aus der Registry'
        Assert-WaechterGleichExakt ('HKLM:' + $freigabe) ([string]$a.Freigabe) 'Registry-Ordner fuer alle: Freigabe fuer alle'
        $t61Person = $gu.ToUpperInvariant() + '\'; $t61Alle = $ga.ToLowerInvariant() + '\'
        $gleich = & { . $t61Stubs; Get-PersistenzAutostartOrdner }
        Assert-WaechterGleich $ohne.Count $gleich.Count 'derselbe Ordner nur einmal'
        $t61Wirf = $true; $t61Alle = $ordner + '\AlleStart'
        $k = New-TestPersistenzKontext
        $teil = & { . $t61Stubs; Get-PersistenzAutostartOrdner }
        Assert-WaechterGleich ($ohne.Count + 1) $teil.Count 'Fehler beim Registry-Ordner der Person: die anderen Wege bleiben'
        $eintrag = $null
        $tab = Get-WaechterElementFehlerTabelle -Kontext $k
        foreach ($s in $tab.Keys) { if ($s.EndsWith('|Persistenz A5 Autostart-Ordner', $o)) { $eintrag = $tab[$s] } }
        Assert-WaechterWahr ($null -ne $eintrag) ('Elementfehler gezaehlt (Schluessel: ' + (@($tab.Keys) -join ', ') + ')')
        Assert-WaechterWahr (([string]$eintrag.Erster).IndexOf('Testfehler Benutzerordner', $o) -ge 0) ('Grund im Log: ' + $eintrag.Erster)
        Assert-WaechterWahr (([string]$eintrag.Erster).IndexOf('(Registry)', $o) -ge 0) ('Weg genannt: ' + $eintrag.Erster)
        $t61Wirf = $false
        Assert-WaechterGleichExakt ([string](Get-WaechterBenutzerOrdner -Art MyDocuments)) ([string](Get-PersistenzDokumenteOrdner)) 'Dokumente-Ordner fuer Entlastungen aus der Registry (Kern-Helfer)'
        $gd = [Environment]::GetFolderPath('MyDocuments', 'DoNotVerify')
        $t61Dok = $ordner + '\Dok'
        $beide = & { function Get-PersistenzDokumenteOrdner { return $t61Dok }; Get-PersistenzDokumenteOrdnerAlle }
        Assert-WaechterGleichExakt ($t61Dok + '|' + $gd) ($beide -join '|') 'Profile: Ordner aus der Registry und GetFolderPath, wenn sie abweichen'
        $t61DokGleich = $gd.ToUpperInvariant() + '\'
        $eins = & { function Get-PersistenzDokumenteOrdner { return $t61DokGleich }; Get-PersistenzDokumenteOrdnerAlle }
        Assert-WaechterGleich 1 @($eins).Count 'derselbe Dokumente-Ordner nur einmal'
        $profil = [System.IO.Path]::Combine($t61Dok, 'WindowsPowerShell', 'profile.ps1')
        [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($profil))
        [System.IO.File]::WriteAllText($profil, 'Write-Output test')
        $pp = & { function Get-PersistenzDokumenteOrdner { return $t61Dok }; Get-PersistenzProfilPfade -Kontext (New-TestPersistenzKontext) }
        $gefunden = $false
        foreach ($x in $pp) { if ([string]::Equals([string]$x, $profil, [System.StringComparison]::OrdinalIgnoreCase)) { $gefunden = $true } }
        Assert-WaechterWahr $gefunden 'Profil im Dokumente-Ordner aus der Registry wird gefunden'
        $t61Roaming = $ordner + '\Roaming'
        $t61AppStub = { function Get-WaechterBenutzerOrdner { param([string]$Art) if ($Art -eq 'ApplicationData') { return $t61Roaming }; return $null } }
        $script:PersistenzAppDataOrdner = $null
        Assert-WaechterFalsch (Get-PersistenzAppDataWurzel -Pfad ($t61Roaming + '\x.exe')) 'Gegenprobe: der Testordner ist sonst kein AppData-Ordner'
        $script:PersistenzAppDataOrdner = $null
        Assert-WaechterWahr (& { . $t61AppStub; Get-PersistenzAppDataWurzel -Pfad ($t61Roaming + '\x.exe') }) 'Datei direkt im AppData-Ordner aus der Registry'
        Assert-WaechterWahr (Get-PersistenzAppDataWurzel -Pfad (([Environment]::GetFolderPath('ApplicationData', 'DoNotVerify')).TrimEnd('\') + '\x.exe')) 'GetFolderPath zaehlt weiter'
        $t61Fremd = 'Q:\Pr' + [char]0xFC + 'fung\AppData\Roaming'
        $t61MusterStub = { function Get-WaechterBenutzerOrdner { param([string]$Art) if ($Art -eq 'ApplicationData') { return $t61Fremd }; return $null } }
        $script:PersistenzMusterCache = $null
        $eigene = & { . $t61MusterStub; (Get-PersistenzMuster).EigeneOrdner }
        Assert-WaechterEnthaelt $eigene $t61Fremd 'AppData aus der Registry mit Nicht-ASCII-Zeichen zaehlt als eigener Ordner'
    } finally {
        $script:PersistenzAppDataOrdner = $t61AppDataAlt
        $script:PersistenzMusterCache = $t61MusterAlt
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Registry-Verweise mit "/" nach dem Laufwerk und laufwerksrelativ werden erkannt und verfolgt, HKCU/X ohne Doppelpunkt und HKLM: allein nicht' -Skript {
    $mu = Get-PersistenzMuster
    foreach ($t in @('HKCU:/Software/WaechterTest/Verweis', 'HKLM:/SOFTWARE/WaechterTest', 'HKCU:Software\WaechterTest\Verweis', 'Registry::HKEY_CURRENT_USER\Software\WaechterTest')) {
        Assert-WaechterWahr ($mu.RegPfad.IsMatch($t)) ('RegPfad erkennt ' + $t)
    }
    $v = Get-PersistenzVerweise -Text 'x -Path HKCU:/Software/WaechterTest/Verweis -Name Wert'
    Assert-WaechterWahr ($v.Schluessel.Contains('HKCU:\Software\WaechterTest\Verweis')) ('"/" trennt wie "\" (Lesart von PowerShell): ' + (@($v.Schluessel) -join ' | '))
    $v2 = Get-PersistenzVerweise -Text 'x -Path HKCU:Software\WaechterTest\Verweis -Name Wert'
    Assert-WaechterWahr ($v2.Schluessel.Contains('HKCU:\Software\WaechterTest\Verweis')) ('laufwerksrelativ ab der Wurzel: ' + (@($v2.Schluessel) -join ' | '))
    Assert-WaechterGleich 0 (Get-PersistenzVerweise -Text 'x HKCU/Software/WaechterTest/Verweis').Schluessel.Count 'HKCU/... ohne Doppelpunkt ist kein Registry-Pfad'
    Assert-WaechterGleich 0 (Get-PersistenzVerweise -Text 'x HKLM: y').Schluessel.Count 'HKLM: allein ergibt keinen Verweis'
    $schluessel = New-WaechterTestRegistrySchluessel -Name 'Verweis\Nutzlast'
    Set-WaechterTestRegistryWert -Schluessel $schluessel -Name 'Daten' -Wert 'test'
    Assert-WaechterWahr ($schluessel.StartsWith('HKCU:\', [System.StringComparison]::Ordinal)) 'Vorbedingung: Testschluessel in der Form HKCU:\'
    $schraeg = 'HKCU:/' + $schluessel.Substring(6).Replace('\', '/')
    $leser = [pscustomobject]@{ Quelle = 'Test'; Ort = 'HKCU:\Software\WaechterTest\VerweisStart'; Name = 'Start' }
    $k = New-TestPersistenzKontext
    Get-PersistenzKetteVerfolgen -Kontext $k -Leser $leser -Text ((Get-TestPersistenzTeile).Lesen + ' -LiteralPath "' + $schraeg + '"') -Tiefe 0
    Assert-WaechterGleich 1 (Get-PersistenzLeser -Kontext $k -Art Schluessel -Schluessel $schluessel).Count 'der Startbefehl ist als Leser des Schluessels eingetragen'
    $text = [string](Get-PersistenzVerweisBeschreibung -Kontext $k -Ort $leser.Ort -Name $leser.Name)
    Assert-WaechterFalsch ($text.IndexOf('(nicht vorhanden)', [System.StringComparison]::Ordinal) -ge 0) 'nichts als fehlend gemeldet'
}

function Get-TestPersistenzKernHinweise {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    $liste = [System.Collections.Generic.List[string]]::new()
    foreach ($h in (Get-PersistenzZustand -Kontext $Kontext).Hinweise) { if (([string]$h).IndexOf('Kernel-Name', [System.StringComparison]::Ordinal) -ge 0) { $liste.Add([string]$h) } }
    return , $liste
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Get-WaechterRegKernelName: derselbe Schluessel in anderer Schreibweise nur einmal, ein fehlender faellt weg, nicht lesbarer Name bleibt mit Hinweis' -Skript {
    $a = New-WaechterTestRegistrySchluessel -Name 'KernelName\A'
    $b = New-WaechterTestRegistrySchluessel -Name 'KernelName\B'
    $aGross = 'HKCU:\' + $a.Substring(6).ToUpperInvariant()
    $fehlt = $a + '\fehlt'
    $pfade = [string[]]@($a, $aGross, $b, $fehlt)
    $aus = @{}
    Assert-WaechterWahr (-not [string]::IsNullOrEmpty([string](Get-WaechterRegKernelName -Pfad $a))) ('Voraussetzung: Systemfunktionen verfuegbar (' + [string](Get-WaechterNativFehler) + ')')
    $k = New-TestPersistenzKontext
    $r = Get-PersistenzEindeutigeSchluessel -Kontext $k -Pfade $pfade
    Assert-WaechterGleich 2 $r.Count ('zwei Schluessel: ' + ($r -join ' | '))
    Assert-WaechterGleichExakt $a ([string]$r[0]) 'erster Pfad je Kernel-Schluessel'
    Assert-WaechterGleichExakt $b ([string]$r[1]) 'der andere Schluessel bleibt'
    Assert-WaechterGleich 0 (Get-TestPersistenzKernHinweise $k).Count 'kein Hinweis'
    $k = New-TestPersistenzKontext
    & {
        function Get-WaechterRegKernelName { param([AllowEmptyString()][string]$Pfad) return $null }
        function Get-WaechterNativFehler { return 'Test: Systemfunktionen nicht verfuegbar' }
        $aus.B = Get-PersistenzEindeutigeSchluessel -Kontext $k -Pfade $pfade
    }
    Assert-WaechterGleich 3 $aus.B.Count ('Systemfunktionen aus: alle vorhandenen Pfade bleiben: ' + ($aus.B -join ' | '))
    Assert-WaechterGleich 0 (Get-TestPersistenzKernHinweise $k).Count 'Systemfunktionen aus: kein zweiter Hinweis'
    Assert-WaechterGleich 0 (Get-WaechterElementFehlerTabelle -Kontext $k).Count 'Systemfunktionen aus: kein Elementfehler aus Persistenz'
    $k = New-TestPersistenzKontext
    & {
        function Get-WaechterRegKernelName { param([AllowEmptyString()][string]$Pfad) return $null }
        function Get-WaechterNativFehler { return $null }
        $aus.C = Get-PersistenzEindeutigeSchluessel -Kontext $k -Pfade $pfade
    }
    Assert-WaechterGleich 3 $aus.C.Count 'Name nicht lesbar: vorhandene Pfade bleiben'
    $h = Get-TestPersistenzKernHinweise $k
    Assert-WaechterGleich 2 $h.Count ('ein Hinweis je vorhandenem Pfad, Schreibweise egal: ' + ($h -join ' | '))
    $mitA = 0; foreach ($t in $h) { if ($t.IndexOf($a + ' ', [System.StringComparison]::Ordinal) -ge 0) { $mitA++ } }
    Assert-WaechterGleich 1 $mitA 'genau ein Hinweis nennt den ersten Pfad'
    $k = New-TestPersistenzKontext
    & {
        function Get-WaechterRegKernelName { param([AllowEmptyString()][string]$Pfad) throw 'Testfehler Kernel-Name' }
        function Get-WaechterNativFehler { return $null }
        $aus.D = Get-PersistenzEindeutigeSchluessel -Kontext $k -Pfade $pfade
    }
    Assert-WaechterGleich 3 $aus.D.Count 'Fassade wirft: vorhandene Pfade bleiben'
    Assert-WaechterGleich 0 (Get-TestPersistenzKernHinweise $k).Count 'Fassade wirft: kein Hinweis'
    $eintrag = $null
    $tab = Get-WaechterElementFehlerTabelle -Kontext $k
    foreach ($x in $tab.Keys) { if (([string]$x).EndsWith('|Persistenz Registry lesen', [System.StringComparison]::Ordinal)) { $eintrag = $tab[$x] } }
    Assert-WaechterWahr ($null -ne $eintrag) ('Elementfehler gezaehlt (Schluessel: ' + (@($tab.Keys) -join ', ') + ')')
    Assert-WaechterGleich 4 ([int]$eintrag.Anzahl) 'ein Elementfehler je Pfad'
    Assert-WaechterWahr (([string]$eintrag.Erster).IndexOf('Testfehler Kernel-Name', [System.StringComparison]::Ordinal) -ge 0) ('Grund genannt: ' + $eintrag.Erster)
    $text = [System.IO.File]::ReadAllText([System.IO.Path]::Combine($script:WaechterWurzel, 'modules', 'Persistenz.ps1'))
    foreach ($verboten in @(('nt' + 'dll'), ('Nt' + 'Query' + 'Key'), ('Persistenz' + 'Nt' + 'Fehler'), ('Define' + 'PInvoke'), ('Dll' + 'Import'))) {
        Assert-WaechterWahr ($text.IndexOf($verboten, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) ('Persistenz.ps1 enthaelt nicht: ' + $verboten)
    }
}

function Get-TestPersistenzModulpfadFunde {
    param([Parameter(Mandatory = $true)][string]$Ort, [Parameter(Mandatory = $true)][string]$Wert, [string]$Art = 'String')
    $rw = [pscustomobject]@{ Schluessel = $Ort; Name = 'PSModulePath'; Art = $Art; Wert = $Wert; Laenge = $Wert.Length }
    $f = Get-TestPersistenzFunde { Find-PersistenzUmgebungWert -Kontext (New-TestPersistenzKontext) -RegWert $rw -Benutzer }
    Test-TestPersistenzAlleGueltig $f
    return , $f
}

function Get-TestPersistenzRunFund {
    param([Parameter(Mandatory = $true)][string]$Ort, [Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][string]$Befehl)
    $ein = Get-PersistenzEintrag -Quelle 'Run-Schluessel' -Ort $Ort -Name $Name -Befehl $Befehl -Art 'String'
    $f = Get-TestPersistenzFunde { Find-PersistenzRunWertBewertung -Kontext (New-TestPersistenzKontext) -Eintrag $ein -FreigabeSchluessel $null -FreigabeFest }
    if ($f.Count -ne 1) { throw ('Run-Wert ' + $Name + ': genau ein Fund erwartet, erhalten ' + $f.Count) }
    Test-TestPersistenzAlleGueltig $f
    return $f[0]
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'PSModulePath: Ordner in AppData, Temp, Users\Public, Downloads oder im Windows-Ordner Mittel, andere zusaetzliche Ordner nur Info, Netz Hoch' -Skript {
    $o = [System.StringComparison]::Ordinal
    $ort = New-WaechterTestRegistrySchluessel -Name 'Modulpfad\Environment'
    $std = ([string](Get-PersistenzDokumenteOrdner)).TrimEnd('\') + '\WindowsPowerShell\Modules'
    $roaming = ([Environment]::GetFolderPath('ApplicationData', 'DoNotVerify')).TrimEnd('\')
    $lokal = ([Environment]::GetFolderPath('LocalApplicationData', 'DoNotVerify')).TrimEnd('\')
    $profil = ([Environment]::GetFolderPath('UserProfile', 'DoNotVerify')).TrimEnd('\')
    $oeffentlich = [System.IO.Path]::GetDirectoryName(([Environment]::GetFolderPath('CommonDocuments', 'DoNotVerify')).TrimEnd('\'))
    $windows = ([Environment]::GetFolderPath('Windows', 'DoNotVerify')).TrimEnd('\')
    $programmDaten = ([Environment]::GetFolderPath('CommonApplicationData', 'DoNotVerify')).TrimEnd('\')
    $frei = Get-WaechterTestFreiesLaufwerk
    $mittel = [ordered]@{
        'AppData\Roaming' = ($roaming + '\WaechterTest\Module')
        'AppData\Local' = ($lokal + '\WaechterTest\Module')
        'AppData\LocalLow' = ([System.IO.Path]::GetDirectoryName($lokal) + '\LocalLow\WaechterTest\Module')
        'Temp im Windows-Ordner' = ($windows + '\Temp\WaechterTest')
        'Ordner namens Temp' = ($frei + ':\Temp\WaechterTest\Module')
        'Users\Public' = ($oeffentlich + '\WaechterTest\Module')
        'Downloads' = ($profil + '\Downloads\WaechterTest')
        'beschreibbarer Ordner im Windows-Ordner' = ($windows + '\Tasks\WaechterTest')
    }
    foreach ($fall in $mittel.Keys) {
        $f = Get-TestPersistenzModulpfadFunde -Ort $ort -Wert ($std + ';' + $mittel[$fall])
        Assert-WaechterGleich 1 $f.Count ($fall + ': ein Fund')
        Assert-WaechterGleich 'Mittel' $f[0].Schwere ($fall + ': bleibt Mittel')
        Assert-WaechterWahr (Test-TestPersistenzHatIndikator $f[0] 'modulordner-ablageort') ($fall + ': Indikator modulordner-ablageort')
        Assert-WaechterWahr (Test-TestPersistenzHatIndikator $f[0] 'psmodulepath-benutzer') ($fall + ': Indikator psmodulepath-benutzer wie bisher')
        Assert-WaechterWahr ($f[0].Beschreibung.IndexOf($mittel[$fall], $o) -ge 0) ($fall + ': der Ordner wird genannt')
    }
    $andere = [ordered]@{
        'anderes Laufwerk (wie D:\Tools\PSModules)' = ($frei + ':\Tools\PSModules')
        'Ordner auf dem Systemlaufwerk' = ($windows.Substring(0, 2) + '\WaechterTest\Tools\PSModules')
        'Profil ausserhalb von AppData und Downloads' = ($profil + '\WaechterTest\PSModules')
        'ProgramData' = ($programmDaten + '\WaechterTest\Module')
    }
    foreach ($fall in $andere.Keys) {
        Assert-WaechterWahr (Test-WaechterBenutzerPfad $andere[$fall]) ($fall + ': Vorbedingung - fuer Test-WaechterBenutzerPfad ein Benutzerpfad')
        $f = Get-TestPersistenzModulpfadFunde -Ort $ort -Wert ($std + ';' + $andere[$fall])
        Assert-WaechterGleich 1 $f.Count ($fall + ': ein Fund (zur Information)')
        Assert-WaechterGleich 'Info' $f[0].Schwere ($fall + ': hoechstens Info')
        Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $f[0] 'modulordner-ablageort') ($fall + ': kein Ablageort')
        Assert-WaechterWahr (Test-TestPersistenzHatIndikator $f[0] 'psmodulepath-benutzer') ($fall + ': Indikator psmodulepath-benutzer')
        Assert-WaechterWahr ($f[0].Beschreibung.IndexOf($andere[$fall], $o) -ge 0) ($fall + ': der Ordner wird genannt')
        Assert-WaechterWahr ($f[0].Beschreibung.IndexOf('Wenn du die Ordner nicht kennst', $o) -ge 0) ($fall + ': Laientext in Du-Form mit Hinweis, was zu tun ist')
        Assert-WaechterFalsch ($f[0].Beschreibung.IndexOf($std, $o) -ge 0) ($fall + ': der Standardordner wird nicht genannt')
    }
    $gemischt = Get-TestPersistenzModulpfadFunde -Ort $ort -Wert ($std + ';' + $andere['ProgramData'] + ';' + $mittel['AppData\Roaming'])
    Assert-WaechterGleich 1 $gemischt.Count 'gemischt: ein Fund'
    Assert-WaechterGleich 'Mittel' $gemischt[0].Schwere 'gemischt: Mittel'
    Assert-WaechterWahr ($gemischt[0].Beschreibung.IndexOf($mittel['AppData\Roaming'], $o) -ge 0) 'gemischt: Ablageort genannt'
    Assert-WaechterWahr ($gemischt[0].Beschreibung.IndexOf(('Weitere zusaetzliche Ordner: ' + $andere['ProgramData']), $o) -ge 0) 'gemischt: der andere Ordner wird zusaetzlich genannt'
    $ers = Get-TestPersistenzModulpfadFunde -Ort $ort -Wert ($std + ';%APPDATA%\WaechterTest\Module') -Art 'ExpandString'
    Assert-WaechterGleich 1 $ers.Count 'REG_EXPAND_SZ: ein Fund'
    Assert-WaechterGleich 'Mittel' $ers[0].Schwere 'REG_EXPAND_SZ: %APPDATA% liegt in AppData'
    $netz = '\\server.example.invalid\freigabe\Module'
    $fn = Get-TestPersistenzModulpfadFunde -Ort $ort -Wert ($std + ';' + $netz + ';' + $andere['ProgramData'])
    Assert-WaechterGleich 1 $fn.Count 'Netz: ein Fund'
    Assert-WaechterGleich 'Hoch' $fn[0].Schwere 'Netz: Hoch'
    Assert-WaechterWahr (Test-TestPersistenzHatIndikator $fn[0] 'startet-aus-netz') 'Netz: Indikator startet-aus-netz'
    Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $fn[0] 'modulordner-ablageort') 'Netz: kein Ablageort'
    Assert-WaechterGleich 0 (Get-TestPersistenzModulpfadFunde -Ort $ort -Wert $std).Count 'nur Standardordner: kein Fund'
    Assert-WaechterWahr (Test-WaechterAblagePfad -Pfad $roaming) 'AppData selbst ist ein Ablageort'
    Assert-WaechterFalsch (Test-WaechterAblagePfad -Pfad ($oeffentlich + 'X\Module')) 'Trenner-Grenze: Users\PublicX ist nicht Users\Public'
    Assert-WaechterFalsch (Test-WaechterAblagePfad -Pfad ($windows + '\System32\WindowsPowerShell\v1.0\Modules')) 'Systemordner ist kein Ablageort'
    Assert-WaechterFalsch (Test-WaechterAblagePfad -Pfad ($frei + ':\')) 'Laufwerkswurzel ist kein Ablageort'
    $stubFunde = & {
        function Test-WaechterAblagePfad { param([AllowNull()][string]$Pfad, [switch]$Datei) return $false }
        Get-TestPersistenzModulpfadFunde -Ort $ort -Wert ($std + ';' + $mittel['AppData\Roaming'])
    }
    Assert-WaechterGleich 1 @($stubFunde).Count 'Stub: ein Fund'
    Assert-WaechterGleich 'Info' @($stubFunde)[0].Schwere 'Stub: ohne Ablageort aus dem Helfer nur Info - es gibt keine zweite, eigene Liste'
    $text = [System.IO.File]::ReadAllText([System.IO.Path]::Combine($script:WaechterWurzel, 'modules', 'Persistenz.ps1'))
    foreach ($alt in @(('Get-Persistenz' + 'AblageWurzeln'), ('Test-Persistenz' + 'AblageOrdner'))) {
        Assert-WaechterFalsch ($text.IndexOf($alt, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) ('Persistenz.ps1 ohne eigene Ablage-Liste: ' + $alt)
    }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Getarnte Programmdatei wird je Befehl genau einmal begruendet: vorhandene Datei getarnte-programmdatei (Kritisch), fehlende Datei nur dll-tarnung' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-dlltarnung'
    try {
        $o = [System.StringComparison]::Ordinal
        $lader = Join-WaechterTestText @('run', 'dll32.exe')
        $run = New-WaechterTestRegistrySchluessel -Name 'DllTarnung\Run'
        $daten = [System.IO.Path]::Combine($ordner, 'daten.dat')
        [System.IO.File]::WriteAllText($daten, 'test')
        $fehlt = [System.IO.Path]::Combine($ordner, 'fehlt.dat')
        $zaehle = { param($Liste, [string]$Name) $n = 0; foreach ($x in $Liste) { if ([string]::Equals([string]$x, $Name, [System.StringComparison]::Ordinal)) { $n++ } }; $n }
        $vorkommen = {
            param([string]$Text, [string]$Teil)
            $n = 0; $i = $Text.IndexOf($Teil, [System.StringComparison]::Ordinal)
            while ($i -ge 0) { $n++; $i = $Text.IndexOf($Teil, $i + $Teil.Length, [System.StringComparison]::Ordinal) }
            $n
        }
        foreach ($fall in @(@('vorhanden', $daten), @('fehlt', $fehlt))) {
            $befehl = $lader + ' "' + $fall[1] + '",Start'
            $bw = Test-WaechterBefehl -Text $befehl
            $dllText = $null; $dllGewicht = 0
            foreach ($tr in $bw.Treffer) { if ([string]::Equals([string]$tr.Name, 'dll-tarnung', $o)) { $dllText = [string]$tr.Beschreibung; $dllGewicht = [int]$tr.Gewicht } }
            Assert-WaechterWahr ($null -ne $dllText -and $dllGewicht -gt 0) ($fall[0] + ': Vorbedingung - Test-WaechterBefehl meldet dll-tarnung')
            $info = Get-PersistenzBefehlInfo -Kontext (New-TestPersistenzKontext) -Befehl $befehl
            $f = Get-TestPersistenzRunFund -Ort $run -Name 'Bild' -Befehl $befehl
            if ([string]::Equals($fall[0], 'vorhanden', $o)) {
                Assert-WaechterWahr $info.Tarnung 'vorhanden: Persistenz erkennt die getarnte Datei'
                Assert-WaechterGleich 0 (& $zaehle $info.Indikatoren 'dll-tarnung') 'vorhanden: dll-tarnung faellt in der Befehlsbewertung weg'
                Assert-WaechterGleich ([int]$bw.Punkte - $dllGewicht) ([int]$info.Punkte) 'vorhanden: die Punkte von dll-tarnung zaehlen nicht zusaetzlich'
                Assert-WaechterGleich 'Kritisch' $f.Schwere 'vorhanden: Kritisch'
                Assert-WaechterGleich 1 (& $zaehle $f.Indikatoren 'getarnte-programmdatei') 'vorhanden: getarnte-programmdatei genau einmal'
                Assert-WaechterGleich 0 (& $zaehle $f.Indikatoren 'dll-tarnung') 'vorhanden: kein zweiter Indikator fuer denselben Fall'
                Assert-WaechterGleich 1 (& $vorkommen $f.Beschreibung 'als harmlose Datei getarnt') 'vorhanden: genau ein Grund im Laientext'
                Assert-WaechterGleich 0 (& $vorkommen $f.Beschreibung $dllText) 'vorhanden: der Text von dll-tarnung steht nicht zusaetzlich da'
            } else {
                Assert-WaechterFalsch $info.Tarnung 'fehlt: ohne Datei keine Tarnung'
                Assert-WaechterGleich 1 (& $zaehle $info.Indikatoren 'dll-tarnung') 'fehlt: dll-tarnung bleibt in der Befehlsbewertung'
                Assert-WaechterGleich ([int]$bw.Punkte) ([int]$info.Punkte) 'fehlt: Punkte wie Test-WaechterBefehl'
                Assert-WaechterGleich 1 (& $zaehle $f.Indikatoren 'dll-tarnung') 'fehlt: dll-tarnung genau einmal im Fund'
                Assert-WaechterGleich 0 (& $zaehle $f.Indikatoren 'getarnte-programmdatei') 'fehlt: keine Tarnung im Fund'
                Assert-WaechterGleich 1 (& $vorkommen $f.Beschreibung $dllText) 'fehlt: der Grund steht genau einmal im Laientext'
            }
        }
        $dienstExe = New-TestPersistenzPe -Pfad ([System.IO.Path]::Combine($ordner, 'dienst.exe'))
        $dienst = [pscustomobject]@{ Name = 'WaechterTestAblage'; DisplayName = 'Test'; PathName = ('"' + $dienstExe + '" --dienst'); StartMode = 'Auto'; State = 'Stopped'; StartName = 'LocalSystem' }
        foreach ($tA7Ablage in @($true, $false)) {
            $fd = & {
                function Test-WaechterBenutzerPfad { param([AllowNull()][string]$Pfad) return $false }
                function Test-WaechterAblagePfad { param([AllowNull()][string]$Pfad, [switch]$Datei) return $tA7Ablage }
                Get-TestPersistenzFunde { Find-PersistenzDienstVerdacht -Kontext (New-TestPersistenzKontext) -Dienst $dienst }
            }
            Test-TestPersistenzAlleGueltig $fd
            Assert-WaechterGleich 1 $fd.Count ('A7 Ablageort ' + $tA7Ablage + ': ein Fund')
            if ($tA7Ablage) {
                Assert-WaechterGleich 'Hoch' $fd[0].Schwere 'A7 Ablageort: Hoch'
                Assert-WaechterWahr (Test-TestPersistenzHatIndikator $fd[0] 'dienst-benutzerpfad') 'A7 Ablageort: Indikator dienst-benutzerpfad'
                Assert-WaechterWahr ($fd[0].Beschreibung.IndexOf('Ablageort wie Temp oder Downloads', $o) -ge 0) 'A7 Ablageort: Grund im Laientext'
            } else {
                Assert-WaechterGleich 'Mittel' $fd[0].Schwere 'A7 ohne Ablageort: nur unsigniert, Mittel'
                Assert-WaechterWahr (Test-TestPersistenzHatIndikator $fd[0] 'dienst-unsigniert') 'A7 ohne Ablageort: Indikator dienst-unsigniert'
                Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $fd[0] 'dienst-benutzerpfad') 'A7 ohne Ablageort: kein dienst-benutzerpfad'
            }
        }
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Get-PersistenzRegNorm liefert jede Lesart, die der Windows-API zuerst; die Kette verfolgt alle und meldet "nicht vorhanden" nur einmal' -Skript {
    $o = [System.StringComparison]::Ordinal
    $basis = 'HKCU:\Software\WaechterTest\Lesart'
    $exakt = Get-PersistenzRegNorm -Pfad $basis
    Assert-WaechterGleich 1 $exakt.Count 'eindeutiger Pfad: eine Lesart'
    Assert-WaechterGleichExakt $basis $exakt[0] 'eindeutiger Pfad: Vertragsform'
    $faelle = [ordered]@{
        'Trennerfolge' = 'HKCU:\Software\\WaechterTest\Lesart'
        'Trenner am Anfang' = 'HKCU:\\Software\WaechterTest\Lesart'
        'NUL im Namen' = ($basis + [char]0 + 'X')
    }
    foreach ($fall in $faelle.Keys) {
        $l = Get-PersistenzRegNorm -Pfad $faelle[$fall]
        $t = Split-WaechterRegPfad $faelle[$fall]
        Assert-WaechterFalsch $t.Exakt ($fall + ': Vorbedingung - Split-WaechterRegPfad nennt den Pfad mehrdeutig')
        Assert-WaechterGleichExakt ('HKCU:\' + $t.Unterpfad) $l[0] ($fall + ': die Lesart der Windows-API zuerst, nichts still gekuerzt')
        Assert-WaechterEnthaelt @($l) $basis ($fall + ': die nachsichtige Lesart (.NET, Laufwerk HKCU:) ist dabei')
        Assert-WaechterGleich @($t.Lesarten).Count $l.Count ($fall + ': je Lesart genau ein Eintrag')
    }
    Assert-WaechterGleich 2 (Get-PersistenzRegNorm -Pfad 'HKCR\CLSID\{00000000-0000-0000-0000-000000000000}').Count 'HKCR: HKCU- und HKLM-Classes'
    $schluessel = New-WaechterTestRegistrySchluessel -Name 'Lesarten\Nutzlast'
    Set-WaechterTestRegistryWert -Schluessel $schluessel -Name 'Daten' -Wert 'test'
    $i = $schluessel.LastIndexOf([char]'\')
    $mitFolge = $schluessel.Substring(0, $i) + '\' + $schluessel.Substring($i)
    $fehltFolge = $schluessel.Substring(0, $i) + '\\Fehlt'
    $fehltNachsichtig = $schluessel.Substring(0, $i) + '\Fehlt'
    $lesen = (Get-TestPersistenzTeile).Lesen
    $leser = [pscustomobject]@{ Quelle = 'Test'; Ort = 'HKCU:\Software\WaechterTest\LesartStart'; Name = 'Start' }
    $k = New-TestPersistenzKontext
    Get-PersistenzKetteVerfolgen -Kontext $k -Leser $leser -Text ($lesen + ' -LiteralPath "' + $mitFolge + '"; ' + $lesen + ' -LiteralPath "' + $fehltFolge + '"') -Tiefe 0
    Assert-WaechterGleich 1 (Get-PersistenzLeser -Kontext $k -Art Schluessel -Schluessel $schluessel).Count 'Trennerfolge: der Startbefehl ist als Leser des vorhandenen Schluessels eingetragen'
    Assert-WaechterGleich 0 (Get-PersistenzLeser -Kontext $k -Art Fehlend -Schluessel $mitFolge).Count 'Trennerfolge: die API-Lesart gilt nicht als fehlend, eine andere Lesart findet den Schluessel'
    Assert-WaechterGleich 1 (Get-PersistenzLeser -Kontext $k -Art Fehlend -Schluessel $fehltFolge).Count 'fehlender Schluessel: einmal als fehlend gemerkt (erste Lesart)'
    Assert-WaechterGleich 0 (Get-PersistenzLeser -Kontext $k -Art Fehlend -Schluessel $fehltNachsichtig).Count 'fehlender Schluessel: keine zweite Meldung fuer die andere Lesart'
    $text = Get-PersistenzVerweisBeschreibung -Kontext $k -Ort $leser.Ort -Name $leser.Name
    $n = 0; $p = $text.IndexOf('(nicht vorhanden)', $o)
    while ($p -ge 0) { $n++; $p = $text.IndexOf('(nicht vorhanden)', $p + 1, $o) }
    Assert-WaechterGleich 1 $n 'Laientext: genau ein "nicht vorhanden" (der fehlende Schluessel), keiner fuer den gefundenen'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'RunOnce startet ueber cmd mit start /min ein verstecktes PowerShell: Hoch ueber das Merkmal start-minimiert; derselbe Befehl ohne start /min Mittel' -Skript {
    $ort = New-WaechterTestRegistrySchluessel -Name 'StartMinimiert\RunOnce'
    $smin = Join-WaechterTestText @('start /', 'min')
    $versteckt = (Join-WaechterTestText @('power', 'shell -w hid', 'den -no', 'p')) + ' -c "Write-Output test"'
    $befehl = 'cmd.exe /c ' + $smin + ' "" ' + $versteckt
    Assert-WaechterEnthaelt (Test-WaechterBefehl -Text $befehl).Indikatoren 'start-minimiert' 'Vorbedingung: Test-WaechterBefehl erkennt start /min'
    $f = Get-TestPersistenzRunFund -Ort $ort -Name 'Setup' -Befehl $befehl
    Assert-WaechterGleich 'Hoch' $f.Schwere 'start /min: Hoch'
    Assert-WaechterGleich 'Autostart-Registry' $f.Kategorie 'start /min: Kategorie Autostart-Registry'
    Assert-WaechterWahr (Test-TestPersistenzHatIndikator $f 'start-minimiert') 'start /min: das Merkmal steht im Fund'
    $g = Get-TestPersistenzRunFund -Ort $ort -Name 'Setup' -Befehl ('cmd.exe /c ' + $versteckt)
    Assert-WaechterGleich 'Mittel' $g.Schwere 'Gegenprobe ohne start /min: Mittel'
    Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $g 'start-minimiert') 'Gegenprobe ohne start /min: kein Merkmal'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Run-Wert startet Herstellerskript im Programme-Ordner nur mit Bypass, NoProfile oder verstecktem Fenster: Schwere aus Test-WaechterBefehl (Niedrig)' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-herstellerskript'
    try {
        $o = [System.StringComparison]::Ordinal
        $t = Get-TestPersistenzTeile
        $nop = Join-WaechterTestText @('-No', 'Profile')
        $ep = Join-WaechterTestText @('-Execution', 'Policy By', 'pass')
        $hid = Join-WaechterTestText @('-Window', 'Style Hid', 'den')
        $run = New-WaechterTestRegistrySchluessel -Name 'Hersteller\Run'
        $pf = ([Environment]::GetFolderPath('ProgramFiles')).TrimEnd('\') + '\WaechterTestHersteller\Tool\update.ps1'
        Assert-WaechterFalsch ([System.IO.File]::Exists($pf)) 'Vorbedingung: das Herstellerskript gibt es nicht'
        $faelle = [ordered]@{
            'NoProfile und Bypass' = @(($t.Ps + ' ' + $nop + ' ' + $ep + ' -File "' + $pf + '"'), 'bypass')
            'verstecktes Fenster und NoProfile' = @(($t.Ps + ' ' + $hid + ' ' + $nop + ' -File "' + $pf + '"'), 'hidden')
        }
        foreach ($fall in $faelle.Keys) {
            $befehl = [string]$faelle[$fall][0]
            Assert-WaechterGleich 'Niedrig' (Get-WaechterSchwereAusPunkten ([int](Test-WaechterBefehl -Text $befehl).Punkte)) ($fall + ': Vorbedingung - Test-WaechterBefehl sagt Niedrig')
            $f = Get-TestPersistenzRunFund -Ort $run -Name 'Hersteller' -Befehl $befehl
            Assert-WaechterGleich 'Niedrig' $f.Schwere ($fall + ': Schwere aus Test-WaechterBefehl')
            Assert-WaechterWahr (Test-TestPersistenzHatIndikator $f 'skript-programmordner') ($fall + ': Indikator skript-programmordner')
            Assert-WaechterWahr (Test-TestPersistenzHatIndikator $f ([string]$faelle[$fall][1])) ($fall + ': das Merkmal bleibt sichtbar')
            Assert-WaechterWahr ($f.Beschreibung.IndexOf('Programme-Ordner', $o) -ge 0) ($fall + ': Grund im Laientext')
            $alt = & {
                function Get-PersistenzHerstellerSkripte { param([Parameter(Mandatory = $true)][psobject]$Info) return [string[]]@() }
                Get-TestPersistenzRunFund -Ort $run -Name 'Hersteller' -Befehl $befehl
            }
            Assert-WaechterGleich 'Mittel' $alt.Schwere ($fall + ': Gegenprobe ohne Regel')
        }
        $alle = $t.Ps + ' ' + $hid + ' ' + $nop + ' ' + $ep + ' -File "' + $pf + '"'
        $fa = Get-TestPersistenzRunFund -Ort $run -Name 'Hersteller' -Befehl $alle
        Assert-WaechterGleich (Get-WaechterSchwereAusPunkten ([int](Test-WaechterBefehl -Text $alle).Punkte)) $fa.Schwere 'alle drei Optionen: Schwere aus Test-WaechterBefehl'
        Assert-WaechterWahr (Test-TestPersistenzHatIndikator $fa 'skript-programmordner') 'alle drei Optionen: Herstellerskript'
        $faAlt = & {
            function Get-PersistenzHerstellerSkripte { param([Parameter(Mandatory = $true)][psobject]$Info) return [string[]]@() }
            Get-TestPersistenzRunFund -Ort $run -Name 'Hersteller' -Befehl $alle
        }
        Assert-WaechterWahr ((Get-WaechterSchwereRang $faAlt.Schwere) -gt (Get-WaechterSchwereRang $fa.Schwere)) ('alle drei Optionen: ohne Regel schwerer (' + $faAlt.Schwere + ')')
        $skript = [System.IO.Path]::Combine($ordner, 'update.ps1')
        [System.IO.File]::WriteAllText($skript, 'Write-Output test')
        $wieBisher = [ordered]@{
            'Skript im Benutzerpfad' = ($t.Ps + ' ' + $nop + ' ' + $ep + ' -File "' + $skript + '"')
            'staerkeres Merkmal (-bxor)' = ($t.Ps + ' ' + $nop + ' ' + $ep + ' -File "' + $pf + '" -Zahl 5 -bxor 3')
            'weitere Programmdatei' = ($t.Ps + ' ' + $nop + ' ' + $ep + ' -File "' + $pf + '" "' + [System.IO.Path]::GetDirectoryName($pf) + '\helfer.exe"')
            'zweites Skript (Inhalt nicht mitbewertet)' = ($t.Ps + ' ' + $nop + ' ' + $ep + ' -File "' + $pf + '" "' + [System.IO.Path]::GetDirectoryName($pf) + '\zwei.ps1"')
        }
        foreach ($fall in $wieBisher.Keys) {
            $f = Get-TestPersistenzRunFund -Ort $run -Name 'Hersteller' -Befehl $wieBisher[$fall]
            Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $f 'skript-programmordner') ($fall + ': kein Herstellerskript')
            Assert-WaechterWahr ((Get-WaechterSchwereRang $f.Schwere) -ge (Get-WaechterSchwereRang 'Mittel')) ($fall + ': mindestens Mittel, ist ' + $f.Schwere)
            $alt = & {
                function Get-PersistenzHerstellerSkripte { param([Parameter(Mandatory = $true)][psobject]$Info) return [string[]]@() }
                Get-TestPersistenzRunFund -Ort $run -Name 'Hersteller' -Befehl $wieBisher[$fall]
            }
            Assert-WaechterGleich $alt.Schwere $f.Schwere ($fall + ': Schwere wie ohne die Regel')
        }
        $tHsProgramme = [System.IO.Path]::Combine($ordner, 'Programme', 'Hersteller')
        [void][System.IO.Directory]::CreateDirectory($tHsProgramme)
        $gut = [System.IO.Path]::Combine($tHsProgramme, 'gut.ps1')
        $liest = [System.IO.Path]::Combine($tHsProgramme, 'liest.ps1')
        $binaer = [System.IO.Path]::Combine($tHsProgramme, 'binaer.ps1')
        [System.IO.File]::WriteAllText($gut, 'Write-Output test')
        [System.IO.File]::WriteAllText($liest, ($t.Lesen + ' -LiteralPath HKCU:\Software\WaechterTest'))
        [System.IO.File]::WriteAllBytes($binaer, [byte[]]@(87, 0, 114, 0, 105, 0))
        Assert-WaechterEnthaelt (Test-WaechterBefehl -Text ([System.IO.File]::ReadAllText($liest))).Indikatoren 'registry-lesen' 'Vorbedingung: der Skriptinhalt hat ein staerkeres Merkmal'
        & {
            $tHsOrigProgramm = ${function:Test-PersistenzProgrammOrdner}
            $tHsOrigBenutzer = ${function:Test-WaechterBenutzerPfad}
            function Test-PersistenzProgrammOrdner { param([AllowNull()][string]$Pfad) if (([string]$Pfad).StartsWith($tHsProgramme + '\', [System.StringComparison]::OrdinalIgnoreCase)) { return $true }; return (& $tHsOrigProgramm $Pfad) }
            function Test-WaechterBenutzerPfad { param([AllowNull()][string]$Pfad) if (([string]$Pfad).StartsWith($tHsProgramme + '\', [System.StringComparison]::OrdinalIgnoreCase)) { return $false }; return (& $tHsOrigBenutzer $Pfad) }
            $fg = Get-TestPersistenzRunFund -Ort $run -Name 'Hersteller' -Befehl ($t.Ps + ' ' + $nop + ' ' + $ep + ' -File "' + $gut + '"')
            Assert-WaechterGleich 'Niedrig' $fg.Schwere 'vorhandenes Herstellerskript mit harmlosem Inhalt: Niedrig'
            Assert-WaechterWahr (Test-TestPersistenzHatIndikator $fg 'skript-programmordner') 'vorhandenes Herstellerskript: Indikator'
            $fl = Get-TestPersistenzRunFund -Ort $run -Name 'Hersteller' -Befehl ($t.Ps + ' ' + $nop + ' ' + $ep + ' -File "' + $liest + '"')
            Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $fl 'skript-programmordner') 'Skriptinhalt mit staerkerem Merkmal: kein Herstellerskript'
            Assert-WaechterWahr (Test-TestPersistenzHatIndikator $fl 'registry-lesen') 'Skriptinhalt mit staerkerem Merkmal: Merkmal sichtbar'
            Assert-WaechterWahr ((Get-WaechterSchwereRang $fl.Schwere) -ge (Get-WaechterSchwereRang 'Mittel')) ('Skriptinhalt mit staerkerem Merkmal: mindestens Mittel, ist ' + $fl.Schwere)
            $fb = Get-TestPersistenzRunFund -Ort $run -Name 'Hersteller' -Befehl ($t.Ps + ' ' + $nop + ' ' + $ep + ' -File "' + $binaer + '"')
            Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $fb 'skript-programmordner') 'vorhandenes Skript mit unbekanntem Inhalt: kein Herstellerskript'
            Assert-WaechterWahr ((Get-WaechterSchwereRang $fb.Schwere) -ge (Get-WaechterSchwereRang 'Mittel')) ('vorhandenes Skript mit unbekanntem Inhalt: mindestens Mittel, ist ' + $fb.Schwere)
        }
    } finally { Remove-WaechterTestOrdner $ordner }
}

function Get-TestPersistenzIfeoFunde {
    param([Parameter(Mandatory = $true)][psobject]$Eintrag)
    $f = Get-TestPersistenzFunde { Find-PersistenzIfeoBewertung -Kontext (New-TestPersistenzKontext) -Eintrag $Eintrag }
    Test-TestPersistenzAlleGueltig $f
    return , $f
}

function Get-TestPersistenzSpeFund {
    param([Parameter(Mandatory = $true)][psobject]$Eintrag, [AllowEmptyCollection()][object[]]$Ifeo = @())
    $k = New-TestPersistenzKontext
    $a = Get-PersistenzIfeoAusloeser -Kontext $k -Eintraege $Ifeo
    $f = Get-TestPersistenzFunde { Find-PersistenzSpeBewertung -Kontext $k -Eintrag $Eintrag -Ausloeser $a }
    if ($f.Count -ne 1) { throw ('SilentProcessExit ' + [string]$Eintrag.Extra.Exe + ': genau ein Fund erwartet, erhalten ' + $f.Count) }
    Test-TestPersistenzAlleGueltig $f
    return $f[0]
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Bewertung je Eintrag (A9 IFEO): Bedienungshilfe Kritisch, Filter aus eine Stufe tiefer, fremde VerifierDlls gemeldet, Microsoft-DLL still' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-a9-ifeo'
    try {
        $ort = 'HKCU:\Software\WaechterTest\rohdaten-a9\Ifeo'
        $sys = ([Environment]::GetFolderPath('System')).TrimEnd('\')
        $notepad = $sys + '\notepad.exe'
        $prog = 'waechtertest-a9.exe'
        $bed = Join-WaechterTestText @('set', 'hc.exe')
        $f = Get-TestPersistenzIfeoFunde (New-PersistenzIfeoEintrag -Exe $bed -Schluessel ($ort + '\' + $bed) -Debugger 'cmd.exe' -DebuggerArt 'String')
        Assert-WaechterGleich 1 $f.Count 'Bedienungshilfe: genau ein Fund'
        $d = Get-TestPersistenzFund $f 'IFEO' 'Debugger'
        Assert-WaechterGleich 'Kritisch' $d.Schwere 'Bedienungshilfe umgeleitet'
        Assert-WaechterEnthaelt $d.Indikatoren 'ifeo-debugger' 'Indikator ifeo-debugger'
        Assert-WaechterEnthaelt $d.Indikatoren 'bedienungshilfe-hintertuer' 'Indikator Bedienungshilfe'
        Assert-WaechterGleich 'RegistryWert' $d.Aktion.Typ 'Aktion RegistryWert'
        Assert-WaechterGleichExakt ($ort + '\' + $bed) ([string]$d.Aktion.Schluessel) 'Aktion: genau dieser Schluessel'
        Assert-WaechterGleich 'Debugger' $d.Aktion.Name 'Aktion: der Wert Debugger'
        $getarnt = (Join-WaechterTestText @('set', 'hc')) + [char]0x200D + '.exe'
        $fg = Get-TestPersistenzIfeoFunde (New-PersistenzIfeoEintrag -Exe $getarnt -Schluessel ($ort + '\' + $getarnt) -Debugger 'cmd.exe' -DebuggerArt 'String')
        Assert-WaechterGleich 'Hoch' $fg[0].Schwere 'getarnter Name: Hoch'
        Assert-WaechterEnthaelt $fg[0].Indikatoren 'unsichtbare-zeichen-name' 'getarnter Name: Indikator'
        Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $fg[0] 'bedienungshilfe-hintertuer') 'getarnter Name: keine Bedienungshilfe'
        $filterPfad = 'C:\WaechterTest\' + $prog
        foreach ($fall in @(@($true, 'Hoch'), @($false, 'Mittel'))) {
            $an = [bool]$fall[0]
            $fe = New-PersistenzIfeoEintrag -Exe $prog -Schluessel ($ort + '\' + $prog + '\Filter1') -Debugger $notepad -DebuggerArt 'String' -Filter `
                -FilterFullPath $filterPfad -FilterAktiv $an -UseFilter ([string][int]$an)
            $ff = Get-TestPersistenzIfeoFunde $fe
            Assert-WaechterGleich 1 $ff.Count ('Filter an=' + $an + ': ein Fund')
            Assert-WaechterGleich ([string]$fall[1]) $ff[0].Schwere ('Filter an=' + $an + ': Schwere')
            Assert-WaechterEnthaelt $ff[0].Indikatoren 'ifeo-filter' ('Filter an=' + $an + ': Indikator ifeo-filter')
            Assert-WaechterGleich (-not $an) (Test-TestPersistenzHatIndikator $ff[0] 'derzeit-inaktiv') ('Filter an=' + $an + ': derzeit-inaktiv nur ausgeschaltet')
            Assert-WaechterGleich (-not $an) ([bool]$ff[0].Daten.Deaktiviert) ('Filter an=' + $an + ': Daten.Deaktiviert')
            Assert-WaechterGleichExakt $filterPfad ([string]$ff[0].Daten.FilterFullPath) ('Filter an=' + $an + ': Daten.FilterFullPath')
        }
        $k32 = $sys + '\kernel32.dll'
        $sig = Get-WaechterSignatur -Pfad $k32
        Assert-WaechterWahr ($null -ne $sig -and $sig.IstMicrosoft) 'Vorbedingung: kernel32.dll ist Microsoft-signiert'
        $dll = [System.IO.Path]::Combine($ordner, 'waechtertest-a9.dll')
        $fv = Get-TestPersistenzIfeoFunde (New-PersistenzIfeoEintrag -Exe $prog -Schluessel ($ort + '\' + $prog) -VerifierDlls ('kernel32.dll ' + $dll))
        Assert-WaechterGleich 1 $fv.Count 'VerifierDlls: ein Fund'
        $v = Get-TestPersistenzFund $fv 'DLL-Injektion' 'VerifierDlls'
        Assert-WaechterGleich 'Hoch' $v.Schwere 'VerifierDlls: Hoch'
        Assert-WaechterEnthaelt $v.Indikatoren 'ifeo-verifierdlls' 'VerifierDlls: Indikator'
        Assert-WaechterGleichExakt $dll ([string]$v.Daten.Ziel) 'VerifierDlls: die fremde DLL ist das Ziel'
        $f0 = Get-TestPersistenzIfeoFunde (New-PersistenzIfeoEintrag -Exe $prog -Schluessel ($ort + '\' + $prog) -GlobalFlag '512' -GlobalFlagArt 'DWord')
        Assert-WaechterGleich 0 $f0.Count 'GlobalFlag allein: kein Fund'
        $fm = Get-TestPersistenzIfeoFunde (New-PersistenzIfeoEintrag -Exe $prog -Schluessel ($ort + '\' + $prog) -VerifierDlls 'kernel32.dll')
        Assert-WaechterGleich 0 $fm.Count 'Microsoft-DLL im Systemordner: kein Fund'
        $pf = ([Environment]::GetFolderPath('ProgramFiles')).TrimEnd('\')
        $ersatz = $null
        foreach ($kand in @([System.IO.Path]::Combine($pf, 'Windows NT', 'Accessories', 'wordpad.exe'), [System.IO.Path]::Combine($pf, 'Windows Mail', 'wab.exe'),
                [System.IO.Path]::Combine($pf, 'Windows Media Player', 'wmplayer.exe'))) { if ([System.IO.File]::Exists($kand)) { $ersatz = $kand; break } }
        Assert-WaechterWahr ($null -ne $ersatz) 'Vorbedingung: ein signiertes Windows-Programm im Programme-Ordner'
        $ft = Get-TestPersistenzIfeoFunde (New-PersistenzIfeoEintrag -Exe 'taskmgr.exe' -Schluessel ($ort + '\taskmgr.exe') -Debugger ('"' + $ersatz + '"') -DebuggerArt 'String')
        Assert-WaechterGleich 1 $ft.Count 'Task-Manager-Ersatz: ein Hinweis'
        Assert-WaechterGleich 'Info' $ft[0].Schwere 'signierter Task-Manager-Ersatz: nur Info'
        $fa = Get-TestPersistenzIfeoFunde (New-PersistenzIfeoEintrag -Exe $prog -Schluessel ($ort + '\' + $prog) -Debugger ('"' + $ersatz + '"') -DebuggerArt 'String')
        Assert-WaechterGleich 'Hoch' $fa[0].Schwere 'derselbe Ersatz vor einem anderen Programm: Hoch'
        $fw = Get-TestPersistenzIfeoFunde (New-PersistenzIfeoEintrag -Exe 'taskmgr.exe' -Schluessel ($ort + '\taskmgr.exe') -Debugger ('"' + $notepad + '"') -DebuggerArt 'String')
        Assert-WaechterGleich 'Hoch' $fw[0].Schwere 'Ersatz aus dem Windows-Ordner: keine Ausnahme'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Bewertung je Eintrag (A9 SilentProcessExit): scharf Hoch, inaktiv Niedrig, Lader Kritisch, ohne Befehl kein Fund' -Skript {
    $ifeoOrt = 'HKCU:\Software\WaechterTest\rohdaten-a9\Ifeo'
    $speOrt = 'HKCU:\Software\WaechterTest\rohdaten-a9\Spe'
    $notepad = ([Environment]::GetFolderPath('System')).TrimEnd('\') + '\notepad.exe'
    $prog = 'waechtertest-a9.exe'
    $spe = New-PersistenzSpeEintrag -Exe $prog -Ort ($speOrt + '\' + $prog) -Befehl $notepad -ReportingMode '1'
    $s = Get-TestPersistenzSpeFund $spe
    Assert-WaechterGleich 'Niedrig' $s.Schwere 'ohne Ausloeser: Niedrig'
    Assert-WaechterGleich 'IFEO' $s.Kategorie 'Kategorie'
    Assert-WaechterGleich 'MonitorProcess' $s.Name 'Name'
    Assert-WaechterEnthaelt $s.Indikatoren 'silentprocessexit' 'Indikator silentprocessexit'
    Assert-WaechterEnthaelt $s.Indikatoren 'derzeit-inaktiv' 'ohne Ausloeser: derzeit-inaktiv'
    Assert-WaechterWahr ([bool]$s.Daten.Deaktiviert) 'ohne Ausloeser: Daten.Deaktiviert'
    Assert-WaechterGleich 'RegistryWert' $s.Aktion.Typ 'Aktion RegistryWert'
    Assert-WaechterGleichExakt ($speOrt + '\' + $prog) ([string]$s.Aktion.Schluessel) 'Aktion: genau dieser Schluessel'
    Assert-WaechterGleich 'MonitorProcess' $s.Aktion.Name 'Aktion: der Wert MonitorProcess'
    $haupt = New-PersistenzIfeoEintrag -Exe $prog -Schluessel ($ifeoOrt + '\' + $prog) -GlobalFlag '512' -GlobalFlagArt 'DWord'
    $s2 = Get-TestPersistenzSpeFund $spe -Ifeo @($haupt)
    Assert-WaechterGleich 'Hoch' $s2.Schwere 'scharf: Hoch'
    Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $s2 'derzeit-inaktiv') 'scharf: nicht inaktiv'
    Assert-WaechterFalsch ([bool]$s2.Daten.Deaktiviert) 'scharf: Daten.Deaktiviert'
    Assert-WaechterGleichExakt '0x200' ([string]$s2.Daten.GlobalFlag) 'scharf: Daten.GlobalFlag'
    $s3 = Get-TestPersistenzSpeFund $spe -Ifeo @((New-PersistenzIfeoEintrag -Exe $prog -Schluessel ($ifeoOrt + '\' + $prog) -GlobalFlag '2' -GlobalFlagArt 'DWord'))
    Assert-WaechterGleich 'Niedrig' $s3.Schwere 'GlobalFlag ohne 0x200: Niedrig'
    Assert-WaechterEnthaelt $s3.Indikatoren 'derzeit-inaktiv' 'GlobalFlag ohne 0x200: derzeit-inaktiv'
    Assert-WaechterGleichExakt '0x2' ([string]$s3.Daten.GlobalFlag) 'GlobalFlag ohne 0x200: Daten.GlobalFlag'
    $s4 = Get-TestPersistenzSpeFund $spe -Ifeo @((New-PersistenzIfeoEintrag -Exe $prog -Schluessel ($ifeoOrt + '\' + $prog) -GlobalFlag '0x200;' -GlobalFlagArt 'String'))
    Assert-WaechterGleich 'Hoch' $s4.Schwere 'GlobalFlag-Text: scharf (fail-closed)'
    Assert-WaechterEnthaelt $s4.Indikatoren 'globalflag-unklar' 'GlobalFlag-Text: globalflag-unklar'
    Assert-WaechterGleichExakt '0x200;' ([string]$s4.Daten.GlobalFlag) 'GlobalFlag-Text: Rohtext in den Daten'
    $filterPfad = 'C:\WaechterTest\' + $prog
    $filterAus = New-PersistenzIfeoEintrag -Exe $prog -Schluessel ($ifeoOrt + '\' + $prog + '\Filter1') -GlobalFlag '512' -GlobalFlagArt 'DWord' -Filter -FilterFullPath $filterPfad -FilterAktiv $false -UseFilter '0'
    $filterAn = New-PersistenzIfeoEintrag -Exe $prog -Schluessel ($ifeoOrt + '\' + $prog + '\Filter1') -GlobalFlag '512' -GlobalFlagArt 'DWord' -Filter -FilterFullPath $filterPfad -FilterAktiv $true -UseFilter '1'
    $s5 = Get-TestPersistenzSpeFund $spe -Ifeo @($filterAus)
    Assert-WaechterGleich 'Niedrig' $s5.Schwere 'ausgeschalteter Filter: kein Ausloeser'
    Assert-WaechterEnthaelt $s5.Indikatoren 'derzeit-inaktiv' 'ausgeschalteter Filter: derzeit-inaktiv'
    $s6 = Get-TestPersistenzSpeFund $spe -Ifeo @($filterAn)
    Assert-WaechterGleich 'Hoch' $s6.Schwere 'eingeschalteter Filter: scharf'
    Assert-WaechterEnthaelt $s6.Indikatoren 'ifeo-filter' 'eingeschalteter Filter: ifeo-filter'
    Assert-WaechterGleichExakt $filterPfad ([string]$s6.Daten.FilterFullPath) 'eingeschalteter Filter: Pfad in den Daten'
    $s7 = Get-TestPersistenzSpeFund $spe -Ifeo @($filterAn, $haupt)
    Assert-WaechterGleich 'Hoch' $s7.Schwere 'Hauptschluessel und Filter: scharf'
    Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $s7 'ifeo-filter') 'der Hauptschluessel geht vor dem Filter (gilt fuer jeden Pfad)'
    $gross = $prog.ToUpperInvariant()
    $s8 = Get-TestPersistenzSpeFund $spe -Ifeo @((New-PersistenzIfeoEintrag -Exe $gross -Schluessel ($ifeoOrt + '\' + $gross) -GlobalFlag '512' -GlobalFlagArt 'DWord'))
    Assert-WaechterGleich 'Hoch' $s8.Schwere 'Gross-/Kleinschreibung: derselbe Programmname'
    $getarnt = 'waechtertest-a9' + [char]0x200D + '.exe'
    $s9 = Get-TestPersistenzSpeFund $spe -Ifeo @((New-PersistenzIfeoEintrag -Exe $getarnt -Schluessel ($ifeoOrt + '\' + $getarnt) -GlobalFlag '512' -GlobalFlagArt 'DWord'))
    Assert-WaechterGleich 'Niedrig' $s9.Schwere 'unsichtbares Zeichen: anderer Programmname, kein Ausloeser'
    $lader = Get-TestPersistenzLader -Schluessel ($speOrt + '\Environment') -Name 'UserCache'
    $sv = Get-TestPersistenzSpeFund (New-PersistenzSpeEintrag -Exe 'userinit.exe' -Ort ($speOrt + '\userinit.exe') -Befehl $lader -ReportingMode '1')
    Assert-WaechterGleich 'Kritisch' $sv.Schwere 'Lader, inaktiv: Kritisch'
    Assert-WaechterEnthaelt $sv.Indikatoren 'derzeit-inaktiv' 'Lader: derzeit-inaktiv'
    foreach ($leer in @('', '   ')) {
        $fl = Get-TestPersistenzFunde { Find-PersistenzSpeBewertung -Kontext (New-TestPersistenzKontext) -Eintrag (New-PersistenzSpeEintrag -Exe $prog -Ort ($speOrt + '\' + $prog) -Befehl $leer) -Ausloeser $null }
        Assert-WaechterGleich 0 $fl.Count ('leerer Befehl [' + $leer + ']: kein Fund')
    }
    $k = New-TestPersistenzKontext
    Assert-WaechterGleich 0 (Get-PersistenzIfeoAusloeser -Kontext $k -Eintraege @()).Count 'keine Rohdaten: kein Ausloeser'
    $ohne = New-PersistenzIfeoEintrag -Exe $prog -Schluessel ($ifeoOrt + '\' + $prog) -Debugger $notepad -DebuggerArt 'String'
    Assert-WaechterGleich 0 (Get-PersistenzIfeoAusloeser -Kontext $k -Eintraege @($ohne)).Count 'ohne GlobalFlag: kein Ausloeser'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Sammler (A9 IFEO und SilentProcessExit): reicht jeden Eintrag unveraendert an die Bewertung, ein Fehler kostet nur diesen Eintrag' -Skript {
    $ort = 'HKCU:\Software\WaechterTest\rohdaten-a9'
    $notepad = ([Environment]::GetFolderPath('System')).TrimEnd('\') + '\notepad.exe'
    $tA9Ifeo = [System.Collections.Generic.List[object]]::new()
    $tA9Ifeo.Add((New-PersistenzIfeoEintrag -Exe 'waechtertest-a9-kaputt.exe' -Schluessel ($ort + '\Ifeo\waechtertest-a9-kaputt.exe') -Debugger $notepad -DebuggerArt 'String'))
    $tA9Ifeo.Add((New-PersistenzIfeoEintrag -Exe 'waechtertest-a9.exe' -Schluessel ($ort + '\Ifeo\waechtertest-a9.exe') -Debugger $notepad -DebuggerArt 'String' -GlobalFlag '512' -GlobalFlagArt 'DWord'))
    $tA9Spe = [System.Collections.Generic.List[object]]::new()
    $tA9Spe.Add((New-PersistenzSpeEintrag -Exe 'waechtertest-a9.exe' -Ort ($ort + '\Spe\waechtertest-a9.exe') -Befehl $notepad))
    $tA9Gesehen = [System.Collections.Generic.List[object]]::new()
    $tA9Orig = ${function:Find-PersistenzIfeoBewertung}
    $k = New-TestPersistenzKontext
    $f = & {
        function Get-PersistenzIfeoEintraege { param([psobject]$Kontext, [string[]]$Schluessel) return , $tA9Ifeo }
        function Get-PersistenzSpeEintraege { param([string[]]$Schluessel, [psobject]$Kontext) return , $tA9Spe }
        function Find-PersistenzIfeoBewertung {
            param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
            $tA9Gesehen.Add($Eintrag)
            if ([string]::Equals([string]$Eintrag.Exe, 'waechtertest-a9-kaputt.exe', [System.StringComparison]::Ordinal)) { throw 'Testfehler mit Absicht' }
            & $tA9Orig @PSBoundParameters
        }
        Get-TestPersistenzFunde { Find-PersistenzIfeo -Kontext $k }
    }
    Assert-WaechterGleich 2 $tA9Gesehen.Count 'jeder IFEO-Eintrag genau einmal bewertet'
    for ($i = 0; $i -lt 2; $i++) { Assert-WaechterWahr ([object]::ReferenceEquals($tA9Gesehen[$i], $tA9Ifeo[$i])) ('Eintrag ' + $i + ': unveraendert weitergereicht') }
    Assert-WaechterGleich 2 $f.Count 'Debugger des heilen Eintrags und SilentProcessExit'
    $d = Get-TestPersistenzFund $f 'IFEO' 'Debugger'
    Assert-WaechterGleichExakt ($ort + '\Ifeo\waechtertest-a9.exe') ([string]$d.Ort) 'Debugger-Fund vom heilen Eintrag'
    $s = Get-TestPersistenzFund $f 'IFEO' 'MonitorProcess'
    Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $s 'derzeit-inaktiv') 'Ausloeser aus denselben Rohdaten: scharf'
    Assert-WaechterGleichExakt '0x200' ([string]$s.Daten.GlobalFlag) 'GlobalFlag aus den Rohdaten'
    $tab = Get-WaechterElementFehlerTabelle -Kontext $k
    $eintrag = $null
    foreach ($x in $tab.Keys) { if ($x.EndsWith('|Persistenz A9 IFEO', [System.StringComparison]::Ordinal)) { $eintrag = $tab[$x] } }
    Assert-WaechterWahr ($null -ne $eintrag) ('Elementfehler gezaehlt (Schluessel: ' + (@($tab.Keys) -join ', ') + ')')
    Assert-WaechterGleich 1 ([int]$eintrag.Anzahl) 'genau ein Fehler'
    Assert-WaechterWahr (([string]$eintrag.Erster).IndexOf('waechtertest-a9-kaputt.exe', [System.StringComparison]::Ordinal) -ge 0) ('Element genannt: ' + $eintrag.Erster)
    Test-TestPersistenzAlleGueltig $f
}

function Get-TestPersistenzBewertungFunde {
    param([Parameter(Mandatory = $true)][string]$Bewertung, [Parameter(Mandatory = $true)][psobject]$Eintrag, [hashtable]$Zusatz = @{},
          [psobject]$Kontext)
    $k = $Kontext; if ($null -eq $k) { $k = New-TestPersistenzKontext }
    $f = Get-TestPersistenzFunde { & $Bewertung -Kontext $k -Eintrag $Eintrag @Zusatz }
    Test-TestPersistenzAlleGueltig $f
    return , $f
}

function Invoke-TestPersistenzSammler {
    param([Parameter(Mandatory = $true)][string]$Bewertung, [Parameter(Mandatory = $true)][scriptblock]$Sammler,
          [Parameter(Mandatory = $true)][scriptblock]$Werfen)
    $tSaGesehen = [System.Collections.Generic.List[object]]::new()
    $tSaOrig = (Get-Item -LiteralPath ('function:' + $Bewertung)).ScriptBlock
    $tSaWerfen = $Werfen
    $tSaKontext = New-TestPersistenzKontext
    $tSaStub = {
        param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag)
        $tSaGesehen.Add($Eintrag)
        if (& $tSaWerfen $Eintrag) { throw 'Testfehler mit Absicht' }
        & $tSaOrig @PSBoundParameters
    }
    $f = & {
        Set-Item -LiteralPath ('function:local:' + $Bewertung) -Value $tSaStub
        Get-TestPersistenzFunde { & $Sammler $tSaKontext }
    }
    Test-TestPersistenzAlleGueltig $f
    return [pscustomobject]@{ Funde = $f; Gesehen = $tSaGesehen; Kontext = $tSaKontext }
}

function Get-TestPersistenzElementFehler {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Pruefung)
    $tab = Get-WaechterElementFehlerTabelle -Kontext $Kontext
    foreach ($x in $tab.Keys) { if ($x.EndsWith('|' + $Pruefung, [System.StringComparison]::Ordinal)) { return $tab[$x] } }
    return $null
}

function Test-TestPersistenzEinFehler {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Pruefung, [Parameter(Mandatory = $true)][string]$Teil)
    $e = Get-TestPersistenzElementFehler -Kontext $Kontext -Pruefung $Pruefung
    Assert-WaechterWahr ($null -ne $e) ('Elementfehler gezaehlt: ' + $Pruefung)
    Assert-WaechterGleich 1 ([int]$e.Anzahl) ('genau ein Fehler: ' + $Pruefung)
    Assert-WaechterWahr (([string]$e.Erster).IndexOf($Teil, [System.StringComparison]::Ordinal) -ge 0) ('Element genannt: ' + $e.Erster)
}

function Format-TestPersistenzWert {
    param([AllowNull()][object]$Wert)
    if ($null -eq $Wert) { return '<null>' }
    if ($Wert -is [string]) { return ('s:' + $Wert) }
    if ($Wert -is [System.Collections.IDictionary]) {
        $schluessel = [System.Collections.Generic.List[string]]::new()
        foreach ($k in $Wert.Keys) { $schluessel.Add([string]$k) }
        $schluessel.Sort([System.StringComparer]::Ordinal)
        $teile = [System.Collections.Generic.List[string]]::new()
        foreach ($k in $schluessel) { $teile.Add($k + '=' + (Format-TestPersistenzWert $Wert[$k])) }
        return ('d:{' + ($teile -join ';') + '}')
    }
    if ($Wert -is [System.Management.Automation.PSCustomObject]) {
        $teile = [System.Collections.Generic.List[string]]::new()
        foreach ($p in $Wert.PSObject.Properties) { $teile.Add($p.Name + '=' + (Format-TestPersistenzWert $p.Value)) }
        return ('o:{' + ($teile -join ';') + '}')
    }
    if ($Wert -is [System.Collections.IEnumerable]) {
        $teile = [System.Collections.Generic.List[string]]::new()
        foreach ($x in $Wert) { $teile.Add((Format-TestPersistenzWert $x)) }
        return ('a:[' + ($teile -join ',') + ']')
    }
    return ($Wert.GetType().Name + ':' + [string]$Wert)
}

function Test-TestPersistenzGleicheForm {
    param([Parameter(Mandatory = $true)][psobject]$Ist, [Parameter(Mandatory = $true)][psobject]$Soll, [Parameter(Mandatory = $true)][string]$Was)
    $ni = [System.Collections.Generic.List[string]]::new(); foreach ($p in $Ist.PSObject.Properties) { $ni.Add($p.Name) }
    $ns = [System.Collections.Generic.List[string]]::new(); foreach ($p in $Soll.PSObject.Properties) { $ns.Add($p.Name) }
    Assert-WaechterGleichExakt ($ns -join ',') ($ni -join ',') ($Was + ': Eigenschaften')
    foreach ($n in $ns) {
        Assert-WaechterGleichExakt (Format-TestPersistenzWert $Soll.$n) (Format-TestPersistenzWert $Ist.$n) ($Was + ': ' + $n)
    }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Bewertung je Eintrag (A1 Winlogon): Zusatz im Profil mindestens Hoch, Lader Kritisch, Abweichung mit Sollwert-Aktion, Windows-Standard still' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-a1'
    try {
        $ort = 'HKCU:\Software\WaechterTest\rohdaten-a1'
        $win = ([Environment]::GetFolderPath('Windows')).TrimEnd('\')
        $fremd = [System.IO.Path]::Combine($ordner, 'waechtertest-a1.exe')
        $dll = [System.IO.Path]::Combine($ordner, 'waechtertest-a1.dll')
        $bw = 'Find-PersistenzWinlogonBewertung'
        $f = Get-TestPersistenzBewertungFunde $bw (New-PersistenzWinlogonEintrag -Art 'Benutzer' -Ort ($ort + '\Winlogon') -Name 'Userinit' -Befehl ($win + '\System32\notepad.exe'))
        Assert-WaechterGleich 1 $f.Count 'Benutzer: ein Fund'
        $u = Get-TestPersistenzFund $f 'Winlogon' 'Userinit'
        Assert-WaechterGleich 'Hoch' $u.Schwere 'Benutzer: Hoch'
        Assert-WaechterEnthaelt $u.Indikatoren 'winlogon-benutzer' 'Benutzer: Indikator'
        Assert-WaechterGleich 'RegistryWert' $u.Aktion.Typ 'Benutzer: Aktion RegistryWert'
        Assert-WaechterGleichExakt ($ort + '\Winlogon') ([string]$u.Aktion.Schluessel) 'Benutzer: genau dieser Schluessel'
        Assert-WaechterGleichExakt 'Userinit' ([string]$u.Aktion.Name) 'Benutzer: genau dieser Wert'
        Assert-WaechterGleichExakt 'Winlogon (Benutzer)' ([string]$u.Daten.Quelle) 'Benutzer: Quelle aus dem Konstruktor'
        $lader = 'explorer.exe, ' + (Get-TestPersistenzLader -Schluessel ($ort + '\Environment') -Name 'UserCache')
        $fl = Get-TestPersistenzBewertungFunde $bw (New-PersistenzWinlogonEintrag -Art 'Benutzer' -Ort ($ort + '\Winlogon') -Name 'Shell' -Befehl $lader)
        Assert-WaechterGleich 1 $fl.Count 'Lader: ein Fund'
        Assert-WaechterGleich 'Kritisch' $fl[0].Schwere 'Lader: Kritisch'
        Assert-WaechterEnthaelt $fl[0].Indikatoren 'kombi-conhost-shell' 'Lader: unsichtbare Konsole'
        $fs = Get-TestPersistenzBewertungFunde $bw (New-PersistenzWinlogonEintrag -Art 'System' -Ort ($ort + '\System') -Name 'Shell' -Befehl ('explorer.exe, ' + $fremd))
        Assert-WaechterGleich 1 $fs.Count 'Sollwert-Abweichung: ein Fund'
        Assert-WaechterGleich 'Hoch' $fs[0].Schwere 'Sollwert-Abweichung: Hoch'
        Assert-WaechterEnthaelt $fs[0].Indikatoren 'winlogon-abweichung' 'Sollwert-Abweichung: Indikator'
        Assert-WaechterGleich 'RegistryWert' $fs[0].Aktion.Typ 'Sollwert-Abweichung: Aktion RegistryWert'
        Assert-WaechterGleichExakt 'explorer.exe' ([string]$fs[0].Aktion.Sollwert) 'Sollwert-Abweichung: die Aktion setzt den Windows-Standard'
        Assert-WaechterGleichExakt 'Winlogon' ([string]$fs[0].Daten.Quelle) 'Sollwert-Abweichung: Quelle'
        $fu = Get-TestPersistenzBewertungFunde $bw (New-PersistenzWinlogonEintrag -Art 'System' -Ort ($ort + '\System') -Name 'Shell' -Befehl ('explorer' + [char]0xFEFF + '.exe'))
        Assert-WaechterGleich 1 $fu.Count 'unsichtbares Zeichen: ein Fund'
        Assert-WaechterEnthaelt $fu[0].Indikatoren 'unsichtbare-zeichen-pfad' 'unsichtbares Zeichen: Indikator'
        Assert-WaechterEnthaelt $fu[0].Indikatoren 'winlogon-abweichung' 'unsichtbares Zeichen: Abweichung'
        $fx = Get-TestPersistenzBewertungFunde $bw (New-PersistenzWinlogonEintrag -Art 'System' -Ort ($ort + '\System') -Name 'Userinit' -Befehl '%SystemRoot%\system32\userinit.exe,' -WertArt 'String')
        Assert-WaechterGleich 1 $fx.Count 'REG_SZ mit Variable: ein Fund'
        Assert-WaechterGleich 'Niedrig' $fx[0].Schwere 'REG_SZ mit Variable: nur Schreibweise, Niedrig'
        $ft = Get-TestPersistenzBewertungFunde $bw (New-PersistenzWinlogonEintrag -Art 'System' -Ort ($ort + '\System') -Name 'Taskman' -Befehl $fremd)
        Assert-WaechterGleich 1 $ft.Count 'ohne Sollwert: ein Fund'
        Assert-WaechterGleich 'Mittel' $ft[0].Schwere 'ohne Sollwert: Mittel'
        Assert-WaechterEnthaelt $ft[0].Indikatoren 'winlogon-unbekannt' 'ohne Sollwert: Indikator'
        Assert-WaechterWahr ([string]::IsNullOrEmpty([string]$ft[0].Aktion.Sollwert)) 'ohne Sollwert: die Aktion setzt keinen Sollwert'
        $nOrt = $ort + '\System\Notify\waechtertest'
        $fn = Get-TestPersistenzBewertungFunde $bw (New-PersistenzWinlogonEintrag -Art 'Notify' -Ort $nOrt -Name 'DllName' -Befehl $dll)
        Assert-WaechterGleich 1 $fn.Count 'fremde Notify-DLL: ein Fund'
        Assert-WaechterGleich 'Mittel' $fn[0].Schwere 'fremde Notify-DLL: Mittel'
        Assert-WaechterEnthaelt $fn[0].Indikatoren 'winlogon-notify' 'Notify: Indikator'
        Assert-WaechterGleich 'RegistrySchluessel' $fn[0].Aktion.Typ 'Notify: Aktion RegistrySchluessel'
        Assert-WaechterGleichExakt $nOrt ([string]$fn[0].Aktion.Schluessel) 'Notify: genau dieser Schluessel'
        Assert-WaechterGleichExakt 'Winlogon-Notify' ([string]$fn[0].Daten.Quelle) 'Notify: Quelle'
        $fm = Get-TestPersistenzBewertungFunde $bw (New-PersistenzWinlogonEintrag -Art 'Notify' -Ort $nOrt -Name 'DllName' -Befehl ($dll + '.'))
        Assert-WaechterGleich 1 $fm.Count 'mehrdeutiger DLL-Name: ein Fund'
        Assert-WaechterWahr (Test-TestPersistenzMindestensHoch $fm[0]) ('mehrdeutiger DLL-Name: mind. Hoch, ist ' + $fm[0].Schwere)
        Assert-WaechterEnthaelt $fm[0].Indikatoren 'mehrdeutiger-name' 'mehrdeutiger DLL-Name: Indikator'
        $fb = Get-TestPersistenzBewertungFunde $bw (New-PersistenzWinlogonEintrag -Art 'SafeBoot' -Ort ($ort + '\SafeBoot') -Name 'AlternateShell' -Befehl $fremd)
        Assert-WaechterGleich 1 $fb.Count 'SafeBoot: ein Fund'
        Assert-WaechterGleich 'Hoch' $fb[0].Schwere 'SafeBoot: Hoch'
        Assert-WaechterGleichExakt 'cmd.exe' ([string]$fb[0].Aktion.Sollwert) 'SafeBoot: Sollwert cmd.exe'
        Assert-WaechterGleichExakt 'Abgesicherter Modus' ([string]$fb[0].Daten.Quelle) 'SafeBoot: Quelle'
        $still = @(
            (New-PersistenzWinlogonEintrag -Art 'System' -Ort ($ort + '\System') -Name 'Shell' -Befehl 'explorer.exe'),
            (New-PersistenzWinlogonEintrag -Art 'System' -Ort ($ort + '\System') -Name 'Userinit' -Befehl ($win + '\system32\userinit.exe,')),
            (New-PersistenzWinlogonEintrag -Art 'System' -Ort ($ort + '\System') -Name 'Userinit' -Befehl ($win.ToUpperInvariant() + '\SYSTEM32\USERINIT.EXE , ')),
            (New-PersistenzWinlogonEintrag -Art 'System' -Ort ($ort + '\System') -Name 'Userinit' -Befehl '%SystemRoot%\system32\userinit.exe,' -WertArt 'ExpandString'),
            (New-PersistenzWinlogonEintrag -Art 'System' -Ort ($ort + '\System') -Name 'VMApplet' -Befehl 'SystemPropertiesPerformance.exe /pagefile'),
            (New-PersistenzWinlogonEintrag -Art 'System' -Ort ($ort + '\System') -Name 'ShellInfrastructure' -Befehl 'sihost.exe'),
            (New-PersistenzWinlogonEintrag -Art 'SafeBoot' -Ort ($ort + '\SafeBoot') -Name 'AlternateShell' -Befehl 'cmd.exe'),
            (New-PersistenzWinlogonEintrag -Art 'Notify' -Ort $nOrt -Name 'DllName' -Befehl 'kernel32.dll'))
        foreach ($e in $still) {
            $f0 = Get-TestPersistenzBewertungFunde $bw $e
            Assert-WaechterGleich 0 $f0.Count ('Windows-Standard still: ' + $e.Art + ' ' + $e.Name + ' = ' + $e.Befehl)
        }
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Sammler (A1 Winlogon): liest nur, reicht jeden Eintrag genau einmal an die Bewertung, ein Fehler kostet nur diesen Eintrag' -Skript {
    $wl = New-WaechterTestRegistrySchluessel -Name 'RohdatenA1\Winlogon'
    $sb = New-WaechterTestRegistrySchluessel -Name 'RohdatenA1\SafeBoot'
    $no = New-WaechterTestRegistrySchluessel -Name 'RohdatenA1\Winlogon\Notify\waechtertest'
    Set-WaechterTestRegistryWert -Schluessel $wl -Name 'Shell' -Wert 'explorer.exe'
    Set-WaechterTestRegistryWert -Schluessel $wl -Name 'Userinit' -Wert '%SystemRoot%\system32\userinit.exe,' -Art ExpandString
    Set-WaechterTestRegistryWert -Schluessel $no -Name 'DllName' -Wert 'kernel32.dll'
    Set-WaechterTestRegistryWert -Schluessel $sb -Name 'AlternateShell' -Wert 'cmd.exe'
    $erg = Invoke-TestPersistenzSammler -Bewertung 'Find-PersistenzWinlogonBewertung' `
        -Sammler { param($k) Find-PersistenzWinlogon -Kontext $k -BenutzerSchluessel @($wl) -SystemSchluessel @($wl) -SafeBootSchluessel $sb } `
        -Werfen { param($e) [string]::Equals([string]$e.Art, 'Benutzer', [System.StringComparison]::Ordinal) -and [string]::Equals([string]$e.Name, 'Shell', [System.StringComparison]::Ordinal) }
    $soll = @(
        (New-PersistenzWinlogonEintrag -Art 'Benutzer' -Ort $wl -Name 'Shell' -Befehl 'explorer.exe' -WertArt 'String'),
        (New-PersistenzWinlogonEintrag -Art 'Benutzer' -Ort $wl -Name 'Userinit' -Befehl '%SystemRoot%\system32\userinit.exe,' -WertArt 'ExpandString'),
        (New-PersistenzWinlogonEintrag -Art 'System' -Ort $wl -Name 'Shell' -Befehl 'explorer.exe' -WertArt 'String'),
        (New-PersistenzWinlogonEintrag -Art 'System' -Ort $wl -Name 'Userinit' -Befehl '%SystemRoot%\system32\userinit.exe,' -WertArt 'ExpandString'),
        (New-PersistenzWinlogonEintrag -Art 'Notify' -Ort $no -Name 'DllName' -Befehl 'kernel32.dll' -WertArt 'String'),
        (New-PersistenzWinlogonEintrag -Art 'SafeBoot' -Ort $sb -Name 'AlternateShell' -Befehl 'cmd.exe' -WertArt 'String'))
    Assert-WaechterGleich $soll.Count $erg.Gesehen.Count 'jeder Eintrag genau einmal bewertet'
    for ($i = 0; $i -lt $soll.Count; $i++) { Test-TestPersistenzGleicheForm $erg.Gesehen[$i] $soll[$i] ('Eintrag ' + $i + ' (' + $soll[$i].Art + ' ' + $soll[$i].Name + ')') }
    Test-TestPersistenzEinFehler -Kontext $erg.Kontext -Pruefung 'Persistenz A1 Winlogon' -Teil ($wl + '\Shell')
    Assert-WaechterGleich 1 $erg.Funde.Count 'nur Userinit im Benutzerprofil'
    Assert-WaechterGleichExakt 'Userinit' ([string]$erg.Funde[0].Name) 'Fund: Userinit'
    Assert-WaechterGleichExakt 'Winlogon (Benutzer)' ([string]$erg.Funde[0].Daten.Quelle) 'Fund: aus dem Benutzerprofil'
    $quellen = @{ 'Benutzer' = 'Winlogon (Benutzer)'; 'System' = 'Winlogon'; 'Notify' = 'Winlogon-Notify'; 'SafeBoot' = 'Abgesicherter Modus' }
    foreach ($a in @('Benutzer', 'System', 'Notify', 'SafeBoot')) {
        Assert-WaechterGleichExakt $quellen[$a] ([string](New-PersistenzWinlogonEintrag -Art $a -Ort $wl -Name 'Shell' -Befehl 'x').Quelle) ('Quelle zu ' + $a)
    }
    Assert-WaechterFehler { [void](New-PersistenzWinlogonEintrag -Art 'benutzer' -Ort $wl -Name 'Shell' -Befehl 'x') } 'Art nur exakt (benutzer)'
    Assert-WaechterFehler { [void](New-PersistenzWinlogonEintrag -Art 'Run' -Ort $wl -Name 'Shell' -Befehl 'x') } 'unbekannte Art'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Rohdaten: New-PersistenzRegWertEintrag hat die Form von Get-PersistenzRegWerte und Get-PersistenzRegWert, fuer jede Wertart' -Skript {
    $s = New-WaechterTestRegistrySchluessel -Name 'RohdatenRegWert'
    $faelle = @(
        @('', 'Standard', 'String'), @('Text', 'Write-Output test', 'String'), @('Pfad', '%APPDATA%\waechtertest\x.exe', 'ExpandString'),
        @('Liste', [string[]]@('eins', 'zwei'), 'MultiString'), @('Bytes', [byte[]]@(1, 2, 171), 'Binary'), @('Zahl', 42, 'DWord'),
        @('Gross', [long]5000000000, 'QWord'))
    foreach ($fa in $faelle) { Set-WaechterTestRegistryWert -Schluessel $s -Name $fa[0] -Wert $fa[1] -Art $fa[2] }
    $gelesen = Get-PersistenzRegWerte -Pfad $s
    Assert-WaechterGleich $faelle.Count $gelesen.Count 'alle Werte gelesen'
    $ist = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::Ordinal)
    foreach ($w in $gelesen) { $ist[$w.Name] = $w }
    foreach ($fa in $faelle) {
        $soll = New-PersistenzRegWertEintrag -Schluessel $s -Name $fa[0] -Wert $fa[1] -Art $fa[2]
        Test-TestPersistenzGleicheForm $ist[$fa[0]] $soll ('Get-PersistenzRegWerte ' + $fa[2])
        Test-TestPersistenzGleicheForm (Get-PersistenzRegWert -Pfad $s -Name $fa[0]) $soll ('Get-PersistenzRegWert ' + $fa[2])
    }
    Assert-WaechterGleichExakt ('eins' + "`n" + 'zwei') ([string]$ist['Liste'].Wert) 'MultiString zeilenweise'
    Assert-WaechterGleichExakt '0102ab' ([string]$ist['Bytes'].Wert) 'Binaer als Hex klein'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Bewertung je Eintrag (A3 CLSID-Nutzlast): Loader-CLSID und grosse Datenmenge Kritisch, Block ohne Programmverweis Hoch, mit Verweis Mittel' -Skript {
    $ort = 'HKCU:\Software\WaechterTest\rohdaten-a3\CLSID'
    $bw = 'Find-PersistenzClsidBewertung'
    $vg = '{A1B2C3D4-E5F6-7890-1234-567890ABCDEF}'
    $zg = '{3F2504E0-4F89-11D3-9A0C-0305E82C3301}'
    $vs = $ort + '\' + $vg
    $zs = $ort + '\' + $zg
    $werte = [System.Collections.Generic.List[object]]::new()
    foreach ($i in 0..2) { $werte.Add((New-PersistenzRegWertEintrag -Schluessel $vs -Name ('CacheBlock_' + $i) -Wert (Get-TestPersistenzHexBlock))) }
    $f = Get-TestPersistenzBewertungFunde $bw (New-PersistenzClsidEintrag -Schluessel $vs -Werte $werte)
    Assert-WaechterGleich 1 $f.Count 'Loader-CLSID: ein Fund'
    Assert-WaechterGleich 'Kritisch' $f[0].Schwere 'Loader-CLSID: Kritisch'
    Assert-WaechterEnthaelt $f[0].Indikatoren 'loader-clsid' 'Loader-CLSID: Indikator'
    Assert-WaechterEnthaelt $f[0].Indikatoren 'clsid-nutzlast' 'Loader-CLSID: clsid-nutzlast'
    Assert-WaechterGleich 'RegistrySchluessel' $f[0].Aktion.Typ 'Loader-CLSID: Aktion RegistrySchluessel'
    Assert-WaechterGleichExakt $vs ([string]$f[0].Aktion.Schluessel) 'Loader-CLSID: genau dieser Schluessel'
    Assert-WaechterGleichExakt $vg ([string]$f[0].Daten.Clsid) 'CLSID aus dem Schluessel abgeleitet'
    Assert-WaechterGleich 3 ([int]$f[0].Daten.AnzahlWerte) 'Loader-CLSID: drei Werte'
    $gross = [System.Collections.Generic.List[object]]::new()
    foreach ($i in 0..4) { $gross.Add((New-PersistenzRegWertEintrag -Schluessel $zs -Name ('Data' + $i) -Wert (Get-TestPersistenzHexBlock 400))) }
    $fg = Get-TestPersistenzBewertungFunde $bw (New-PersistenzClsidEintrag -Schluessel $zs -Werte $gross)
    Assert-WaechterGleich 'Kritisch' $fg[0].Schwere 'grosse Datenmenge: Kritisch'
    $block = New-PersistenzRegWertEintrag -Schluessel $zs -Name 'Block1' -Wert (Get-TestPersistenzHexBlock 60)
    $fo = Get-TestPersistenzBewertungFunde $bw (New-PersistenzClsidEintrag -Schluessel $zs -Werte @($block))
    Assert-WaechterGleich 'Hoch' $fo[0].Schwere 'ohne Programmverweis: Hoch'
    $fm = Get-TestPersistenzBewertungFunde $bw (New-PersistenzClsidEintrag -Schluessel $zs -Werte @($block) -HatServer $true)
    Assert-WaechterGleich 'Mittel' $fm[0].Schwere 'mit Programmverweis: Mittel'
    $ag = '{12345678-9ABC-DEF0-1234-56789ABCDEF0}'
    $fa = Get-TestPersistenzBewertungFunde $bw (New-PersistenzClsidEintrag -Schluessel ($ort + '\' + $ag) -Werte @((New-PersistenzRegWertEintrag -Schluessel ($ort + '\' + $ag) -Name 'Block1' -Wert (Get-TestPersistenzHexBlock 60))))
    Assert-WaechterEnthaelt $fa[0].Indikatoren 'gefaelschte-clsid' 'ausgedachte GUID: Indikator'
    $k = New-TestPersistenzKontext
    [void](Get-PersistenzWertVerfolgen -Kontext $k -Leser (Get-PersistenzEintrag -Quelle 'Run-Eintrag' -Ort ($ort + '\Run') -Name 'Test' -Befehl 'Write-Output test') -RegWert $block)
    $fk = Get-TestPersistenzBewertungFunde $bw (New-PersistenzClsidEintrag -Schluessel $zs -Werte @($block)) -Kontext $k
    Assert-WaechterGleich 'Kritisch' $fk[0].Schwere 'gelesen: Kritisch'
    Assert-WaechterEnthaelt $fk[0].Indikatoren 'von-autostart-gelesen' 'gelesen: Indikator'
    $sys = ([Environment]::GetFolderPath('System')).TrimEnd('\')
    $normal = @((New-PersistenzRegWertEintrag -Schluessel $zs -Name '' -Wert 'Testobjekt'),
        (New-PersistenzRegWertEintrag -Schluessel ($zs + '\InprocServer32') -Name '' -Wert ($sys + '\shell32.dll')),
        (New-PersistenzRegWertEintrag -Schluessel ($zs + '\InprocServer32') -Name 'ThreadingModel' -Wert 'Apartment'))
    $bytes = New-Object byte[] 1500; (New-Object System.Random 3).NextBytes($bytes)
    $still = @(
        @('normaler COM-Eintrag', (New-PersistenzClsidEintrag -Schluessel $zs -Werte $normal -HatServer $true)),
        @('kleiner Hex-Wert', (New-PersistenzClsidEintrag -Schluessel $zs -Werte @((New-PersistenzRegWertEintrag -Schluessel $zs -Name 'Block1' -Wert (Get-TestPersistenzHexBlock 3))))),
        @('Binaer unter 2 KB', (New-PersistenzClsidEintrag -Schluessel $zs -Werte @((New-PersistenzRegWertEintrag -Schluessel $zs -Name 'IconData' -Wert $bytes -Art 'Binary')))),
        @('keine Werte', (New-PersistenzClsidEintrag -Schluessel $zs)))
    foreach ($fall in $still) {
        Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bw $fall[1]).Count ('still: ' + $fall[0])
    }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Sammler (A3 CLSID-Nutzlast): liest je CLSID nur die Rohdaten, reicht jede genau einmal an die Bewertung, ein Fehler kostet nur diese CLSID' -Skript {
    $wurzel = New-WaechterTestRegistrySchluessel -Name 'RohdatenA3\CLSID'
    $c1 = '{3F2504E0-4F89-11D3-9A0C-0305E82C3301}'
    $c2 = '{3F2504E0-4F89-11D3-9A0C-0305E82C3302}'
    $s1 = New-WaechterTestRegistrySchluessel -Name ('RohdatenA3\CLSID\' + $c1)
    $s1i = New-WaechterTestRegistrySchluessel -Name ('RohdatenA3\CLSID\' + $c1 + '\InprocServer32')
    $s2 = New-WaechterTestRegistrySchluessel -Name ('RohdatenA3\CLSID\' + $c2)
    $hex = Get-TestPersistenzHexBlock 60
    $sys = ([Environment]::GetFolderPath('System')).TrimEnd('\')
    Set-WaechterTestRegistryWert -Schluessel $s1 -Name '' -Wert 'Testobjekt'
    Set-WaechterTestRegistryWert -Schluessel $s1 -Name 'Data0' -Wert $hex
    Set-WaechterTestRegistryWert -Schluessel $s1i -Name '' -Wert ($sys + '\shell32.dll')
    Set-WaechterTestRegistryWert -Schluessel $s1i -Name 'ThreadingModel' -Wert 'Apartment'
    Set-WaechterTestRegistryWert -Schluessel $s2 -Name 'Block1' -Wert $hex
    $erg = Invoke-TestPersistenzSammler -Bewertung 'Find-PersistenzClsidBewertung' -Sammler { param($k) Find-PersistenzClsidNutzlast -Kontext $k -Wurzeln @($wurzel) } `
        -Werfen { param($e) [string]::Equals([string]$e.Clsid, $c1, [System.StringComparison]::Ordinal) }
    $soll = @(
        (New-PersistenzClsidEintrag -Schluessel $s1 -HatServer $true -Werte @((New-PersistenzRegWertEintrag -Schluessel $s1 -Name '' -Wert 'Testobjekt'),
            (New-PersistenzRegWertEintrag -Schluessel $s1 -Name 'Data0' -Wert $hex), (New-PersistenzRegWertEintrag -Schluessel $s1i -Name '' -Wert ($sys + '\shell32.dll')),
            (New-PersistenzRegWertEintrag -Schluessel $s1i -Name 'ThreadingModel' -Wert 'Apartment'))),
        (New-PersistenzClsidEintrag -Schluessel $s2 -Werte @((New-PersistenzRegWertEintrag -Schluessel $s2 -Name 'Block1' -Wert $hex))))
    Assert-WaechterGleich 2 $erg.Gesehen.Count 'jede CLSID genau einmal bewertet'
    for ($i = 0; $i -lt 2; $i++) { Test-TestPersistenzGleicheForm $erg.Gesehen[$i] $soll[$i] ('CLSID ' + $i) }
    Test-TestPersistenzEinFehler -Kontext $erg.Kontext -Pruefung 'Persistenz A3 CLSID-Nutzlasten' -Teil $c1
    Assert-WaechterGleich 1 $erg.Funde.Count 'die zweite CLSID wurde trotzdem bewertet'
    Assert-WaechterGleichExakt $s2 ([string]$erg.Funde[0].Ort) 'Fund der zweiten CLSID'
    Assert-WaechterGleich 'Hoch' $erg.Funde[0].Schwere 'zweite CLSID: Block ohne Programmverweis'
    $fh = Get-TestPersistenzFunde { Find-PersistenzClsidSchluessel -Kontext (New-TestPersistenzKontext) -Schluessel $s2 }
    Assert-WaechterGleich 1 $fh.Count 'Huelle: ein Fund'
    Assert-WaechterGleich 'Hoch' $fh[0].Schwere 'Huelle: dasselbe Urteil'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Bewertung je Eintrag (A3 Registry-Breitensuche): zufaellige Base64- und Binaerbloecke Mittel, PE im Block oder von einem Autostart gelesen Kritisch' -Skript {
    $ort = 'HKCU:\Software\WaechterTest\rohdaten-a3\App'
    $bw = 'Find-PersistenzBreitensucheBewertung'
    $zufall = New-Object System.Random 7
    $roh = New-Object byte[] 9000; $zufall.NextBytes($roh)
    $b64 = [Convert]::ToBase64String($roh)
    $f = Get-TestPersistenzBewertungFunde $bw (New-PersistenzBreitensucheEintrag -Schluessel $ort -Name 'Zustand' -Daten $b64)
    Assert-WaechterGleich 1 $f.Count 'Base64-Block: ein Fund'
    Assert-WaechterGleich 'Mittel' $f[0].Schwere 'Base64-Block: Mittel'
    Assert-WaechterEnthaelt $f[0].Indikatoren 'registry-blob' 'Base64-Block: Indikator'
    Assert-WaechterGleich 'RegistryWert' $f[0].Aktion.Typ 'Aktion RegistryWert'
    Assert-WaechterGleichExakt $ort ([string]$f[0].Aktion.Schluessel) 'Aktion: genau dieser Schluessel'
    Assert-WaechterGleichExakt 'Zustand' ([string]$f[0].Aktion.Name) 'Aktion: genau dieser Wert'
    Assert-WaechterGleichExakt 'String' ([string]$f[0].Daten.Art) 'Daten.Art'
    Assert-WaechterGleich $b64.Length ([int]$f[0].Daten.Groesse) 'Daten.Groesse in Zeichen'
    $bin = New-Object byte[] 70000; $zufall.NextBytes($bin)
    $fb = Get-TestPersistenzBewertungFunde $bw (New-PersistenzBreitensucheEintrag -Schluessel $ort -Name 'Puffer' -Daten $bin -Binaer $true)
    Assert-WaechterGleich 'Mittel' $fb[0].Schwere 'Binaerblock: Mittel'
    Assert-WaechterGleichExakt 'Binary' ([string]$fb[0].Daten.Art) 'Binaerblock: Daten.Art'
    Assert-WaechterGleich 70000 ([int]$fb[0].Daten.Groesse) 'Binaerblock: Groesse in Bytes'
    $pe = [byte[]]$bin.Clone()
    $pe[0] = 0x4D; $pe[1] = 0x5A; [BitConverter]::GetBytes([int]128).CopyTo($pe, 0x3C)
    $pe[128] = 0x50; $pe[129] = 0x45; $pe[130] = 0; $pe[131] = 0
    [BitConverter]::GetBytes([uint16]0x8664).CopyTo($pe, 132); [BitConverter]::GetBytes([uint16]0x2022).CopyTo($pe, 150)
    $fp = Get-TestPersistenzBewertungFunde $bw (New-PersistenzBreitensucheEintrag -Schluessel $ort -Name 'Puffer' -Daten $pe -Binaer $true)
    Assert-WaechterGleich 'Kritisch' $fp[0].Schwere 'PE im Block: Kritisch'
    Assert-WaechterEnthaelt $fp[0].Indikatoren 'pe-versteckt' 'PE im Block: Indikator'
    $k = New-TestPersistenzKontext
    [void](Get-PersistenzWertVerfolgen -Kontext $k -Leser (Get-PersistenzEintrag -Quelle 'Run-Eintrag' -Ort ($ort + '\Run') -Name 'Test' -Befehl 'Write-Output test') -RegWert (New-PersistenzRegWertEintrag -Schluessel $ort -Name 'Zustand' -Wert $b64))
    $fk = Get-TestPersistenzBewertungFunde $bw (New-PersistenzBreitensucheEintrag -Schluessel $ort -Name 'Zustand' -Daten $b64) -Kontext $k
    Assert-WaechterGleich 'Kritisch' $fk[0].Schwere 'gelesen: Kritisch'
    Assert-WaechterEnthaelt $fk[0].Indikatoren 'von-autostart-gelesen' 'gelesen: Indikator'
    $png = [byte[]]$bin.Clone(); $png[0] = 0x89; $png[1] = 0x50; $png[2] = 0x4E; $png[3] = 0x47
    Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bw (New-PersistenzBreitensucheEintrag -Schluessel $ort -Name 'Bild' -Daten $png -Binaer $true)).Count 'Bild-Kopf: still'
    Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bw (New-PersistenzBreitensucheEintrag -Schluessel $ort -Name 'Puffer' -Daten (New-Object byte[] 70000) -Binaer $true)).Count 'gleichfoermige Bytes: still'
    foreach ($g in @(($ort + '\Zustand'), $ort)) {
        $kg = New-TestPersistenzKontext
        [void](Register-WaechterGemeldet -Kontext $kg -Art 'Registry' -Schluessel $g -Schwere 'Mittel')
        Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bw (New-PersistenzBreitensucheEintrag -Schluessel $ort -Name 'Zustand' -Daten $b64) -Kontext $kg).Count ('schon gemeldet: ' + $g)
    }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Sammler (A3 Registry-Breitensuche): liest nur, reicht jeden Kandidaten genau einmal an die Bewertung, ein Fehler kostet nur diesen Kandidaten' -Skript {
    $wurzel = New-WaechterTestRegistrySchluessel -Name 'RohdatenA3\Breit'
    $app1 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA3\Breit\App1'
    $app2 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA3\Breit\App2'
    $tief = New-WaechterTestRegistrySchluessel -Name 'RohdatenA3\Breit\App2\Tief'
    $zufall = New-Object System.Random 11
    $teile = @()
    foreach ($i in 0..3) { $b = New-Object byte[] 9000; $zufall.NextBytes($b); $teile += [Convert]::ToBase64String($b) }
    Set-WaechterTestRegistryWert -Schluessel $app1 -Name 'Zustand' -Wert $teile[0]
    Set-WaechterTestRegistryWert -Schluessel $app1 -Name 'Klein' -Wert 'Write-Output test'
    Set-WaechterTestRegistryWert -Schluessel $app2 -Name 'Liste' -Wert ([string[]]@($teile[1], $teile[2])) -Art MultiString
    Set-WaechterTestRegistryWert -Schluessel $tief -Name 'Daten' -Wert $teile[3]
    $erg = Invoke-TestPersistenzSammler -Bewertung 'Find-PersistenzBreitensucheBewertung' `
        -Sammler { param($k) Find-PersistenzRegistryBreitensuche -Kontext $k -Wurzel $wurzel -MaxTiefe 3 -BudgetMs 60000 } `
        -Werfen { param($e) [string]::Equals([string]$e.Name, 'Zustand', [System.StringComparison]::Ordinal) }
    $soll = @(
        (New-PersistenzBreitensucheEintrag -Schluessel $app1 -Name 'Zustand' -Daten $teile[0]),
        (New-PersistenzBreitensucheEintrag -Schluessel $app2 -Name 'Liste' -Daten ($teile[1] + "`n" + $teile[2])),
        (New-PersistenzBreitensucheEintrag -Schluessel $tief -Name 'Daten' -Daten $teile[3]))
    Assert-WaechterGleich 3 $erg.Gesehen.Count 'jeder Kandidat genau einmal bewertet (Breite zuerst)'
    for ($i = 0; $i -lt 3; $i++) { Test-TestPersistenzGleicheForm $erg.Gesehen[$i] $soll[$i] ('Kandidat ' + $soll[$i].Name) }
    Test-TestPersistenzEinFehler -Kontext $erg.Kontext -Pruefung 'Persistenz A3 Registry-Breitensuche' -Teil ($app1 + '\Zustand')
    Assert-WaechterGleich 2 $erg.Funde.Count 'die anderen Kandidaten wurden bewertet'
    foreach ($fu in $erg.Funde) { Assert-WaechterGleich 'Mittel' $fu.Schwere ('Kandidat ' + $fu.Name + ': Mittel') }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Bewertung je Eintrag (A15 Active Setup): Lader, getarnte Datei und Registry-Nutzlast Kritisch, Unsigniertes im Benutzerordner Hoch, Windows-Programme still' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-a15'
    try {
        $ort = 'HKCU:\Software\WaechterTest\rohdaten-a15\{3C5B1F2A-7D4E-4B6A-9C8D-2E1F0A3B4C5D}'
        $sys = ([Environment]::GetFolderPath('System')).TrimEnd('\')
        $bw = 'Find-PersistenzActiveSetupBewertung'
        $f = Get-TestPersistenzBewertungFunde $bw (New-PersistenzActiveSetupEintrag -Ort $ort -Befehl (Get-TestPersistenzLader -Schluessel ($ort + '\Environment') -Name 'UserCache'))
        Assert-WaechterGleich 1 $f.Count 'Lader: ein Fund'
        $a = Get-TestPersistenzFund $f 'Active Setup' 'StubPath'
        Assert-WaechterGleich 'Kritisch' $a.Schwere 'Lader: Kritisch'
        Assert-WaechterEnthaelt $a.Indikatoren 'active-setup' 'Lader: Indikator active-setup'
        Assert-WaechterEnthaelt $a.Indikatoren 'kombi-conhost-shell' 'Lader: unsichtbare Konsole'
        Assert-WaechterGleich 'RegistryWert' $a.Aktion.Typ 'Aktion RegistryWert'
        Assert-WaechterGleichExakt $ort ([string]$a.Aktion.Schluessel) 'Aktion: genau dieser Komponenten-Schluessel'
        Assert-WaechterGleichExakt 'StubPath' ([string]$a.Aktion.Name) 'Aktion: genau der Wert StubPath'
        Assert-WaechterGleichExakt 'Active Setup' ([string]$a.Daten.Quelle) 'Quelle'
        $exe = New-TestPersistenzPe -Pfad ([System.IO.Path]::Combine($ordner, 'waechtertest-a15.exe'))
        $fu = Get-TestPersistenzBewertungFunde $bw (New-PersistenzActiveSetupEintrag -Ort $ort -Befehl ('"' + $exe + '" /UserInstall'))
        Assert-WaechterGleich 1 $fu.Count 'unsigniert: ein Fund'
        Assert-WaechterGleich 'Hoch' $fu[0].Schwere 'unsigniertes Programm im Benutzerordner: Hoch'
        $vbs = [System.IO.Path]::Combine($ordner, 'waechtertest-a15.vbs')
        [System.IO.File]::WriteAllText($vbs, 'WScript.Echo "test"')
        $fs = Get-TestPersistenzBewertungFunde $bw (New-PersistenzActiveSetupEintrag -Ort $ort -Befehl ('"' + $sys + '\wscript.exe" "' + $vbs + '"'))
        Assert-WaechterGleich 1 $fs.Count 'Skript: ein Fund'
        Assert-WaechterGleich 'Hoch' $fs[0].Schwere 'Skript im Benutzerordner: Hoch'
        $jpg = New-TestPersistenzPe -Pfad ([System.IO.Path]::Combine($ordner, 'bild.jpg'))
        $ft = Get-TestPersistenzBewertungFunde $bw (New-PersistenzActiveSetupEintrag -Ort $ort -Befehl ('"' + $sys + '\rundll32.exe" "' + $jpg + '",Start'))
        Assert-WaechterGleich 1 $ft.Count 'Tarnung: ein Fund'
        Assert-WaechterGleich 'Kritisch' $ft[0].Schwere 'getarnte Programmdatei: Kritisch'
        Assert-WaechterWahr (([string]$ft[0].Beschreibung).IndexOf('Getarnte Programmdatei', [System.StringComparison]::Ordinal) -ge 0) 'getarnte Programmdatei: im Text genannt'
        $k = New-TestPersistenzKontext
        $leser = New-PersistenzActiveSetupEintrag -Ort $ort -Befehl ('"' + $sys + '\notepad.exe"')
        [void](Get-PersistenzWertVerfolgen -Kontext $k -Leser $leser -RegWert (New-PersistenzRegWertEintrag -Schluessel ($ort + '\Daten') -Name 'Block' -Wert (Get-TestPersistenzHexBlock)))
        $fk = Get-TestPersistenzBewertungFunde $bw $leser -Kontext $k
        Assert-WaechterGleich 1 $fk.Count 'liest Nutzlast: ein Fund'
        Assert-WaechterGleich 'Kritisch' $fk[0].Schwere 'liest Nutzlast: Kritisch'
        Assert-WaechterWahr (([string]$fk[0].Beschreibung).IndexOf(($ort + '\Daten\Block'), [System.StringComparison]::Ordinal) -ge 0) 'liest Nutzlast: Verweis im Text'
        $fm = Get-TestPersistenzBewertungFunde $bw (New-PersistenzActiveSetupEintrag -Ort $ort -Befehl ('"' + $exe + '."'))
        Assert-WaechterGleich 1 $fm.Count 'mehrdeutiger Name: ein Fund'
        Assert-WaechterWahr (Test-TestPersistenzMindestensHoch $fm[0]) ('mehrdeutiger Name: mind. Hoch, ist ' + $fm[0].Schwere)
        Assert-WaechterEnthaelt $fm[0].Indikatoren 'mehrdeutiger-name' 'mehrdeutiger Name: Indikator'
        $still = @(
            (New-PersistenzActiveSetupEintrag -Ort $ort -Befehl ('"' + $sys + '\notepad.exe"')),
            (New-PersistenzActiveSetupEintrag -Ort $ort -Befehl '%SystemRoot%\System32\notepad.exe' -Art 'ExpandString'),
            (New-PersistenzActiveSetupEintrag -Ort $ort -Befehl '%SystemRoot%\System32\notepad.exe' -Art 'String'),
            (New-PersistenzActiveSetupEintrag -Ort $ort -Befehl '%SystemRoot%\system32\regsvr32.exe /s /n /i:/UserInstall %SystemRoot%\system32\themeui.dll' -Art 'ExpandString'),
            (New-PersistenzActiveSetupEintrag -Ort $ort -Befehl ('"' + [System.IO.Path]::Combine($ordner, 'fehlt.exe') + '"')),
            (New-PersistenzActiveSetupEintrag -Ort $ort -Befehl ''))
        foreach ($e in $still) { Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bw $e).Count ('still: ' + $e.Art + ' ' + $e.Befehl) }
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Sammler (A15 Active Setup): liest je Komponente nur den StubPath, jeder Eintrag genau einmal an die Bewertung, ein Fehler kostet nur diesen Eintrag' -Skript {
    $as = New-WaechterTestRegistrySchluessel -Name 'RohdatenA15\Installed Components'
    $c1 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA15\Installed Components\{3C5B1F2A-7D4E-4B6A-9C8D-2E1F0A3B4C5D}'
    $c2 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA15\Installed Components\{8E0D2C4B-1A3F-4E5D-B6C7-9F8E7D6C5B4A}'
    $c3 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA15\Installed Components\{5A4B3C2D-1E0F-4A9B-8C7D-6E5F4A3B2C1D}'
    $c4 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA15\Installed Components\{7F6E5D4C-3B2A-4190-8F7E-6D5C4B3A2910}'
    $lader = Get-TestPersistenzLader -Schluessel ($as + '\Environment') -Name 'UserCache'
    Set-WaechterTestRegistryWert -Schluessel $c1 -Name 'StubPath' -Wert '%SystemRoot%\System32\notepad.exe' -Art ExpandString
    Set-WaechterTestRegistryWert -Schluessel $c2 -Name 'StubPath' -Wert $lader
    Set-WaechterTestRegistryWert -Schluessel $c3 -Name 'StubPath' -Wert '   '
    Set-WaechterTestRegistryWert -Schluessel $c4 -Name 'Version' -Wert '1,0,0,0'
    $erg = Invoke-TestPersistenzSammler -Bewertung 'Find-PersistenzActiveSetupBewertung' -Sammler { param($k) Find-PersistenzActiveSetup -Kontext $k -Schluessel @($as) } `
        -Werfen { param($e) [string]::Equals([string]$e.Ort, $c1, [System.StringComparison]::Ordinal) }
    $soll = @((New-PersistenzActiveSetupEintrag -Ort $c1 -Befehl '%SystemRoot%\System32\notepad.exe' -Art 'ExpandString'),
        (New-PersistenzActiveSetupEintrag -Ort $c2 -Befehl $lader -Art 'String'))
    Assert-WaechterGleich 2 $erg.Gesehen.Count 'nur Komponenten mit StubPath, jede genau einmal'
    for ($i = 0; $i -lt 2; $i++) { Test-TestPersistenzGleicheForm $erg.Gesehen[$i] $soll[$i] ('Komponente ' + $i) }
    Test-TestPersistenzEinFehler -Kontext $erg.Kontext -Pruefung 'Persistenz A15 Active Setup' -Teil ($c1 + '\StubPath')
    Assert-WaechterGleich 1 $erg.Funde.Count 'die zweite Komponente wurde trotzdem bewertet'
    Assert-WaechterGleichExakt $c2 ([string]$erg.Funde[0].Ort) 'Fund der zweiten Komponente'
    Assert-WaechterGleich 'Kritisch' $erg.Funde[0].Schwere 'zweite Komponente: Lader'
    $e = New-PersistenzActiveSetupEintrag -Ort $c1 -Befehl 'x' -Art 'ExpandString'
    Assert-WaechterGleichExakt 'Active Setup' ([string]$e.Quelle) 'Quelle'
    Assert-WaechterGleichExakt 'StubPath' ([string]$e.Name) 'Name'
    Assert-WaechterGleichExakt 'Ja' (Get-PersistenzEintragModus $e) 'REG_EXPAND_SZ: Windows ersetzt genau einmal'
    Assert-WaechterGleichExakt 'Unklar' (Get-PersistenzEintragModus (New-PersistenzActiveSetupEintrag -Ort $c1 -Befehl 'x')) 'REG_SZ: beide Lesarten'
}

function Test-TestPersistenzGesehenWie {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object]$Gesehen, [Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]]$Soll,
          [Parameter(Mandatory = $true)][scriptblock]$Schluessel, [Parameter(Mandatory = $true)][string]$Was)
    $ist = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::Ordinal)
    $n = 0
    foreach ($e in $Gesehen) {
        $n++
        $k = [string](& $Schluessel $e)
        Assert-WaechterFalsch ($ist.ContainsKey($k)) ($Was + ': doppelt bewertet ' + $k)
        $ist[$k] = $e
    }
    Assert-WaechterGleich $Soll.Count $n ($Was + ': jeder Eintrag genau einmal')
    foreach ($s in $Soll) {
        $k = [string](& $Schluessel $s)
        Assert-WaechterWahr ($ist.ContainsKey($k)) ($Was + ': gesehen ' + $k)
        Test-TestPersistenzGleicheForm $ist[$k] $s ($Was + ' ' + $k)
    }
}

function Get-TestPersistenzOrte {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object]$Funde)
    $l = [System.Collections.Generic.List[string]]::new()
    foreach ($x in $Funde) { $l.Add([string]$x.Ort + '|' + [string]$x.Name) }
    $l.Sort([System.StringComparer]::Ordinal)
    return ($l.ToArray() -join ';')
}

function Get-TestPersistenzSortiert {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][string[]]$Texte)
    $l = [System.Collections.Generic.List[string]]::new()
    foreach ($t in $Texte) { $l.Add($t) }
    $l.Sort([System.StringComparer]::Ordinal)
    return ($l.ToArray() -join ';')
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Bewertung je Eintrag (A10 AppInit_DLLs und AppCertDlls): eingeschaltet oder nicht eindeutig Hoch, ausgeschaltet Mittel, leere Werte still' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-a10'
    try {
        $ai = Join-WaechterTestText @('AppInit', '_DLLs')
        $ort = 'HKCU:\Software\WaechterTest\rohdaten-a10\Windows'
        $cert = 'HKCU:\Software\WaechterTest\rohdaten-a10\' + (Join-WaechterTestText @('App', 'CertDlls'))
        $dll = [System.IO.Path]::Combine($ordner, 'waechtertest-a10.dll')
        $sys = ([Environment]::GetFolderPath('System')).TrimEnd('\')
        $liste = { param([object]$Wert) New-PersistenzRegWertEintrag -Schluessel $ort -Name $ai -Wert $Wert }
        $schalter = { param([object]$Wert, [string]$Art) New-PersistenzRegWertEintrag -Schluessel $ort -Name ('Load' + $ai) -Wert $Wert -Art $Art }
        $bw = 'Find-PersistenzAppInitBewertung'
        $f = Get-TestPersistenzBewertungFunde $bw (New-PersistenzAppInitEintrag -Schluessel $ort -Liste (& $liste $dll) -Schalter (& $schalter 1 'DWord'))
        Assert-WaechterGleich 1 $f.Count 'eingeschaltet: ein Fund'
        $a = Get-TestPersistenzFund $f 'DLL-Injektion' $ai
        Assert-WaechterGleich 'Hoch' $a.Schwere 'eingeschaltet: Hoch'
        Assert-WaechterEnthaelt $a.Indikatoren 'appinit-dlls' 'Indikator appinit-dlls'
        Assert-WaechterFalsch ([bool]$a.Daten.Deaktiviert) 'eingeschaltet: nicht als ausgeschaltet vermerkt'
        Assert-WaechterGleich 'RegistryWert' $a.Aktion.Typ 'Aktion RegistryWert'
        Assert-WaechterGleichExakt $ort ([string]$a.Aktion.Schluessel) 'Aktion: genau dieser Schluessel'
        Assert-WaechterGleichExakt $ai ([string]$a.Aktion.Name) 'Aktion: genau dieser Wert'
        Assert-WaechterWahr ($null -ne $a.Aktion.Sollwert -and [string]::IsNullOrEmpty([string]$a.Aktion.Sollwert)) 'Aktion: Sollwert leer'
        foreach ($fall in @(@($dll, $null), @($dll, (& $schalter 0 'DWord')), @(($sys + '\kernel32.dll'), $null))) {
            $fa = Get-TestPersistenzBewertungFunde $bw (New-PersistenzAppInitEintrag -Schluessel $ort -Liste (& $liste $fall[0]) -Schalter $fall[1])
            Assert-WaechterGleich 1 $fa.Count ('ausgeschaltet: ein Fund (' + $fall[0] + ')')
            Assert-WaechterGleich 'Mittel' $fa[0].Schwere ('ausgeschaltet: Mittel (' + $fall[0] + ')')
            Assert-WaechterWahr ([bool]$fa[0].Daten.Deaktiviert) 'ausgeschaltet: vermerkt'
        }
        $ft = Get-TestPersistenzBewertungFunde $bw (New-PersistenzAppInitEintrag -Schluessel $ort -Liste (& $liste $dll) -Schalter (& $schalter '1x' 'String'))
        Assert-WaechterGleich 1 $ft.Count 'Schalter "1x": ein Fund'
        Assert-WaechterGleich 'Hoch' $ft[0].Schwere 'Schalter "1x": Hoch'
        Assert-WaechterWahr (([string]$ft[0].Beschreibung).IndexOf('nicht eindeutig lesbar', [System.StringComparison]::Ordinal) -ge 0) 'Schalter "1x": im Text erklaert'
        $fb = Get-TestPersistenzBewertungFunde $bw (New-PersistenzAppInitEintrag -Schluessel $ort -Liste (& $liste $dll) -Schalter (& $schalter ([byte[]]@(1, 0, 0, 0)) 'Binary'))
        Assert-WaechterGleich 'Hoch' $fb[0].Schwere 'Schalter als 4 Bytes: Hoch'
        $fd = Get-TestPersistenzBewertungFunde $bw (New-PersistenzAppInitEintrag -Schluessel $ort -Liste (& $liste ($dll + ',' + $dll + '.')) -Schalter $null)
        Assert-WaechterGleich 1 $fd.Count 'mehrdeutig: ein Fund'
        Assert-WaechterGleich 'Hoch' $fd[0].Schwere 'mehrdeutig: Hoch'
        Assert-WaechterEnthaelt $fd[0].Indikatoren 'mehrdeutiger-name' 'mehrdeutig: Indikator'
        Assert-WaechterWahr ([bool]$fd[0].Daten.Deaktiviert) 'mehrdeutig: weiter als ausgeschaltet vermerkt'
        Assert-WaechterWahr (-not [string]::IsNullOrEmpty([string]$fd[0].Daten.ExaktPfad)) 'mehrdeutig: ExaktPfad'
        foreach ($l in @((& $liste ''), (& $liste '   '), $null)) {
            $e = New-PersistenzAppInitEintrag -Schluessel $ort -Liste $l -Schalter (& $schalter 1 'DWord')
            Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bw $e).Count 'leere oder fehlende Liste: still'
        }
        $bc = 'Find-PersistenzAppCertBewertung'
        $fc = Get-TestPersistenzBewertungFunde $bc (New-PersistenzAppCertEintrag -Schluessel $cert -Wert (New-PersistenzRegWertEintrag -Schluessel $cert -Name 'Test' -Wert $dll))
        Assert-WaechterGleich 1 $fc.Count 'AppCert: ein Fund'
        $c = Get-TestPersistenzFund $fc 'DLL-Injektion' 'Test'
        Assert-WaechterGleich 'Hoch' $c.Schwere 'AppCert: Hoch'
        Assert-WaechterEnthaelt $c.Indikatoren 'appcert-dlls' 'AppCert: Indikator'
        Assert-WaechterGleichExakt $cert ([string]$c.Ort) 'AppCert: Ort'
        Assert-WaechterGleich 'RegistryWert' $c.Aktion.Typ 'AppCert: Aktion RegistryWert'
        Assert-WaechterGleichExakt $cert ([string]$c.Aktion.Schluessel) 'AppCert: Aktion genau dieser Schluessel'
        Assert-WaechterGleichExakt 'Test' ([string]$c.Aktion.Name) 'AppCert: Aktion genau dieser Wert'
        $fcm = Get-TestPersistenzBewertungFunde $bc (New-PersistenzAppCertEintrag -Schluessel $cert -Wert (New-PersistenzRegWertEintrag -Schluessel $cert -Name 'Mehr' -Wert ($dll + '.')))
        Assert-WaechterGleich 'Hoch' $fcm[0].Schwere 'AppCert mehrdeutig: Hoch'
        Assert-WaechterEnthaelt $fcm[0].Indikatoren 'mehrdeutiger-name' 'AppCert mehrdeutig: Indikator'
        foreach ($leer in @('', '  ')) {
            $e = New-PersistenzAppCertEintrag -Schluessel $cert -Wert (New-PersistenzRegWertEintrag -Schluessel $cert -Name 'Leer' -Wert $leer)
            Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bc $e).Count 'AppCert: leerer Wert still'
        }
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Sammler (A10 AppInit_DLLs und AppCertDlls): reicht jeden Eintrag genau einmal an die Bewertung, ein Fehler kostet nur diesen Eintrag, leere Werte entfallen' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-a10-sammler'
    try {
        $ai = Join-WaechterTestText @('AppInit', '_DLLs')
        $w1 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA10\Windows1'
        $w2 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA10\Windows2'
        $w3 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA10\Windows3'
        $w4 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA10\Windows4'
        $cert = New-WaechterTestRegistrySchluessel -Name ('RohdatenA10\' + (Join-WaechterTestText @('App', 'CertDlls')))
        $dll1 = [System.IO.Path]::Combine($ordner, 'eins.dll'); $dll2 = [System.IO.Path]::Combine($ordner, 'zwei.dll')
        Set-WaechterTestRegistryWert -Schluessel $w1 -Name $ai -Wert $dll1
        Set-WaechterTestRegistryWert -Schluessel $w1 -Name ('Load' + $ai) -Wert 1 -Art DWord
        Set-WaechterTestRegistryWert -Schluessel $w2 -Name $ai -Wert $dll2
        Set-WaechterTestRegistryWert -Schluessel $w3 -Name $ai -Wert '   '
        Set-WaechterTestRegistryWert -Schluessel $w3 -Name ('Load' + $ai) -Wert 1 -Art DWord
        Set-WaechterTestRegistryWert -Schluessel $w4 -Name ('Load' + $ai) -Wert 1 -Art DWord
        Set-WaechterTestRegistryWert -Schluessel $cert -Name 'Eins' -Wert $dll1
        Set-WaechterTestRegistryWert -Schluessel $cert -Name 'Leer' -Wert ''
        Set-WaechterTestRegistryWert -Schluessel $cert -Name 'Zwei' -Wert $dll2
        $sammler = { param($k) Find-PersistenzDllInjektion -Kontext $k -WindowsSchluessel @($w1, $w2, $w3, $w4) -AppCertSchluessel $cert }
        $alle = @(($w1 + '|' + $ai), ($w2 + '|' + $ai), ($cert + '|Eins'), ($cert + '|Zwei'))
        $erg = Invoke-TestPersistenzSammler -Bewertung 'Find-PersistenzAppInitBewertung' -Sammler $sammler `
            -Werfen { param($e) [string]::Equals([string]$e.Schluessel, $w1, [System.StringComparison]::Ordinal) }
        $soll = @(
            (New-PersistenzAppInitEintrag -Schluessel $w1 -Liste (New-PersistenzRegWertEintrag -Schluessel $w1 -Name $ai -Wert $dll1) -Schalter (New-PersistenzRegWertEintrag -Schluessel $w1 -Name ('Load' + $ai) -Wert 1 -Art 'DWord')),
            (New-PersistenzAppInitEintrag -Schluessel $w2 -Liste (New-PersistenzRegWertEintrag -Schluessel $w2 -Name $ai -Wert $dll2) -Schalter $null))
        Assert-WaechterGleich 2 $erg.Gesehen.Count 'AppInit: nur Schluessel mit Liste, jeder genau einmal'
        for ($i = 0; $i -lt 2; $i++) { Test-TestPersistenzGleicheForm $erg.Gesehen[$i] $soll[$i] ('AppInit ' + $i) }
        Test-TestPersistenzEinFehler -Kontext $erg.Kontext -Pruefung 'Persistenz A10 AppInit_DLLs' -Teil ($w1 + '\' + $ai)
        Assert-WaechterGleich 1 (Get-WaechterElementFehlerTabelle -Kontext $erg.Kontext).Count 'AppInit: sonst keine Fehler'
        Assert-WaechterGleichExakt (Get-TestPersistenzSortiert @($alle[1], $alle[2], $alle[3])) (Get-TestPersistenzOrte $erg.Funde) 'AppInit: nur der Fund des fehlerhaften Eintrags fehlt'
        $erg = Invoke-TestPersistenzSammler -Bewertung 'Find-PersistenzAppCertBewertung' -Sammler $sammler `
            -Werfen { param($e) [string]::Equals([string]$e.Wert.Name, 'Eins', [System.StringComparison]::Ordinal) }
        Test-TestPersistenzGesehenWie -Gesehen $erg.Gesehen -Was 'AppCert' -Schluessel { param($x) [string]$x.Wert.Name } -Soll @(
            (New-PersistenzAppCertEintrag -Schluessel $cert -Wert (New-PersistenzRegWertEintrag -Schluessel $cert -Name 'Eins' -Wert $dll1)),
            (New-PersistenzAppCertEintrag -Schluessel $cert -Wert (New-PersistenzRegWertEintrag -Schluessel $cert -Name 'Zwei' -Wert $dll2)))
        Test-TestPersistenzEinFehler -Kontext $erg.Kontext -Pruefung 'Persistenz A10 AppCertDlls' -Teil ($cert + '\Eins')
        Assert-WaechterGleich 1 (Get-WaechterElementFehlerTabelle -Kontext $erg.Kontext).Count 'AppCert: sonst keine Fehler'
        Assert-WaechterGleichExakt (Get-TestPersistenzSortiert @($alle[0], $alle[1], $alle[3])) (Get-TestPersistenzOrte $erg.Funde) 'AppCert: nur der Fund des fehlerhaften Werts fehlt'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Bewertung je Eintrag (A11 Systemerweiterungen): fehlende DLL Mittel, unsignierte DLL und mehrdeutiger Name Hoch, Windows-Standard still' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-a11'
    try {
        $basis = 'HKCU:\Software\WaechterTest\rohdaten-a11'
        $lsa = $basis + '\Lsa'; $sm = $basis + '\Session Manager'; $mon = $basis + '\Monitors'; $ns = $basis + '\NetSh'
        $sys = ([Environment]::GetFolderPath('System')).TrimEnd('\')
        $pe = New-TestPersistenzPe -Pfad ([System.IO.Path]::Combine($ordner, 'waechtertest-a11.dll'))
        $exe = New-TestPersistenzPe -Pfad ([System.IO.Path]::Combine($ordner, 'waechtertest-a11.exe'))
        $multi = { param([string]$Schluessel, [string]$Name, [string[]]$Zeilen) New-PersistenzRegWertEintrag -Schluessel $Schluessel -Name $Name -Wert $Zeilen -Art 'MultiString' }
        $monitor = { param([string]$Name, [object]$Driver, [string]$Art = 'String')
            $s = $mon + '\' + $Name; $d = $null
            if ($null -ne $Driver) { $d = New-PersistenzRegWertEintrag -Schluessel $s -Name 'Driver' -Wert $Driver -Art $Art }
            New-PersistenzDruckmonitorEintrag -Monitor $Name -Schluessel $s -Driver $d }
        $bl = 'Find-PersistenzLsaBewertung'
        $f = Get-TestPersistenzBewertungFunde $bl (& $multi $lsa 'Notification Packages' @('scecli', 'waechtertestpaket'))
        Assert-WaechterGleich 1 $f.Count 'LSA: ein Fund'
        $l = Get-TestPersistenzFund $f 'Systemerweiterung' 'Notification Packages'
        Assert-WaechterGleich 'Mittel' $l.Schwere 'LSA: fehlende Paket-DLL Mittel'
        Assert-WaechterEnthaelt $l.Indikatoren 'lsa-paket' 'LSA: Indikator'
        Assert-WaechterGleichExakt 'scecli' (@($l.Aktion.Sollwert) -join '|') 'LSA: Sollwert behaelt nur das Standardpaket'
        Assert-WaechterGleichExakt $lsa ([string]$l.Aktion.Schluessel) 'LSA: Aktion Schluessel'
        Assert-WaechterGleichExakt 'Notification Packages' ([string]$l.Aktion.Name) 'LSA: Aktion Wert'
        $fp = Get-TestPersistenzBewertungFunde $bl (& $multi $lsa 'Security Packages' @('kerberos', $pe))
        Assert-WaechterGleich 'Hoch' $fp[0].Schwere 'LSA: unsignierte DLL Hoch'
        Assert-WaechterGleichExakt 'kerberos' (@($fp[0].Aktion.Sollwert) -join '|') 'LSA: Sollwert ohne die fremde DLL'
        $fm = Get-TestPersistenzBewertungFunde $bl (& $multi $lsa 'Authentication Packages' @('msv1_0', 'waechtertestpaket.'))
        Assert-WaechterGleich 'Hoch' $fm[0].Schwere 'LSA: mehrdeutiger Name Hoch'
        foreach ($i in @('mehrdeutiger-name', 'nicht-auswertbar')) { Assert-WaechterEnthaelt $fm[0].Indikatoren $i ('LSA mehrdeutig: ' + $i) }
        Assert-WaechterWahr (-not [string]::IsNullOrEmpty([string]$fm[0].Daten.ExaktPfad)) 'LSA mehrdeutig: ExaktPfad'
        $bb = 'Find-PersistenzBootExecuteBewertung'
        $fb = Get-TestPersistenzBewertungFunde $bb (& $multi $sm 'BootExecute' @('autocheck autochk *', 'waechtertestboot'))
        Assert-WaechterGleich 1 $fb.Count 'BootExecute: ein Fund'
        Assert-WaechterGleich 'Mittel' $fb[0].Schwere 'BootExecute: fehlendes Programm Mittel'
        Assert-WaechterEnthaelt $fb[0].Indikatoren 'bootexecute' 'BootExecute: Indikator'
        Assert-WaechterGleichExakt 'autocheck autochk *' (@($fb[0].Aktion.Sollwert) -join '|') 'BootExecute: Sollwert behaelt autocheck'
        Assert-WaechterGleich 'Hoch' (Get-TestPersistenzBewertungFunde $bb (& $multi $sm 'SetupExecute' @($exe)))[0].Schwere 'SetupExecute: unsigniertes Programm Hoch'
        $fbm = Get-TestPersistenzBewertungFunde $bb (& $multi $sm 'PlatformExecute' @('waechtertestboot. /x'))
        Assert-WaechterGleich 'Hoch' $fbm[0].Schwere 'PlatformExecute: mehrdeutiger Name Hoch'
        Assert-WaechterEnthaelt $fbm[0].Indikatoren 'mehrdeutiger-name' 'PlatformExecute: Indikator'
        $bm = 'Find-PersistenzDruckmonitorBewertung'
        $fo = Get-TestPersistenzBewertungFunde $bm (& $monitor 'Testmonitor' $pe)
        Assert-WaechterGleich 1 $fo.Count 'Druckmonitor: ein Fund'
        $m = Get-TestPersistenzFund $fo 'Systemerweiterung' 'Driver'
        Assert-WaechterGleich 'Hoch' $m.Schwere 'Druckmonitor: unsignierte DLL Hoch'
        Assert-WaechterEnthaelt $m.Indikatoren 'druckmonitor' 'Druckmonitor: Indikator'
        Assert-WaechterGleichExakt ($mon + '\Testmonitor') ([string]$m.Ort) 'Druckmonitor: Ort ist der Monitor-Schluessel'
        Assert-WaechterGleich 'RegistrySchluessel' $m.Aktion.Typ 'Druckmonitor: Aktion RegistrySchluessel'
        Assert-WaechterGleichExakt ($mon + '\Testmonitor') ([string]$m.Aktion.Schluessel) 'Druckmonitor: Aktion genau dieser Schluessel'
        Assert-WaechterGleich 'Mittel' (Get-TestPersistenzBewertungFunde $bm (& $monitor 'Testmonitor' 'waechtertestmonitor.dll'))[0].Schwere 'Druckmonitor: fehlende DLL Mittel'
        $fom = Get-TestPersistenzBewertungFunde $bm (& $monitor 'Testmonitor' 'localspl.dll.')
        Assert-WaechterGleich 'Hoch' $fom[0].Schwere 'Druckmonitor: Standardname mit Punkt am Ende Hoch'
        Assert-WaechterEnthaelt $fom[0].Indikatoren 'mehrdeutiger-name' 'Druckmonitor mehrdeutig: Indikator'
        $bn = 'Find-PersistenzNetShBewertung'
        $fn = Get-TestPersistenzBewertungFunde $bn (New-PersistenzRegWertEintrag -Schluessel $ns -Name 'testhelfer' -Wert $pe)
        Assert-WaechterGleich 1 $fn.Count 'NetSh: ein Fund'
        Assert-WaechterGleich 'Hoch' $fn[0].Schwere 'NetSh: unsignierte DLL Hoch'
        Assert-WaechterEnthaelt $fn[0].Indikatoren 'netsh-helfer' 'NetSh: Indikator'
        Assert-WaechterGleich 'RegistryWert' $fn[0].Aktion.Typ 'NetSh: Aktion RegistryWert'
        Assert-WaechterGleichExakt 'testhelfer' ([string]$fn[0].Aktion.Name) 'NetSh: Aktion genau dieser Wert'
        Assert-WaechterGleich 'Mittel' (Get-TestPersistenzBewertungFunde $bn (New-PersistenzRegWertEintrag -Schluessel $ns -Name 'testhelfer' -Wert 'waechtertesthelfer.dll'))[0].Schwere 'NetSh: fehlende DLL Mittel'
        $fnm = Get-TestPersistenzBewertungFunde $bn (New-PersistenzRegWertEintrag -Schluessel $ns -Name 'mehr' -Wert ($pe + '.'))
        Assert-WaechterGleich 'Hoch' $fnm[0].Schwere 'NetSh: mehrdeutiger Name Hoch'
        Assert-WaechterEnthaelt $fnm[0].Indikatoren 'mehrdeutiger-name' 'NetSh mehrdeutig: Indikator'
        $still = @(
            @($bl, (& $multi $lsa 'Security Packages' @('kerberos', 'msv1_0', 'schannel', 'wdigest', 'tspkg', 'pku2u', '""'))),
            @($bl, (& $multi $lsa 'Authentication Packages' @('msv1_0'))),
            @($bl, (& $multi $lsa 'Security Packages' @('kerberos', ($sys + '\kernel32.dll')))),
            @($bb, (& $multi $sm 'BootExecute' @('autocheck autochk *'))),
            @($bb, (& $multi $sm 'SetupExecute' @(''))),
            @($bm, (& $monitor 'Local Port' 'localspl.dll')),
            @($bm, (& $monitor 'Ohne' $null)),
            @($bm, (& $monitor 'Testmonitor' '%SystemRoot%\System32\kernel32.dll' 'ExpandString')),
            @($bn, (New-PersistenzRegWertEintrag -Schluessel $ns -Name 'ifmon' -Wert 'ifmon.dll')),
            @($bn, (New-PersistenzRegWertEintrag -Schluessel $ns -Name 'zahl' -Wert 1 -Art 'DWord')),
            @($bn, (New-PersistenzRegWertEintrag -Schluessel $ns -Name 'leer' -Wert '')),
            @($bn, (New-PersistenzRegWertEintrag -Schluessel $ns -Name 'sys' -Wert ($sys + '\kernel32.dll'))))
        for ($i = 0; $i -lt $still.Count; $i++) { Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $still[$i][0] $still[$i][1]).Count ('still ' + $i + ' (' + $still[$i][0] + ')') }
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Sammler (A11 Systemerweiterungen): liest nur die vorgesehenen Werte, jeder Eintrag genau einmal an seine Bewertung, ein Fehler kostet nur diesen Eintrag' -Skript {
    $lsa = New-WaechterTestRegistrySchluessel -Name 'RohdatenA11\Lsa'
    $lsaOs = New-WaechterTestRegistrySchluessel -Name 'RohdatenA11\Lsa\OSConfig'
    $sm = New-WaechterTestRegistrySchluessel -Name 'RohdatenA11\SM'
    $mon = New-WaechterTestRegistrySchluessel -Name 'RohdatenA11\Mon'
    $ns = New-WaechterTestRegistrySchluessel -Name 'RohdatenA11\NetSh'
    Set-WaechterTestRegistryWert -Schluessel $lsa -Name 'Notification Packages' -Wert ([string[]]@('scecli', 'waechtertestpaket')) -Art MultiString
    Set-WaechterTestRegistryWert -Schluessel $lsa -Name 'Security Packages' -Wert ([string[]]@('kerberos', 'msv1_0')) -Art MultiString
    Set-WaechterTestRegistryWert -Schluessel $lsa -Name 'Andere' -Wert 'waechtertestpaket'
    Set-WaechterTestRegistryWert -Schluessel $lsaOs -Name 'Authentication Packages' -Wert ([string[]]@('msv1_0', 'waechtertestauth')) -Art MultiString
    Set-WaechterTestRegistryWert -Schluessel $sm -Name 'BootExecute' -Wert ([string[]]@('autocheck autochk *', 'waechtertestboot')) -Art MultiString
    Set-WaechterTestRegistryWert -Schluessel $sm -Name 'PlatformExecute' -Wert ([string[]]@('waechtertestplattform')) -Art MultiString
    Set-WaechterTestRegistryWert -Schluessel $sm -Name 'Andere' -Wert 'waechtertestboot'
    Set-WaechterTestRegistryWert -Schluessel ($mon + '\Local Port') -Name 'Driver' -Wert 'localspl.dll'
    Set-WaechterTestRegistryWert -Schluessel ($mon + '\Ohne') -Name 'Andere' -Wert 'x'
    Set-WaechterTestRegistryWert -Schluessel ($mon + '\Testmonitor') -Name 'Driver' -Wert 'waechtertestmonitor.dll'
    Set-WaechterTestRegistryWert -Schluessel $ns -Name 'ifmon' -Wert 'ifmon.dll'
    Set-WaechterTestRegistryWert -Schluessel $ns -Name 'testhelfer' -Wert 'waechtertesthelfer.dll'
    Set-WaechterTestRegistryWert -Schluessel $ns -Name 'zahl' -Wert 1 -Art DWord
    $sammler = { param($k) Find-PersistenzSystemerweiterungen -Kontext $k -LsaSchluessel $lsa -SessionSchluessel $sm -MonitorSchluessel $mon -NetShSchluessel $ns }
    $wertName = { param($x) [string]$x.Schluessel + '|' + [string]$x.Name }
    $multi = { param([string]$Schluessel, [string]$Name, [string[]]$Zeilen) New-PersistenzRegWertEintrag -Schluessel $Schluessel -Name $Name -Wert $Zeilen -Art 'MultiString' }
    $alle = @(($lsa + '|Notification Packages'), ($lsaOs + '|Authentication Packages'), ($sm + '|BootExecute'), ($sm + '|PlatformExecute'),
        ($mon + '\Testmonitor|Driver'), ($ns + '|testhelfer'))
    $erg = Invoke-TestPersistenzSammler -Bewertung 'Find-PersistenzLsaBewertung' -Sammler $sammler `
        -Werfen { param($e) [string]::Equals([string]$e.Name, 'Notification Packages', [System.StringComparison]::Ordinal) }
    Test-TestPersistenzGesehenWie -Gesehen $erg.Gesehen -Was 'LSA' -Schluessel $wertName -Soll @(
        (& $multi $lsa 'Notification Packages' @('scecli', 'waechtertestpaket')), (& $multi $lsa 'Security Packages' @('kerberos', 'msv1_0')),
        (& $multi $lsaOs 'Authentication Packages' @('msv1_0', 'waechtertestauth')))
    Test-TestPersistenzEinFehler -Kontext $erg.Kontext -Pruefung 'Persistenz A11 LSA-Pakete' -Teil ($lsa + '\Notification Packages')
    Assert-WaechterGleich 1 (Get-WaechterElementFehlerTabelle -Kontext $erg.Kontext).Count 'LSA: sonst keine Fehler'
    Assert-WaechterGleichExakt (Get-TestPersistenzSortiert @($alle[1], $alle[2], $alle[3], $alle[4], $alle[5])) (Get-TestPersistenzOrte $erg.Funde) 'LSA: nur der Fund des fehlerhaften Werts fehlt'
    $erg = Invoke-TestPersistenzSammler -Bewertung 'Find-PersistenzBootExecuteBewertung' -Sammler $sammler `
        -Werfen { param($e) [string]::Equals([string]$e.Name, 'BootExecute', [System.StringComparison]::Ordinal) }
    Test-TestPersistenzGesehenWie -Gesehen $erg.Gesehen -Was 'BootExecute' -Schluessel $wertName -Soll @(
        (& $multi $sm 'BootExecute' @('autocheck autochk *', 'waechtertestboot')), (& $multi $sm 'PlatformExecute' @('waechtertestplattform')))
    Test-TestPersistenzEinFehler -Kontext $erg.Kontext -Pruefung 'Persistenz A11 BootExecute' -Teil ($sm + '\BootExecute')
    Assert-WaechterGleich 1 (Get-WaechterElementFehlerTabelle -Kontext $erg.Kontext).Count 'BootExecute: sonst keine Fehler'
    Assert-WaechterGleichExakt (Get-TestPersistenzSortiert @($alle[0], $alle[1], $alle[3], $alle[4], $alle[5])) (Get-TestPersistenzOrte $erg.Funde) 'BootExecute: nur der Fund des fehlerhaften Werts fehlt'
    $erg = Invoke-TestPersistenzSammler -Bewertung 'Find-PersistenzDruckmonitorBewertung' -Sammler $sammler `
        -Werfen { param($e) [string]::Equals([string]$e.Monitor, 'Local Port', [System.StringComparison]::Ordinal) }
    Test-TestPersistenzGesehenWie -Gesehen $erg.Gesehen -Was 'Druckmonitor' -Schluessel { param($x) [string]$x.Monitor } -Soll @(
        (New-PersistenzDruckmonitorEintrag -Monitor 'Local Port' -Schluessel ($mon + '\Local Port') -Driver (New-PersistenzRegWertEintrag -Schluessel ($mon + '\Local Port') -Name 'Driver' -Wert 'localspl.dll')),
        (New-PersistenzDruckmonitorEintrag -Monitor 'Ohne' -Schluessel ($mon + '\Ohne') -Driver $null),
        (New-PersistenzDruckmonitorEintrag -Monitor 'Testmonitor' -Schluessel ($mon + '\Testmonitor') -Driver (New-PersistenzRegWertEintrag -Schluessel ($mon + '\Testmonitor') -Name 'Driver' -Wert 'waechtertestmonitor.dll')))
    Test-TestPersistenzEinFehler -Kontext $erg.Kontext -Pruefung 'Persistenz A11 Druckmonitore' -Teil ($mon + '\Local Port')
    Assert-WaechterGleich 1 (Get-WaechterElementFehlerTabelle -Kontext $erg.Kontext).Count 'Druckmonitore: sonst keine Fehler'
    Assert-WaechterGleichExakt (Get-TestPersistenzSortiert $alle) (Get-TestPersistenzOrte $erg.Funde) 'Druckmonitore: der fehlerhafte Monitor kostet keinen anderen Fund'
    $erg = Invoke-TestPersistenzSammler -Bewertung 'Find-PersistenzNetShBewertung' -Sammler $sammler `
        -Werfen { param($e) [string]::Equals([string]$e.Name, 'ifmon', [System.StringComparison]::Ordinal) }
    Test-TestPersistenzGesehenWie -Gesehen $erg.Gesehen -Was 'NetSh' -Schluessel $wertName -Soll @(
        (New-PersistenzRegWertEintrag -Schluessel $ns -Name 'ifmon' -Wert 'ifmon.dll'), (New-PersistenzRegWertEintrag -Schluessel $ns -Name 'testhelfer' -Wert 'waechtertesthelfer.dll'),
        (New-PersistenzRegWertEintrag -Schluessel $ns -Name 'zahl' -Wert 1 -Art 'DWord'))
    Test-TestPersistenzEinFehler -Kontext $erg.Kontext -Pruefung 'Persistenz A11 NetSh-Helfer' -Teil ($ns + '\ifmon')
    Assert-WaechterGleich 1 (Get-WaechterElementFehlerTabelle -Kontext $erg.Kontext).Count 'NetSh: sonst keine Fehler'
    Assert-WaechterGleichExakt (Get-TestPersistenzSortiert $alle) (Get-TestPersistenzOrte $erg.Funde) 'NetSh: der fehlerhafte Helfer kostet keinen anderen Fund'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Bewertung je Eintrag (A12 COM-Hijacking): unsignierter Server im Benutzerordner Hoch, dieselbe CLSID systemweit Kritisch, TreatAs und ScriptletURL Hoch' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-a12-com'
    try {
        $clsid = '{6C1F0D2E-3B4A-4C5D-8E9F-0A1B2C3D4E5F}'
        $schl = 'HKCU:\Software\WaechterTest\rohdaten-a12\CLSID\' + $clsid
        $sys = ([Environment]::GetFolderPath('System')).TrimEnd('\')
        $su = Join-WaechterTestText @('Scriptlet', 'URL')
        $dll = New-TestPersistenzPe -Pfad ([System.IO.Path]::Combine($ordner, 'komponente.dll'))
        $exe = New-TestPersistenzPe -Pfad ([System.IO.Path]::Combine($ordner, 'komponente.exe'))
        $url = 'file:///' + $ordner.Replace('\', '/') + '/test.sct'
        $rw = { param([string]$Unter, [string]$Name, [string]$Wert, [string]$Art = 'String')
            $p = $schl; if ($Unter) { $p = $schl + '\' + $Unter }
            New-PersistenzRegWertEintrag -Schluessel $p -Name $Name -Wert $Wert -Art $Art }
        $bw = 'Find-PersistenzComBewertung'
        $f = Get-TestPersistenzBewertungFunde $bw (New-PersistenzComEintrag -Schluessel $schl -Unterschluessel @('InprocServer32') -Werte @((& $rw 'InprocServer32' '' $dll)))
        Assert-WaechterGleich 1 $f.Count 'Server-DLL: ein Fund'
        $c = Get-TestPersistenzFund $f 'COM-Hijacking' 'InprocServer32'
        Assert-WaechterGleich 'Hoch' $c.Schwere 'Server-DLL: Hoch'
        Assert-WaechterEnthaelt $c.Indikatoren 'com-server-benutzerpfad' 'Server-DLL: Indikator'
        Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $c 'com-ueberschreibung') 'Server-DLL: nur im Benutzerprofil, keine Ueberschreibung'
        Assert-WaechterGleich 'RegistrySchluessel' $c.Aktion.Typ 'Aktion RegistrySchluessel'
        Assert-WaechterGleichExakt $schl ([string]$c.Aktion.Schluessel) 'Aktion: genau dieser CLSID-Schluessel'
        Assert-WaechterGleichExakt $clsid ([string]$c.Daten.Clsid) 'CLSID aus dem Schluessel'
        $fu = Get-TestPersistenzBewertungFunde $bw (New-PersistenzComEintrag -Schluessel $schl -Unterschluessel @('InprocServer32') -Werte @((& $rw 'InprocServer32' '' $dll)) -HklmVorhanden $true)
        Assert-WaechterGleich 'Kritisch' $fu[0].Schwere 'Ueberschreibung: Kritisch'
        Assert-WaechterEnthaelt $fu[0].Indikatoren 'com-ueberschreibung' 'Ueberschreibung: Indikator'
        Assert-WaechterGleich 'Hoch' (Get-TestPersistenzBewertungFunde $bw (New-PersistenzComEintrag -Schluessel $schl -Unterschluessel @('inprocserver32') -Werte @((& $rw 'InprocServer32' '' $dll))))[0].Schwere 'andere Schreibweise: Hoch'
        Assert-WaechterGleich 'Hoch' (Get-TestPersistenzBewertungFunde $bw (New-PersistenzComEintrag -Schluessel $schl -Unterschluessel @('LocalServer32') -Werte @((& $rw 'LocalServer32' '' ('"' + $exe + '" -Embedding')))))[0].Schwere 'LocalServer32: Hoch'
        $treat = & $rw 'TreatAs' '' '{00000000-0000-0000-0000-000000000001}'
        $ft = Get-TestPersistenzBewertungFunde $bw (New-PersistenzComEintrag -Schluessel $schl -Unterschluessel @('TreatAs') -Werte @($treat))
        Assert-WaechterGleich 'Hoch' $ft[0].Schwere 'TreatAs: Hoch'
        Assert-WaechterEnthaelt $ft[0].Indikatoren 'com-treatas' 'TreatAs: Indikator'
        Assert-WaechterGleich 'Kritisch' (Get-TestPersistenzBewertungFunde $bw (New-PersistenzComEintrag -Schluessel $schl -Unterschluessel @('TreatAs') -Werte @($treat) -HklmVorhanden $true))[0].Schwere 'TreatAs, systemweit vorhanden: Kritisch'
        foreach ($unter in @('', 'InprocServer32')) {
            $us = [string[]]@(); if ($unter) { $us = [string[]]@($unter) }
            $fs = Get-TestPersistenzBewertungFunde $bw (New-PersistenzComEintrag -Schluessel $schl -Unterschluessel $us -Werte @((& $rw $unter $su $url)))
            Assert-WaechterGleich 1 $fs.Count ('Skript-Verweis an "' + $unter + '": ein Fund')
            Assert-WaechterGleich 'Hoch' $fs[0].Schwere ('Skript-Verweis an "' + $unter + '": Hoch')
            Assert-WaechterEnthaelt $fs[0].Indikatoren 'com-scriptlet' 'Skript-Verweis: Indikator'
        }
        $still = @(
            (New-PersistenzComEintrag -Schluessel $schl -Unterschluessel @('InprocServer32') -Werte @((& $rw 'InprocServer32' '' ($sys + '\shell32.dll'))) -HklmVorhanden $true),
            (New-PersistenzComEintrag -Schluessel $schl -Unterschluessel @('InprocServer32') -Werte @((& $rw 'InprocServer32' '' '%SystemRoot%\System32\shell32.dll' 'ExpandString')) -HklmVorhanden $true),
            (New-PersistenzComEintrag -Schluessel $schl -Unterschluessel @('InprocServer32') -Werte @((& $rw 'InprocServer32' '' ([System.IO.Path]::Combine($ordner, 'fehlt.dll'))))),
            (New-PersistenzComEintrag -Schluessel $schl -Unterschluessel @('InprocServer32') -Werte @((& $rw 'InprocServer32' '' ''))),
            (New-PersistenzComEintrag -Schluessel $schl -Unterschluessel @('TreatAs') -Werte @((& $rw 'TreatAs' '' ''))),
            (New-PersistenzComEintrag -Schluessel $schl -Unterschluessel @('ProgID', 'Version') -HklmVorhanden $true),
            (New-PersistenzComEintrag -Schluessel $schl -Werte @((& $rw 'InprocServer32' '' $dll))))
        for ($i = 0; $i -lt $still.Count; $i++) { Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bw $still[$i]).Count ('still ' + $i) }
        $k = New-TestPersistenzKontext
        $e = New-PersistenzComEintrag -Schluessel $schl -Unterschluessel @('TreatAs') -Werte @($treat)
        Assert-WaechterGleich 1 (Get-TestPersistenzBewertungFunde $bw $e -Kontext $k).Count 'erster Durchgang: ein Fund'
        Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bw $e -Kontext $k).Count 'schon gemeldet: still'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Doppelmeldungen mit Schwere: ein frueherer Info- oder Niedrig-Fund unterdrueckt einen spaeteren Hoch-Fund nicht, ein frueherer Hoch-Fund schon' -Skript {
    $schl = 'HKCU:\Software\WaechterTest\rohdaten-h8\CLSID\{6C1F0D2E-3B4A-4C5D-8E9F-0A1B2C3D4E60}'
    $treat = New-PersistenzRegWertEintrag -Schluessel ($schl + '\TreatAs') -Name '' -Wert '{00000000-0000-0000-0000-000000000001}'
    $com = New-PersistenzComEintrag -Schluessel $schl -Unterschluessel @('TreatAs') -Werte @($treat)
    $bw = 'Find-PersistenzComBewertung'
    $f0 = Get-TestPersistenzBewertungFunde $bw $com
    Assert-WaechterGleich 1 $f0.Count 'ohne frueheren Fund: ein Fund'
    Assert-WaechterGleich 'Hoch' $f0[0].Schwere 'ohne frueheren Fund: Hoch'
    foreach ($s in @('Info', 'Niedrig', 'Mittel')) {
        $k = New-TestPersistenzKontext
        [void](Register-WaechterGemeldet -Kontext $k -Art 'Registry' -Schluessel $schl -Schwere $s)
        $f = Get-TestPersistenzBewertungFunde $bw $com -Kontext $k
        Assert-WaechterGleich 1 $f.Count ('frueher ' + $s + ': der Hoch-Fund wird nicht unterdrueckt')
        Assert-WaechterGleich 'Hoch' $f[0].Schwere ('frueher ' + $s + ': Hoch')
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Registry -Schluessel $schl -Schwere 'Hoch') ('frueher ' + $s + ': danach als Hoch registriert')
        Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Registry -Schluessel $schl -Schwere 'Kritisch') ('frueher ' + $s + ': ein Kritisch-Fund bleibt offen')
        Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bw $com -Kontext $k).Count ('frueher ' + $s + ': der zweite Hoch-Fund wird unterdrueckt')
    }
    foreach ($s in @('Hoch', 'Kritisch')) {
        $k = New-TestPersistenzKontext
        [void](Register-WaechterGemeldet -Kontext $k -Art 'Registry' -Schluessel $schl -Schwere $s)
        Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bw $com -Kontext $k).Count ('frueher ' + $s + ': der Hoch-Fund wird unterdrueckt')
    }
    $ort = 'HKCU:\Software\WaechterTest\rohdaten-h8\App'
    $id = $ort + '\Zustand'
    $bs = 'Find-PersistenzBreitensucheBewertung'
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt 700; $i++) { [void]$sb.Append('Write-Output test' + "`r`n") }
    $lesbar = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($sb.ToString()))
    $roh = New-Object byte[] 9000; (New-Object System.Random 7).NextBytes($roh)
    $zufall = [Convert]::ToBase64String($roh)
    $k = New-TestPersistenzKontext
    $fn = Get-TestPersistenzBewertungFunde $bs (New-PersistenzBreitensucheEintrag -Schluessel $ort -Name 'Zustand' -Daten $lesbar) -Kontext $k
    Assert-WaechterGleich 1 $fn.Count 'Niedrig-Fund: ein Fund'
    Assert-WaechterGleich 'Niedrig' $fn[0].Schwere 'Niedrig-Fund: Niedrig'
    Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Registry -Schluessel $id -Schwere 'Niedrig') 'Niedrig-Fund: als Niedrig registriert'
    Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Registry -Schluessel $id -Schwere 'Hoch') 'Niedrig-Fund: ein spaeterer Hoch-Fund (z. B. im System-Modul) wird nicht unterdrueckt'
    $fm = Get-TestPersistenzBewertungFunde $bs (New-PersistenzBreitensucheEintrag -Schluessel $ort -Name 'Zustand' -Daten $zufall) -Kontext $k
    Assert-WaechterGleich 1 $fm.Count 'nach Niedrig: der schwerere Mittel-Fund zum selben Wert kommt'
    Assert-WaechterGleich 'Mittel' $fm[0].Schwere 'nach Niedrig: Mittel'
    Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bs (New-PersistenzBreitensucheEintrag -Schluessel $ort -Name 'Zustand' -Daten $zufall) -Kontext $k).Count 'nach Mittel: ein gleich schwerer Fund wird unterdrueckt'
    Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bs (New-PersistenzBreitensucheEintrag -Schluessel $ort -Name 'Zustand' -Daten $lesbar) -Kontext $k).Count 'nach Mittel: ein leichterer Fund wird unterdrueckt'
    $kw = New-TestPersistenzKontext
    $aufgabe = '\Microsoft\Windows\NetTrace\GatherNetworkInfo'
    $fw = Get-TestPersistenzFunde { Get-PersistenzNeuerFund -Kontext $kw -Kategorie 'Geplante Aufgabe' -Schwere 'Mittel' -Titel 'Test' -Beschreibung 'Test.' `
        -Ort $aufgabe -Name 'GatherNetworkInfo' -Wert '%windir%\system32\gatherNetworkInfo.vbs' -GemeldetAufgabe @($aufgabe) }
    Assert-WaechterGleich 1 $fw.Count 'Whitelist: ein Fund'
    Assert-WaechterGleich 'Info' $fw[0].Schwere 'Whitelist: als Info ausgegeben'
    Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $kw -Art Aufgabe -Schluessel $aufgabe -Schwere 'Info') 'Whitelist: als Info registriert'
    Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $kw -Art Aufgabe -Schluessel $aufgabe -Schwere 'Niedrig') 'Whitelist: ein spaeterer Niedrig-Fund wird nicht unterdrueckt'
    Test-TestPersistenzAlleGueltig $f0, $fn, $fm, $fw
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Sammler (A12 COM-Hijacking): liest je CLSID nur die Rohdaten, jede CLSID genau einmal an die Bewertung, ein Fehler kostet nur diese CLSID' -Skript {
    $cw = New-WaechterTestRegistrySchluessel -Name 'RohdatenA12\CLSID'
    $cw2 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA12\WOW\CLSID'
    $hk = New-WaechterTestRegistrySchluessel -Name 'RohdatenA12\HKLM'
    $g = '{6C1F0D2E-3B4A-4C5D-8E9F-0A1B2C3D4E0'
    $c1 = $g + '1}'; $c2 = $g + '2}'; $c3 = $g + '3}'; $c4 = $g + '4}'
    $sys = ([Environment]::GetFolderPath('System')).TrimEnd('\')
    $su = Join-WaechterTestText @('Scriptlet', 'URL')
    $url = 'file:///C:/WaechterTest/a12/test.sct'
    Set-WaechterTestRegistryWert -Schluessel ($cw + '\' + $c1 + '\InprocServer32') -Name '' -Wert ($sys + '\shell32.dll')
    Set-WaechterTestRegistryWert -Schluessel ($cw + '\' + $c1 + '\InprocServer32') -Name 'ThreadingModel' -Wert 'Apartment'
    Set-WaechterTestRegistryWert -Schluessel ($cw + '\' + $c2 + '\TreatAs') -Name '' -Wert '{00000000-0000-0000-0000-0000000000AA}'
    Set-WaechterTestRegistryWert -Schluessel ($hk + '\' + $c2) -Name '' -Wert 'systemweit'
    Set-WaechterTestRegistryWert -Schluessel ($cw + '\' + $c3 + '\ProgID') -Name '' -Wert 'Waechter.Test'
    Set-WaechterTestRegistryWert -Schluessel ($cw2 + '\' + $c4) -Name $su -Wert $url
    $erg = Invoke-TestPersistenzSammler -Bewertung 'Find-PersistenzComBewertung' `
        -Sammler { param($k) Find-PersistenzComHijacking -Kontext $k -Wurzeln @($cw, $cw2) -HklmWurzel $hk } `
        -Werfen { param($e) [string]::Equals([string]$e.Clsid, $c1, [System.StringComparison]::Ordinal) }
    $soll = @(
        (New-PersistenzComEintrag -Schluessel ($cw + '\' + $c1) -Clsid $c1 -Unterschluessel @('InprocServer32') `
            -Werte @((New-PersistenzRegWertEintrag -Schluessel ($cw + '\' + $c1 + '\InprocServer32') -Name '' -Wert ($sys + '\shell32.dll')))),
        (New-PersistenzComEintrag -Schluessel ($cw + '\' + $c2) -Clsid $c2 -Unterschluessel @('TreatAs') `
            -Werte @((New-PersistenzRegWertEintrag -Schluessel ($cw + '\' + $c2 + '\TreatAs') -Name '' -Wert '{00000000-0000-0000-0000-0000000000AA}')) -HklmVorhanden $true),
        (New-PersistenzComEintrag -Schluessel ($cw + '\' + $c3) -Clsid $c3 -Unterschluessel @('ProgID')),
        (New-PersistenzComEintrag -Schluessel ($cw2 + '\' + $c4) -Clsid $c4 -Werte @((New-PersistenzRegWertEintrag -Schluessel ($cw2 + '\' + $c4) -Name $su -Wert $url))))
    Assert-WaechterGleich 4 $erg.Gesehen.Count 'jede CLSID beider Wurzeln genau einmal'
    for ($i = 0; $i -lt 4; $i++) { Test-TestPersistenzGleicheForm $erg.Gesehen[$i] $soll[$i] ('CLSID ' + $i) }
    Test-TestPersistenzEinFehler -Kontext $erg.Kontext -Pruefung 'Persistenz A12 COM-Hijacking' -Teil ('CLSID ' + $c1)
    Assert-WaechterGleich 1 (Get-WaechterElementFehlerTabelle -Kontext $erg.Kontext).Count 'sonst keine Fehler'
    Assert-WaechterGleich 2 $erg.Funde.Count 'TreatAs (systemweit vorhanden) und ScriptletURL'
    $t = Get-TestPersistenzFund $erg.Funde 'COM-Hijacking' 'TreatAs'
    Assert-WaechterGleich 'Kritisch' $t.Schwere 'TreatAs, systemweit vorhanden: Kritisch'
    Assert-WaechterGleichExakt ($cw + '\' + $c2) ([string]$t.Ort) 'TreatAs: Ort'
    Assert-WaechterGleichExakt ($cw2 + '\' + $c4) ([string](Get-TestPersistenzFund $erg.Funde 'COM-Hijacking' $su).Ort) 'ScriptletURL aus der zweiten Wurzel'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Bewertung je Eintrag (A12 Shell-Hijacking): UAC-Klasse mit Befehl oder DelegateExecute Kritisch, Standardverb Hoch, anderes Verb nur bei Verdacht' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-a12-shell'
    try {
        $kw = 'HKCU:\Software\WaechterTest\rohdaten-a12\Classes'
        $ms = Join-WaechterTestText @('ms-set', 'tings')
        $sys = ([Environment]::GetFolderPath('System')).TrimEnd('\')
        $np = '"' + $sys + '\notepad.exe" "%1"'
        $lader = Get-TestPersistenzLader -Schluessel ($kw + '\Daten') -Name 'Block'
        $exe = New-TestPersistenzPe -Pfad ([System.IO.Path]::Combine($ordner, 'waechtertest-a12.exe'))
        $sv = { param([string]$Klasse, [string]$Verb, [string]$Befehl, [string]$Art = 'String', [object]$Delegate = $null)
            New-PersistenzShellEintrag -Klasse $Klasse -Verb $Verb -Schluessel ($kw + '\' + $Klasse + '\shell\' + $Verb + '\command') -Befehl $Befehl -BefehlArt $Art -Delegate $Delegate }
        $bw = 'Find-PersistenzShellBewertung'
        $f = Get-TestPersistenzBewertungFunde $bw (& $sv $ms 'open' 'cmd.exe /c Write-Output test')
        Assert-WaechterGleich 1 $f.Count 'UAC-Klasse: ein Fund'
        $s = Get-TestPersistenzFund $f 'Shell-Hijacking'
        Assert-WaechterGleich 'Kritisch' $s.Schwere 'UAC-Klasse: Kritisch'
        foreach ($i in @('shell-hijacking', 'uac-umgehung')) { Assert-WaechterEnthaelt $s.Indikatoren $i ('UAC-Klasse: ' + $i) }
        Assert-WaechterGleich 'RegistrySchluessel' $s.Aktion.Typ 'Aktion RegistrySchluessel'
        Assert-WaechterGleichExakt ($kw + '\' + $ms + '\shell\open\command') ([string]$s.Aktion.Schluessel) 'Aktion: genau der command-Schluessel'
        $fd = Get-TestPersistenzBewertungFunde $bw (& $sv $ms 'open' '' '' '')
        Assert-WaechterGleich 'Kritisch' $fd[0].Schwere 'nur DelegateExecute: Kritisch'
        Assert-WaechterWahr (([string]$fd[0].Beschreibung).IndexOf((Join-WaechterTestText @('Delegate', 'Execute')), [System.StringComparison]::Ordinal) -ge 0) 'DelegateExecute im Text'
        Assert-WaechterGleich 'Kritisch' (Get-TestPersistenzBewertungFunde $bw (& $sv 'mscfile' 'open' '%SystemRoot%\system32\mmc.exe "%1" %*' 'ExpandString'))[0].Schwere 'mscfile (REG_EXPAND_SZ): Kritisch'
        Assert-WaechterGleich 'Kritisch' (Get-TestPersistenzBewertungFunde $bw (& $sv 'exefile' 'runas' $np))[0].Schwere 'exefile/runas: Kritisch'
        Assert-WaechterGleich 'Kritisch' (Get-TestPersistenzBewertungFunde $bw (& $sv 'Folder' 'open' '' '' '{11111111-2222-3333-4444-555555555555}'))[0].Schwere 'Folder mit DelegateExecute: Kritisch'
        Assert-WaechterGleich 'Hoch' (Get-TestPersistenzBewertungFunde $bw (& $sv 'Folder' 'open' $np))[0].Schwere 'Folder-Standardverb: Hoch'
        $fh = Get-TestPersistenzBewertungFunde $bw (& $sv 'txtfile' 'open' $np)
        Assert-WaechterGleich 'Hoch' $fh[0].Schwere 'txtfile/open: Hoch'
        Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $fh[0] 'uac-umgehung') 'txtfile: keine UAC-Klasse'
        Assert-WaechterGleich 'Kritisch' (Get-TestPersistenzBewertungFunde $bw (& $sv 'txtfile' 'open' $lader))[0].Schwere 'txtfile/open mit Lader: Kritisch'
        Assert-WaechterGleich 'Mittel' (Get-TestPersistenzBewertungFunde $bw (& $sv 'Directory' 'TestPe' ('"' + $exe + '" "%V"')))[0].Schwere 'anderes Verb, unsigniert: Mittel'
        Assert-WaechterGleich 'Hoch' (Get-TestPersistenzBewertungFunde $bw (& $sv 'Directory' 'TestLader' $lader))[0].Schwere 'anderes Verb, Lader: Hoch'
        $still = @((& $sv 'Directory' 'TestEditor' $np), (& $sv 'Folder' 'TestVerb' $np), (& $sv 'txtfile' 'open' '' ''), (& $sv 'txtfile' 'open' '   '), (& $sv $ms 'open' '' ''))
        for ($i = 0; $i -lt $still.Count; $i++) { Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bw $still[$i]).Count ('still: ' + $still[$i].Klasse + '/' + $still[$i].Verb + ' ' + $i) }
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Sammler (A12 Shell-Hijacking): liest je Verb nur Standardwert und DelegateExecute, jedes Verb genau einmal, ein Fehler kostet nur dieses Verb' -Skript {
    $kw = New-WaechterTestRegistrySchluessel -Name 'RohdatenA12S\Classes'
    $ms = Join-WaechterTestText @('ms-set', 'tings')
    $de = Join-WaechterTestText @('Delegate', 'Execute')
    $np = '"' + ([Environment]::GetFolderPath('System')).TrimEnd('\') + '\notepad.exe" "%1"'
    $cmd = { param([string]$Klasse, [string]$Verb) $kw + '\' + $Klasse + '\shell\' + $Verb + '\command' }
    Set-WaechterTestRegistryWert -Schluessel (& $cmd 'txtfile' 'edit') -Name '' -Wert $np
    Set-WaechterTestRegistryWert -Schluessel (& $cmd 'txtfile' 'open') -Name '' -Wert $np
    Set-WaechterTestRegistryWert -Schluessel (& $cmd $ms 'open') -Name $de -Wert ''
    Set-WaechterTestRegistryWert -Schluessel (& $cmd 'Directory' 'TestEditor') -Name '' -Wert $np
    Set-WaechterTestRegistryWert -Schluessel ($kw + '\Directory\shell\OhneCommand') -Name 'MUIVerb' -Wert 'Test'
    Set-WaechterTestRegistryWert -Schluessel (& $cmd 'TestKlasse' 'open') -Name '' -Wert $np
    $erg = Invoke-TestPersistenzSammler -Bewertung 'Find-PersistenzShellBewertung' `
        -Sammler { param($k) Find-PersistenzShellHijacking -Kontext $k -KlassenWurzel $kw -Klassen @('txtfile', $ms, 'Directory', 'Fehlt') } `
        -Werfen { param($e) [string]::Equals([string]$e.Verb, 'edit', [System.StringComparison]::Ordinal) }
    $soll = @(
        (New-PersistenzShellEintrag -Klasse 'txtfile' -Verb 'edit' -Schluessel (& $cmd 'txtfile' 'edit') -Befehl $np -BefehlArt 'String'),
        (New-PersistenzShellEintrag -Klasse 'txtfile' -Verb 'open' -Schluessel (& $cmd 'txtfile' 'open') -Befehl $np -BefehlArt 'String'),
        (New-PersistenzShellEintrag -Klasse $ms -Verb 'open' -Schluessel (& $cmd $ms 'open') -Befehl '' -BefehlArt '' -Delegate ''),
        (New-PersistenzShellEintrag -Klasse 'Directory' -Verb 'TestEditor' -Schluessel (& $cmd 'Directory' 'TestEditor') -Befehl $np -BefehlArt 'String'))
    Assert-WaechterGleich 4 $erg.Gesehen.Count 'nur Verben mit command-Schluessel in den genannten Klassen, jedes genau einmal'
    for ($i = 0; $i -lt 4; $i++) { Test-TestPersistenzGleicheForm $erg.Gesehen[$i] $soll[$i] ('Verb ' + $i) }
    Test-TestPersistenzEinFehler -Kontext $erg.Kontext -Pruefung 'Persistenz A12 Shell-Hijacking' -Teil (& $cmd 'txtfile' 'edit')
    Assert-WaechterGleich 1 (Get-WaechterElementFehlerTabelle -Kontext $erg.Kontext).Count 'sonst keine Fehler'
    Assert-WaechterGleichExakt (Get-TestPersistenzSortiert @(((& $cmd 'txtfile' 'open') + '|'), ((& $cmd $ms 'open') + '|'))) (Get-TestPersistenzOrte $erg.Funde) 'txtfile/open und die UAC-Klasse wurden trotzdem bewertet'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Bewertung je Eintrag (A13 Konsolen-AutoRun): Lader, getarnte Datei und Registry-Nutzlast Kritisch, sonstiger Befehl Hoch, bekanntes Werkzeug Niedrig' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-a13'
    try {
        $ort = 'HKCU:\Software\WaechterTest\rohdaten-a13\Command Processor'
        $sys = ([Environment]::GetFolderPath('System')).TrimEnd('\')
        $bw = 'Find-PersistenzKonsolenAutoRunBewertung'
        $f = Get-TestPersistenzBewertungFunde $bw (New-PersistenzAutoRunEintrag -Ort $ort -Befehl (Get-TestPersistenzLader -Schluessel ($ort + '\Daten') -Name 'Nichts' -OhneKonsole))
        Assert-WaechterGleich 1 $f.Count 'Lader: ein Fund'
        $a = Get-TestPersistenzFund $f 'Konsolen-AutoRun' 'AutoRun'
        Assert-WaechterGleich 'Kritisch' $a.Schwere 'Lader: Kritisch'
        Assert-WaechterEnthaelt $a.Indikatoren 'konsolen-autorun' 'Lader: Indikator'
        Assert-WaechterGleich 'RegistryWert' $a.Aktion.Typ 'Aktion RegistryWert'
        Assert-WaechterGleichExakt $ort ([string]$a.Aktion.Schluessel) 'Aktion: genau dieser Schluessel'
        Assert-WaechterGleichExakt 'AutoRun' ([string]$a.Aktion.Name) 'Aktion: genau dieser Wert'
        $jpg = New-TestPersistenzPe -Pfad ([System.IO.Path]::Combine($ordner, 'bild.jpg'))
        $ft = Get-TestPersistenzBewertungFunde $bw (New-PersistenzAutoRunEintrag -Ort $ort -Befehl ('"' + $sys + '\rundll32.exe" "' + $jpg + '",Start'))
        Assert-WaechterGleich 'Kritisch' $ft[0].Schwere 'Tarnung: Kritisch'
        Assert-WaechterEnthaelt $ft[0].Indikatoren 'getarnte-programmdatei' 'Tarnung: Indikator'
        $k = New-TestPersistenzKontext
        $leser = New-PersistenzAutoRunEintrag -Ort $ort -Befehl 'echo test'
        [void](Get-PersistenzWertVerfolgen -Kontext $k -Leser $leser -RegWert (New-PersistenzRegWertEintrag -Schluessel ($ort + '\Daten') -Name 'Block' -Wert (Get-TestPersistenzHexBlock)))
        $fk = Get-TestPersistenzBewertungFunde $bw $leser -Kontext $k
        Assert-WaechterGleich 'Kritisch' $fk[0].Schwere 'liest Nutzlast: Kritisch'
        Assert-WaechterEnthaelt $fk[0].Indikatoren 'liest-registry-nutzlast' 'liest Nutzlast: Indikator'
        $exe = New-TestPersistenzPe -Pfad ([System.IO.Path]::Combine($ordner, 'waechtertest-a13.exe'))
        $fm = Get-TestPersistenzBewertungFunde $bw (New-PersistenzAutoRunEintrag -Ort $ort -Befehl ('"' + $exe + '."'))
        Assert-WaechterGleich 'Hoch' $fm[0].Schwere 'mehrdeutiger Name: Hoch (Schwere aus der Bewertung)'
        Assert-WaechterEnthaelt $fm[0].Indikatoren 'mehrdeutiger-name' 'mehrdeutiger Name: Indikator'
        $hoch = @(
            (New-PersistenzAutoRunEintrag -Ort $ort -Befehl 'echo test'),
            (New-PersistenzAutoRunEintrag -Ort $ort -Befehl ('"' + $exe + '"')),
            (New-PersistenzAutoRunEintrag -Ort $ort -Befehl ('"' + [System.IO.Path]::Combine($ordner, 'fehlt.exe') + '"')),
            (New-PersistenzAutoRunEintrag -Ort $ort -Befehl ('echo a' + "`n" + 'echo b') -Art 'MultiString'),
            (New-PersistenzAutoRunEintrag -Ort $ort -Befehl 'echo test' -Name 'autorun'))
        foreach ($e in $hoch) {
            $fh = Get-TestPersistenzBewertungFunde $bw $e
            Assert-WaechterGleich 1 $fh.Count ('ein Fund: ' + $e.Befehl)
            Assert-WaechterGleich 'Hoch' $fh[0].Schwere ('Hoch: ' + $e.Befehl)
            Assert-WaechterGleichExakt ([string]$e.Name) ([string]$fh[0].Aktion.Name) ('Aktion: Wertname wie gelesen (' + $e.Name + ')')
        }
        $niedrig = @(
            (New-PersistenzAutoRunEintrag -Ort $ort -Befehl '"C:\Program Files (x86)\clink\clink.bat" inject --autorun'),
            (New-PersistenzAutoRunEintrag -Ort $ort -Befehl ('%SystemRoot%\System32\doskey.exe /macrofile=' + [System.IO.Path]::Combine($ordner, 'makros.txt')) -Art 'ExpandString'))
        foreach ($e in $niedrig) { Assert-WaechterGleich 'Niedrig' (Get-TestPersistenzBewertungFunde $bw $e)[0].Schwere ('Niedrig: ' + $e.Befehl) }
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'A13 Konsolen-AutoRun: gueltig signiertes Programm aus dem Windows- oder Programme-Ordner ohne Merkmale Mittel, unsigniert oder im Benutzerordner Hoch' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-a13-entscheidung'
    try {
        $ort = 'HKCU:\Software\WaechterTest\rohdaten-a13e\Command Processor'
        $bw = 'Find-PersistenzKonsolenAutoRunBewertung'
        $sys = ([Environment]::GetFolderPath('System')).TrimEnd('\')
        $tA13eExe = New-TestPersistenzPe -Pfad ([System.IO.Path]::Combine($ordner, 'waechtertest-a13e.exe'))
        $np = '"' + $sys + '\notepad.exe"'
        $faelle = @(
            @($np, $true, $false, $false, 'Mittel', 'Windows-Programm, signiert'),
            @($np, $false, $false, $false, 'Hoch', 'Windows-Programm, unsigniert'),
            @(('"' + $tA13eExe + '"'), $true, $true, $false, 'Mittel', 'Programme-Ordner, signiert'),
            @(('"' + $tA13eExe + '"'), $false, $true, $false, 'Hoch', 'Programme-Ordner, unsigniert'),
            @(('"' + $tA13eExe + '"'), $true, $false, $true, 'Hoch', 'Benutzerordner, signiert'),
            @(('"' + $tA13eExe + '."'), $true, $true, $false, 'Hoch', 'mehrdeutiger Name, signiert'))
        $signiertText = 'Das Programm ist gueltig signiert und liegt im Windows- oder Programme-Ordner.'
        foreach ($tA13e in $faelle) {
            $f = & {
                function Get-WaechterSignatur {
                    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad, [switch]$AuchSkripte)
                    $g = [bool]$tA13e[1]; $st = 'Unsigniert'; if ($g) { $st = 'Gueltig' }
                    return [pscustomobject]@{ Pfad = $Pfad; Status = $st; StatusRoh = $null; Signierer = 'CN=Test'; SigniererCN = 'Test'; Aussteller = $null; Typ = $null
                        IstMicrosoft = $false; IstBekannt = $false; IstGueltig = $g; NichtGeprueft = $false; Grund = $null }
                }
                function Test-PersistenzProgrammOrdner { param([AllowNull()][string]$Pfad) return ([bool]$tA13e[2] -and ([string]$Pfad).StartsWith($tA13eExe, [System.StringComparison]::OrdinalIgnoreCase)) }
                function Test-WaechterBenutzerPfad { param([AllowNull()][string]$Pfad) return [bool]$tA13e[3] }
                Get-TestPersistenzBewertungFunde $bw (New-PersistenzAutoRunEintrag -Ort $ort -Befehl $tA13e[0])
            }
            Assert-WaechterGleich 1 $f.Count ($tA13e[5] + ': ein Fund')
            Assert-WaechterGleich $tA13e[4] $f[0].Schwere ($tA13e[5] + ': ' + $tA13e[4])
            Assert-WaechterEnthaelt $f[0].Indikatoren 'konsolen-autorun' ($tA13e[5] + ': Indikator')
            $n = Get-TestPersistenzTextAnzahl $f[0].Beschreibung $signiertText
            if ([string]::Equals([string]$tA13e[4], 'Mittel', [System.StringComparison]::Ordinal)) { Assert-WaechterGleich 1 $n ($tA13e[5] + ': Grund genau einmal') }
            else { Assert-WaechterGleich 0 $n ($tA13e[5] + ': kein Signatur-Grund') }
        }
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Getarnte Programmdatei ist in Active Setup, Anmeldeskript, SilentProcessExit und WMI Kritisch, Indikator und Grund je genau einmal' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-tarnung'
    try {
        $basis = 'HKCU:\Software\WaechterTest\rohdaten-tarnung'
        $sys = ([Environment]::GetFolderPath('System')).TrimEnd('\')
        $jpg = New-TestPersistenzPe -Pfad ([System.IO.Path]::Combine($ordner, 'bild.jpg'))
        $tarn = '"' + $sys + '\' + (Join-WaechterTestText @('run', 'dll32.exe')) + '" "' + $jpg + '",Start'
        $pruefe = {
            param([string]$Fall, $F)
            Test-TestPersistenzAlleGueltig $F
            Assert-WaechterGleich 1 $F.Count ($Fall + ': ein Fund')
            Assert-WaechterGleich 'Kritisch' $F[0].Schwere ($Fall + ': Kritisch')
            $n = 0; foreach ($i in $F[0].Indikatoren) { if ([string]::Equals([string]$i, 'getarnte-programmdatei', [System.StringComparison]::Ordinal)) { $n++ } }
            Assert-WaechterGleich 1 $n ($Fall + ': Indikator genau einmal')
            Assert-WaechterGleich 1 (Get-TestPersistenzTextAnzahl $F[0].Beschreibung 'Getarnte Programmdatei') ($Fall + ': Grund genau einmal')
        }
        & $pruefe 'A15 Active Setup' (Get-TestPersistenzBewertungFunde 'Find-PersistenzActiveSetupBewertung' (New-PersistenzActiveSetupEintrag -Ort ($basis + '\{3C5B1F2A-7D4E-4B6A-9C8D-2E1F0A3B4C5D}') -Befehl $tarn))
        & $pruefe 'A2 Anmeldeskript' (Get-TestPersistenzFunde { Find-PersistenzUmgebungWert -Kontext (New-TestPersistenzKontext) -RegWert (New-PersistenzRegWertEintrag -Schluessel ($basis + '\Environment') -Name 'UserInitMprLogonScript' -Wert $tarn) -Benutzer })
        $k9 = New-TestPersistenzKontext
        & $pruefe 'A9 SilentProcessExit' (Get-TestPersistenzFunde { Find-PersistenzSpeBewertung -Kontext $k9 -Eintrag (New-PersistenzSpeEintrag -Exe 'waechtertest-tarnung.exe' -Ort ($basis + '\Spe\waechtertest-tarnung.exe') -Befehl $tarn -ReportingMode '1') -Ausloeser (Get-PersistenzIfeoAusloeser -Kontext $k9 -Eintraege @()) })
        $wmi = [pscustomobject]@{ CommandLine = @([pscustomobject]@{ Name = 'WaechterTestTarnung'; CommandLineTemplate = $tarn; ExecutablePath = '' }); ActiveScript = @(); Bindungen = @(); Filter = @() }
        & $pruefe 'A8 WMI' (Get-TestPersistenzFunde { Find-PersistenzWmi -Kontext (New-TestPersistenzKontext) -Objekte $wmi })
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'A1 Winlogon: REG_SZ mit Variable, deren Ersetzung genau den Windows-Standard ergibt, ist Niedrig mit Sollwert-Aktion; REG_EXPAND_SZ still' -Skript {
    $ort = 'HKCU:\Software\WaechterTest\rohdaten-a1s\Winlogon'
    $win = ([Environment]::GetFolderPath('Windows')).TrimEnd('\')
    $bw = 'Find-PersistenzWinlogonBewertung'
    $sw = 'weicht nur in der Schreibweise vom Windows-Standard'
    $faelle = @(
        @('Userinit', '%SystemRoot%\system32\userinit.exe,', ($win + '\system32\userinit.exe,')),
        @('Shell', '%windir%\explorer.exe', 'explorer.exe'),
        @('Userinit', ' %SYSTEMROOT%\System32\USERINIT.EXE , ', ($win + '\system32\userinit.exe,')))
    foreach ($t in $faelle) {
        $f = Get-TestPersistenzBewertungFunde $bw (New-PersistenzWinlogonEintrag -Art 'System' -Ort $ort -Name $t[0] -Befehl $t[1] -WertArt 'String')
        Assert-WaechterGleich 1 $f.Count ($t[1] + ': ein Fund')
        Assert-WaechterGleich 'Niedrig' $f[0].Schwere ($t[1] + ': Niedrig')
        Assert-WaechterEnthaelt $f[0].Indikatoren 'winlogon-schreibweise' ($t[1] + ': Indikator')
        foreach ($i in @('winlogon-abweichung', 'ziel-fehlt', 'nicht-auswertbar')) { Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $f[0] $i) ($t[1] + ': ohne ' + $i) }
        Assert-WaechterGleich 1 (Get-TestPersistenzTextAnzahl $f[0].Beschreibung $sw) ($t[1] + ': Grund genau einmal')
        Assert-WaechterGleich 0 (Get-TestPersistenzTextAnzahl $f[0].Beschreibung 'existiert nicht') ($t[1] + ': kein verwaister Eintrag')
        Assert-WaechterGleich 'RegistryWert' $f[0].Aktion.Typ ($t[1] + ': Aktion RegistryWert')
        Assert-WaechterGleichExakt $t[2] ([string]$f[0].Aktion.Sollwert) ($t[1] + ': die Aktion setzt den Standard')
    }
    Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bw (New-PersistenzWinlogonEintrag -Art 'System' -Ort $ort -Name 'Userinit' -Befehl '%SystemRoot%\system32\userinit.exe,' -WertArt 'ExpandString')).Count 'REG_EXPAND_SZ: still'
    foreach ($b in @(('%SystemRoot%\system32\userinit.exe, ' + $win + '\waechtertest-a1s.exe'), ('%SystemRoot%\system32\userinit' + [char]0xFEFF + '.exe,'), '%WAECHTERTEST_A1S_FEHLT%\userinit.exe,')) {
        $fa = Get-TestPersistenzBewertungFunde $bw (New-PersistenzWinlogonEintrag -Art 'System' -Ort $ort -Name 'Userinit' -Befehl $b -WertArt 'String')
        $fall = ConvertTo-WaechterAnzeigeText $b
        Assert-WaechterGleich 1 $fa.Count ('Abweichung: ein Fund (' + $fall + ')')
        Assert-WaechterWahr (Test-TestPersistenzMindestensHoch $fa[0]) ('Abweichung: mind. Hoch, ist ' + $fa[0].Schwere + ' (' + $fall + ')')
        Assert-WaechterEnthaelt $fa[0].Indikatoren 'winlogon-abweichung' ('Abweichung: Indikator (' + $fall + ')')
        Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $fa[0] 'winlogon-schreibweise') ('Abweichung: keine Schreibweise (' + $fall + ')')
    }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'A3 Registry-Breitensuche: dekodiert lesbarer Text ohne Merkmale Niedrig, mit Merkmalen mindestens Mittel, Lader Kritisch; Zufallsdaten Mittel' -Skript {
    $ort = 'HKCU:\Software\WaechterTest\rohdaten-a3b\App'
    $bw = 'Find-PersistenzBreitensucheBewertung'
    $teile = Get-TestPersistenzTeile
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt 700; $i++) { [void]$sb.Append('Write-Output test' + "`r`n") }
    $harmlos = $sb.ToString()
    $versteckt = $teile.Ps + ' ' + (Join-WaechterTestText @('-w', ' hid', 'den -no', 'p')) + ' -c "Write-Output test"'
    $lader = Get-TestPersistenzLader -Schluessel ($ort + '\Daten') -Name 'Block' -OhneKonsole
    $ohne = 'Dekodiert ist es lesbarer Text ohne auffaellige Befehle'
    $mit = 'Der dekodierte Text enthaelt auffaellige Befehle'
    $u8 = [System.Text.Encoding]::UTF8
    $faelle = @(
        @('Base64 (UTF-8) ohne Merkmale', [Convert]::ToBase64String($u8.GetBytes($harmlos)), 'Niedrig', $ohne),
        @('Base64 (UTF-16) ohne Merkmale', [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($harmlos)), 'Niedrig', $ohne),
        @('Hex ohne Merkmale', [BitConverter]::ToString($u8.GetBytes($harmlos)).Replace('-', ''), 'Niedrig', $ohne),
        @('Base64 mit verstecktem Fenster', [Convert]::ToBase64String($u8.GetBytes($harmlos + $versteckt)), 'Mittel', $mit),
        @('Base64 mit Lader', [Convert]::ToBase64String($u8.GetBytes($harmlos + $lader)), 'Kritisch', $mit))
    foreach ($fall in $faelle) {
        $f = Get-TestPersistenzBewertungFunde $bw (New-PersistenzBreitensucheEintrag -Schluessel $ort -Name 'Zustand' -Daten $fall[1])
        Assert-WaechterGleich 1 $f.Count ($fall[0] + ': ein Fund')
        Assert-WaechterGleich $fall[2] $f[0].Schwere ($fall[0] + ': ' + $fall[2])
        Assert-WaechterEnthaelt $f[0].Indikatoren 'registry-blob' ($fall[0] + ': Indikator')
        Assert-WaechterGleich 1 (Get-TestPersistenzTextAnzahl $f[0].Beschreibung $fall[3]) ($fall[0] + ': Grund genau einmal')
        Assert-WaechterGleich 'RegistryWert' $f[0].Aktion.Typ ($fall[0] + ': Aktion RegistryWert')
    }
    $roh = New-Object byte[] 9000; (New-Object System.Random 7).NextBytes($roh)
    $fz = Get-TestPersistenzBewertungFunde $bw (New-PersistenzBreitensucheEintrag -Schluessel $ort -Name 'Zustand' -Daten ([Convert]::ToBase64String($roh)))
    Assert-WaechterGleich 'Mittel' $fz[0].Schwere 'Zufall: Mittel wie bisher'
    Assert-WaechterGleich 0 (Get-TestPersistenzTextAnzahl $fz[0].Beschreibung $ohne) 'Zufall: kein Lesbar-Grund'
    Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bw (New-PersistenzBreitensucheEintrag -Schluessel $ort -Name 'Zustand' -Daten ($u8.GetBytes($harmlos * 6)) -Binaer $true)).Count 'lesbare Binaerdaten: still'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'A3 CLSID: lesbarer Klartext ueber 4096 Zeichen ohne Merkmale Mittel, mit Merkmalen mindestens Hoch, Lader Kritisch; kurzer Klartext still' -Skript {
    $s = 'HKCU:\Software\WaechterTest\rohdaten-a3c\CLSID\{3F2504E0-4F89-11D3-9A0C-0305E82C3301}'
    $bw = 'Find-PersistenzClsidBewertung'
    $teile = Get-TestPersistenzTeile
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt 120; $i++) { [void]$sb.Append('Testobjekt, Zeile ' + $i + ': eine harmlose Beschreibung ohne Befehle. ') }
    $text = $sb.ToString()
    Assert-WaechterWahr ($text.Length -gt 4096) 'Voraussetzung: Klartext ueber 4096 Zeichen'
    $versteckt = $teile.Ps + ' ' + (Join-WaechterTestText @('-w', ' hid', 'den -no', 'p')) + ' -c "Write-Output test"'
    $lader = Get-TestPersistenzLader -Schluessel ($s + '\Daten') -Name 'Block' -OhneKonsole
    $ohne = 'Auffaellige Befehle hat der Waechter darin nicht gefunden'
    $mit = 'Der Text enthaelt auffaellige Befehle'
    $faelle = @(
        @('Klartext ohne Programmverweis', $text, $false, 'Mittel', 'clsid-langer-text', 'clsid-nutzlast', $ohne),
        @('Klartext mit Programmverweis', $text, $true, 'Mittel', 'clsid-langer-text', 'clsid-nutzlast', $ohne),
        @('Klartext ueber 32 KB', ($text * 6), $false, 'Mittel', 'clsid-langer-text', 'clsid-nutzlast', $ohne),
        @('Klartext mit verstecktem Fenster', ($text + $versteckt), $true, 'Hoch', 'clsid-nutzlast', 'clsid-langer-text', $mit),
        @('Klartext mit Lader', ($text + $lader), $true, 'Kritisch', 'clsid-nutzlast', 'clsid-langer-text', $mit))
    foreach ($fall in $faelle) {
        $e = New-PersistenzClsidEintrag -Schluessel $s -Werte @((New-PersistenzRegWertEintrag -Schluessel $s -Name 'Info' -Wert $fall[1])) -HatServer $fall[2]
        $f = Get-TestPersistenzBewertungFunde $bw $e
        Assert-WaechterGleich 1 $f.Count ($fall[0] + ': ein Fund')
        Assert-WaechterGleich $fall[3] $f[0].Schwere ($fall[0] + ': ' + $fall[3])
        Assert-WaechterEnthaelt $f[0].Indikatoren $fall[4] ($fall[0] + ': ' + $fall[4])
        Assert-WaechterFalsch (Test-TestPersistenzHatIndikator $f[0] $fall[5]) ($fall[0] + ': ohne ' + $fall[5])
        Assert-WaechterGleich 1 (Get-TestPersistenzTextAnzahl $f[0].Beschreibung $fall[6]) ($fall[0] + ': Grund genau einmal')
        Assert-WaechterGleich 0 (Get-TestPersistenzTextAnzahl $f[0].Beschreibung 'kodierter Daten') ($fall[0] + ': nicht als kodiert beschrieben')
        Assert-WaechterGleich 'RegistrySchluessel' $f[0].Aktion.Typ ($fall[0] + ': Aktion RegistrySchluessel')
    }
    $eg = New-PersistenzClsidEintrag -Schluessel $s -Werte @((New-PersistenzRegWertEintrag -Schluessel $s -Name 'Info' -Wert $text), (New-PersistenzRegWertEintrag -Schluessel $s -Name 'Block1' -Wert (Get-TestPersistenzHexBlock 60)))
    $fg = Get-TestPersistenzBewertungFunde $bw $eg
    Assert-WaechterGleich 'Hoch' $fg[0].Schwere 'gemischt: Hoch wie bisher'
    Assert-WaechterEnthaelt $fg[0].Indikatoren 'clsid-nutzlast' 'gemischt: clsid-nutzlast'
    Assert-WaechterGleich 0 (Get-TestPersistenzBewertungFunde $bw (New-PersistenzClsidEintrag -Schluessel $s -Werte @((New-PersistenzRegWertEintrag -Schluessel $s -Name 'Info' -Wert $text.Substring(0, 3000))))).Count 'kurzer Klartext: still'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'A12 Shell-Klasse Folder: uac-umgehung nur beim Standardverb mit DelegateExecute (Kritisch), Standardverb mit Befehl Hoch mit shell-umleitung' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-a12-folder'
    try {
        $kw = 'HKCU:\Software\WaechterTest\rohdaten-a12f\Classes'
        $sys = ([Environment]::GetFolderPath('System')).TrimEnd('\')
        $np = '"' + $sys + '\notepad.exe" "%1"'
        $lader = Get-TestPersistenzLader -Schluessel ($kw + '\Daten') -Name 'Block' -OhneKonsole
        $exe = New-TestPersistenzPe -Pfad ([System.IO.Path]::Combine($ordner, 'waechtertest-a12f.exe'))
        $ms = Join-WaechterTestText @('ms-set', 'tings')
        $de = '{11111111-2222-3333-4444-555555555555}'
        $uacText = 'Diese Umleitung im Benutzerprofil ist ein bekannter Trick'
        $ordnerText = 'Beim Oeffnen von Ordnern startet dieses Programm'
        $bw = 'Find-PersistenzShellBewertung'
        $faelle = @(
            @('Folder', 'open', $np, $null, 'Hoch', $false, $true, 0, 1),
            @('Folder', 'open', '', $de, 'Kritisch', $true, $false, 1, 0),
            @('Folder', 'open', $np, '', 'Kritisch', $true, $false, 1, 0),
            @('Folder', 'TestVerb', $lader, $null, 'Hoch', $false, $true, 0, 0),
            @('Folder', 'TestVerb', ('"' + $exe + '" "%V"'), $null, 'Mittel', $false, $true, 0, 0),
            @('Folder', 'TestVerb', $lader, '', 'Hoch', $false, $true, 0, 0),
            @($ms, 'open', 'cmd.exe /c Write-Output test', $null, 'Kritisch', $true, $false, 1, 0))
        foreach ($t in $faelle) {
            $e = New-PersistenzShellEintrag -Klasse $t[0] -Verb $t[1] -Schluessel ($kw + '\' + $t[0] + '\shell\' + $t[1] + '\command') -Befehl $t[2] -BefehlArt 'String' -Delegate $t[3]
            $f = Get-TestPersistenzBewertungFunde $bw $e
            $fall = $t[0] + '/' + $t[1] + ' (Befehl: ' + ([string]$t[2]).Length + ' Zeichen, DelegateExecute: ' + ($null -ne $t[3]) + ')'
            Assert-WaechterGleich 1 $f.Count ($fall + ': ein Fund')
            Assert-WaechterGleich $t[4] $f[0].Schwere ($fall + ': ' + $t[4])
            Assert-WaechterGleich ([bool]$t[5]) (Test-TestPersistenzHatIndikator $f[0] 'uac-umgehung') ($fall + ': uac-umgehung')
            Assert-WaechterGleich ([bool]$t[6]) (Test-TestPersistenzHatIndikator $f[0] 'shell-umleitung') ($fall + ': shell-umleitung')
            Assert-WaechterEnthaelt $f[0].Indikatoren 'shell-hijacking' ($fall + ': shell-hijacking')
            Assert-WaechterGleich $t[7] (Get-TestPersistenzTextAnzahl $f[0].Beschreibung $uacText) ($fall + ': UAC-Text')
            Assert-WaechterGleich $t[8] (Get-TestPersistenzTextAnzahl $f[0].Beschreibung $ordnerText) ($fall + ': Ordner-Text')
        }
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Sammler (A13 Konsolen-AutoRun): liest je Schluessel nur den Wert AutoRun, jeder Wert genau einmal an die Bewertung, ein Fehler kostet nur diesen Wert' -Skript {
    $s1 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA13\CmdA'
    $s2 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA13\CmdB'
    $s3 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA13\CmdC'
    $s4 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA13\CmdD'
    $s5 = New-WaechterTestRegistrySchluessel -Name 'RohdatenA13\CmdE'
    $clink = '"C:\Program Files (x86)\clink\clink.bat" inject --autorun'
    Set-WaechterTestRegistryWert -Schluessel $s1 -Name 'AutoRun' -Wert 'echo test'
    Set-WaechterTestRegistryWert -Schluessel $s2 -Name 'AutoRun' -Wert $clink
    Set-WaechterTestRegistryWert -Schluessel $s3 -Name 'autorun' -Wert '%SystemRoot%\System32\doskey.exe' -Art ExpandString
    Set-WaechterTestRegistryWert -Schluessel $s4 -Name 'AutoRun' -Wert '   '
    Set-WaechterTestRegistryWert -Schluessel $s5 -Name 'Andere' -Wert 'echo test'
    $erg = Invoke-TestPersistenzSammler -Bewertung 'Find-PersistenzKonsolenAutoRunBewertung' `
        -Sammler { param($k) Find-PersistenzKonsolenAutoRun -Kontext $k -Schluessel @($s1, $s2, $s3, $s4, $s5) } `
        -Werfen { param($e) [string]::Equals([string]$e.Ort, $s1, [System.StringComparison]::Ordinal) }
    $soll = @(
        (New-PersistenzAutoRunEintrag -Ort $s1 -Befehl 'echo test' -Art 'String' -Name 'AutoRun'),
        (New-PersistenzAutoRunEintrag -Ort $s2 -Befehl $clink -Art 'String' -Name 'AutoRun'),
        (New-PersistenzAutoRunEintrag -Ort $s3 -Befehl '%SystemRoot%\System32\doskey.exe' -Art 'ExpandString' -Name 'autorun'))
    Assert-WaechterGleich 3 $erg.Gesehen.Count 'nur nicht leere AutoRun-Werte, jeder genau einmal'
    for ($i = 0; $i -lt 3; $i++) { Test-TestPersistenzGleicheForm $erg.Gesehen[$i] $soll[$i] ('Wert ' + $i) }
    Test-TestPersistenzEinFehler -Kontext $erg.Kontext -Pruefung 'Persistenz A13 Konsolen-AutoRun' -Teil ($s1 + '\AutoRun')
    Assert-WaechterGleich 1 (Get-WaechterElementFehlerTabelle -Kontext $erg.Kontext).Count 'sonst keine Fehler'
    Assert-WaechterGleichExakt (Get-TestPersistenzSortiert @(($s2 + '|AutoRun'), ($s3 + '|autorun'))) (Get-TestPersistenzOrte $erg.Funde) 'die anderen Werte wurden trotzdem bewertet'
    $e = New-PersistenzAutoRunEintrag -Ort $s1 -Befehl 'x' -Art 'ExpandString'
    Assert-WaechterGleichExakt 'Konsolen-AutoRun' ([string]$e.Quelle) 'Quelle'
    Assert-WaechterGleichExakt 'AutoRun' ([string]$e.Name) 'Name ohne Angabe'
    Assert-WaechterGleichExakt 'Ja' (Get-PersistenzEintragModus $e) 'REG_EXPAND_SZ: Windows ersetzt genau einmal'
    Assert-WaechterGleichExakt 'Unklar' (Get-PersistenzEintragModus (New-PersistenzAutoRunEintrag -Ort $s1 -Befehl 'x')) 'REG_SZ: beide Lesarten'
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Bekannte Ordner nur ueber GetFolderPath: umgebogenes SystemRoot/windir/ProgramFiles (nur im Prozess) aendert kein Urteil' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-bekannt'
    $t77Alt = @{}
    foreach ($v in @('SystemRoot', 'windir', 'ProgramFiles')) { $t77Alt[$v] = [Environment]::GetEnvironmentVariable($v, [System.EnvironmentVariableTarget]::Process) }
    try {
        $falsch = Join-Path $ordner 'Windows'
        $falschPf = Join-Path $ordner 'Programme'
        foreach ($v in @('SystemRoot', 'windir')) { [Environment]::SetEnvironmentVariable($v, $falsch, [System.EnvironmentVariableTarget]::Process) }
        [Environment]::SetEnvironmentVariable('ProgramFiles', $falschPf, [System.EnvironmentVariableTarget]::Process)
        $echt = ([Environment]::GetFolderPath('Windows')).TrimEnd('\')
        Assert-WaechterFalsch ([string]::Equals($echt, $falsch, [System.StringComparison]::OrdinalIgnoreCase)) 'GetFolderPath liest nicht aus der Umgebung'
        Assert-WaechterWahr (Get-PersistenzWindowsWurzel ($echt + '\explorer.exe')) 'echter Windows-Ordner'
        Assert-WaechterFalsch (Get-PersistenzWindowsWurzel ($falsch + '\explorer.exe')) 'umgebogenes SystemRoot ist nicht der Windows-Ordner'
        Assert-WaechterWahr (Test-PersistenzProgrammOrdner (([Environment]::GetFolderPath('ProgramFiles')).TrimEnd('\') + '\Test\app.exe')) 'echter Programme-Ordner'
        Assert-WaechterFalsch (Test-PersistenzProgrammOrdner ($falschPf + '\Test\app.exe')) 'umgebogenes ProgramFiles ist nicht der Programme-Ordner'
        $wl = New-WaechterTestRegistrySchluessel -Name 'Bekannt\Winlogon'
        Set-WaechterTestRegistryWert -Schluessel $wl -Name 'Userinit' -Wert ($echt + '\system32\userinit.exe,')
        $f = Get-TestPersistenzFunde { Find-PersistenzWinlogon -Kontext (New-TestPersistenzKontext) -BenutzerSchluessel @() -SystemSchluessel @($wl) -SafeBootSchluessel '' }
        Assert-WaechterGleich 0 $f.Count 'echter Userinit bleibt still, auch bei umgebogenem SystemRoot'
        Set-WaechterTestRegistryWert -Schluessel $wl -Name 'Userinit' -Wert ($falsch + '\system32\userinit.exe,')
        $f2 = Get-TestPersistenzFunde { Find-PersistenzWinlogon -Kontext (New-TestPersistenzKontext) -BenutzerSchluessel @() -SystemSchluessel @($wl) -SafeBootSchluessel '' }
        $u = Get-TestPersistenzFund $f2 'Winlogon' 'Userinit'
        Assert-WaechterWahr (Test-TestPersistenzMindestensHoch $u) ('Userinit im umgebogenen Ordner mindestens Hoch, ist ' + $u.Schwere)
        Assert-WaechterEnthaelt $u.Indikatoren 'winlogon-abweichung' 'Abweichung vom Sollwert'
        Assert-WaechterGleichExakt ($echt + '\system32\userinit.exe,') ([string]$u.Aktion.Sollwert) 'Sollwert aus dem echten Windows-Ordner'
        Test-TestPersistenzAlleGueltig $f2
    } finally {
        foreach ($v in $t77Alt.Keys) { [Environment]::SetEnvironmentVariable($v, $t77Alt[$v], [System.EnvironmentVariableTarget]::Process) }
        Remove-WaechterTestOrdner $ordner
    }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Fehler bei einem Run-Wert: die anderen Werte werden bewertet, der Fehler wird mit Element gezaehlt' -Skript {
    $ordner = New-WaechterTestOrdner 'persistenz-elementfehler'
    try {
        $run = New-WaechterTestRegistrySchluessel -Name 'Elementfehler\Run'
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'Kaputt' -Wert ('"' + (Join-Path $ordner 'kaputt.exe') + '"')
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'Verwaist' -Wert ('"' + (Join-Path $ordner 'fehlt\nicht-da.exe') + '"')
        $k = New-TestPersistenzKontext
        $t72Orig = ${function:Find-PersistenzRunWertBewertung}
        $f = & {
            function Find-PersistenzRunWertBewertung {
                param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Eintrag, [AllowNull()][string]$FreigabeSchluessel, [switch]$FreigabeFest)
                if ([string]::Equals([string]$Eintrag.Name, 'Kaputt', [System.StringComparison]::Ordinal)) { throw 'Testfehler mit Absicht' }
                & $t72Orig @PSBoundParameters
            }
            Get-TestPersistenzFunde { Find-PersistenzRunWerte -Kontext $k -Schluessel @($run) -FreigabeSchluessel '' }
        }
        Assert-WaechterGleich 1 $f.Count 'der andere Wert wird trotzdem bewertet'
        Assert-WaechterGleich 'Verwaist' $f[0].Name 'Fund des anderen Werts'
        $tab = Get-WaechterElementFehlerTabelle -Kontext $k
        $eintrag = $null
        foreach ($s in $tab.Keys) { if ($s.EndsWith('|Persistenz A4 Run-Schluessel', [System.StringComparison]::Ordinal)) { $eintrag = $tab[$s] } }
        Assert-WaechterWahr ($null -ne $eintrag) ('Elementfehler gezaehlt (Schluessel: ' + (@($tab.Keys) -join ', ') + ')')
        Assert-WaechterGleich 1 ([int]$eintrag.Anzahl) 'genau ein Fehler'
        Assert-WaechterWahr (([string]$eintrag.Erster).IndexOf('Kaputt', [System.StringComparison]::Ordinal) -ge 0) ('Element genannt: ' + $eintrag.Erster)
        Assert-WaechterWahr (([string]$eintrag.Erster).IndexOf('Testfehler', [System.StringComparison]::Ordinal) -ge 0) ('Meldung genannt: ' + $eintrag.Erster)
        Test-TestPersistenzAlleGueltig $f
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Dokumente-Ordner auf einem Laufwerk, das es im Prozess nicht gibt: Warnung statt Stille, kein Zugriff, Modulordner weiter erkannt' -Skript {
    $t79Lw = Get-WaechterTestFreiesLaufwerk
    $t79Dok = $t79Lw + ':\Dokumente'
    $t79Zugriffe = [System.Collections.Generic.List[string]]::new()
    $t79OrigAttr = ${function:Get-WaechterPfadAttribute}
    $t79OrigLink = ${function:Get-WaechterLinkDaten}
    function Get-PersistenzDokumenteOrdner { return $t79Dok }
    function Get-WaechterPfadAttribute { param([Parameter(Mandatory = $true)][string]$Pfad) $t79Zugriffe.Add($Pfad); return (& $t79OrigAttr -Pfad $Pfad) }
    function Get-WaechterLinkDaten { param([Parameter(Mandatory = $true)][string]$Pfad) $t79Zugriffe.Add($Pfad); return (& $t79OrigLink -Pfad $Pfad) }
    Clear-WaechterNetzwerkCache
    try {
        Assert-WaechterWahr (Test-PersistenzLaufwerkFehlt $t79Dok) 'freier Buchstabe fehlt im Prozess'
        Assert-WaechterWahr (Test-PersistenzLaufwerkFehlt ('\\?\' + $t79Dok)) 'auch in der exakten Form'
        Assert-WaechterFalsch (Test-PersistenzLaufwerkFehlt ([Environment]::SystemDirectory)) 'Systemlaufwerk ist vorhanden'
        foreach ($p in @('', 'Dokumente\x', '\\server.example.invalid\f\x', ([string][char]0x212A + ':\x'), ([string][char]0x131 + ':\x'))) {
            Assert-WaechterFalsch (Test-PersistenzLaufwerkFehlt $p) ('kein Laufwerksbuchstabe: ' + (ConvertTo-WaechterAnzeigeText $p))
        }
        $k = New-TestPersistenzKontext
        $l = Get-PersistenzProfilPfade -Kontext $k
        foreach ($p in $l) { Assert-WaechterFalsch ($p.StartsWith($t79Lw + ':', [System.StringComparison]::OrdinalIgnoreCase)) ('kein Profil vom fehlenden Laufwerk: ' + $p) }
        $warnung = $null
        foreach ($h in (Get-PersistenzZustand -Kontext $k).Hinweise) { if ($h.IndexOf($t79Dok, [System.StringComparison]::Ordinal) -ge 0) { $warnung = $h } }
        Assert-WaechterWahr ($null -ne $warnung) 'Warnung im Log statt Stille'
        Assert-WaechterWahr ($warnung.IndexOf('nicht geprueft', [System.StringComparison]::Ordinal) -ge 0) ('Warnung sagt, was fehlt: ' + $warnung)
        $sysProfil = [System.IO.Path]::Combine([Environment]::SystemDirectory, 'WindowsPowerShell', 'v1.0')
        $gesucht = $false
        foreach ($z in $t79Zugriffe) {
            Assert-WaechterFalsch ($z.IndexOf($t79Lw + ':', [System.StringComparison]::OrdinalIgnoreCase) -ge 0) ('kein Zugriff auf das fehlende Laufwerk: ' + $z)
            if ($z.IndexOf($sysProfil, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { $gesucht = $true }
        }
        Assert-WaechterWahr $gesucht 'Systemprofile werden weiter gesucht'
        $ort = New-WaechterTestRegistrySchluessel -Name 'Umgebung79'
        $std = [pscustomobject]@{ Name = 'PSModulePath'; Wert = ($t79Dok + '\WindowsPowerShell\Modules;' + $t79Dok + '\PowerShell\Modules\'); Schluessel = $ort; Art = 'String' }
        $f = Get-TestPersistenzFunde { Find-PersistenzUmgebungWert -Kontext $k -RegWert $std -Benutzer }
        Assert-WaechterGleich 0 $f.Count 'Standard-Modulordner auf dem fehlenden Laufwerk bleibt still'
        $extra = $t79Lw + ':\Fremd\Modules'
        $fremd = [pscustomobject]@{ Name = 'PSModulePath'; Wert = ($t79Dok + '\WindowsPowerShell\Modules;' + $extra); Schluessel = $ort; Art = 'String' }
        $f2 = Get-TestPersistenzFunde { Find-PersistenzUmgebungWert -Kontext $k -RegWert $fremd -Benutzer }
        Assert-WaechterGleich 1 $f2.Count 'zusaetzlicher Modulordner wird gemeldet'
        Assert-WaechterEnthaelt $f2[0].Indikatoren 'psmodulepath-benutzer' 'Indikator'
        Assert-WaechterWahr ($f2[0].Beschreibung.IndexOf($extra, [System.StringComparison]::Ordinal) -ge 0) 'der zusaetzliche Ordner wird genannt'
        Assert-WaechterFalsch ($f2[0].Beschreibung.IndexOf(($t79Dok + '\WindowsPowerShell'), [System.StringComparison]::Ordinal) -ge 0) 'der Standardordner nicht'
        Test-TestPersistenzAlleGueltig $f2
    } finally { Clear-WaechterNetzwerkCache }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Invoke-WaechterPersistenz ruft jede Quelle einzeln auf: ein Fehler kostet nur diese Quelle' -Skript {
    $t72Quellen = @('Find-PersistenzLadeketten', 'Find-PersistenzWinlogon', 'Find-PersistenzUmgebung', 'Find-PersistenzClsidNutzlast',
        'Find-PersistenzRunWerte', 'Find-PersistenzKonsolenAutoRun', 'Find-PersistenzProfile', 'Find-PersistenzOrdnerUmleitung',
        'Find-PersistenzAutostartOrdner', 'Find-PersistenzAufgaben', 'Find-PersistenzComHijacking', 'Find-PersistenzShellHijacking',
        'Find-PersistenzIfeo', 'Find-PersistenzDllInjektion', 'Find-PersistenzSystemerweiterungen', 'Find-PersistenzDienste',
        'Find-PersistenzWmi', 'Find-PersistenzActiveSetup', 'Find-PersistenzKorrelation', 'Find-PersistenzRegistryBreitensuche')
    $t72Werfen = [string[]]@('Find-PersistenzKonsolenAutoRun', 'Find-PersistenzOrdnerUmleitung', 'Find-PersistenzComHijacking')
    $t72Aufrufe = [System.Collections.Generic.List[string]]::new()
    $t72Stub = {
        param([psobject]$Kontext, [int]$BudgetMs)
        $t72Name = $MyInvocation.MyCommand.Name
        $t72Aufrufe.Add($t72Name)
        if ([Array]::IndexOf($t72Werfen, $t72Name) -ge 0) { throw ('Testfehler mit Absicht in ' + $t72Name) }
    }
    $vorher = $script:WaechterPruefFehler.Count
    try {
        & {
            foreach ($q in $t72Quellen) { Set-Item -LiteralPath ('function:local:' + $q) -Value $t72Stub }
            $f = @(Invoke-WaechterPersistenz -Kontext (New-TestPersistenzKontext))
            Assert-WaechterGleich 0 $f.Count 'die Stubs liefern keine Funde'
        }
        Assert-WaechterGleichExakt ($t72Quellen -join ',') ($t72Aufrufe -join ',') 'jede Quelle genau einmal, in der festen Reihenfolge (auch nach einem Fehler)'
        $neu = [System.Collections.Generic.List[string]]::new()
        for ($i = $vorher; $i -lt $script:WaechterPruefFehler.Count; $i++) { $neu.Add([string]$script:WaechterPruefFehler[$i].Pruefung) }
        Assert-WaechterGleichExakt 'Persistenz A13 Konsolen-AutoRun,Persistenz A5 Ordner-Umleitung,Persistenz A12 COM-Hijacking' ($neu -join ',') 'je Fehler genau ein Pruef-Fehler mit dem Namen der Quelle'
    } finally {
        while ($script:WaechterPruefFehler.Count -gt $vorher) { $script:WaechterPruefFehler.RemoveAt($script:WaechterPruefFehler.Count - 1) }
    }
    foreach ($q in $t72Quellen) {
        $echt = [string](Get-Item -LiteralPath ('function:' + $q)).ScriptBlock
        Assert-WaechterFalsch ($echt.IndexOf('t72Aufrufe', [System.StringComparison]::Ordinal) -ge 0) ('Stub bleibt lokal: ' + $q)
    }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Profil-Muster aus Bruchstuecken: Muster unveraendert (SHA-256), gleiche Erkennung' -Skript {
    $mu = Get-PersistenzMuster
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        foreach ($paar in @(@('ProfilIex', '8fd95fb820be09638746ba2644031dd9a1620471d2586f397270ffc8cf4c7fa7'), @('ProfilGefahr', '2100798081cd42d0bb08a04c101d9b6e39221f0154e010ec46b60c4b2dea0290'))) {
            $h = ([System.BitConverter]::ToString($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($mu[$paar[0]].ToString())))).Replace('-', '').ToLowerInvariant()
            Assert-WaechterGleichExakt $paar[1] $h ($paar[0] + ': Muster unveraendert')
            Assert-WaechterGleich ([int]$mu.ProfilWerkzeug.Options) ([int]$mu[$paar[0]].Options) ($paar[0] + ': Optionen wie bei den anderen Mustern')
        }
    } finally { $sha.Dispose() }
    $lang = Join-WaechterTestText @('Invoke-', 'Expression')
    $kurz = Join-WaechterTestText @('i', 'ex')
    Assert-WaechterWahr ($mu.ProfilIex.IsMatch('x | ' + $kurz)) 'kurze Form'
    Assert-WaechterWahr ($mu.ProfilIex.IsMatch('x | ' + $lang.ToLowerInvariant())) 'lange Form, ohne Gross-/Kleinschreibung'
    foreach ($n in @('msiexec.exe /i x.msi', 'iexplore.exe', 'Write-Output test')) { Assert-WaechterFalsch ($mu.ProfilIex.IsMatch($n)) ('kein Treffer: ' + $n) }
    $harmlos = @(('oh-my-posh init pwsh | ' + $lang), ('(& starship init powershell) | ' + $kurz))
    $bleibt = @(
        ('oh-my-posh init pwsh --config https://example.invalid/t.json | ' + $lang),
        ('conda hook | ' + $kurz + ' # ' + (Join-WaechterTestText @('down', 'load', 'string'))),
        ('zoxide init powershell | ' + $kurz + ' # ' + (Join-WaechterTestText @('web', 'client'))),
        ('zoxide init powershell ' + (Join-WaechterTestText @('-e', 'nc ')) + ('QUJD' * 6) + ' | ' + $kurz),
        ('starship init | ' + $kurz + ' # ' + (Join-WaechterTestText @('from', 'base64'))),
        ($lang + ' $befehl'),
        'Write-Output test')
    $rest = Get-PersistenzProfilBereinigt -Text ((@($harmlos) + @($bleibt)) -join "`n")
    foreach ($h in $harmlos) { Assert-WaechterWahr ($rest.IndexOf($h, [System.StringComparison]::Ordinal) -lt 0) 'harmlose Init-Zeile entfernt' }
    $i = 0
    foreach ($b in $bleibt) { $i++; Assert-WaechterWahr ($rest.IndexOf($b, [System.StringComparison]::Ordinal) -ge 0) ('Zeile ' + $i + ' bleibt zur Bewertung') }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Keine vollstaendigen Schadcode-Zeilen im Klartext (Persistenz.ps1, Test-Persistenz.ps1)' -Skript {
    $rx = { param([string[]]$Teile) return [System.Text.RegularExpressions.Regex]::new(($Teile -join ''), [System.Text.RegularExpressions.RegexOptions]'IgnoreCase, CultureInvariant') }
    $ix = & $rx @('(?:\bi', 'ex\b|invoke-', 'expression)')
    $lad = & $rx @('(?:\.down', 'load(?:string|data|file)\s*\(|(?:invoke-', 'webrequest|\biw', 'r|invoke-', 'restmethod|\bir', 'm|start-', 'bitstransfer)\s+[^\s|)\]]|new-object\s+(?:system\.)?net\.', 'web', 'client)')
    $wc = & $rx @('net\.', 'web', 'client')
    $dl = & $rx @('\.down', 'load(?:string|data|file)\s*\(')
    $b64 = & $rx @('frombase', '64string\s*\(')
    $lade = & $rx @('(?:\bi', 'ex\s*\(|invoke-', 'expression\s*\(|\|\s*i', 'ex\b|\|\s*invoke-', 'expression\b|assembly\]::lo', 'ad\s*\()')
    $einzeln = [ordered]@{
        'Kodierter Befehl'    = (& $rx @('(?:^|\s)-e(?:n(?:c(?:o(?:d(?:e(?:d(?:c(?:o(?:m(?:m(?:a(?:n(?:d)?)?)?)?)?)?)?)?)?)?)?)?)?\s+[A-Za-z0-9+/]{4', '0,}={0,2}'))
        'AMSI-Umgehung'       = (& $rx @('(?:ams', 'iutils|ams', 'iinitfailed|ams', 'iscanbuffer|ams', 'icontext)'))
        'certutil-Download'   = (& $rx @('certu', 'til(?:\.exe)?\b.*(?:-urlca', 'che|-verifyc', 'tl).*https?:'))
        'mshta-Fernskript'    = (& $rx @('msh', 'ta(?:\.exe)?\b.*(?:https?:|javas', 'cript:|vbsc', 'ript:)'))
        'regsvr32-Fernskript' = (& $rx @('regsv', 'r32(?:\.exe)?\b.*/i:\s*https?:'))
        'bitsadmin-Download'  = (& $rx @('bitsad', 'min(?:\.exe)?\b.*/trans', 'fer\b.*https?:'))
        'Credential-Dump'     = (& $rx @('(?:sekur', 'lsa::|invoke-mimi', 'katz|lsadu', 'mp::)'))
    }
    $gruppen = @(
        (& $rx @('\bi', 'ex\b|invoke-', 'expression|scriptblock\]::cre', 'ate|assembly\]::lo', 'ad')),
        (& $rx @('down', 'load(?:string|file|data)|web', 'client|invoke-', 'webrequest|invoke-', 'restmethod|start-', 'bitstransfer')),
        (& $rx @('from', 'base64|encoded', 'command|(?:^|[\s''"|(])[-/]e', '(?:nc?)?\s')),
        (& $rx @('am', 'si(?:utils|initfailed|scanbuffer|context)')))
    $treffer = [System.Collections.Generic.List[string]]::new()
    foreach ($datei in @([System.IO.Path]::Combine($script:WaechterWurzel, 'modules', 'Persistenz.ps1'), [System.IO.Path]::Combine($script:TestOrdner, 'Test-Persistenz.ps1'))) {
        $zeilen = [System.IO.File]::ReadAllText($datei) -split "`r?`n"
        $kurzname = [System.IO.Path]::GetFileName($datei)
        for ($i = 0; $i -lt $zeilen.Length; $i++) {
            $z = $zeilen[$i]
            $fenster = $z; if ($i + 1 -lt $zeilen.Length) { $fenster = $z + ' ' + $zeilen[$i + 1] }
            $kat = [System.Collections.Generic.List[string]]::new()
            if ($ix.IsMatch($fenster) -and $lad.IsMatch($fenster)) { $kat.Add('Download+Ausfuehren') }
            if ($wc.IsMatch($fenster) -and $dl.IsMatch($fenster)) { $kat.Add('WebClient-Download') }
            if ($b64.IsMatch($z) -and $lade.IsMatch($z)) { $kat.Add('Base64-Ausfuehrung') }
            foreach ($k in $einzeln.Keys) { if ($einzeln[$k].IsMatch($z)) { $kat.Add($k) } }
            $n = 0; foreach ($g in $gruppen) { if ($g.IsMatch($z)) { $n++ } }
            if ($n -ge 2) { $kat.Add('Stichwoerter aus ' + $n + ' Gruppen') }
            if ($kat.Count -gt 0) { $treffer.Add($kurzname + ':' + ($i + 1) + ' ' + ($kat -join ', ')) }
        }
    }
    Assert-WaechterGleich 0 $treffer.Count ('Zeilen mit vollstaendigem Muster (nur Ort und Kategorie): ' + ($treffer -join '; '))
}

function Get-TestPersistenzZuHoch {
    param([AllowEmptyCollection()][object]$Funde, [string]$Hoechstens = 'Info')
    $zuviel = New-Object System.Collections.Generic.List[string]
    foreach ($f in $Funde) {
        if ((Get-WaechterSchwereRang $f.Schwere) -gt (Get-WaechterSchwereRang $Hoechstens)) { $zuviel.Add($f.Kategorie + ' ' + $f.Ort + ' ' + $f.Name + ' = ' + $f.Schwere) }
    }
    return ($zuviel -join '; ')
}

$script:TestPersistenzRunOnce = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce'
$script:TestPersistenzBekannt = '^(?:OneDrive|BraveSoftware Update|Steam|Spotify|SecurityHealth|RtkAudUService|msedge_cleanup_\{[0-9A-Fa-f-]{36}\})$'

function Get-TestPersistenzNppBefehl {
    return (Join-WaechterTestText @('"C:\Windows\system32\WindowsPowerShell\v1.0\power', 'shell.exe" -NoProfile -NonInteractive -Window', 'Style Hid', 'den -Execution',
        'Policy By', 'pass -Command "$p = (Get-Item', 'Property -LiteralPath ''HKLM:\SOFTWARE\Notepad++'' -Name ContextMenuFolder).ContextMenuFolder.TrimEnd(''\''); ',
        'Add-AppxPackage -Path (Join-Path $p ''NppShell.msix'') -ExternalLocation $p; Remove-ItemProperty -LiteralPath ''HKLM:\SOFTWARE\Notepad++'' -Name ContextMenuFolder -ErrorAction SilentlyContinue"'))
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Fehlalarme: echte Winlogon-, Run- und RunOnce-Eintraege, Umgebung (nur lesend)' -Skript {
    $k = New-TestPersistenzKontext
    $fw = Get-TestPersistenzFunde { Find-PersistenzWinlogon -Kontext $k -BenutzerSchluessel @() }
    Assert-WaechterGleich '' (Get-TestPersistenzZuHoch $fw 'Info') 'Winlogon (HKLM) und SafeBoot sind Standard'
    $fu = Get-TestPersistenzFunde { Find-PersistenzUmgebung -Kontext $k }
    Assert-WaechterGleich 0 $fu.Count ('echte Umgebungsvariablen: ' + (Get-TestPersistenzZuHoch $fu 'Info'))
    foreach ($e in (Get-PersistenzRunEintraege)) {
        $f = Get-TestPersistenzFunde { Find-PersistenzRunWertBewertung -Kontext $k -Eintrag $e }
        if ($e.Name -match $script:TestPersistenzBekannt) {
            Assert-WaechterGleich '' (Get-TestPersistenzZuHoch $f 'Info') ('bekanntes Programm ' + $e.Name)
        } elseif ($e.Name -eq 'RegisterNppShell') {
            Assert-WaechterGleich 1 $f.Count 'Notepad++ RunOnce'
            Assert-WaechterGleich 'Info' $f[0].Schwere 'Notepad++ hoechstens Info'
            Assert-WaechterGleich 'npp-shell' $f[0].Whitelist 'zentrale Whitelist'
        }
        Test-TestPersistenzAlleGueltig $f
    }
    $npp = Get-PersistenzEintrag -Quelle 'RunOnce' -Ort $script:TestPersistenzRunOnce -Name 'RegisterNppShell' -Befehl (Get-TestPersistenzNppBefehl)
    $fn = Get-TestPersistenzFunde { Find-PersistenzRunWertBewertung -Kontext $k -Eintrag $npp -FreigabeSchluessel '' -FreigabeFest }
    Assert-WaechterGleich 1 $fn.Count 'Notepad++ (aufgezeichnet)'
    Assert-WaechterGleich 'Info' $fn[0].Schwere 'Notepad++ (aufgezeichnet) Info'
    Assert-WaechterGleich 'npp-shell' $fn[0].Whitelist 'Notepad++ (aufgezeichnet) Whitelist'
    $edge = @(
        @('msedge_cleanup_{6E047675-CC92-4451-81BC-F9FAFDD4DE99}', '"C:\Program Files (x86)\Microsoft\EdgeWebView\Application\158.0.4370.61\Installer\setup.exe" --msedgewebview --delete-old-versions --system-level --verbose-logging --on-logon'),
        @('msedge_cleanup_{EE1E3EB3-BDA0-4326-8588-8598869CFBB4}', '"C:\Program Files (x86)\Microsoft\Copilot\Application\158.0.4370.61\Installer\setup.exe" --mscopilot --channel=stable --delete-old-versions --system-level --verbose-logging --on-logon')
    )
    foreach ($paar in $edge) {
        $e = Get-PersistenzEintrag -Quelle 'RunOnce' -Ort $script:TestPersistenzRunOnce -Name $paar[0] -Befehl $paar[1]
        $fe = Get-TestPersistenzFunde { Find-PersistenzRunWertBewertung -Kontext $k -Eintrag $e -FreigabeSchluessel '' -FreigabeFest }
        Assert-WaechterGleich '' (Get-TestPersistenzZuHoch $fe 'Info') ('Edge-Aufraeumen ' + $paar[0])
    }
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Fehlalarme: NetTrace-Aufgabe, Dienste, WMI, Active Setup (nur lesend)' -Skript {
    $k = New-TestPersistenzKontext
    $nt = $null
    try { $nt = Get-ScheduledTask -TaskPath '\Microsoft\Windows\NetTrace\' -TaskName 'GatherNetworkInfo' -ErrorAction Stop } catch { $nt = $null }
    if ($null -ne $nt) {
        $ft = Get-TestPersistenzFunde { Find-PersistenzAufgabeVerdacht -Kontext $k -Aufgabe $nt }
        Assert-WaechterGleich '' (Get-TestPersistenzZuHoch $ft 'Info') 'NetTrace-Aufgabe hoechstens Info'
        foreach ($x in $ft) { Assert-WaechterGleich 'nettrace-gathernetworkinfo' $x.Whitelist 'NetTrace ueber die zentrale Whitelist' }
    }
    $namen = @('WinDefend', 'WdNisSvc', 'MDCoreSvc', 'Steam Client Service')
    $gepruefte = 0
    foreach ($d in (Get-WaechterDienstListe -Kontext $k)) {
        if ($namen -notcontains [string]$d.Name) { continue }
        $gepruefte++
        $fd = Get-TestPersistenzFunde { Find-PersistenzDienstVerdacht -Kontext $k -Dienst $d }
        Assert-WaechterGleich 0 $fd.Count ('Dienst ' + $d.Name + ': ' + (Get-TestPersistenzZuHoch $fd 'Info'))
    }
    Assert-WaechterWahr ($gepruefte -ge 1) 'mindestens ein bekannter Dienst gelesen'
    $fw = Get-TestPersistenzFunde { Find-PersistenzWmi -Kontext $k }
    Assert-WaechterGleich '' (Get-TestPersistenzZuHoch $fw 'Info') 'WMI-Abonnements'
    $fs = Get-TestPersistenzFunde { Find-PersistenzActiveSetup -Kontext $k }
    Assert-WaechterGleich '' (Get-TestPersistenzZuHoch $fs 'Niedrig') 'Active Setup'
    $fc = Get-TestPersistenzFunde { Find-PersistenzShellHijacking -Kontext $k }
    Assert-WaechterGleich 0 $fc.Count ('Shell-Klassen: ' + (Get-TestPersistenzZuHoch $fc 'Info'))
}

Register-WaechterTest -Gruppe 'Persistenz' -Name 'Echter Lauf (normal und -Schnell): Laufzeit, Vertrag, keine Fehlalarme' -Skript {
    $fehlerVorher = $script:WaechterPruefFehler.Count
    $laeufe = @(@('normal', $false, 20000), @('Schnell', $true, 10000))
    foreach ($lauf in $laeufe) {
        $k = New-WaechterKontext -Modus Scan -Schnell:([bool]$lauf[1]) -KeineFragen
        $uhr = [System.Diagnostics.Stopwatch]::StartNew()
        $f = Get-TestPersistenzFunde { Invoke-WaechterPersistenz -Kontext $k }
        $ms = $uhr.ElapsedMilliseconds
        Assert-WaechterWahr ($ms -lt [int]$lauf[2] * $script:TestZeitfaktor) ('Laufzeit ' + $lauf[0] + ': ' + $ms + ' ms (Ziel unter ' + ([int]$lauf[2] * $script:TestZeitfaktor) + ' ms)')
        $ids = New-Object 'System.Collections.Generic.HashSet[string]'
        foreach ($x in $f) {
            Assert-WaechterFund -Fund $x -Modul 'Persistenz'
            Assert-WaechterWahr ($ids.Add([string]$x.Id)) ('doppelte Id ' + $x.Id)
            if ($x.Ort -match '\\WaechterTest\\') { continue }
            if ($x.Name -match $script:TestPersistenzBekannt -or @('WinDefend', 'WdNisSvc', 'MDCoreSvc', 'Steam Client Service', 'SCM Event Log Filter', 'SCM Event Log Consumer') -contains [string]$x.Name) {
                Assert-WaechterGleich 'Info' $x.Schwere ('bekannter Eintrag ' + $x.Name)
            }
            if ($x.Name -eq 'RegisterNppShell') { Assert-WaechterGleich 'npp-shell' $x.Whitelist 'Notepad++ ueber die Whitelist' }
            if ($x.Name -eq 'GatherNetworkInfo') { Assert-WaechterGleich 'Info' $x.Schwere 'NetTrace-Aufgabe' }
        }
    }
    $neu = New-Object System.Collections.Generic.List[string]
    for ($i = $fehlerVorher; $i -lt $script:WaechterPruefFehler.Count; $i++) { $neu.Add([string]$script:WaechterPruefFehler[$i].Pruefung + ': ' + [string]$script:WaechterPruefFehler[$i].Fehler) }
    Assert-WaechterGleich 0 $neu.Count ('abgebrochene Einzelpruefungen: ' + ($neu -join ' | '))
}
