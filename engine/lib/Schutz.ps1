$script:WaechterFundIdMuster = '^[A-Za-z0-9-]{1,80}\z'

function Test-WaechterFundIdFormat {
    param([AllowNull()][AllowEmptyString()][string]$Id)
    if ([string]::IsNullOrEmpty($Id)) { return $false }
    return [regex]::IsMatch($Id, $script:WaechterFundIdMuster)
}

function Test-WaechterTextBekannt {
    param([AllowNull()][AllowEmptyString()][string]$Text, [AllowNull()][object]$Erlaubt)
    if ([string]::IsNullOrEmpty($Text) -or $null -eq $Erlaubt) { return $false }
    foreach ($e in $Erlaubt) { if ([string]::Equals([string]$e, $Text, [System.StringComparison]::OrdinalIgnoreCase)) { return $true } }
    return $false
}

function New-WaechterFundSammlung {
    return [pscustomobject]@{
        Liste = [System.Collections.Generic.List[object]]::new()
        Index = [System.Collections.Generic.Dictionary[string,int]]::new([System.StringComparer]::OrdinalIgnoreCase)
    }
}

function Get-WaechterFundInhalt {
    param([Parameter(Mandatory = $true)][psobject]$Fund)
    $trenner = [string][char]0
    $zeile = ''
    if ($null -ne $Fund.Zeile) { $zeile = [string]$Fund.Zeile }
    return (([string]$Fund.Modul).ToLowerInvariant() + $trenner + [string]$Fund.Kategorie + $trenner + ([string]$Fund.Ort).ToLowerInvariant() +
        $trenner + [string]$Fund.Name + $trenner + $zeile + $trenner + [string]$Fund.Wert)
}

function Send-WaechterFundEreignisEinmal {
    param([Parameter(Mandatory = $true)][psobject]$Fund)
    if ($script:WaechterAusgabe -ne 'JsonStream') { return }
    if ($script:WaechterGesendeteFundIds.Add([string]$Fund.Id)) {
        Send-WaechterEreignis -Typ 'fund' -Daten ([ordered]@{ fund = (ConvertTo-WaechterFundEreignis -Fund $Fund) })
    }
}

function Merge-WaechterDoppelterFund {
    param([Parameter(Mandatory = $true)][psobject]$Sammlung, [Parameter(Mandatory = $true)][int]$Position, [Parameter(Mandatory = $true)][psobject]$Fund)
    $vorhanden = $Sammlung.Liste[$Position]
    $behalten = $vorhanden; $anderer = $Fund
    if ((Get-WaechterSchwereRang ([string]$Fund.Schwere)) -gt (Get-WaechterSchwereRang ([string]$vorhanden.Schwere))) {
        $idEintrag = [string]$vorhanden.Id
        $behalten = $Fund; $anderer = $vorhanden
        try { $behalten.Id = $idEintrag } catch { }
        if (-not [string]::Equals([string]$behalten.Id, $idEintrag, [System.StringComparison]::Ordinal)) {
            $behalten = $vorhanden; $anderer = $Fund
        }
    }
    $ind = [System.Collections.Generic.List[string]]::new()
    foreach ($quelle in @($behalten, $anderer)) {
        foreach ($i in $quelle.Indikatoren) {
            $t = [string]$i
            if ($t.Length -gt 0 -and -not $ind.Contains($t)) { $ind.Add($t) }
        }
    }
    $neu = [string[]]$ind.ToArray()
    if ($null -ne $behalten.PSObject.Properties['Indikatoren']) { $behalten.Indikatoren = $neu }
    else { Add-Member -InputObject $behalten -MemberType NoteProperty -Name 'Indikatoren' -Value $neu }
    $Sammlung.Liste[$Position] = $behalten
    Write-WaechterStatus -Typ Detail ('Doppelter Fund ' + [string]$behalten.Id + ' zusammengefuehrt (Schwere ' + [string]$behalten.Schwere + ', ' + $neu.Count + ' Indikator(en)).')
}

function Add-WaechterFundSammlung {
    param([Parameter(Mandatory = $true)][psobject]$Sammlung, [AllowNull()][object]$Fund)
    if (-not (Test-WaechterFund $Fund)) { return 'ungueltig' }
    if (-not (Test-WaechterTextBekannt ([string]$Fund.Modul) @($script:WaechterModulPraefix.Keys))) { return 'ungueltig' }
    if (-not (Test-WaechterTextBekannt ([string]$Fund.Schwere) $script:WaechterSchwereNamen)) { return 'ungueltig' }
    $id = [string]$Fund.Id
    if (-not (Test-WaechterFundIdFormat $id)) { return 'ungueltig' }
    $pos = -1
    if (-not $Sammlung.Index.TryGetValue($id, [ref]$pos)) {
        $Sammlung.Index[$id] = $Sammlung.Liste.Count
        $Sammlung.Liste.Add($Fund)
        Send-WaechterFundEreignisEinmal -Fund $Fund
        return 'neu'
    }
    $inhalt = Get-WaechterFundInhalt -Fund $Fund
    if ([string]::Equals((Get-WaechterFundInhalt -Fund $Sammlung.Liste[$pos]), $inhalt, [System.StringComparison]::Ordinal)) {
        Merge-WaechterDoppelterFund -Sammlung $Sammlung -Position $pos -Fund $Fund
        return 'doppelt'
    }
    $basis = $id
    $m = [regex]::Match($id, '^([A-Za-z]+-[0-9A-Fa-f]{16})-[0-9]{1,3}\z')
    if ($m.Success) { $basis = $m.Groups[1].Value }
    for ($n = 2; $n -le 999; $n++) {
        $endung = '-' + $n
        $kandidat = $basis
        if ($kandidat.Length + $endung.Length -gt 80) { $kandidat = $kandidat.Substring(0, 80 - $endung.Length) }
        $kandidat = $kandidat + $endung
        $p = -1
        if ($Sammlung.Index.TryGetValue($kandidat, [ref]$p)) {
            if ([string]::Equals((Get-WaechterFundInhalt -Fund $Sammlung.Liste[$p]), $inhalt, [System.StringComparison]::Ordinal)) {
                Merge-WaechterDoppelterFund -Sammlung $Sammlung -Position $p -Fund $Fund
                return 'doppelt'
            }
            continue
        }
        $reserviert = $null
        if ($null -ne $script:WaechterIdMaterial) {
            if ($script:WaechterIdMaterial.TryGetValue($kandidat, [ref]$reserviert)) { continue }
            $script:WaechterIdMaterial[$kandidat] = (Get-WaechterHash ('orchestrator|' + $inhalt))
        }
        Write-WaechterStatus -Typ Warnung ('Fund-Id ' + $id + ' kam im Lauf mit anderem Inhalt doppelt vor - der Fund erhaelt die Id ' + $kandidat + '.')
        $Fund.Id = $kandidat
        $Sammlung.Index[$kandidat] = $Sammlung.Liste.Count
        $Sammlung.Liste.Add($Fund)
        Send-WaechterFundEreignisEinmal -Fund $Fund
        return 'umbenannt'
    }
    return 'ungueltig'
}

$script:WaechterProzentGrund = 'enthaelt nach dem Ersetzen der Umgebungsvariablen noch ein %-Zeichen (unbekannte Variable oder ein Wert mit %NAME%), nicht verwendet'
$script:WaechterKurznameProzentGrund = 'enthaelt ausgeschrieben (8.3-Kurzname) ein %-Zeichen, nicht verwendet'

function Test-WaechterOrdnerVorhanden {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrWhiteSpace($Pfad) -or (Test-WaechterNetzwerkPfad $Pfad)) { return $false }
    try { return [System.IO.Directory]::Exists($Pfad) } catch { return $false }
}

function Test-WaechterDateiVorhanden {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrWhiteSpace($Pfad) -or (Test-WaechterNetzwerkPfad $Pfad)) { return $false }
    try { return [System.IO.File]::Exists($Pfad) } catch { return $false }
}

function Get-WaechterParameterPfad {
    param([AllowNull()][string]$Pfad, [switch]$OhneErsetzen)
    if ([string]::IsNullOrEmpty($Pfad)) { return $null }
    $rand = [char[]]@([char]32, [char]9, [char]34)
    $t = $Pfad.Trim($rand)
    if (-not $OhneErsetzen) { $t = ([string](Expand-WaechterUmgebung -Text $t).Text).Trim($rand) }
    if ($t.Length -eq 0) { return $null }
    $grund = $null
    if ($t.IndexOf([char]'%') -ge 0) { $grund = $script:WaechterProzentGrund }
    else {
        $zerlegt = Split-WaechterLokalPfad $t -MitGrund
        if ($null -ne $zerlegt -and $null -ne $zerlegt.Mehrdeutig) { $grund = Get-WaechterMehrdeutigText -Grund ([string]$zerlegt.Mehrdeutig) }
    }
    return [pscustomobject]@{ Text = $t; Anzeige = (Get-WaechterKurztext $t 400); Grund = $grund }
}

$script:WaechterKurznameLangText = 'ausgeschrieben (8.3-Kurzname)'
$script:WaechterKurznameNichtAufloesbarText = '8.3-Kurzname nicht aufloesbar'

function Get-WaechterLangerPfad {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    return [System.IO.Path]::GetFullPath($Pfad)
}

function Get-WaechterKurznameGrund {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    if ($Pfad.IndexOf([char]'~') -lt 0) { return $null }
    $lang = $null
    try { $lang = [string](Get-WaechterLangerPfad -Pfad $Pfad) } catch { $lang = $null }
    if ([string]::IsNullOrEmpty($lang)) { return (Get-WaechterMehrdeutigText -Grund $script:WaechterKurznameNichtAufloesbarText) }
    if ($lang.IndexOf([char]'%') -ge 0) { return $script:WaechterKurznameProzentGrund }
    $zerlegt = Split-WaechterLokalPfad $lang -MitGrund -Roh
    if ($null -eq $zerlegt) { return (Get-WaechterMehrdeutigText -Grund $script:WaechterKurznameNichtAufloesbarText) }
    if ($null -ne $zerlegt.Mehrdeutig) { return (Get-WaechterMehrdeutigText -Grund ([string]$zerlegt.Mehrdeutig + ', ' + $script:WaechterKurznameLangText)) }
    return $null
}

function Resolve-WaechterProjektPfade {
    param([AllowNull()][AllowEmptyCollection()][string[]]$Pfade)
    $gueltig = [System.Collections.Generic.List[string]]::new()
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $hinweise = [System.Collections.Generic.List[string]]::new()
    foreach ($p in $Pfade) {
        $eintrag = Get-WaechterParameterPfad $p
        if ($null -eq $eintrag) { continue }
        $anzeige = $eintrag.Anzeige
        if ($null -ne $eintrag.Grund) { $hinweise.Add('Projektpfad uebersprungen: ' + $anzeige + ' - ' + $eintrag.Grund); continue }
        $pruefung = Get-WaechterNetzwerkPruefung -Pfad $eintrag.Text
        if (-not $pruefung.Ok) { $hinweise.Add('Projektpfad uebersprungen: ' + $anzeige + ' - ' + [string]$pruefung.Grund); continue }
        if (-not $pruefung.Existiert) { $hinweise.Add('Projektpfad nicht gefunden und uebersprungen: ' + $anzeige); continue }
        $n = [string]$pruefung.Normiert
        if ($n -cnotmatch '^[a-zA-Z]:\\') { $hinweise.Add('Projektpfad uebersprungen: ' + $anzeige + ' - nur Laufwerkspfade (C:\...) werden gescannt.'); continue }
        $kurzGrund = Get-WaechterKurznameGrund -Pfad $n
        if ($null -ne $kurzGrund) { $hinweise.Add('Projektpfad uebersprungen: ' + $anzeige + ' - ' + $kurzGrund); continue }
        if (-not (Test-WaechterOrdnerVorhanden -Pfad $n)) { $hinweise.Add('Projektpfad nicht gefunden und uebersprungen: ' + $anzeige); continue }
        if ($gesehen.Add($n)) { $gueltig.Add($n) }
    }
    return [pscustomobject]@{ Gueltig = [string[]]$gueltig.ToArray(); Hinweise = [string[]]$hinweise.ToArray() }
}

function Resolve-WaechterBerichtPfad {
    param([AllowNull()][string]$Pfad)
    $erg = [pscustomobject]@{ Ok = $false; Pfad = $null; Fehler = $null }
    $eintrag = Get-WaechterParameterPfad $Pfad
    if ($null -eq $eintrag) { $erg.Fehler = 'Kein -BerichtPfad angegeben.'; return $erg }
    $anzeige = $eintrag.Anzeige
    if ($null -ne $eintrag.Grund) { $erg.Fehler = ('-BerichtPfad wird nicht gelesen: ' + $anzeige + ' - ' + $eintrag.Grund); return $erg }
    $pruefung = Get-WaechterNetzwerkPruefung -Pfad $eintrag.Text
    if (-not $pruefung.Ok) { $erg.Fehler = ('-BerichtPfad wird nicht gelesen: ' + $anzeige + ' - ' + [string]$pruefung.Grund); return $erg }
    if (-not $pruefung.Existiert) { $erg.Fehler = ('Bericht nicht gefunden: ' + $anzeige); return $erg }
    if ($pruefung.NurOnline) { $erg.Fehler = ('-BerichtPfad wird nicht gelesen: ' + $anzeige + ' - ' + $script:WaechterNurOnlineGrund); return $erg }
    $n = [string]$pruefung.Normiert
    if ($n -cnotmatch '^[a-zA-Z]:\\') { $erg.Fehler = ('-BerichtPfad wird nicht gelesen: ' + $anzeige + ' - nur Laufwerkspfade (C:\...) sind erlaubt.'); return $erg }
    $kurzGrund = Get-WaechterKurznameGrund -Pfad $n
    if ($null -ne $kurzGrund) { $erg.Fehler = ('-BerichtPfad wird nicht gelesen: ' + $anzeige + ' - ' + $kurzGrund); return $erg }
    if (-not (Test-WaechterDateiVorhanden -Pfad $n)) { $erg.Fehler = ('Bericht nicht gefunden: ' + $anzeige); return $erg }
    $erg.Ok = $true; $erg.Pfad = $n
    return $erg
}

function Resolve-WaechterAusschluesse {
    param([AllowNull()][AllowEmptyCollection()][string[]]$Eintraege)
    $erg = [pscustomobject]@{ Gueltig = [string[]]@(); Fehler = $null }
    $gueltig = [System.Collections.Generic.List[string]]::new()
    foreach ($a in $Eintraege) {
        $eintrag = Get-WaechterParameterPfad $a
        if ($null -eq $eintrag) { continue }
        $anzeige = $eintrag.Anzeige
        if ($null -ne $eintrag.Grund) { $erg.Fehler = ('-Ausschluesse: ' + $anzeige + ' - ' + $eintrag.Grund + '.'); return $erg }
        $text = [string]$eintrag.Text
        if ($text -cnotmatch '^(?:[a-zA-Z]:\\|\\\\[^\\])') {
            $erg.Fehler = ("-Ausschluesse: '" + $anzeige + "' ist kein absoluter Pfad (erlaubt: C:\Ordner oder \\Server\Freigabe, mehrere mit '|' getrennt).")
            return $erg
        }
        if ($text.IndexOf([char]'~') -ge 0) {
            $pruefung = Get-WaechterNetzwerkPruefung -Pfad $text
            $kurzGrund = $null
            if ($pruefung.Ok) { $kurzGrund = Get-WaechterKurznameGrund -Pfad ([string]$pruefung.Normiert) }
            if ($null -ne $kurzGrund) { $erg.Fehler = ('-Ausschluesse: ' + $anzeige + ' - ' + $kurzGrund + '.'); return $erg }
        }
        $gueltig.Add($text)
    }
    $erg.Gueltig = [string[]]$gueltig.ToArray()
    return $erg
}

$script:WaechterErsatzOrdnerRegex = New-WaechterRegex -Muster '^ONIDEV-[0-9a-f]{16}\\Shield\z'

function Get-WaechterErsatzBasis {
    param([AllowNull()][string]$Pfad)
    $endung = '\ONIDEV\Shield'
    if ([string]::IsNullOrEmpty($Pfad) -or $Pfad.Length -le $endung.Length -or -not $Pfad.EndsWith($endung, [System.StringComparison]::OrdinalIgnoreCase)) { return $null }
    return $Pfad.Substring(0, $Pfad.Length - $endung.Length)
}

function Test-WaechterErsatzDatenOrdner {
    param([AllowNull()][string]$Pfad, [AllowNull()][string]$Basis)
    if ([string]::IsNullOrEmpty($Pfad) -or [string]::IsNullOrEmpty($Basis)) { return $false }
    $kopf = $Basis.TrimEnd([char]'\') + '\'
    if ($Pfad.Length -le $kopf.Length -or -not $Pfad.StartsWith($kopf, [System.StringComparison]::OrdinalIgnoreCase)) { return $false }
    return $script:WaechterErsatzOrdnerRegex.IsMatch($Pfad.Substring($kopf.Length))
}

function Test-WaechterBerichtDirektIn {
    param([AllowNull()][string]$Pfad, [AllowNull()][string]$Ordner)
    if ([string]::IsNullOrEmpty($Pfad) -or [string]::IsNullOrEmpty($Ordner)) { return $false }
    $kopf = $Ordner.TrimEnd([char]'\') + '\Berichte\'
    if ($Pfad.Length -le $kopf.Length -or -not $Pfad.StartsWith($kopf, [System.StringComparison]::OrdinalIgnoreCase)) { return $false }
    return ($Pfad.Substring($kopf.Length).IndexOfAny([char[]]@([char]'\', [char]'/', [char]':')) -lt 0)
}

function Test-WaechterBerichtImErsatz {
    param([AllowNull()][string]$Pfad, [AllowNull()][string]$Basis)
    if ([string]::IsNullOrEmpty($Pfad) -or [string]::IsNullOrEmpty($Basis)) { return $false }
    $kopf = $Basis.TrimEnd([char]'\') + '\'
    if ($Pfad.Length -le $kopf.Length -or -not $Pfad.StartsWith($kopf, [System.StringComparison]::OrdinalIgnoreCase)) { return $false }
    $teile = $Pfad.Substring($kopf.Length).Split([char]'\')
    if ($teile.Length -lt 2) { return $false }
    $kandidat = $kopf + $teile[0] + '\' + $teile[1]
    return ((Test-WaechterErsatzDatenOrdner -Pfad $kandidat -Basis $Basis) -and (Test-WaechterBerichtDirektIn -Pfad $Pfad -Ordner $kandidat))
}

function Resolve-WaechterDatenOrdner {
    [CmdletBinding()]
    param(
        [AllowNull()][AllowEmptyString()][string]$DatenOrdner,
        [AllowNull()][AllowEmptyString()][string]$BerichtPfad,
        [Parameter(Mandatory = $true)][bool]$IstAdmin,
        [AllowNull()][AllowEmptyString()][string]$AdminStandardOrdner,
        [AllowNull()][AllowEmptyString()][string]$BenutzerStandardOrdner,
        [scriptblock]$AdminInitialisierung = { Initialize-WaechterAdminDatenOrdner }
    )
    $erg = [pscustomobject]@{ ExitCode = 0; Fehler = $null; Pfad = $null; BerichtPfad = $null; Angelegt = $false; Meldungen = @() }

    $eintrag = $null
    $ausParameter = $false
    if (-not [string]::IsNullOrWhiteSpace($DatenOrdner)) {
        $eintrag = Get-WaechterParameterPfad $DatenOrdner
        $ausParameter = $true
        if ($null -eq $eintrag) { $erg.ExitCode = 2; $erg.Fehler = '-DatenOrdner ist leer.'; return $erg }
    } else {
        $std = $BenutzerStandardOrdner; if ($IstAdmin) { $std = $AdminStandardOrdner }
        $eintrag = Get-WaechterParameterPfad $std -OhneErsetzen
        if ($null -eq $eintrag) { $erg.ExitCode = 1; $erg.Fehler = 'Standard-Datenordner nicht ermittelbar. Bitte -DatenOrdner angeben.'; return $erg }
    }
    $pfad = $eintrag.Text
    $ablehnen = {
        param([string]$Grund)
        if ($ausParameter) { $erg.ExitCode = 2; $erg.Fehler = ('-DatenOrdner wird nicht verwendet: ' + $eintrag.Anzeige + ' - ' + $Grund + '. Nur lokale Ordner ohne % sind erlaubt.') }
        else { $erg.ExitCode = 1; $erg.Fehler = ('Standard-Datenordner wird nicht verwendet: ' + $eintrag.Anzeige + ' - ' + $Grund + '. Bitte -DatenOrdner mit einem lokalen Ordner angeben.') }
        return $erg
    }
    if ($null -ne $eintrag.Grund) { return (& $ablehnen $eintrag.Grund) }
    $netz = Get-WaechterNetzwerkPruefung -Pfad $pfad
    if ($netz.IstNetzwerk) { return (& $ablehnen ([string]$netz.Grund)) }
    if ($pfad -cnotmatch '^(?:[a-zA-Z]:\\|\\\\[^\\])') { $erg.ExitCode = 2; $erg.Fehler = ('-DatenOrdner muss ein absoluter Pfad sein: ' + $eintrag.Anzeige); return $erg }
    if (-not $netz.Ok) { return (& $ablehnen ([string]$netz.Grund)) }
    $pfad = [string]$netz.Normiert
    if ($pfad -cnotmatch '^[a-zA-Z]:\\') { return (& $ablehnen 'nur Laufwerkspfade (C:\...) sind erlaubt') }
    $kurzGrund = Get-WaechterKurznameGrund -Pfad $pfad
    if ($null -ne $kurzGrund) { return (& $ablehnen $kurzGrund) }
    $erg.Pfad = $pfad

    if (-not $IstAdmin) {
        try {
            if (-not (Test-WaechterOrdnerVorhanden -Pfad $pfad)) { [void][System.IO.Directory]::CreateDirectory($pfad); $erg.Angelegt = $true }
        } catch { $erg.ExitCode = 1; $erg.Fehler = ('Datenordner kann nicht angelegt werden: ' + $pfad + ' (' + $_.Exception.Message + ')'); return $erg }
        $erg.Meldungen += ([pscustomobject]@{ Typ = 'Detail'; Text = ('Datenordner: ' + $pfad) })
        return $erg
    }

    $adminNorm = $null
    if (-not [string]::IsNullOrWhiteSpace($AdminStandardOrdner)) {
        try { $adminNorm = [System.IO.Path]::GetFullPath($AdminStandardOrdner); if ($adminNorm.Length -gt 3) { $adminNorm = $adminNorm.TrimEnd('\') } } catch { $adminNorm = $null }
    }
    $istStandard = ($null -ne $adminNorm) -and [string]::Equals($pfad, $adminNorm, [System.StringComparison]::OrdinalIgnoreCase)
    $ersatzBasis = $null
    if ($istStandard) { $ersatzBasis = Get-WaechterErsatzBasis -Pfad $pfad }
    $bericht = $null; $berichtNorm = $null
    $berichtAusserhalb = {
        param([string]$Ordner)
        $erg.ExitCode = 2
        $erg.Fehler = ('Admin-Lauf: -BerichtPfad muss im geschuetzten Ordner ' + $Ordner.TrimEnd([char]'\') + '\Berichte\ liegen. Berichte aus Ordnern, die Programme ohne Adminrechte aendern koennen, werden nicht verwendet: ' + $bericht.Anzeige)
        return $erg
    }
    if (-not [string]::IsNullOrWhiteSpace($BerichtPfad)) {
        $bericht = Get-WaechterParameterPfad $BerichtPfad -OhneErsetzen
        if ($null -eq $bericht) { $erg.ExitCode = 2; $erg.Fehler = 'Admin-Lauf: -BerichtPfad ist leer.'; return $erg }
        if ($null -ne $bericht.Grund) {
            $erg.ExitCode = 2; $erg.Fehler = ('Admin-Lauf: -BerichtPfad wird nicht gelesen: ' + $bericht.Anzeige + ' - ' + $bericht.Grund); return $erg
        }
        $berichtWeg = Get-WaechterNetzwerkPruefung -Pfad $bericht.Text
        if (-not $berichtWeg.Ok) {
            $erg.ExitCode = 2; $erg.Fehler = ('Admin-Lauf: -BerichtPfad wird nicht gelesen: ' + $bericht.Anzeige + ' - ' + [string]$berichtWeg.Grund); return $erg
        }
        $berichtNorm = [string]$berichtWeg.Normiert
        if (-not ((Test-WaechterBerichtDirektIn -Pfad $berichtNorm -Ordner $pfad) -or (Test-WaechterBerichtImErsatz -Pfad $berichtNorm -Basis $ersatzBasis))) { return (& $berichtAusserhalb $pfad) }
        $kurzGrund = Get-WaechterKurznameGrund -Pfad $berichtNorm
        if ($null -ne $kurzGrund) {
            $erg.ExitCode = 2; $erg.Fehler = ('Admin-Lauf: -BerichtPfad wird nicht gelesen: ' + $bericht.Anzeige + ' - ' + $kurzGrund); return $erg
        }
        $umleitung = Get-WaechterUmleitung -Pfad $berichtNorm
        if ($null -ne $umleitung) { $erg.ExitCode = 2; $erg.Fehler = ('Admin-Lauf: -BerichtPfad fuehrt ueber eine Umleitung (Junction/symbolischer Link): ' + $umleitung); return $erg }
    }

    if ($istStandard) {
        $init = $null
        try { $init = & $AdminInitialisierung } catch { $init = [pscustomobject]@{ Ok = $false; Pfad = $null; Grund = $_.Exception.Message; Meldungen = [string[]]@(); IstErsatz = $false } }
        if ($null -ne $init) {
            foreach ($meldung in @($init.Meldungen)) {
                if ([string]::IsNullOrWhiteSpace([string]$meldung)) { continue }
                $typ = 'Info'; if (([string]$meldung).Contains('NICHT uebernommen')) { $typ = 'Warnung' }
                $erg.Meldungen += ([pscustomobject]@{ Typ = $typ; Text = [string]$meldung })
            }
        }
        if ($null -eq $init -or -not $init.Ok) {
            $grund = 'unbekannt'; if ($null -ne $init -and $init.Grund) { $grund = [string]$init.Grund }
            $erg.ExitCode = 1; $erg.Fehler = ('Geschuetzter Datenordner nicht verfuegbar: ' + $grund); return $erg
        }
        $endgueltig = $pfad
        $initPfad = [string]$init.Pfad
        if (-not [string]::IsNullOrWhiteSpace($initPfad)) {
            $initPfad = $initPfad.TrimEnd([char]'\')
            if ([bool]$init.IstErsatz -and (Test-WaechterErsatzDatenOrdner -Pfad $initPfad -Basis $ersatzBasis)) { $endgueltig = $initPfad }
            elseif (-not [string]::Equals($initPfad, $pfad, [System.StringComparison]::OrdinalIgnoreCase)) {
                $erg.ExitCode = 1; $erg.Fehler = ('Geschuetzter Datenordner nicht verfuegbar: gepruefter Ordner ' + $init.Pfad + ' ist nicht ' + $pfad + '.'); return $erg
            }
        }
        if ($null -ne $berichtNorm) {
            if (-not (Test-WaechterBerichtDirektIn -Pfad $berichtNorm -Ordner $endgueltig)) { return (& $berichtAusserhalb $endgueltig) }
            $umleitung = Get-WaechterUmleitung -Pfad $berichtNorm
            if ($null -ne $umleitung) { $erg.ExitCode = 2; $erg.Fehler = ('Admin-Lauf: -BerichtPfad fuehrt ueber eine Umleitung (Junction/symbolischer Link): ' + $umleitung); return $erg }
            if (-not (Test-WaechterDateiVorhanden -Pfad $berichtNorm)) {
                $erg.ExitCode = 2
                $erg.Fehler = ('Admin-Lauf: -BerichtPfad ' + $bericht.Anzeige + ' liegt nicht im geschuetzten Datenordner ' + $endgueltig + '. Berichte aus einem unsicheren, beiseite gelegten Ordner werden nie verwendet.')
                return $erg
            }
            $erg.BerichtPfad = $berichtNorm
        }
        $erg.Pfad = $endgueltig
        $erg.Meldungen += ([pscustomobject]@{ Typ = 'Detail'; Text = ('Datenordner: ' + $endgueltig) })
        return $erg
    }

    $schutzHinweis = ' Ein Admin-Lauf verwendet keine Berichte oder Quarantaene-Daten aus Ordnern, die Programme ohne Adminrechte aendern koennen. Ohne -DatenOrdner starten (Standard: ' + $AdminStandardOrdner + ') oder einen Ordner angeben, den nur SYSTEM und Administratoren aendern koennen.'
    if (-not [System.IO.Directory]::Exists($pfad)) {
        $vorhanden = $pfad
        do {
            $vorhanden = [System.IO.Path]::GetDirectoryName($vorhanden)
            if ([string]::IsNullOrEmpty($vorhanden)) { break }
            $teil = Split-WaechterLokalPfad $vorhanden -MitGrund -Roh
            $teilGrund = $null
            if ($null -eq $teil) { $teilGrund = $script:WaechterNichtPruefbarGrund }
            elseif ($null -ne $teil.Mehrdeutig) { $teilGrund = Get-WaechterMehrdeutigText -Grund ([string]$teil.Mehrdeutig) }
            if ($null -ne $teilGrund) {
                $erg.ExitCode = 2; $erg.Fehler = ('Admin-Lauf: Der Datenordner ' + (Get-WaechterKurztext $pfad 400) + ' laege in einem ungeschuetzten Ordner (' + $teilGrund + ').' + $schutzHinweis); return $erg
            }
        } while (-not [System.IO.Directory]::Exists($vorhanden))
        if ([string]::IsNullOrEmpty($vorhanden)) { $erg.ExitCode = 2; $erg.Fehler = ('Admin-Lauf: Laufwerk des Datenordners nicht gefunden: ' + $pfad); return $erg }
        $elternSchutz = Get-WaechterOrdnerSchutz -Pfad $vorhanden -Vorfahr -MitEltern
        if (-not $elternSchutz.Ok) {
            $erg.ExitCode = 2; $erg.Fehler = ('Admin-Lauf: Der Datenordner ' + $pfad + ' laege in einem ungeschuetzten Ordner (' + $elternSchutz.Grund + ').' + $schutzHinweis); return $erg
        }
        try { [void][System.IO.Directory]::CreateDirectory($pfad, (New-WaechterGeschuetzteAcl)); $erg.Angelegt = $true }
        catch { $erg.ExitCode = 1; $erg.Fehler = ('Datenordner kann nicht angelegt werden: ' + $pfad + ' (' + $_.Exception.Message + ')'); return $erg }
    }
    $schutz = Get-WaechterOrdnerSchutz -Pfad $pfad -MitEltern
    if (-not $schutz.Ok) {
        if ($erg.Angelegt) { try { [System.IO.Directory]::Delete($pfad, $false) } catch { }; $erg.Angelegt = $false }
        $erg.ExitCode = 2; $erg.Fehler = ('Admin-Lauf: Der Datenordner ' + $pfad + ' ist nicht geschuetzt (' + $schutz.Grund + ').' + $schutzHinweis); return $erg
    }
    $inhalt = Get-WaechterDatenInhaltSchutz -Pfad $pfad
    if (-not $inhalt.Ok) {
        if ($erg.Angelegt) { try { [System.IO.Directory]::Delete($pfad, $false) } catch { }; $erg.Angelegt = $false }
        $erg.ExitCode = 2; $erg.Fehler = ('Admin-Lauf: Der Datenordner ' + $pfad + ' enthaelt Daten, die Programme ohne Adminrechte aendern koennten (' + $inhalt.Grund + ').' + $schutzHinweis); return $erg
    }
    $erg.BerichtPfad = $berichtNorm
    $erg.Meldungen += ([pscustomobject]@{ Typ = 'Detail'; Text = ('Datenordner: ' + $pfad) })
    return $erg
}

function Get-WaechterEintragSchutz {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][bool]$IstOrdner)
    $erg = [pscustomobject]@{ Ok = $false; Grund = $null }
    $abschnitte = [System.Security.AccessControl.AccessControlSections]'Access, Owner'
    $sec = $null
    try {
        if ($IstOrdner) { $sec = New-Object System.Security.AccessControl.DirectorySecurity($Pfad, $abschnitte) }
        else { $sec = New-Object System.Security.AccessControl.FileSecurity($Pfad, $abschnitte) }
    } catch { $erg.Grund = ('Berechtigungen von ' + $Pfad + ' nicht lesbar: ' + $_.Exception.Message); return $erg }
    $besitzer = $null
    try { $besitzer = $sec.GetOwner([System.Security.Principal.SecurityIdentifier]).Value } catch { $besitzer = $null }
    if ($null -eq $besitzer -or -not $script:WaechterVertrauteBesitzerSet.Contains([string]$besitzer)) {
        $erg.Grund = ('Besitzer von ' + $Pfad + ' ist nicht SYSTEM/Administratoren/TrustedInstaller: ' + $besitzer); return $erg
    }
    $schreibende = [System.Collections.Generic.List[string]]::new()
    try {
        foreach ($r in $sec.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier])) {
            if ($r.AccessControlType -ne [System.Security.AccessControl.AccessControlType]::Allow) { continue }
            $sid = [string]$r.IdentityReference.Value
            if ($script:WaechterVertrauteAceSidSet.Contains($sid)) { continue }
            $recht = [int]$r.FileSystemRights
            if (($recht -band 0x500D0046) -ne 0) { $schreibende.Add(('{0}: 0x{1:X8}' -f $sid, $recht)) }
        }
    } catch { $erg.Grund = ('Berechtigungen von ' + $Pfad + ' nicht auswertbar: ' + $_.Exception.Message); return $erg }
    if ($schreibende.Count -gt 0) { $erg.Grund = ('Andere Konten duerfen ' + $Pfad + ' aendern: ' + ($schreibende -join '; ')); return $erg }
    $erg.Ok = $true
    return $erg
}

function Get-WaechterDatenInhaltSchutz {
    param([Parameter(Mandatory = $true)][string]$Pfad, [string[]]$Namen = @('Berichte', 'Quarantaene'), [int]$MaxEintraege = 20000)
    $erg = [pscustomobject]@{ Ok = $false; Grund = $null; Eintrag = $null; Anzahl = 0 }
    $stapel = [System.Collections.Generic.Stack[string]]::new()
    foreach ($n in $Namen) { $stapel.Push($Pfad.TrimEnd('\') + '\' + $n) }
    $anzahl = 0
    while ($stapel.Count -gt 0) {
        $e = $stapel.Pop()
        $erg.Eintrag = $e
        $attr = $null
        try { $attr = Get-WaechterPfadAttribute -Pfad $e }
        catch { $erg.Grund = ('Attribute von ' + $e + ' nicht lesbar: ' + (Get-WaechterInnererFehler $_.Exception).Message); return $erg }
        if ($null -eq $attr) { continue }
        $anzahl++; $erg.Anzahl = $anzahl
        if ($anzahl -gt $MaxEintraege) { $erg.Grund = ('mehr als ' + $MaxEintraege + ' Eintraege, nicht vollstaendig pruefbar'); return $erg }
        $a = [int]$attr
        if (($a -band [int][System.IO.FileAttributes]::ReparsePoint) -ne 0) { $erg.Grund = ('Umleitung oder Platzhalter (Reparse-Punkt): ' + $e); return $erg }
        $zerlegt = Split-WaechterLokalPfad $e -MitGrund -Roh
        if ($null -eq $zerlegt -or $null -ne $zerlegt.Mehrdeutig) {
            $name = $e.Substring($e.LastIndexOf([char]'\') + 1)
            if ($name.EndsWith('.', [System.StringComparison]::Ordinal) -or $name.EndsWith(' ', [System.StringComparison]::Ordinal)) { $erg.Grund = ('Name mit Punkt oder Leerzeichen am Ende: ' + $e) }
            else {
                $g = $script:WaechterNichtPruefbarGrund
                if ($null -ne $zerlegt) { $g = Get-WaechterMehrdeutigText -Grund ([string]$zerlegt.Mehrdeutig) }
                $erg.Grund = ($g + ': ' + (Get-WaechterKurztext $e 400))
            }
            return $erg
        }
        $istOrdner = (($a -band [int][System.IO.FileAttributes]::Directory) -ne 0)
        $s = Get-WaechterEintragSchutz -Pfad $e -IstOrdner $istOrdner
        if (-not $s.Ok) { $erg.Grund = [string]$s.Grund; return $erg }
        if ($istOrdner) {
            try { foreach ($k in [System.IO.Directory]::EnumerateFileSystemEntries($e)) { $stapel.Push([string]$k) } }
            catch { $erg.Grund = ('Inhalt von ' + $e + ' nicht lesbar: ' + (Get-WaechterInnererFehler $_.Exception).Message); return $erg }
        }
    }
    $erg.Ok = $true; $erg.Eintrag = $null
    return $erg
}

function Test-WaechterFundMitAktion {
    param([AllowNull()][object]$Fund)
    if ($null -eq $Fund) { return $false }
    $typ = [string](Get-WaechterFundFeld (Get-WaechterFundFeld $Fund 'Aktion') 'Typ')
    if (-not [string]::Equals($typ, 'Keine', [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    return (Test-WaechterFundExaktZiel $Fund)
}

function Test-WaechterFundExaktZiel {
    param([AllowNull()][object]$Fund)
    if ($null -eq $Fund) { return $false }
    $mehrdeutig = $false
    foreach ($i in (Get-WaechterFundFeld $Fund 'Indikatoren')) {
        if ([string]::Equals([string]$i, 'mehrdeutiger-name', [System.StringComparison]::OrdinalIgnoreCase)) { $mehrdeutig = $true; break }
    }
    if (-not $mehrdeutig) { return $false }
    $daten = Get-WaechterFundFeld $Fund 'Daten'
    if ($null -eq $daten -or [bool](Get-WaechterFundFeld $daten 'IstOrdner')) { return $false }
    $exakt = Get-WaechterFundFeld $daten 'ExaktPfad'
    if (-not ($exakt -is [string]) -or $exakt.Length -gt 32000 -or -not $exakt.StartsWith('\\?\', [System.StringComparison]::Ordinal)) { return $false }
    $rest = $exakt.Substring(4)
    if (-not $script:WaechterLaufwerkPfadRegex.IsMatch($rest)) { return $false }
    $pos = $rest.LastIndexOf([char]'\')
    if ($pos -lt 2) { return $false }
    $name = $rest.Substring($pos + 1)
    if ($name.Length -eq 0 -or $name.Length -gt 255) { return $false }
    if ($name.IndexOfAny([System.IO.Path]::GetInvalidFileNameChars()) -ge 0 -or $name.IndexOf([char]0xF8FF) -ge 0) { return $false }
    if ($name.TrimEnd([char[]]@([char]0x2E, [char]0x20, [char]0x85, [char]0xA0)).Length -eq 0) { return $false }
    if ($null -eq (Get-WaechterNamenGrund -Name $name -Letzter)) { return $false }
    $eltern = $rest.Substring(0, $pos)
    if ($pos -eq 2) { $eltern = $rest.Substring(0, 3) }
    $z = Split-WaechterLokalPfad -Pfad $eltern
    return ($null -ne $z -and [string]::Equals([string]$z.Pfad, $eltern, [System.StringComparison]::Ordinal))
}

function Get-WaechterFundFeld {
    param([AllowNull()][object]$Objekt, [Parameter(Mandatory = $true)][string]$Name)
    if ($null -eq $Objekt -or $Objekt -is [string] -or $Objekt -is [ValueType]) { return $null }
    if ($Objekt -is [System.Collections.IDictionary]) {
        foreach ($k in $Objekt.Keys) {
            if ([string]::Equals([string]$k, $Name, [System.StringComparison]::OrdinalIgnoreCase)) { return , $Objekt[$k] }
        }
        return $null
    }
    foreach ($p in $Objekt.PSObject.Properties) {
        if ([string]::Equals([string]$p.Name, $Name, [System.StringComparison]::OrdinalIgnoreCase)) { return , $p.Value }
    }
    return $null
}

function Find-WaechterFundExakt {
    param([AllowNull()][AllowEmptyCollection()][object[]]$Funde, [AllowNull()][AllowEmptyCollection()][string[]]$Ids)
    $index = [System.Collections.Generic.Dictionary[string,object]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $mehrfach = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($f in $Funde) {
        if ($null -eq $f) { continue }
        $fid = [string]$f.Id
        if (-not (Test-WaechterFundIdFormat $fid)) { continue }
        if ($index.ContainsKey($fid)) { [void]$mehrfach.Add($fid) } else { $index.Add($fid, $f) }
    }
    $erg = [System.Collections.Hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($id in $Ids) {
        if (-not (Test-WaechterFundIdFormat $id)) { continue }
        if ($mehrfach.Contains($id)) {
            Write-WaechterStatus -Typ Warnung ('Id ' + $id + ' kommt im Bericht mehrfach vor - fuer diese Id gibt es keine Vorschau und keine Aktion.')
            continue
        }
        $treffer = $null
        if ($index.TryGetValue($id, [ref]$treffer)) { $erg[$id] = $treffer }
    }
    return $erg
}

function ConvertTo-WaechterPfadArray {
    param([AllowNull()][object]$Werte)
    $liste = [System.Collections.Generic.List[string]]::new()
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($w in $Werte) {
        $t = [string]$w
        if ([string]::IsNullOrWhiteSpace($t)) { continue }
        if ($gesehen.Add($t)) { $liste.Add($t) }
    }
    return , ([string[]]$liste.ToArray())
}

function Get-WaechterBerichtStand {
    param([Parameter(Mandatory = $true)][string[]]$Modi)
    $erg = [pscustomobject]@{ Startzeit = $null; Funde = $null; Pfad = $null }
    $pfad = $null
    foreach ($m in $Modi) {
        try { $pfad = Get-WaechterNeuesterBericht -Modus $m } catch { $pfad = $null; Write-WaechterStatus -Typ Warnung ('Berichte (' + $m + ') nicht lesbar: ' + $_.Exception.Message) }
        if (-not [string]::IsNullOrWhiteSpace($pfad)) { break }
    }
    if ([string]::IsNullOrWhiteSpace($pfad)) { return $erg }
    $erg.Pfad = $pfad
    try {
        $b = Import-WaechterJson -Pfad $pfad
        $funde = [ordered]@{}
        foreach ($s in @('Kritisch', 'Hoch', 'Mittel', 'Niedrig', 'Info')) { $funde[$s] = [int]$b.Zaehlung.$s }
        $erg.Startzeit = [string]$b.Startzeit
        $erg.Funde = $funde
    } catch { Write-WaechterStatus -Typ Warnung ('Letzter Bericht nicht lesbar: ' + $pfad + ' - ' + $_.Exception.Message) }
    return $erg
}

function Invoke-WaechterBerichtAngebot {
    param(
        [AllowNull()][AllowEmptyString()][string]$HtmlPfad,
        [Parameter(Mandatory = $true)][bool]$IstAdmin,
        [scriptblock]$Frage = { param($Text) Read-WaechterJaNein $Text },
        [scriptblock]$Oeffnen = { param($Pfad) Invoke-Item -LiteralPath $Pfad }
    )
    if ([string]::IsNullOrWhiteSpace($HtmlPfad)) { return 'keinBericht' }
    if ($IstAdmin) {
        Write-WaechterStatus -Typ Info ('HTML-Bericht: ' + $HtmlPfad)
        Write-WaechterStatus -Typ Info 'Bitte ohne Adminrechte oeffnen (z.B. im Explorer per Doppelklick). Ein Browser mit Adminrechten waere ein unnoetiges Risiko.'
        return 'nurPfad'
    }
    if (-not [bool](& $Frage 'HTML-Bericht jetzt im Browser oeffnen?')) { return 'abgelehnt' }
    try { $null = & $Oeffnen $HtmlPfad } catch { Write-WaechterStatus -Typ Warnung ('HTML-Bericht konnte nicht geoeffnet werden: ' + $_.Exception.Message) }
    return 'geoeffnet'
}

function Get-WaechterFehlerstromText {
    param([AllowNull()][object]$Fehler)
    $b = Get-WaechterFehlerBeschreibung -Fehler $Fehler
    return ([string]$b.Text + [string]$b.Stelle)
}

$script:WaechterNativStandardPfad = [System.IO.Path]::Combine([string]$PSScriptRoot, 'Nativ.ps1')
$script:WaechterNativPfad = $script:WaechterNativStandardPfad
$script:WaechterNativStand = $null
$script:WaechterNativFehler = $null
$script:WaechterNativGeladen = $false
if (-not ($script:WaechterNativTyp -is [type] -and $script:WaechterNativTyp.Assembly.IsDynamic -and
        [string]::Equals([string]$script:WaechterNativTyp.FullName, 'WaechterNativ.Aufrufe', [System.StringComparison]::Ordinal))) {
    $script:WaechterNativTyp = $null
}
$script:WaechterNativPruefung = 'Systemfunktionen (lib\Nativ.ps1)'
$script:WaechterNativVorzeitig = 'Datei beendet das Laden vorzeitig (break oder continue auf oberster Ebene)'

function Import-WaechterNativ {
    if ([string]::Equals([string]$script:WaechterNativStand, 'ok', [System.StringComparison]::Ordinal)) { return $true }
    if ([string]::Equals([string]$script:WaechterNativStand, 'fehler', [System.StringComparison]::Ordinal)) { return $false }
    $pfad = [string]$script:WaechterNativPfad
    $nativFertig = $false; $nativGefangen = $false; $nativGrund = $null
    try {
        try {
            if ($pfad -cnotmatch '^(?:\\\\\?\\)?[A-Za-z]:\\') { throw ('kein vollstaendiger lokaler Ladepfad: ' + $pfad) }
            if (-not [System.IO.File]::Exists($pfad)) { throw ('Datei fehlt: ' + $pfad) }
            $script:WaechterNativGeladen = $false
            foreach ($nativEinmal in 1) { $null = . $pfad; $nativFertig = $true }
            $nativGefangen = $true
        } catch {
            $nativGefangen = $true; $nativGrund = $_
        } finally {
            if (-not $nativGefangen) { throw $script:WaechterNativVorzeitig }
        }
    } catch {
        if ($null -eq $nativGrund) { $nativGrund = $script:WaechterNativVorzeitig }
    }
    if ($null -eq $nativGrund -and -not $nativFertig) { $nativGrund = $script:WaechterNativVorzeitig }
    if ($null -eq $nativGrund -and (-not ($script:WaechterNativGeladen -is [bool] -and $script:WaechterNativGeladen) -or -not ($script:WaechterNativTyp -is [type]))) {
        $nativGrund = 'die Datei hat die Systemfunktionen nicht bereitgestellt'
    }
    if ($null -ne $nativGrund) {
        Disable-WaechterNativ -Fehler $nativGrund
        return $false
    }
    $script:WaechterNativStand = 'ok'
    return $true
}

function Disable-WaechterNativ {
    param([AllowNull()][object]$Fehler)
    if ([string]::Equals([string]$script:WaechterNativStand, 'fehler', [System.StringComparison]::Ordinal)) { return }
    $script:WaechterNativStand = 'fehler'
    $script:WaechterNativFehler = Get-WaechterNativFehlerText -Fehler $Fehler
    Write-WaechterElementFehler -Kontext $null -Pruefung $script:WaechterNativPruefung -Fehler $script:WaechterNativFehler
}

function Get-WaechterNativFehlerText {
    param([AllowNull()][object]$Fehler)
    $folge = 'Pruefungen mit Systemfunktionen laufen ohne sie weiter'
    if (Test-WaechterNativBlockiert -Fehler $Fehler) { return ('Dein Virenschutz hat lib\Nativ.ps1 beim Laden blockiert (AMSI); ' + $folge) }
    $b = Get-WaechterFehlerBeschreibung -Fehler $Fehler
    return ('lib\Nativ.ps1 ist nicht nutzbar: ' + [string]$b.Text + [string]$b.Stelle + '; ' + $folge)
}

function Test-WaechterNativBlockiert {
    param([AllowNull()][object]$Fehler)
    $marke = 'ScriptContainedMaliciousContent'
    $o = [System.StringComparison]::Ordinal
    $ex = $null
    if ($Fehler -is [System.Management.Automation.ErrorRecord]) {
        if (([string]$Fehler.FullyQualifiedErrorId).IndexOf($marke, $o) -ge 0) { return $true }
        $ex = $Fehler.Exception
    } elseif ($Fehler -is [System.Exception]) { $ex = $Fehler }
    for ($i = 0; $null -ne $ex -and $i -lt 10; $i++) {
        if ($ex -is [System.Management.Automation.IContainsErrorRecord]) {
            $id = ''
            try { $id = [string]$ex.ErrorRecord.FullyQualifiedErrorId } catch { $id = '' }
            if ($id.IndexOf($marke, $o) -ge 0) { return $true }
        }
        $ex = $ex.InnerException
    }
    return $false
}

function Test-WaechterNativSchnittstellenFehler {
    param([AllowNull()][object]$Fehler)
    $ex = $null
    if ($Fehler -is [System.Management.Automation.ErrorRecord]) { $ex = $Fehler.Exception } elseif ($Fehler -is [System.Exception]) { $ex = $Fehler }
    for ($i = 0; $null -ne $ex -and $i -lt 10; $i++) {
        if ($ex -is [System.TypeLoadException] -or $ex -is [System.Runtime.InteropServices.MarshalDirectiveException] -or
            $ex -is [System.BadImageFormatException] -or $ex -is [System.Management.Automation.CommandNotFoundException] -or
            $ex -is [System.Management.Automation.ParameterBindingException] -or
            ($ex -is [System.Management.Automation.MethodException] -and -not ($ex -is [System.Management.Automation.MethodInvocationException]))) { return $true }
        $ex = $ex.InnerException
    }
    return $false
}

function Invoke-WaechterNativ {
    param([Parameter(Mandatory = $true)][string]$Name, [Parameter(Mandatory = $true)][hashtable]$Argumente)
    if (-not (Import-WaechterNativ)) { return $null }
    try {
        return (& $Name @Argumente)
    } catch {
        if (-not (Test-WaechterNativSchnittstellenFehler -Fehler $_)) { throw }
        Disable-WaechterNativ -Fehler $_
        return $null
    }
}

function Get-WaechterNativFehler {
    return $script:WaechterNativFehler
}

function Reset-WaechterNativ {
    param([AllowNull()][AllowEmptyString()][string]$Pfad)
    if ([string]::IsNullOrEmpty($Pfad)) { $script:WaechterNativPfad = $script:WaechterNativStandardPfad } else { $script:WaechterNativPfad = $Pfad }
    $script:WaechterNativStand = $null
    $script:WaechterNativFehler = $null
    $script:WaechterNativGeladen = $false
}

function Get-WaechterRegSchreibzeit {
    param([Parameter(Mandatory = $true)][Microsoft.Win32.RegistryKey]$Schluessel)
    return (Invoke-WaechterNativ -Name 'Get-WaechterNativRegSchreibzeit' -Argumente @{ Schluessel = $Schluessel })
}

function Get-WaechterRegKernelName {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad)
    return (Invoke-WaechterNativ -Name 'Get-WaechterNativRegKernelName' -Argumente @{ Pfad = $Pfad })
}

function Get-WaechterRegWerteNativ {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad, [switch]$NurNamen,
        [ValidateRange(1, 1048576)][int]$MaxAnzahl = 65536, [ValidateRange(0, 67108864)][int]$MaxDaten = 1048576,
        [ValidateRange(0, 1073741824)][long]$MaxGesamt = 67108864)
    return (Invoke-WaechterNativ -Name 'Get-WaechterNativRegWerte' -Argumente @{ Pfad = $Pfad; NurNamen = [bool]$NurNamen; MaxAnzahl = $MaxAnzahl; MaxDaten = $MaxDaten; MaxGesamt = $MaxGesamt })
}

function Get-WaechterRegWertNativ {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name,
        [ValidateRange(0, 67108864)][int]$MaxDaten = 1048576)
    return (Invoke-WaechterNativ -Name 'Get-WaechterNativRegWert' -Argumente @{ Pfad = $Pfad; Name = $Name; MaxDaten = $MaxDaten })
}

function Get-WaechterGeladeneTreiber {
    return (Invoke-WaechterNativ -Name 'Get-WaechterNativGeladeneTreiber' -Argumente @{})
}

function Get-WaechterDosGeraetZiel {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Laufwerk)
    if ($Laufwerk -cnotmatch '^[A-Za-z]:\z') { throw (New-Object System.ArgumentException ('Get-WaechterDosGeraetZiel: nur ein Laufwerksbuchstabe mit Doppelpunkt (z.B. C:), nicht: ' + $Laufwerk)) }
    return (Invoke-WaechterNativ -Name 'Get-WaechterNativDosGeraetZiel' -Argumente @{ Laufwerk = $Laufwerk })
}

$script:WaechterReparseAttribut = [uint32]1024
$script:WaechterReparseNamensErsatz = [uint32]536870912
$script:WaechterReparsePlatzhalter = [char[]]@([char]'*', [char]'?', [char]'<', [char]'>', [char]34)

function Get-WaechterNativPfadSperre {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad)
    $o = [System.StringComparison]::Ordinal
    $vorne = 0
    if ($Pfad.StartsWith('\\?\', $o)) { $vorne = 4 }
    if (-not ($Pfad.Length -ge $vorne + 3 -and $Pfad.Substring($vorne, 3) -cmatch '^[A-Za-z]:\\\z')) { return 'kein vollstaendiger lokaler Pfad (erwartet X:\... oder \\?\X:\...)' }
    $rest = $Pfad.Substring($vorne + 3)
    if ($rest.Length -eq 0) { return 'Laufwerkswurzel (kein Eintrag in einem Elternordner)' }
    if ($rest.IndexOfAny($script:WaechterReparsePlatzhalter) -ge 0) { return 'Platzhalter im Pfad (* ? < > "): FindFirstFile laese den Namen als Muster' }
    if ($rest -cmatch '[\x00-\x1F/:|]') { return 'ungueltiges Zeichen im Pfad (Steuerzeichen, /, : oder |)' }
    foreach ($teil in $rest.Split([char]'\')) {
        if ($teil.Length -eq 0 -or [string]::Equals($teil, '.', $o) -or [string]::Equals($teil, '..', $o)) { return 'leerer Bestandteil, . oder .. im Pfad' }
    }
    if (Test-WaechterNetzwerkPfad $Pfad) { return $script:WaechterNetzwerkPfadGrund }
    return $null
}

function Get-WaechterReparseTag {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad, [ref]$Grund)
    if ($null -ne $Grund) { $Grund.Value = $null }
    $o = [System.StringComparison]::Ordinal
    $abgelehnt = Get-WaechterNativPfadSperre -Pfad $Pfad
    if ($null -ne $abgelehnt) {
        if ($null -ne $Grund) { $Grund.Value = $abgelehnt }
        return $null
    }
    $vorne = 0
    if ($Pfad.StartsWith('\\?\', $o)) { $vorne = 4 }
    $rest = $Pfad.Substring($vorne + 3)
    $name = $rest.Substring($rest.LastIndexOf([char]'\') + 1)
    $e = Invoke-WaechterNativ -Name 'Get-WaechterNativVerzeichnisEintrag' -Argumente @{ Pfad = (ConvertTo-WaechterExaktPfad $Pfad) }
    $text = $null
    if ($null -eq $e) { $text = 'Systemfunktionen nicht verfuegbar' }
    elseif (-not $e.Gefunden) { $text = 'Eintrag nicht gefunden oder nicht lesbar' }
    else {
        $lang = [string]$e.Name; $kurz = [string]$e.KurzName
        $passt = (($null -ne $e.Name -and [string]::Equals($lang, $name, [System.StringComparison]::OrdinalIgnoreCase)) -or
            ($kurz.Length -gt 0 -and [string]::Equals($kurz, $name, [System.StringComparison]::OrdinalIgnoreCase)))
        if (-not $passt) { $text = 'gefundener Eintrag passt nicht zum Namen (z.B. 8.3-Kurzname): ' + (ConvertTo-WaechterAnzeigeText $lang) }
    }
    if ($null -ne $text) {
        if ($null -ne $Grund) { $Grund.Value = $text }
        return $null
    }
    $exakt = (($null -ne $e.Name -and [string]::Equals($lang, $name, $o)) -or ($kurz.Length -gt 0 -and [string]::Equals($kurz, $name, $o)))
    $attr = [uint32]$e.Attribute
    $ist = (($attr -band $script:WaechterReparseAttribut) -ne 0)
    $tag = $null; $ersatz = $false
    if ($ist) { $tag = [uint32]$e.Kennung; $ersatz = (($tag -band $script:WaechterReparseNamensErsatz) -ne 0) }
    return [pscustomobject]@{ Pfad = $Pfad; Name = $lang; NameExakt = [bool]$exakt; Attribute = $attr; IstReparse = [bool]$ist; Tag = $tag; IstNamensErsatz = [bool]$ersatz }
}

function Open-WaechterDateiAlleinig {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad, [ref]$Grund)
    if ($null -ne $Grund) { $Grund.Value = $null }
    $text = Get-WaechterNativPfadSperre -Pfad $Pfad
    $e = $null
    $exakt = $null
    if ($null -eq $text) {
        $exakt = ConvertTo-WaechterExaktPfad $Pfad
        $e = Invoke-WaechterNativ -Name 'Open-WaechterNativDateiAlleinig' -Argumente @{ Pfad = $exakt }
        if ($null -eq $e) { $text = 'Systemfunktionen nicht verfuegbar' }
        elseif ($null -eq $e.Strom) { $text = [string]$e.Fehler }
    }
    if ($null -ne $text) {
        if ($null -ne $Grund) { $Grund.Value = $text }
        return $null
    }
    return [pscustomobject]@{ Pfad = $Pfad; ExaktPfad = $exakt; Strom = $e.Strom; Attribute = $e.Attribute; Groesse = $e.Groesse
        Volume = $e.Volume; DateiIndex = $e.DateiIndex; Links = $e.Links }
}

function Remove-WaechterDateiUeberHandle {
    param([Parameter(Mandatory = $true)][AllowNull()][System.IO.FileStream]$Strom, [ref]$Grund, [ref]$LinksDanach)
    if ($null -ne $Grund) { $Grund.Value = $null }
    if ($null -ne $LinksDanach) { $LinksDanach.Value = -1 }
    $text = $null
    if ($null -eq $Strom -or -not $Strom.CanRead) { $text = 'kein offener Strom (Open-WaechterDateiAlleinig)' }
    else {
        $r = Invoke-WaechterNativ -Name 'Set-WaechterNativLoeschmarke' -Argumente @{ Strom = $Strom }
        if ($null -eq $r) { $text = 'Systemfunktionen nicht verfuegbar' }
        elseif (-not [bool]$r.Ok) { $text = [string]$r.Fehler }
    }
    if ($null -ne $text) {
        if ($null -ne $Grund) { $Grund.Value = $text }
        return $false
    }
    if ($null -ne $LinksDanach) {
        try {
            $l = Invoke-WaechterNativ -Name 'Get-WaechterNativDateiLinks' -Argumente @{ Strom = $Strom }
            if ($null -ne $l -and [bool]$l.Ok) { $LinksDanach.Value = [int]$l.Links }
        } catch { }
    }
    $Strom.Dispose()
    return $true
}
