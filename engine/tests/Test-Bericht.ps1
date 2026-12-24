function New-TestBerichtKontext {
    param([string]$Modus = 'Scan', [AllowNull()][object]$IstAdmin = $true, [string]$Computer = 'TEST-PC', [switch]$MitDefender)
    return [pscustomobject]@{
        Version = '1.0.0'; Modus = $Modus; IstAdmin = $IstAdmin; Tage = 30; Schnell = $false; MitDefender = [bool]$MitDefender
        ProjektPfade = [string[]]@('C:\Projekte\Beispiel'); Startzeit = [datetime]::new(2026, 12, 6, 4, 12, 30)
        Computername = $Computer; Benutzername = 'tester'; Windows = 'Windows 10 Pro 22H2'
    }
}

function New-TestBerichtFund {
    param(
        [string]$Schwere = 'Mittel', [string]$Titel = 'Testfund', [string]$Modul = 'Persistenz',
        [string]$Wert = 'C:\Programme\Beispiel\werkzeug.exe --start', [string]$Ort = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
        [string]$Id = 'PERS-0000000000000001', [string]$AktionTyp = 'RegistryWert', [string]$Whitelist = '',
        [AllowNull()][object]$Indikatoren = $null, [AllowNull()][hashtable]$Zusatz = $null
    )
    $f = [ordered]@{
        Id = $Id; Modul = $Modul; Kategorie = 'Autostart'; Schwere = $Schwere; Titel = $Titel; Beschreibung = 'Beschreibung des Testfunds.'
        Ort = $Ort; Name = 'Beispiel'; Wert = $Wert; Empfehlung = 'Pruefe, ob das Programm bekannt ist.'; Zeile = $null
        Indikatoren = $Indikatoren; Aktion = @{ Typ = $AktionTyp }; Zeit = '2026-12-06T04:12:31'; SchwereRang = 0; Punkte = 5
        Whitelist = $Whitelist; Daten = @{}
    }
    if ($null -ne $Zusatz) { foreach ($k in $Zusatz.Keys) { $f[$k] = $Zusatz[$k] } }
    return [pscustomobject]$f
}

function Read-TestBerichtXml {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $streng = [System.Text.UTF8Encoding]::new($false, $true)
    $text = $streng.GetString([System.IO.File]::ReadAllBytes($Pfad))
    $einst = [System.Xml.XmlReaderSettings]::new()
    $einst.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $einst.XmlResolver = $null
    $leser = [System.Xml.XmlReader]::Create([System.IO.StringReader]::new($text.Replace('<!DOCTYPE html>', '')), $einst)
    try {
        $doc = [System.Xml.XmlDocument]::new()
        $doc.XmlResolver = $null
        $doc.Load($leser)
    } finally { $leser.Dispose() }
    return , $doc
}

function Get-TestBerichtAnzahl {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text, [Parameter(Mandatory = $true)][string]$Teil)
    $n = 0; $p = 0
    while ($true) {
        $p = $Text.IndexOf($Teil, $p, [System.StringComparison]::Ordinal)
        if ($p -lt 0) { break }
        $n++; $p += $Teil.Length
    }
    return $n
}

function Assert-TestBerichtSicher {
    param([Parameter(Mandatory = $true)]$Xml)
    Assert-WaechterGleich 1 $Xml.SelectNodes('//script').Count 'genau ein script'
    Assert-WaechterGleich 1 $Xml.SelectNodes('//style').Count 'genau ein style'
    Assert-WaechterGleich 0 $Xml.SelectNodes('//@*[starts-with(translate(local-name(), "ON", "on"), "on")]').Count 'keine on*-Attribute'
    Assert-WaechterGleich 0 $Xml.SelectNodes('//@style').Count 'keine style-Attribute'
    Assert-WaechterGleich 0 $Xml.SelectNodes('//@src').Count 'keine src-Attribute'
    Assert-WaechterGleich 0 $Xml.SelectNodes('//*[local-name()="link" or local-name()="img" or local-name()="iframe" or local-name()="object" or local-name()="embed" or local-name()="base" or local-name()="form" or local-name()="textarea"]').Count 'keine nachladenden oder fremden Elemente'
    foreach ($h in $Xml.SelectNodes('//@href')) {
        $w = $h.Value
        $ok = $w.StartsWith('#') -or ($w -ceq [string]$script:WaechterGitHub) -or ($w -ceq ('mailto:' + $script:WaechterEmail))
        Assert-WaechterWahr $ok ('nur eigene Links: ' + $w)
    }
}

Register-WaechterTest -Gruppe 'Bericht' -Name 'Grundstruktur: wohlgeformt, CSP-Hashes, keine externen Ressourcen, Fusszeile, Reihenfolge' -Skript {
    . (Join-Path $script:WaechterWurzel 'modules\Bericht.ps1')
    $ordner = New-WaechterTestOrdner 'bericht-struktur'
    try {
        $funde = [System.Collections.Generic.List[object]]::new()
        $funde.Add((New-TestBerichtFund -Schwere 'Info' -Titel 'Info-Fund' -Id 'SYS-0000000000000003' -Modul 'System'))
        $funde.Add((New-TestBerichtFund -Schwere 'Kritisch' -Titel 'Kritischer Fund' -Id 'PERS-0000000000000001'))
        $funde.Add((New-TestBerichtFund -Schwere 'Hoch' -Titel 'Hoher Fund' -Id 'PERS-0000000000000002' -Whitelist 'regel-beispiel' -AktionTyp 'Keine'))
        $module = @([ordered]@{ Name = 'Persistenz'; Status = 'fertig'; DauerMs = 850; Anzahl = 2; Fehler = $null; PruefFehler = 0 })
        $ziel = Join-Path $ordner 'Bericht.html'
        $r = New-WaechterBericht -Funde $funde.ToArray() -Kontext (New-TestBerichtKontext) -Module $module -DauerMs 12345 -JsonPfad (Join-Path $ordner 'Bericht.json') -HtmlPfad $ziel
        Assert-WaechterGleich $ziel $r 'Rueckgabe = HtmlPfad'
        $bytes = [System.IO.File]::ReadAllBytes($ziel)
        Assert-WaechterWahr ($bytes[0] -eq 0x3C) 'UTF-8 ohne BOM, Datei beginnt mit <'
        $html = [System.Text.Encoding]::UTF8.GetString($bytes)
        Assert-WaechterWahr $html.StartsWith('<!DOCTYPE html>') 'DOCTYPE'
        Assert-WaechterWahr $html.Contains('<html lang="de">') 'lang=de'
        $cs = $html.IndexOf('<meta charset="utf-8"/>', [System.StringComparison]::Ordinal)
        Assert-WaechterWahr ($cs -ge 0 -and $cs -lt 1024) 'meta charset in den ersten 1024 Bytes'
        $x = Read-TestBerichtXml $ziel
        Assert-TestBerichtSicher $x
        $csp = $x.SelectSingleNode('//meta[@http-equiv="Content-Security-Policy"]').GetAttribute('content')
        $css = $x.SelectSingleNode('//style').InnerText
        $js = $x.SelectSingleNode('//script').InnerText
        $sha = [System.Security.Cryptography.SHA256]::Create()
        try {
            $hCss = [Convert]::ToBase64String($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($css)))
            $hJs = [Convert]::ToBase64String($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($js)))
        } finally { $sha.Dispose() }
        Assert-WaechterWahr $csp.Contains("default-src 'none'") 'CSP default-src none'
        Assert-WaechterWahr $csp.Contains("style-src 'sha256-$hCss'") 'CSP style-Hash passt'
        Assert-WaechterWahr $csp.Contains("script-src 'sha256-$hJs'") 'CSP script-Hash passt'
        Assert-WaechterFalsch $csp.Contains('unsafe') 'CSP ohne unsafe-*'
        Assert-WaechterWahr ($js.IndexOfAny([char[]]@('<', '>', '&')) -lt 0) 'Skript ohne < > &'
        Assert-WaechterFalsch $js.Contains('innerHTML') 'Skript ohne innerHTML'
        $titelText = $x.SelectSingleNode('//title').InnerText
        Assert-WaechterGleich ('Scan - Bericht vom 06.12.2026 04:12 (TEST-PC) - ' + $script:WaechterProdukt) $titelText 'title: Berichtsart, Datum, Computer, Produktname aus Common'
        $fuss = $x.SelectSingleNode('//footer')
        Assert-WaechterWahr ($null -ne $fuss) 'footer vorhanden'
        foreach ($teil in @($script:WaechterCreator, $script:WaechterGitHub, $script:WaechterEmail, ('Engine-Version ' + $script:WaechterVersion), 'Erstellt am ')) {
            Assert-WaechterWahr $fuss.InnerText.Contains($teil) ('Fusszeile enthaelt ' + $teil)
        }
        foreach ($teil in @('--af-brand:#D6005C', '--af-bg:#F2F3F6', 'prefers-color-scheme:dark', '--af-bg:#111318', '@media print', 'Bahnschrift')) {
            Assert-WaechterWahr $css.Contains($teil) ('CSS enthaelt ' + $teil)
        }
        foreach ($teil in @('shadow', 'uppercase', 'gradient', 'glow')) { Assert-WaechterFalsch $css.Contains($teil) ('CSS ohne ' + $teil) }
        Assert-WaechterFalsch $html.Contains('&#183;') 'keine Mittelpunkt-Ketten'
        $pk = $html.IndexOf('Kritischer Fund', [System.StringComparison]::Ordinal)
        $ph = $html.IndexOf('Hoher Fund', [System.StringComparison]::Ordinal)
        $pin = $html.IndexOf('Info-Fund', [System.StringComparison]::Ordinal)
        Assert-WaechterWahr ($pk -ge 0 -and $pk -lt $ph -and $ph -lt $pin) 'Reihenfolge Kritisch, Hoch, Info'
        $details = $x.SelectNodes('//details')
        Assert-WaechterGleich 3 $details.Count 'drei Funde'
        Assert-WaechterGleich 'open' $details[0].GetAttribute('open') 'Kritisch aufgeklappt'
        Assert-WaechterGleich 'open' $details[1].GetAttribute('open') 'Hoch aufgeklappt'
        Assert-WaechterGleich '' $details[2].GetAttribute('open') 'Info zugeklappt'
        Assert-WaechterGleich 1 $x.SelectNodes('//span[@class="bek"]').Count 'ein Fund als Bekannt markiert'
        Assert-WaechterWahr $details[1].InnerXml.Contains('class="bek"') 'Bekannt beim Whitelist-Fund'
        Assert-WaechterWahr $html.Contains('Quarant&#228;ne') 'Quarantaene-Hinweis'
        Assert-WaechterWahr $html.Contains('Men&#252; 3') 'Hinweis auf Menue 3'
        Assert-WaechterGleich 3 (Get-TestBerichtAnzahl $html '<span>Gefunden 06.12.2026 04:12:31</span>') 'Fundzeit deutsch formatiert'
        Assert-WaechterWahr ($null -ne $x.SelectSingleNode('//section[@id="zusammenfassung"]')) 'Zusammenfassung'
        Assert-WaechterWahr ($null -ne $x.SelectSingleNode('//section[@id="module"]')) 'Modultabelle'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Bericht' -Name 'Kodierung: script-Tag, Attribut-Ausbruch und Apostroph in allen Feldern' -Skript {
    . (Join-Path $script:WaechterWurzel 'modules\Bericht.ps1')
    $ordner = New-WaechterTestOrdner 'bericht-kodierung'
    try {
        $skript = Join-WaechterTestText @('<scr', 'ipt>alert(1)</scr', 'ipt>')
        $ausbruch = Join-WaechterTestText @('" on', 'mouseover="alert(2)')
        $apo = "O'Brien"
        $p = $skript + $ausbruch + $apo + ' & <b>fett</b> <a href="https://example.invalid/">x</a>'
        $zusatz = @{ Kategorie = $p; Name = $p; Beschreibung = $p; Empfehlung = $p; Zeit = $p; Punkte = $p; Zeile = $p; Sha256 = $p; Signatur = $p; Signierer = $p; Dateityp = $p }
        $f = New-TestBerichtFund -Schwere 'Hoch' -Titel $p -Modul $p -Wert $p -Ort $p -Id $p -AktionTyp $p -Whitelist $p -Indikatoren ([string[]]@($p, 'zweiter')) -Zusatz $zusatz
        $kontext = New-TestBerichtKontext -Modus $p -Computer $p
        $kontext.Benutzername = $p; $kontext.Windows = $p; $kontext.ProjektPfade = [string[]]@($p)
        $module = @([ordered]@{ Name = $p; Status = $p; DauerMs = 1; Anzahl = 1; Fehler = $p; PruefFehler = 1 })
        $ziel = Join-Path $ordner 'kodierung.html'
        $r = New-WaechterBericht -Funde @($f) -Kontext $kontext -Module $module -JsonPfad ('C:\x\' + $p + '.json') -HtmlPfad $ziel
        Assert-WaechterGleich $ziel $r 'Bericht geschrieben'
        $html = [System.IO.File]::ReadAllText($ziel)
        $x = Read-TestBerichtXml $ziel
        Assert-TestBerichtSicher $x
        Assert-WaechterGleich 0 $x.SelectNodes('//b[.="fett"]').Count 'kein eingeschleustes Element'
        Assert-WaechterFalsch $html.Contains($skript) 'script-Tag nie roh'
        Assert-WaechterFalsch $html.Contains('<b>fett') 'HTML nie roh'
        Assert-WaechterFalsch $html.Contains($ausbruch) 'Attribut-Ausbruch nie roh'
        Assert-WaechterFalsch $html.Contains($apo) 'Apostroph nie roh'
        Assert-WaechterFalsch $html.Contains('example.invalid/"') 'Link aus Fundinhalt nie als Attribut'
        $kodiert = '&lt;script&gt;alert(1)&lt;/script&gt;&quot; onmouseover=&quot;alert(2)O&#39;Brien &amp; &lt;b&gt;fett&lt;/b&gt;'
        $anzahl = Get-TestBerichtAnzahl $html $kodiert
        Assert-WaechterWahr ($anzahl -ge 25) ('kodierte Nutzlast in allen Feldern, gefunden: ' + $anzahl)
        Assert-WaechterWahr $x.SelectSingleNode('//title').InnerText.Contains($skript) 'title zeigt die Nutzlast nur als Text'
        $pua = [string][char]0xE000
        $g = New-TestBerichtFund -Schwere 'Mittel' -Titel ('A' + $pua + 'B') -Modul 'Persistenz' -Wert ('x' + $pua + $pua + 'y')
        $ziel2 = Join-Path $ordner 'trenner.html'
        [void](New-WaechterBericht -Funde @($g) -Kontext (New-TestBerichtKontext) -HtmlPfad $ziel2)
        $html2 = [System.IO.File]::ReadAllText($ziel2)
        Assert-WaechterWahr $html2.Contains('<span class="ti">A' + $pua + 'B</span>') 'Titel vollstaendig'
        Assert-WaechterWahr $html2.Contains('<dt>Modul</dt><dd>Persistenz</dd>') 'Modul nicht verschoben'
        Assert-WaechterWahr $html2.Contains('<pre class="w">x' + $pua + $pua + 'y</pre>') 'Wert vollstaendig'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Bericht' -Name 'Trojan Source: Bidi-, Nullbreiten- und Steuerzeichen werden sichtbar' -Skript {
    . (Join-Path $script:WaechterWurzel 'modules\Bericht.ps1')
    $ordner = New-WaechterTestOrdner 'bericht-unsichtbar'
    try {
        $z = { param([int]$Code) [string][char]$Code }
        $tags = [char]::ConvertFromUtf32(0xE0041) + [char]::ConvertFromUtf32(0xE0042) + [char]::ConvertFromUtf32(0xE0043)
        $teile = [System.Collections.Generic.List[string]]::new()
        $teile.Add('admin' + (& $z 0x202E) + 'gnp.exe')
        $teile.Add("`n" + 'a' + (& $z 0x200B) + 'b')
        $teile.Add("`n" + (& $z 0x2066) + 'isoliert' + (& $z 0x2069))
        $teile.Add("`n" + 'bom' + (& $z 0xFEFF) + 'esc' + (& $z 0x1B) + 'nul' + (& $z 0x0) + 'cr' + (& $z 0x0D) + 'ende')
        $teile.Add("`n" + 'tag' + $tags)
        $teile.Add("`n" + 'halb' + (& $z 0xD800) + 'x')
        $teile.Add("`n" + 'sichtbar' + (' ' * 200) + 'versteckt-teil')
        $teile.Add("`n" + 'tabs' + ("`t" * 40) + 'nach-tabs')
        $teile.Add("`n" + 'nbsp' + (& $z 0xA0) + 'x')
        $teile.Add("`n" + 'common<U+200B>marke')
        $wert = [string]::Join('', $teile.ToArray())
        $f = New-TestBerichtFund -Schwere 'Kritisch' -Titel ('Titel' + (& $z 0x202E) + 'kehrt') -Wert $wert
        $ziel = Join-Path $ordner 'unsichtbar.html'
        $r = New-WaechterBericht -Funde @($f) -Kontext (New-TestBerichtKontext) -HtmlPfad $ziel
        Assert-WaechterGleich $ziel $r 'Bericht geschrieben'
        $x = Read-TestBerichtXml $ziel
        Assert-TestBerichtSicher $x
        $html = [System.IO.File]::ReadAllText($ziel)
        foreach ($code in @(0x202E, 0x200B, 0x2066, 0x2069, 0xFEFF, 0x1B, 0x0, 0x0D, 0xA0, 0xD800, 0xDB40, 0xFFFD)) {
            Assert-WaechterWahr ($html.IndexOf([char]$code) -lt 0) ('kein rohes Zeichen U+' + $code.ToString('X4'))
        }
        foreach ($marke in @('[U+202E]', '[U+200B]', '[U+2066]', '[U+2069]', '[U+FEFF]', '[U+001B]', '[U+0000]', '[U+000D]', '[U+D800]', '[U+00A0]', '[Tag-Zeichen&#215;3: &quot;ABC&quot;]')) {
            Assert-WaechterWahr $html.Contains($marke) ('Marke ' + $marke)
        }
        Assert-WaechterWahr $html.Contains('title="RLO (Bidi-&#220;berschreibung rechts-nach-links)">[U+202E]</span><span class="hid">gnp.exe</span>') 'RLO benannt, Rest der Zeile hervorgehoben'
        Assert-WaechterWahr $html.Contains('<span class="ti">Titel<span class="mk" title="RLO (Bidi-&#220;berschreibung rechts-nach-links)">[U+202E]</span><span class="hid">kehrt</span></span>') 'RLO im Titel'
        Assert-WaechterWahr $html.Contains('>200 Leerzeichen</span><span class="hid">versteckt-teil</span>') 'Leerzeichen-Polster sichtbar, Rest hervorgehoben'
        Assert-WaechterWahr $html.Contains('>40 Tabulatoren</span><span class="hid">nach-tabs</span>') 'Tab-Polster sichtbar'
        Assert-WaechterWahr $html.Contains('<span class="mq" title="NBSP (gesch&#252;tztes Leerzeichen)">[U+00A0]</span>') 'NBSP als leise Marke'
        Assert-WaechterWahr $html.Contains('common<span class="mk" title="ZWSP (Leerzeichen ohne Breite)">[U+200B]</span>') 'Common-Marke umgesetzt'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Bericht' -Name '0 Funde: Ansicht "Keine verdaechtigen Funde" (leere Liste und $null)' -Skript {
    . (Join-Path $script:WaechterWurzel 'modules\Bericht.ps1')
    $ordner = New-WaechterTestOrdner 'bericht-leer'
    try {
        $varianten = [ordered]@{ 'leer.html' = @(); 'null.html' = $null }
        foreach ($name in $varianten.Keys) {
            $ziel = Join-Path $ordner $name
            $r = New-WaechterBericht -Funde $varianten[$name] -Kontext (New-TestBerichtKontext) -Module @() -HtmlPfad $ziel
            Assert-WaechterGleich $ziel $r ('Bericht geschrieben: ' + $name)
            $x = Read-TestBerichtXml $ziel
            Assert-TestBerichtSicher $x
            $html = [System.IO.File]::ReadAllText($ziel)
            Assert-WaechterWahr ($null -ne $x.SelectSingleNode('//section[@id="keine-funde"]')) 'Ansicht ohne Funde'
            Assert-WaechterGleich 'Keine verd' ($x.SelectSingleNode('//h2[@id="t-zus"]').InnerText.Substring(0, 10)) 'Hauptaussage im Statusband'
            Assert-WaechterGleich 1 (Get-TestBerichtAnzahl $html 'Keine verd&#228;chtigen Funde') 'Hauptaussage nur einmal'
            Assert-WaechterWahr $html.Contains('nichts Verd&#228;chtiges gefunden. Du musst nichts tun.') 'nichts zu tun'
            Assert-WaechterGleich 0 $x.SelectNodes('//details').Count 'keine Fund-Details'
            Assert-WaechterWahr ($null -eq $x.SelectSingleNode('//*[@id="filter"]')) 'keine Filterleiste'
            Assert-WaechterWahr $html.Contains('class="karte band gut"') 'Statusband ohne Befund'
            Assert-WaechterWahr ($null -ne $x.SelectSingleNode('//footer')) 'Fusszeile'
        }
        $module = @([ordered]@{ Name = 'System'; Status = 'fehler'; DauerMs = 10; Anzahl = 0; Fehler = 'Zugriff verweigert'; PruefFehler = 0 })
        $ziel = Join-Path $ordner 'fehler.html'
        [void](New-WaechterBericht -Funde @() -Kontext (New-TestBerichtKontext) -Module $module -HtmlPfad $ziel)
        $html = [System.IO.File]::ReadAllText($ziel)
        Assert-WaechterFalsch $html.Contains('Du musst nichts tun') 'kein Entwarnungssatz bei Modulfehler'
        Assert-WaechterWahr $html.Contains('Ein Modul hat einen Fehler gemeldet') 'Hinweis auf Modulfehler'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Bericht' -Name '10 000 Funde: unter 3 s, Groesse begrenzt, nichts aufgeklappt' -Skript {
    . (Join-Path $script:WaechterWurzel 'modules\Bericht.ps1')
    $ordner = New-WaechterTestOrdner 'bericht-10k'
    try {
        $schweren = @('Kritisch', 'Hoch', 'Mittel', 'Mittel', 'Niedrig', 'Niedrig', 'Info', 'Info', 'Info', 'Info')
        $module = @('Persistenz', 'System', 'Projekte', 'Bibliotheken')
        $ind = [string[]]@('benutzerpfad', 'autostart', 'unsigniert')
        $rlo = [string][char]0x202E
        $liste = [System.Collections.Generic.List[object]]::new()
        for ($i = 0; $i -lt 10000; $i++) {
            $wert = '"C:\Users\tester\AppData\Roaming\Beispiel\werkzeug' + $i + '.exe" --start --log "C:\Temp\log' + $i + '.txt" & echo <ok>'
            if ($i % 100 -eq 0) { $wert = $wert + $rlo + 'gnp.exe' }
            $liste.Add([pscustomobject]@{
                Id = ('PERS-{0:x16}' -f $i); Modul = $module[$i % 4]; Kategorie = 'Autostart'; Schwere = $schweren[$i % 10]
                Titel = ('Autostart-Eintrag ' + $i); Beschreibung = 'Ein Programm wird bei jeder Anmeldung gestartet.'
                Ort = ('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run\Eintrag' + $i); Name = ('Werkzeug' + $i); Wert = $wert
                Empfehlung = 'Pruefe, ob das Programm bekannt ist.'; Zeile = $null; Indikatoren = $ind; Aktion = @{ Typ = 'RegistryWert' }
                Zeit = '2026-12-06T04:00:00'; Punkte = ($i % 40); Whitelist = $null
            })
        }
        $funde = $liste.ToArray()
        $kontext = New-TestBerichtKontext
        [void](New-WaechterBericht -Funde @($funde[0]) -Kontext $kontext -HtmlPfad (Join-Path $ordner 'aufwaermen.html'))
        $ziel = Join-Path $ordner 'gross.html'
        $uhr = [System.Diagnostics.Stopwatch]::StartNew()
        $r = New-WaechterBericht -Funde $funde -Kontext $kontext -DauerMs 98765 -HtmlPfad $ziel
        $uhr.Stop()
        Assert-WaechterGleich $ziel $r 'Bericht geschrieben'
        $ms = $uhr.ElapsedMilliseconds
        $mb = [System.IO.FileInfo]::new($ziel).Length / 1MB
        Assert-WaechterWahr ($ms -lt 3000) ('10 000 Funde in ' + $ms + ' ms (Ziel: unter 3000 ms)')
        Assert-WaechterWahr ($mb -lt 25) ('Dateigroesse ' + $mb.ToString('0.0') + ' MB (Ziel: unter 25 MB)')
        $html = [System.IO.File]::ReadAllText($ziel)
        Assert-WaechterGleich 10000 (Get-TestBerichtAnzahl $html '<details class="f ') 'alle Funde im Bericht'
        Assert-WaechterGleich 10000 (Get-TestBerichtAnzahl $html '</details>') 'jedes details geschlossen'
        Assert-WaechterGleich 0 (Get-TestBerichtAnzahl $html 'open="open"') 'bei vielen Funden nichts aufgeklappt'
        Assert-WaechterGleich 100 (Get-TestBerichtAnzahl $html 'title="RLO (Bidi-&#220;berschreibung rechts-nach-links)">[U+202E]</span>') 'jede RLO-Marke'
        Assert-WaechterWahr ($html.IndexOf([char]0x202E) -lt 0) 'kein rohes RLO'
        Assert-WaechterWahr $html.Contains('>Bibliotheken</option>') 'Modulfilter mit Bibliotheken'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Bericht' -Name '1-MB-Wert: Anzeige gekappt, Hinweis auf JSON, keine halben Zeichen' -Skript {
    . (Join-Path $script:WaechterWurzel 'modules\Bericht.ps1')
    $ordner = New-WaechterTestOrdner 'bericht-1mb'
    try {
        $emoji = [char]::ConvertFromUtf32(0x1F600)
        $wert = ('w' * 3999) + $emoji + ('z' * (1048576 - 4001))
        $ort = 'C:\' + ('o' * 1993) + '<U+200B>' + ('p' * 100)
        $indikatoren = [System.Collections.Generic.List[string]]::new()
        for ($i = 1; $i -le 40; $i++) { $indikatoren.Add('indikator-' + $i) }
        $f = New-TestBerichtFund -Schwere 'Hoch' -Titel ('T' * 500) -Wert $wert -Ort $ort -Indikatoren $indikatoren.ToArray() -Zusatz @{ Beschreibung = ('b' * 5000); Empfehlung = ('e' * 5000) }
        Assert-WaechterGleich 1048576 $f.Wert.Length 'Testwert ist 1 MB lang'
        $ziel = Join-Path $ordner 'gross-wert.html'
        $r = New-WaechterBericht -Funde @($f) -Kontext (New-TestBerichtKontext) -HtmlPfad $ziel
        Assert-WaechterGleich $ziel $r 'Bericht geschrieben'
        $laenge = [System.IO.FileInfo]::new($ziel).Length
        Assert-WaechterWahr ($laenge -lt 100KB) ('Datei klein trotz 1-MB-Wert: ' + $laenge + ' Bytes')
        $x = Read-TestBerichtXml $ziel
        $html = [System.IO.File]::ReadAllText($ziel)
        Assert-WaechterWahr $html.Contains('[gek&#252;rzt, 1.048.576 Zeichen gesamt &#8211; voller Wert im JSON-Bericht]') 'Kapp-Hinweis mit Gesamtlaenge'
        $pre = $x.SelectSingleNode('//pre').InnerText
        Assert-WaechterWahr $pre.StartsWith(('w' * 3999) + ' ' + [char]0x2026) 'Schnitt vor dem Emoji (Ersatzzeichenpaar nicht getrennt)'
        Assert-WaechterFalsch $html.Contains('[U+D83D]') 'keine Marke fuer ein halbes Emoji'
        Assert-WaechterWahr ($html.IndexOf([char]0xFFFD) -lt 0) 'kein Ersatzzeichen U+FFFD'
        Assert-WaechterWahr $html.Contains(('o' * 20) + '<span class="cut"> &#8230; [gek&#252;rzt, 2.104 Zeichen gesamt &#8211; voller Text im JSON-Bericht]</span>') 'Ort vor der Common-Marke gekappt'
        Assert-WaechterFalsch $html.Contains('&lt;U+2') 'keine angeschnittene Common-Marke'
        Assert-WaechterGleich 31 $x.SelectNodes('//ul[@class="ind"]/li').Count '30 Indikatoren plus Hinweis'
        Assert-WaechterWahr $html.Contains('<li class="mehr">+10 weitere</li>') 'Rest als +10 weitere'
        Assert-WaechterWahr ($html.Contains('indikator-30</li>') -and -not $html.Contains('indikator-31</li>')) 'genau die ersten 30 Indikatoren'
        Assert-WaechterWahr $html.Contains('<span class="ti">' + ('T' * 200) + '<span class="cut">&#8230;</span></span>') 'Titel auf 200 Zeichen gekappt'
        Assert-WaechterWahr $html.Contains(('b' * 2000) + '<span class="cut"> &#8230; [gek&#252;rzt, 5.000 Zeichen gesamt') 'Beschreibung auf 2000 Zeichen gekappt'
        Assert-WaechterWahr $html.Contains(('e' * 2000) + '<span class="cut"> &#8230; [gek&#252;rzt, 5.000 Zeichen gesamt') 'Empfehlung auf 2000 Zeichen gekappt'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Bericht' -Name 'Zielpfade mit Umlauten, Leerzeichen und [Klammern]: anlegen, ueberschreiben, relativ' -Skript {
    . (Join-Path $script:WaechterWurzel 'modules\Bericht.ps1')
    $ordner = New-WaechterTestOrdner 'bericht-pfade'
    try {
        $ue = [string][char]0x00DC; $ae = [string][char]0x00E4; $ss = [string][char]0x00DF
        $unter = Join-Path $ordner ($ue + 'ber Gr' + $ae + $ss + 'e [Test] (1)')
        $ziel = Join-Path $unter ('Bericht [1] ' + $ae + '.html')
        $f = New-TestBerichtFund -Schwere 'Mittel'
        $r = New-WaechterBericht -Funde @($f) -Kontext (New-TestBerichtKontext -Computer 'ERSTER-PC') -HtmlPfad $ziel
        Assert-WaechterGleich $ziel $r 'Rueckgabe: voller Pfad'
        Assert-WaechterWahr ([System.IO.File]::Exists($ziel)) 'Datei existiert, Ordner angelegt'
        $r2 = New-WaechterBericht -Funde @($f) -Kontext (New-TestBerichtKontext -Computer 'ZWEITER-PC') -HtmlPfad $ziel
        Assert-WaechterGleich $ziel $r2 'Rueckgabe beim Ueberschreiben'
        $html = [System.IO.File]::ReadAllText($ziel)
        Assert-WaechterWahr ($html.Contains('ZWEITER-PC') -and -not $html.Contains('ERSTER-PC')) 'Inhalt ersetzt'
        Push-Location -LiteralPath $unter
        try { $r3 = New-WaechterBericht -Funde @() -Kontext (New-TestBerichtKontext) -HtmlPfad 'relativ [2].html' } finally { Pop-Location }
        $erwartet = Join-Path $unter 'relativ [2].html'
        Assert-WaechterGleich $erwartet $r3 'relativer Pfad gilt ab dem aktuellen Ordner'
        Assert-WaechterWahr ([System.IO.File]::Exists($erwartet)) 'relative Datei existiert'
        Assert-WaechterGleich 0 ([System.IO.Directory]::GetFiles($unter, '*.tmp')).Length 'keine .tmp-Reste'
        Assert-WaechterGleich 2 ([System.IO.Directory]::GetFiles($unter)).Length 'genau zwei Berichte'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Bericht' -Name 'Fehlerfall: ungueltiger Zielpfad liefert $null statt einer Ausnahme' -Skript {
    . (Join-Path $script:WaechterWurzel 'modules\Bericht.ps1')
    $ordner = New-WaechterTestOrdner 'bericht-fehler'
    try {
        $datei = Join-Path $ordner 'datei.txt'
        [System.IO.File]::WriteAllText($datei, 'x')
        $r1 = New-WaechterBericht -Funde @() -Kontext (New-TestBerichtKontext) -HtmlPfad (Join-Path $datei 'bericht.html')
        Assert-WaechterWahr ($null -eq $r1) 'Elternpfad ist eine Datei'
        $r2 = New-WaechterBericht -Funde @() -Kontext (New-TestBerichtKontext) -HtmlPfad (Join-Path $ordner 'ungueltig|name.html')
        Assert-WaechterWahr ($null -eq $r2) 'ungueltiges Zeichen im Namen'
        $r3 = New-WaechterBericht -Funde @() -Kontext (New-TestBerichtKontext) -HtmlPfad $ordner
        Assert-WaechterWahr ($null -eq $r3) 'Ziel ist ein Ordner'
        Assert-WaechterGleich 1 ([System.IO.Directory]::GetFiles($ordner)).Length 'nichts zusaetzlich angelegt'
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Bericht' -Name 'Complete Scan und Bibliotheken-Felder (SHA-256, Signatur), Kopf, Modultabelle, Filter' -Skript {
    . (Join-Path $script:WaechterWurzel 'modules\Bericht.ps1')
    $ordner = New-WaechterTestOrdner 'bericht-komplett'
    try {
        $hash = 'ab' * 32
        $bib = New-TestBerichtFund -Schwere 'Mittel' -Modul 'Bibliotheken' -Id 'BIB-00000000000000aa' -AktionTyp 'Datei' -Titel 'Unsignierte DLL' -Ort 'C:\Users\tester\source\repos\App\lib\helfer.dll' -Zusatz @{ Sha256 = $hash; Signatur = 'Gueltig'; Signierer = 'Beispiel GmbH'; Dateityp = 'PE32+' }
        $bekannt = New-TestBerichtFund -Schwere 'Niedrig' -Modul 'Projekte' -Id 'PROJ-00000000000000bb' -AktionTyp 'Keine' -Whitelist 'regel-x'
        $kontext = New-TestBerichtKontext -Modus 'KomplettScan' -IstAdmin 'False' -MitDefender
        $module = @(
            [ordered]@{ Name = 'Projekte'; Status = 'fertig'; DauerMs = 65000; Anzahl = 1; Fehler = $null; PruefFehler = 1 },
            [ordered]@{ Name = 'Bibliotheken'; Status = 'fehler'; DauerMs = 3720000; Anzahl = 1; Fehler = 'Defender nicht erreichbar'; PruefFehler = 3 }
        )
        $ziel = Join-Path $ordner 'komplett.html'
        $r = New-WaechterBericht -Funde @($bib, $bekannt) -Kontext $kontext -Module $module -DauerMs 3785000 -HtmlPfad $ziel
        Assert-WaechterGleich $ziel $r 'Bericht geschrieben'
        $x = Read-TestBerichtXml $ziel
        Assert-TestBerichtSicher $x
        $html = [System.IO.File]::ReadAllText($ziel)
        Assert-WaechterWahr $x.SelectSingleNode('//title').InnerText.StartsWith('Complete Scan') 'title beginnt mit Complete Scan'
        Assert-WaechterWahr ($x.SelectSingleNode('//h1').InnerText -ceq 'Complete Scan') 'Ueberschrift Complete Scan'
        Assert-WaechterWahr $html.Contains('<dd>Complete Scan, mit Windows Defender</dd>') 'Modus im Kopf (ohne Tage)'
        Assert-WaechterFalsch $html.Contains('30 Tage') 'keine Tage beim Complete Scan'
        Assert-WaechterWahr $html.Contains('<dt>Administratorrechte</dt><dd>Nein</dd>') 'Administratorrechte Nein (auch aus Text)'
        Assert-WaechterWahr $html.Contains('ohne Administratorrechte') 'Admin-Hinweis'
        Assert-WaechterWahr $html.Contains('<span class="st st-ok">Fertig</span>') 'Modulstatus fertig'
        Assert-WaechterWahr $html.Contains('<span class="st st-fe">Fehler</span>') 'Modulstatus Fehler'
        Assert-WaechterWahr $html.Contains('>1 min 05 s<') 'Dauer in Minuten'
        Assert-WaechterWahr $html.Contains('>1 h 02 min<') 'Dauer in Stunden'
        Assert-WaechterWahr $html.Contains('Defender nicht erreichbar<br/>3 Einzelpr&#252;fungen fehlgeschlagen') 'Fehler und Einzelpruefungen (Mehrzahl)'
        Assert-WaechterWahr $html.Contains('<td class="fe">1 Einzelpr&#252;fung fehlgeschlagen</td>') 'Einzelpruefung (Einzahl)'
        Assert-WaechterFalsch $html.Contains('(en)') 'keine Klammer-Mehrzahl'
        Assert-WaechterWahr $html.Contains('Ein Modul hat einen Fehler gemeldet') 'Statusband nennt den Modulfehler'
        Assert-WaechterWahr $html.Contains('<dt>SHA-256</dt><dd><code class="hash">' + $hash + '</code><button type="button" class="kopie" hidden="hidden"') 'SHA-256 in Monospace mit Kopier-Knopf'
        Assert-WaechterWahr $html.Contains('<dt>Signatur</dt><dd>G&#252;ltig</dd>') 'Signatur lesbar'
        Assert-WaechterWahr $html.Contains('<dt>Signierer</dt><dd>Beispiel GmbH</dd>') 'Signierer'
        Assert-WaechterWahr $html.Contains('<dt>Dateityp</dt><dd>PE32+</dd>') 'Dateityp'
        Assert-WaechterGleich 1 $x.SelectNodes('//code[@class="hash"]').Count 'SHA-256 nur beim Fund mit Hash'
        $details = $x.SelectNodes('//details')
        Assert-WaechterGleich '1' $details[0].GetAttribute('data-a') 'Fund mit Aktion Datei'
        Assert-WaechterGleich '' $details[1].GetAttribute('data-a') 'bekannter Fund ohne Aktion'
        Assert-WaechterWahr $html.Contains('>Bibliotheken</option>') 'Modulfilter mit Bibliotheken'
        Assert-WaechterWahr $html.Contains('<button type="button" class="chip" data-s="alle" aria-pressed="true">') 'Chip Alle aktiv'
        Assert-WaechterWahr $html.Contains('<div class="filter" id="filter" hidden="hidden" role="search">') 'Filterleiste ohne Skript verborgen'
        foreach ($paar in @(@('Scan', 'Scan', '<dd>Scan, 30 Tage</dd>'), @('ProjektScan', 'Projekt-Scan', '<dd>Projekt-Scan</dd>'))) {
            $zp = Join-Path $ordner ($paar[0] + '.html')
            [void](New-WaechterBericht -Funde @() -Kontext (New-TestBerichtKontext -Modus $paar[0]) -HtmlPfad $zp)
            Assert-WaechterWahr ((Read-TestBerichtXml $zp).SelectSingleNode('//h1').InnerText -ceq $paar[1]) ('Ueberschrift fuer ' + $paar[0])
            Assert-WaechterWahr ([System.IO.File]::ReadAllText($zp).Contains($paar[2])) ('Modus-Zeile fuer ' + $paar[0] + ': Tage nur beim Scan')
        }
    } finally { Remove-WaechterTestOrdner $ordner }
}

Register-WaechterTest -Gruppe 'Bericht' -Name 'ConvertTo-BerichtHtml: Entities, Klartext, Markenbudget' -Skript {
    . (Join-Path $script:WaechterWurzel 'modules\Bericht.ps1')
    $ein = Join-WaechterTestText @('<a href="x">', "'", ' & ', '</a>')
    Assert-WaechterWahr ((ConvertTo-BerichtHtml $ein) -ceq '&lt;a href=&quot;x&quot;&gt;&#39; &amp; &lt;/a&gt;') 'fuenf Zeichen kodiert'
    Assert-WaechterWahr ((ConvertTo-BerichtHtml $null) -ceq '') 'null ergibt leeren Text'
    $rlo = [string][char]0x202E
    $k = ConvertTo-BerichtHtml -Text ('a' + $rlo + 'b') -Klartext
    Assert-WaechterWahr ($k -ceq 'a[U+202E]b') ('Klartext ohne Elemente: ' + $k)
    $k = ConvertTo-BerichtHtml -Text ('x' + (' ' * 12) + 'y') -Klartext
    Assert-WaechterWahr ($k -ceq 'x[12 Leerzeichen]y') ('Klartext Leerzeichen: ' + $k)
    $muster = ([string][char]0x200B + [string][char]0x200C) * 15000
    $uhr = [System.Diagnostics.Stopwatch]::StartNew()
    $aus = ConvertTo-BerichtHtmlListe -Texte ([string[]]@($muster, $muster))
    $uhr.Stop()
    Assert-WaechterGleich 2 $aus.Length 'zwei Ergebnisse'
    $alles = $aus[0] + $aus[1]
    Assert-WaechterWahr ($alles.IndexOf([char]0x200B) -lt 0 -and $alles.IndexOf([char]0x200C) -lt 0) 'kein rohes unsichtbares Zeichen'
    Assert-WaechterWahr $alles.Contains('[unsichtbar]') 'Ersatzmarke nach dem Budget'
    Assert-WaechterWahr ($uhr.ElapsedMilliseconds -lt 5000) ('60 000 unsichtbare Zeichen in ' + $uhr.ElapsedMilliseconds + ' ms')
}
