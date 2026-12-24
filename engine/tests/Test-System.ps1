function New-TestSystemKontext {
    param([switch]$Schnell)
    $k = New-WaechterKontext -Modus Scan -Schnell:$Schnell -KeineFragen
    $vgl = [System.StringComparer]::OrdinalIgnoreCase
    $k.Cache['System.Referenzen'] = @{ Dateien = [System.Collections.Generic.HashSet[string]]::new($vgl)
        Laufend = [System.Collections.Generic.HashSet[string]]::new($vgl); Ordner = [System.Collections.Generic.HashSet[string]]::new($vgl) }
    return $k
}

function Get-TestSystemFunde {
    param([Parameter(Mandatory = $true)][scriptblock]$Pruefblock)
    $__tsListe = [System.Collections.Generic.List[object]]::new()
    foreach ($__tsObjekt in (& $Pruefblock)) {
        if ($null -ne $__tsObjekt -and $__tsObjekt.PSObject.TypeNames -contains 'Waechter.Fund') { $__tsListe.Add($__tsObjekt) }
    }
    return , $__tsListe
}

function Get-TestSystemFund {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object]$Funde, [Parameter(Mandatory = $true)][string]$Kategorie,
        [string]$Indikator, [AllowEmptyString()][string]$Name, [string]$Ort)
    foreach ($f in $Funde) {
        if ($f.Kategorie -ne $Kategorie) { continue }
        if ($Indikator -and -not (@($f.Indikatoren) -contains $Indikator)) { continue }
        if ($PSBoundParameters.ContainsKey('Name') -and [string]$f.Name -ne $Name) { continue }
        if ($Ort -and [string]$f.Ort -ne $Ort) { continue }
        return $f
    }
    $alle = [System.Collections.Generic.List[string]]::new()
    foreach ($f in $Funde) { $alle.Add(([string]$f.Kategorie + '/' + [string]$f.Name + '/' + [string]$f.Schwere + '/' + (@($f.Indikatoren) -join ','))) }
    throw ('Fund fehlt: ' + $Kategorie + ' ' + $Indikator + ' ' + $Name + ' ' + $Ort + ' (vorhanden: ' + ($alle.ToArray() -join '; ') + ')')
}

function Assert-TestSystemKeinFund {
    param([AllowEmptyCollection()][AllowNull()][object]$Funde, [string]$Kategorie, [string]$Indikator, [AllowEmptyString()][string]$Name,
        [string]$Ort, [string]$Nachricht = 'kein Fund erwartet')
    foreach ($f in $Funde) {
        if ($null -eq $f) { continue }
        if ($Kategorie -and $f.Kategorie -ne $Kategorie) { continue }
        if ($Indikator -and -not (@($f.Indikatoren) -contains $Indikator)) { continue }
        if ($PSBoundParameters.ContainsKey('Name') -and [string]$f.Name -ne $Name) { continue }
        if ($Ort -and [string]$f.Ort -ne $Ort) { continue }
        throw ('Unerwarteter Fund (' + $Nachricht + '): ' + $f.Kategorie + '/' + $f.Name + '/' + $f.Schwere + ': ' + $f.Titel)
    }
}

function Assert-TestSystemFund {
    param([Parameter(Mandatory = $true)][object]$Fund, [Parameter(Mandatory = $true)][string]$Schwere, [string[]]$Indikatoren = @(), [string]$Aktion = '')
    $text = [string]$Fund.Kategorie + '/' + [string]$Fund.Name
    Assert-WaechterGleich $Schwere $Fund.Schwere ('Schwere ' + $text)
    foreach ($i in $Indikatoren) { Assert-WaechterEnthaelt $Fund.Indikatoren $i ('Indikatoren ' + $text) }
    if ($Aktion) { Assert-WaechterGleich $Aktion ([string]$Fund.Aktion.Typ) ('Aktion ' + $text) }
}

function Test-TestSystemAlleGueltig {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][AllowNull()][object]$Funde)
    foreach ($f in $Funde) { if ($null -ne $f) { Assert-WaechterFund -Fund $f -Modul 'System' } }
}

function New-TestSystemPe {
    param([Parameter(Mandatory = $true)][string]$Pfad, [int]$Groesse = 8192, [switch]$Dll)
    [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($Pfad))
    $bytes = New-Object byte[] $Groesse
    $bytes[0] = 0x4D; $bytes[1] = 0x5A
    [BitConverter]::GetBytes([int]128).CopyTo($bytes, 0x3C)
    $bytes[128] = 0x50; $bytes[129] = 0x45
    [BitConverter]::GetBytes([uint16]0x8664).CopyTo($bytes, 132)
    $merkmale = 0x0022; if ($Dll) { $merkmale = 0x2022 }
    [BitConverter]::GetBytes([uint16]$merkmale).CopyTo($bytes, 150)
    [System.IO.File]::WriteAllBytes($Pfad, $bytes)
    return $Pfad
}

function New-TestSystemJpeg {
    param([Parameter(Mandatory = $true)][string]$Pfad, [int]$Groesse = 8192)
    $bytes = New-Object byte[] $Groesse
    $kopf = [byte[]]@(0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00)
    [Array]::Copy($kopf, $bytes, $kopf.Length)
    $bytes[$Groesse - 2] = 0xFF; $bytes[$Groesse - 1] = 0xD9
    [System.IO.File]::WriteAllBytes($Pfad, $bytes)
    return $Pfad
}

function Set-TestSystemText {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text)
    [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($Pfad))
    [System.IO.File]::WriteAllText($Pfad, $Text, (New-Object System.Text.UTF8Encoding($false)))
    return $Pfad
}

function New-TestSystemEreignis {
    param([Parameter(Mandatory = $true)][int]$Id, [Parameter(Mandatory = $true)][datetime]$Zeit, [AllowEmptyCollection()][string[]]$Eigenschaften = @())
    return [pscustomobject]@{ Protokoll = 'Test'; Id = $Id; Zeit = $Zeit; Stufe = 4; Eigenschaften = [string[]]$Eigenschaften }
}

function New-TestSystem5007 {
    param([Parameter(Mandatory = $true)][datetime]$Zeit, [Parameter(Mandatory = $true)][string]$Unterpfad,
        [AllowEmptyString()][string]$Alt = '', [AllowEmptyString()][string]$Neu = '')
    $basis = Join-WaechterTestText @('HKLM\SOFTWARE\Microsoft\Windows ', 'Defender\')
    $a = ''; if ($Alt) { $a = $basis + $Unterpfad + ' = ' + $Alt }
    $n = ''; if ($Neu) { $n = $basis + $Unterpfad + ' = ' + $Neu }
    return (New-TestSystemEreignis -Id 5007 -Zeit $Zeit -Eigenschaften @('4.18.0.0', '{00000000-0000-0000-0000-000000000000}', $a, $n))
}

function New-TestSystemProzess {
    param([Parameter(Mandatory = $true)][int]$ProzessId, [int]$ElternId = 900000099, [Parameter(Mandatory = $true)][string]$Name,
        [AllowEmptyString()][string]$Pfad = '', [AllowEmptyString()][string]$Befehl = '', [Nullable[datetime]]$Start = $null)
    if ($null -eq $Start) { $Start = (Get-Date).AddMinutes(-5) }
    return [pscustomobject]@{ ProcessId = $ProzessId; ParentProcessId = $ElternId; Name = $Name; ExecutablePath = $Pfad; CommandLine = $Befehl; CreationDate = [datetime]$Start }
}

function New-TestSystemZertifikat {
    param([Parameter(Mandatory = $true)][string]$Subject, [string]$Issuer, [Parameter(Mandatory = $true)][datetime]$Ab,
        [Parameter(Mandatory = $true)][string]$Daumen, [string]$Oid, [Nullable[bool]]$Ca = $null, [object[]]$Erweiterungen = @(),
        [Nullable[datetime]]$Bis = $null)
    if (-not $Issuer) { $Issuer = $Subject }
    if ($null -eq $Bis) { $Bis = $Ab.AddYears(2) }
    $ext = [System.Collections.Generic.List[object]]::new()
    if ($null -ne $Ca) { $ext.Add([pscustomobject]@{ Oid = [pscustomobject]@{ Value = '2.5.29.19' }; Critical = $true; CertificateAuthority = [bool]$Ca }) }
    if ($Oid) { $ext.Add([pscustomobject]@{ Oid = [pscustomobject]@{ Value = $Oid }; Critical = $false }) }
    foreach ($e in $Erweiterungen) { $ext.Add($e) }
    return [pscustomobject]@{ Subject = $Subject; Issuer = $Issuer; Thumbprint = $Daumen; NotBefore = $Ab; NotAfter = [datetime]$Bis; FriendlyName = ''; Extensions = $ext.ToArray() }
}

function New-TestSystemDer {
    param([Parameter(Mandatory = $true)][int]$Tag, [AllowEmptyCollection()][object[]]$Teile = @())
    $inhalt = [System.Collections.Generic.List[byte]]::new()
    foreach ($t in $Teile) { $inhalt.AddRange([byte[]]$t) }
    $n = $inhalt.Count
    $r = [System.Collections.Generic.List[byte]]::new()
    $r.Add([byte]$Tag)
    if ($n -lt 0x80) { $r.Add([byte]$n) }
    elseif ($n -lt 0x100) { $r.Add([byte]0x81); $r.Add([byte]$n) }
    else { $r.Add([byte]0x82); $r.Add([byte]($n -shr 8)); $r.Add([byte]($n -band 0xFF)) }
    $r.AddRange($inhalt)
    return , $r.ToArray()
}

function New-TestSystemSan {
    param([Parameter(Mandatory = $true)][string[]]$Namen)
    $ascii = [System.Text.Encoding]::ASCII
    $teile = [System.Collections.Generic.List[object]]::new()
    foreach ($n in $Namen) {
        $i = $n.IndexOf([char]':'); $art = $n.Substring(0, $i); $wert = $n.Substring($i + 1)
        if ($art -ceq 'dns') { $teile.Add((New-TestSystemDer -Tag 0x82 -Teile @(, $ascii.GetBytes($wert)))) }
        elseif ($art -ceq 'ip') { $teile.Add((New-TestSystemDer -Tag 0x87 -Teile @(, ([System.Net.IPAddress]::Parse($wert)).GetAddressBytes()))) }
        elseif ($art -ceq 'url') { $teile.Add((New-TestSystemDer -Tag 0x86 -Teile @(, $ascii.GetBytes($wert)))) }
        elseif ($art -ceq 'mail') { $teile.Add((New-TestSystemDer -Tag 0x81 -Teile @(, $ascii.GetBytes($wert)))) }
        elseif ($art -ceq 'upn') {
            $oid = New-TestSystemDer -Tag 0x06 -Teile @(, [byte[]]@(0x2B, 0x06, 0x01, 0x04, 0x01, 0x82, 0x37, 0x14, 0x02, 0x03))
            $text = New-TestSystemDer -Tag 0xA0 -Teile @(, (New-TestSystemDer -Tag 0x0C -Teile @(, [System.Text.Encoding]::UTF8.GetBytes($wert))))
            $teile.Add((New-TestSystemDer -Tag 0xA0 -Teile @($oid, $text)))
        } else { throw ('Unbekannte Art: ' + $art) }
    }
    return , (New-TestSystemDer -Tag 0x30 -Teile $teile.ToArray())
}

function New-TestSystemErweiterung {
    param([Parameter(Mandatory = $true)][string]$Oid, [AllowNull()][byte[]]$Roh, [switch]$MitCa, [object]$Ca = $null)
    $e = [pscustomobject]@{ Oid = [pscustomobject]@{ Value = $Oid }; Critical = $false; RawData = $Roh }
    if ($MitCa) { $e | Add-Member -NotePropertyName CertificateAuthority -NotePropertyValue $Ca }
    return $e
}

function New-TestSystemTreiberDaten {
    return @{ Sperrliste = 1; Hvci = $null; SModus = $null; SmartApp = $null; Build = 19045; StartOptionen = ' NOEXECUTE=OPTIN  FVEBOOT=2654208'
        Windows = [Environment]::GetFolderPath([Environment+SpecialFolder]::Windows); Installationen = @(); InstallationenFehler = $null
        Ci = @(); CiFehler = $null; Geladen = [string[]]@(); GeladenFehler = $null; Dienste = @(); DiensteFehler = $null
        Geraete = (Get-SystemTabelle); LaufwerkTyp = @{}; Versionen = @{}; BenutzerMuster = $null }
}

function New-TestSystemDienst {
    param([Parameter(Mandatory = $true)][string]$Name, [AllowEmptyString()][string]$Bild = '', [int]$Start = 3)
    return [pscustomobject]@{ Name = $Name; Bild = $Bild; Start = $Start; Typ = 1 }
}

function New-TestSystemVersionsBlock {
    param([Parameter(Mandatory = $true)][string]$Schluessel, [AllowEmptyString()][string]$Text, [byte[]]$Wert = @(), [object[]]$Kinder = @())
    $uni = [System.Text.Encoding]::Unicode
    $b = [System.Collections.Generic.List[byte]]::new()
    $b.AddRange([byte[]]::new(6))
    $b.AddRange($uni.GetBytes($Schluessel + [string][char]0))
    while (($b.Count % 4) -ne 0) { $b.Add([byte]0) }
    $typ = 1; $laenge = 0
    if ($PSBoundParameters.ContainsKey('Text')) { $b.AddRange($uni.GetBytes($Text + [string][char]0)); $laenge = $Text.Length + 1 }
    elseif ($Wert.Length -gt 0) { $typ = 0; $b.AddRange($Wert); $laenge = $Wert.Length }
    foreach ($kind in $Kinder) {
        while (($b.Count % 4) -ne 0) { $b.Add([byte]0) }
        $b.AddRange([byte[]]$kind)
    }
    $erg = $b.ToArray()
    [BitConverter]::GetBytes([uint16]$erg.Length).CopyTo($erg, 0)
    [BitConverter]::GetBytes([uint16]$laenge).CopyTo($erg, 2)
    [BitConverter]::GetBytes([uint16]$typ).CopyTo($erg, 4)
    return , $erg
}

function New-TestSystemVersionsInfo {
    param([Parameter(Mandatory = $true)][object[]]$Tabellen)
    $sprachen = @('040904B0', '040704B0', '040C04B0')
    $tab = [System.Collections.Generic.List[object]]::new()
    for ($i = 0; $i -lt $Tabellen.Count; $i++) {
        $str = [System.Collections.Generic.List[object]]::new()
        foreach ($feld in @($Tabellen[$i].Keys)) { $str.Add((New-TestSystemVersionsBlock -Schluessel ([string]$feld) -Text ([string]$Tabellen[$i][$feld]))) }
        $tab.Add((New-TestSystemVersionsBlock -Schluessel $sprachen[$i] -Kinder $str.ToArray()))
    }
    $sfi = New-TestSystemVersionsBlock -Schluessel 'StringFileInfo' -Kinder $tab.ToArray()
    $vfi = New-TestSystemVersionsBlock -Schluessel 'VarFileInfo' -Kinder @(, (New-TestSystemVersionsBlock -Schluessel 'Translation' -Wert ([byte[]]@(9, 4, 0xB0, 4))))
    $fest = [byte[]]::new(52)
    $fest[0] = 0xBD; $fest[1] = 0x04; $fest[2] = 0xEF; $fest[3] = 0xFE
    return , (New-TestSystemVersionsBlock -Schluessel 'VS_VERSION_INFO' -Wert $fest -Kinder @($sfi, $vfi))
}

function New-TestSystemPeVersion {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][byte[]]$Version, [switch]$Pe32)
    $rva = 0x1000; $rohAb = 0x400
    $res = [byte[]]::new(0x58 + $Version.Length)
    $hoch = [long]2147483648
    foreach ($ebene in @(@(0x00, 16, ($hoch + 0x18)), @(0x18, 1, ($hoch + 0x30)), @(0x30, 0x409, [long]0x48))) {
        [BitConverter]::GetBytes([uint16]1).CopyTo($res, [int]$ebene[0] + 14)
        [BitConverter]::GetBytes([uint32]$ebene[1]).CopyTo($res, [int]$ebene[0] + 16)
        [BitConverter]::GetBytes([uint32]$ebene[2]).CopyTo($res, [int]$ebene[0] + 20)
    }
    [BitConverter]::GetBytes([uint32]($rva + 0x58)).CopyTo($res, 0x48)
    [BitConverter]::GetBytes([uint32]$Version.Length).CopyTo($res, 0x4C)
    [Array]::Copy($Version, 0, $res, 0x58, $Version.Length)
    $roh = [int]([Math]::Ceiling($res.Length / 512.0) * 512)
    $bytes = [byte[]]::new($rohAb + $roh)
    $bytes[0] = 0x4D; $bytes[1] = 0x5A
    [BitConverter]::GetBytes([int]0x80).CopyTo($bytes, 0x3C)
    $bytes[0x80] = 0x50; $bytes[0x81] = 0x45
    $opt = 0x80 + 24
    if ($Pe32) { $maschine = 0x14C; $optGroesse = 0xE0; $magic = 0x10B; $anz = $opt + 92; $dir = $opt + 96 }
    else { $maschine = 0x8664; $optGroesse = 0xF0; $magic = 0x20B; $anz = $opt + 108; $dir = $opt + 112 }
    [BitConverter]::GetBytes([uint16]$maschine).CopyTo($bytes, 0x84)
    [BitConverter]::GetBytes([uint16]1).CopyTo($bytes, 0x86)
    [BitConverter]::GetBytes([uint16]$optGroesse).CopyTo($bytes, 0x94)
    [BitConverter]::GetBytes([uint16]0x0022).CopyTo($bytes, 0x96)
    [BitConverter]::GetBytes([uint16]$magic).CopyTo($bytes, $opt)
    [BitConverter]::GetBytes([uint32]16).CopyTo($bytes, $anz)
    [BitConverter]::GetBytes([uint32]$rva).CopyTo($bytes, $dir + 16)
    [BitConverter]::GetBytes([uint32]$res.Length).CopyTo($bytes, $dir + 20)
    $abschnitt = $opt + $optGroesse
    [System.Text.Encoding]::ASCII.GetBytes('.rsrc').CopyTo($bytes, $abschnitt)
    [BitConverter]::GetBytes([uint32]$res.Length).CopyTo($bytes, $abschnitt + 8)
    [BitConverter]::GetBytes([uint32]$rva).CopyTo($bytes, $abschnitt + 12)
    [BitConverter]::GetBytes([uint32]$roh).CopyTo($bytes, $abschnitt + 16)
    [BitConverter]::GetBytes([uint32]$rohAb).CopyTo($bytes, $abschnitt + 20)
    [Array]::Copy($res, 0, $bytes, $rohAb, $res.Length)
    [void][System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($Pfad))
    [System.IO.File]::WriteAllBytes($Pfad, $bytes)
    return $Pfad
}

function New-TestSystem7045 {
    param([Parameter(Mandatory = $true)][string]$Dienst, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Bild,
        [string]$Typ = 'Kernelmodustreiber', [int]$Tage = 1)
    return (New-TestSystemEreignis -Id 7045 -Zeit (Get-Date).AddDays(-1 * $Tage) -Eigenschaften @($Dienst, $Bild, $Typ, 'Bedarfsstart', ''))
}

function Invoke-TestSystemMitLog {
    param([Parameter(Mandatory = $true)][scriptblock]$Pruefblock)
    $__tsWarnungen = [System.Collections.Generic.List[string]]::new()
    function Write-WaechterStatus {
        param([Parameter(Position = 0)][AllowEmptyString()][string]$Text, [Parameter(Position = 1)][string]$Typ = 'Info', [Nullable[int]]$Prozent = $null, [switch]$Erzwingen)
        if ([string]::Equals($Typ, 'Warnung', [System.StringComparison]::Ordinal)) { $__tsWarnungen.Add($Text) }
    }
    $__tsFunde = Get-TestSystemFunde $Pruefblock
    return @{ Funde = $__tsFunde; Warnungen = $__tsWarnungen }
}

function Set-TestSystemUmgebung {
    param([Parameter(Mandatory = $true)][hashtable]$Werte)
    foreach ($n in @($Werte.Keys)) {
        if (-not ([string]$n).StartsWith('WAECHTER_TEST_', [System.StringComparison]::Ordinal)) { throw ('Nur Testvariablen: ' + $n) }
        [Environment]::SetEnvironmentVariable([string]$n, $Werte[$n], [System.EnvironmentVariableTarget]::Process)
    }
}

function Test-TestSystemWarnung {
    param([AllowEmptyCollection()][AllowNull()][object]$Warnungen, [Parameter(Mandatory = $true)][string[]]$Teile)
    foreach ($w in $Warnungen) {
        $alle = $true
        foreach ($t in $Teile) { if (([string]$w).IndexOf($t, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) { $alle = $false; break } }
        if ($alle) { return $true }
    }
    return $false
}

function New-TestSystemDn {
    param([Parameter(Mandatory = $true)][object[]]$Attribute)
    $mengen = [System.Collections.Generic.List[object]]::new()
    foreach ($a in $Attribute) {
        $atv = New-TestSystemDer -Tag 0x30 -Teile @((New-TestSystemDer -Tag 0x06 -Teile @(, [byte[]]$a[0])), (New-TestSystemDer -Tag ([int]$a[1]) -Teile @(, [byte[]]$a[2])))
        $mengen.Add((New-TestSystemDer -Tag 0x31 -Teile @(, $atv)))
    }
    return [System.Security.Cryptography.X509Certificates.X500DistinguishedName]::new([byte[]](New-TestSystemDer -Tag 0x30 -Teile $mengen.ToArray()))
}

function New-TestSystemZertGlied {
    param([Parameter(Mandatory = $true)][object]$Name, [Parameter(Mandatory = $true)][object]$Schluessel, [object]$Aussteller,
        [object]$Generator, [switch]$Ca, [switch]$Liste, [int]$Nummer = 1)
    $sha256 = [System.Security.Cryptography.HashAlgorithmName]::SHA256
    $dn = $Name
    if ($dn -is [string]) { $dn = [System.Security.Cryptography.X509Certificates.X500DistinguishedName]::new([string]$Name) }
    $dn = [System.Security.Cryptography.X509Certificates.X500DistinguishedName]$dn
    if ($Schluessel -is [System.Security.Cryptography.RSA]) {
        $req = [System.Security.Cryptography.X509Certificates.CertificateRequest]::new($dn, [System.Security.Cryptography.RSA]$Schluessel, $sha256, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
    } elseif ($Schluessel -is [System.Security.Cryptography.X509Certificates.PublicKey]) {
        if ($null -eq $Aussteller) { throw 'New-TestSystemZertGlied: mit PublicKey nur ausgestellt (-Aussteller, -Generator)' }
        $req = [System.Security.Cryptography.X509Certificates.CertificateRequest]::new($dn, [System.Security.Cryptography.X509Certificates.PublicKey]$Schluessel, $sha256)
    } else { $req = [System.Security.Cryptography.X509Certificates.CertificateRequest]::new($dn, [System.Security.Cryptography.ECDsa]$Schluessel, $sha256) }
    if ($Ca) { $req.CertificateExtensions.Add([System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension]::new($true, $false, 0, $true)) }
    if ($Liste) {
        $eku = [System.Security.Cryptography.OidCollection]::new()
        [void]$eku.Add([System.Security.Cryptography.Oid]::new('1.3.6.1.4.1.311.10.3.9'))
        $req.CertificateExtensions.Add([System.Security.Cryptography.X509Certificates.X509EnhancedKeyUsageExtension]::new($eku, $false))
    }
    $jetzt = [DateTimeOffset]::UtcNow
    if ($null -eq $Aussteller) { return $req.CreateSelfSigned($jetzt.AddDays(-1), $jetzt.AddDays(30)) }
    $an = $Aussteller
    if ($an -is [string]) { $an = [System.Security.Cryptography.X509Certificates.X500DistinguishedName]::new([string]$Aussteller) }
    return $req.Create([System.Security.Cryptography.X509Certificates.X500DistinguishedName]$an, [System.Security.Cryptography.X509Certificates.X509SignatureGenerator]$Generator,
        $jetzt.AddDays(-1), $jetzt.AddDays(29), ([byte[]]@(0x57, 0x54, ($Nummer -band 0x7F), 1, 2, 3, 4, 5)))
}

function New-TestSystemCtlListe {
    param([Parameter(Mandatory = $true)][object]$Signierer, [AllowEmptyCollection()][object[]]$Mit = @(), [switch]$OhneZertifikat)
    Add-Type -AssemblyName System.Security
    $ci = New-Object System.Security.Cryptography.Pkcs.ContentInfo((New-Object System.Security.Cryptography.Oid('1.3.6.1.4.1.311.10.1')), ([byte[]]@(0x30, 0x03, 0x02, 0x01, 0x01)))
    $cms = New-Object System.Security.Cryptography.Pkcs.SignedCms($ci, $false)
    $cs = New-Object System.Security.Cryptography.Pkcs.CmsSigner($Signierer)
    $cs.IncludeOption = [System.Security.Cryptography.X509Certificates.X509IncludeOption]::EndCertOnly
    if ($OhneZertifikat) { $cs.IncludeOption = [System.Security.Cryptography.X509Certificates.X509IncludeOption]::None }
    foreach ($c in $Mit) { [void]$cs.Certificates.Add($c) }
    $cms.ComputeSignature($cs, $true)
    return , ([byte[]]$cms.Encode())
}

function Add-TestSystemCtlSignierer {
    param([Parameter(Mandatory = $true)][byte[]]$Roh, [Parameter(Mandatory = $true)][object]$Signierer, [AllowEmptyCollection()][object[]]$Mit = @(), [switch]$OhneZertifikat)
    Add-Type -AssemblyName System.Security
    $cms = New-Object System.Security.Cryptography.Pkcs.SignedCms
    $cms.Decode($Roh)
    $cs = New-Object System.Security.Cryptography.Pkcs.CmsSigner($Signierer)
    $cs.IncludeOption = [System.Security.Cryptography.X509Certificates.X509IncludeOption]::EndCertOnly
    if ($OhneZertifikat) { $cs.IncludeOption = [System.Security.Cryptography.X509Certificates.X509IncludeOption]::None }
    foreach ($c in $Mit) { [void]$cs.Certificates.Add($c) }
    $cms.ComputeSignature($cs, $true)
    return , ([byte[]]$cms.Encode())
}

function Assert-TestSystemStammliste {
    param([Parameter(Mandatory = $true)][byte[]]$Roh, [Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]]$Wurzeln,
        [string]$Schwere = '', [string]$Art = '', [string[]]$Ende = @(), [switch]$Veraendert, [string]$Grund = '',
        [Parameter(Mandatory = $true)][string]$Fall)
    $__tsStammWurzeln = $Wurzeln
    $__tsStammRoh = $Roh
    $__tsStammAlt = (Get-Date).AddDays(-400); $__tsStammFrisch = (Get-Date).AddDays(-2)
    $__tsStammZert = @(
        (New-TestSystemZertifikat -Subject 'CN=WaechterTest Computer' -Ab $__tsStammAlt -Daumen ('f1' * 20)),
        (New-TestSystemZertifikat -Subject 'CN=WaechterTest Benutzer' -Ab $__tsStammAlt -Daumen ('f2' * 20)))
    $__tsStammEinbau = @{}
    $__tsStammEinbau['F1' * 20] = @{ Zeit = $__tsStammFrisch; ZeitOhneWindows = $null; Speicher = 'Computer' }
    $__tsStammEinbau['F2' * 20] = @{ Zeit = $__tsStammFrisch; ZeitOhneWindows = $__tsStammFrisch; Speicher = 'Benutzer' }
    $__tsStammK = New-TestSystemKontext
    $r = Invoke-TestSystemMitLog {
        function Get-SystemZertWurzelnComputer { return , $__tsStammWurzeln }
        [void](Get-SystemZertMsListe -Kontext $__tsStammK -Roh $__tsStammRoh)
        Find-SystemZertifikate -Kontext $__tsStammK -Zertifikate $__tsStammZert -Einbau $__tsStammEinbau
    }
    $f = $r.Funde
    Test-TestSystemAlleGueltig $f
    $ort = 'Cert:\CurrentUser\Root\'
    $ms = Get-SystemZertMsListe -Kontext $__tsStammK
    Assert-WaechterFalsch (Test-TestSystemWarnung -Warnungen $r.Warnungen -Teile @('B11')) ($Fall + ': keine B11-Warnung: ' + ($r.Warnungen -join ' | '))
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Ort ($ort + ('F2' * 20))) -Schwere 'Mittel' -Indikatoren @('zertifikat-neu')
    if ($Veraendert) {
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Indikator 'stammliste-veraendert'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('stammliste-veraendert') -Aktion 'Keine'
        Assert-WaechterWahr ([bool]$Grund) ($Fall + ': -Grund fehlt')
        Assert-WaechterWahr ($x.Beschreibung.IndexOf($Grund, [System.StringComparison]::Ordinal) -ge 0) ($Fall + ': Text nennt den Grund (' + $Grund + '): ' + $x.Beschreibung)
        Assert-TestSystemKeinFund -Funde $f -Indikator 'stammliste-fremde-wurzel' -Nachricht ($Fall + ': kein Urteil fremde Wurzel')
        Assert-TestSystemKeinFund -Funde $f -Ort ($ort + ('F1' * 20)) -Nachricht ($Fall + ': Rueckfallregel, der Computer-Speicher zaehlt ohne gueltige Liste nicht')
        Assert-WaechterGleich 2 $f.Count ($Fall + ': Stammliste und Benutzer-Zertifikat')
        Assert-WaechterWahr ($null -eq $ms.Menge -and $ms.Veraendert -eq $true -and $ms.FremdeWurzel -eq $false) ($Fall + ': die Liste zaehlt nicht')
        $f2 = Get-TestSystemFunde { Find-SystemZertifikate -Kontext $__tsStammK -Zertifikate @() -Einbau @{} }
        Assert-WaechterGleich 0 $f2.Count ($Fall + ': Fund nur einmal je Lauf')
        return
    }
    Assert-TestSystemKeinFund -Funde $f -Indikator 'stammliste-veraendert' -Nachricht ($Fall + ': kein Urteil veraendert')
    if (-not $Schwere) {
        Assert-TestSystemKeinFund -Funde $f -Indikator 'stammliste-fremde-wurzel' -Nachricht ($Fall + ': die Liste gilt')
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Ort ($ort + ('F1' * 20))) -Schwere 'Mittel' -Indikatoren @('zertifikat-neu')
        Assert-WaechterGleich 2 $f.Count ($Fall + ': beide Testzertifikate, keine Rueckfallregel')
        Assert-WaechterWahr ($null -ne $ms.Menge -and $ms.Menge.Count -gt 50 -and $ms.FremdeWurzel -eq $false -and $ms.Veraendert -eq $false) ($Fall + ': die Liste zaehlt')
        return
    }
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Indikator 'stammliste-fremde-wurzel'
    Assert-TestSystemFund -Fund $x -Schwere $Schwere -Indikatoren @('stammliste-fremde-wurzel') -Aktion 'Keine'
    Assert-WaechterGleichExakt $Art ([string]$x.Daten.Art) ($Fall + ': Art')
    Assert-WaechterWahr ($Ende.Count -ge 1) ($Fall + ': -Ende fehlt')
    foreach ($teil in $Ende) { Assert-WaechterWahr ($x.Beschreibung.IndexOf($teil, [System.StringComparison]::Ordinal) -ge 0) ($Fall + ': Text nennt das Ende der Kette (' + $teil + '): ' + $x.Beschreibung) }
    if ([string]::Equals($Schwere, 'Mittel', [System.StringComparison]::Ordinal)) {
        Assert-WaechterWahr ($x.Beschreibung -match 'unbekannten Wurzel' -and $x.Beschreibung -match 'Engine-Update') ($Fall + ': Text Mittel: ' + $x.Beschreibung)
    } else { Assert-WaechterWahr ($x.Beschreibung -match 'fremden Wurzel' -and $x.Beschreibung -notmatch 'Engine-Update') ($Fall + ': Text Hoch: ' + $x.Beschreibung) }
    Assert-TestSystemKeinFund -Funde $f -Ort ($ort + ('F1' * 20)) -Nachricht ($Fall + ': Rueckfallregel, der Computer-Speicher zaehlt ohne gueltige Liste nicht')
    Assert-WaechterGleich 2 $f.Count ($Fall + ': Stammliste und Benutzer-Zertifikat')
    Assert-WaechterWahr ($null -eq $ms.Menge -and $ms.FremdeWurzel -eq $true -and $ms.Veraendert -eq $false) ($Fall + ': die Liste zaehlt nicht')
    $f2 = Get-TestSystemFunde { Find-SystemZertifikate -Kontext $__tsStammK -Zertifikate @() -Einbau @{} }
    Assert-WaechterGleich 0 $f2.Count ($Fall + ': Fund nur einmal je Lauf')
}

function Get-TestSystemFreiesLaufwerk {
    $belegt = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($d in [System.Environment]::GetLogicalDrives()) { if ($d) { [void]$belegt.Add($d.Substring(0, 1)) } }
    foreach ($c in 'QRSTUVWXYJKLMNOP'.ToCharArray()) { if (-not $belegt.Contains([string]$c)) { return [string]$c } }
    return $null
}

function Get-TestSystemTeile {
    return @{
        B64        = (Join-WaechterTestText @('[Convert]::From', 'Base64', 'String'))
        Iex        = (Join-WaechterTestText @('i', 'ex'))
        Enc        = (Join-WaechterTestText @('-Enc', 'odedCommand'))
        Versteckt  = (Join-WaechterTestText @('-Window', 'Style Hid', 'den'))
        Umgehen    = (Join-WaechterTestText @('-Execution', 'Policy By', 'pass'))
        Ausschluss = (Join-WaechterTestText @('Exclu', 'sions\'))
        AntiSpy    = (Join-WaechterTestText @('Disable', 'AntiSpyware'))
        Echtzeit   = (Join-WaechterTestText @('Disable', 'RealtimeMonitoring'))
        Webhook    = (Join-WaechterTestText @('https://discord', '.com/api/', 'web', 'hooks/', '123456789/WaechterTest'))
    }
}

function Get-TestSystemEngineAuszug {
    param([Parameter(Mandatory = $true)][string]$Datei, [int]$Laenge = 25, [int]$MinZeilen = 20)
    $einr = [char[]]@([char]32, [char]9)
    $zeilen = [System.IO.File]::ReadAllLines($Datei)
    $gut = New-Object bool[] $zeilen.Length
    for ($i = 0; $i -lt $zeilen.Length; $i++) { $gut[$i] = ($zeilen[$i].Trim($einr).Length -ge 12) }
    for ($s = 0; ($s + $Laenge) -le $zeilen.Length; $s++) {
        if (-not $gut[$s] -or -not $gut[$s + $Laenge - 1]) { continue }
        $n = 0
        for ($i = $s; $i -lt ($s + $Laenge); $i++) { if ($gut[$i]) { $n++ } }
        if ($n -lt $MinZeilen) { continue }
        $teil = [System.Collections.Generic.List[string]]::new()
        for ($i = $s; $i -lt ($s + $Laenge); $i++) { $teil.Add($zeilen[$i]) }
        return , $teil
    }
    throw ('Kein Fenster aus ' + $Laenge + ' Zeilen mit mindestens ' + $MinZeilen + ' aussagekraeftigen Zeilen in ' + $Datei)
}

Register-WaechterTest -Gruppe 'System' -Name 'Hilfen: IP-Adressen, Tippfehler, Symbolpfad, Firewall-Felder, Proxy, Defender-Ressourcen, Ausnahmen, Fernwartungsnamen' -Skript {
    foreach ($a in @('203.0.113.10', '8.8.8.8', '2001:db8::1')) { Assert-WaechterWahr (Get-SystemIstOeffentlicheIp $a) ('oeffentlich: ' + $a) }
    foreach ($a in @('192.168.1.50', '10.1.2.3', '172.16.0.1', '127.0.0.1', '100.64.0.1', '169.254.1.1', '::1', 'fe80::1', '0.0.0.0', '224.0.0.1', 'keine-ip', '')) {
        Assert-WaechterFalsch (Get-SystemIstOeffentlicheIp $a) ('nicht oeffentlich: ' + $a)
    }
    Assert-WaechterWahr (Get-SystemTippfehler -BasisName 'scvhost') 'Tippfehler scvhost'
    Assert-WaechterWahr (Get-SystemTippfehler -BasisName 'lsasss') 'Tippfehler lsasss'
    foreach ($n in @('svchost', 'notepad', 'chrome', 'discord', 'anydesk')) { Assert-WaechterFalsch (Get-SystemTippfehler -BasisName $n) ('kein Tippfehler: ' + $n) }
    Assert-WaechterGleich 1 (Get-SystemDistanz -A 'svchost' -B 'scvhost') 'Vertauschung = Distanz 1'
    Assert-WaechterGleich 0 (Get-SystemDistanz -A 'lsass' -B 'LSASS') 'Gross-/Kleinschreibung zaehlt nicht'
    Assert-WaechterGleich 'C:\Program Files\WaechterTest\a.exe' (Get-SystemSymbolPfad '"C:\Program Files\WaechterTest\a.exe",0') 'DisplayIcon mit Anfuehrungszeichen'
    Assert-WaechterGleich 'C:\WaechterTest\b.exe' (Get-SystemSymbolPfad 'C:\WaechterTest\b.exe,-101') 'DisplayIcon mit Index'
    Assert-WaechterGleich $null (Get-SystemSymbolPfad 'C:\WaechterTest\c.ico') 'DisplayIcon ohne Programm'
    $regel = 'v2.30|Action=Allow|Active=TRUE|Dir=In|App=C:\WaechterTest\a.exe|Name=Test|'
    Assert-WaechterGleich 'C:\WaechterTest\a.exe' (Get-SystemRegelFeld $regel 'App') 'Regelfeld App'
    Assert-WaechterGleich 'In' (Get-SystemRegelFeld $regel 'dir') 'Regelfeld ohne Gross-/Kleinschreibung'
    Assert-WaechterGleich $null (Get-SystemRegelFeld $regel 'LPort') 'fehlendes Regelfeld'
    foreach ($s in @('127.0.0.1:8888', 'localhost:8080', 'http=127.0.0.1:3128;https=[::1]:3128', '<local>', '')) { Assert-WaechterWahr (Get-SystemProxyLokal $s) ('lokaler Proxy: ' + $s) }
    foreach ($s in @('203.0.113.7:8080', 'http=127.0.0.1:1;https=proxy.example.invalid:8080')) { Assert-WaechterFalsch (Get-SystemProxyLokal $s) ('fremder Proxy: ' + $s) }
    Assert-WaechterGleich 'C:\WaechterTest\x.exe' (Get-SystemPfadAusRessource 'file:_C:\WaechterTest\x.exe') 'Ressource file:_'
    Assert-WaechterGleich 'C:\WaechterTest\a.zip' (Get-SystemPfadAusRessource 'containerfile:_C:\WaechterTest\a.zip->innen.exe') 'Ressource containerfile:_ mit ->'
    Assert-WaechterGleich $null (Get-SystemPfadAusRessource 'regkey:_HKLM\SOFTWARE\WaechterTest') 'Ressource ohne Dateipfad'
    Assert-WaechterGleich 4 (Get-System5007Zahl '0x4') '5007-Wert hex'
    Assert-WaechterGleich 2 (Get-System5007Zahl '2') '5007-Wert dezimal'
    Assert-WaechterGleich $null (Get-System5007Zahl 'abc') '5007-Wert ungueltig'
    $faelle = @(
        @('Prozess', 'powershell.exe', 'Kritisch'), @('Prozess', 'C:\Users\Public\WaechterTest\x.exe', 'Hoch'), @('Prozess', 'D:\Spiele\spiel.exe', 'Hoch'),
        @('Prozess', 'C:\Program Files\WaechterTest\spiel.exe', 'Mittel'), @('Prozess', 'spiel.exe', 'Mittel'),
        @('Endung', '.exe', 'Kritisch'), @('Endung', '*.tmp', 'Hoch'), @('Endung', 'xyz', 'Mittel'),
        @('Pfad', 'C:\', 'Kritisch'), @('Pfad', 'C:\Users', 'Kritisch'), @('Pfad', 'C:\Program Files', 'Kritisch'),
        @('Pfad', 'C:\Users\Public\WaechterTest', 'Hoch'), @('Pfad', 'D:\Spiele', 'Hoch'), @('Pfad', 'C:\Program Files\WaechterTest', 'Mittel'),
        @('IP', '203.0.113.1', 'Mittel'))
    foreach ($fall in $faelle) { Assert-WaechterGleich $fall[2] (Get-SystemAusschlussSchwere -Art $fall[0] -Wert $fall[1]).Schwere ('Ausnahme ' + $fall[0] + ' ' + $fall[1]) }
    foreach ($fall in @(@('Pfad', 'D:\Spiele'), @('Pfad', 'C:\Users\Public\WaechterTest'))) {
        $g = (Get-SystemAusschlussSchwere -Art $fall[0] -Wert $fall[1]).Grund
        Assert-WaechterWahr ($g.IndexOf('Jedes Programm kann dort Dateien ablegen', [System.StringComparison]::Ordinal) -ge 0) ('Grund nennt den beschreibbaren Ordner: ' + $fall[1] + ': ' + $g)
    }
    $g = (Get-SystemAusschlussSchwere -Art 'Prozess' -Wert 'D:\Spiele\spiel.exe').Grund
    Assert-WaechterWahr ($g.IndexOf('in den jedes Programm schreiben darf', [System.StringComparison]::Ordinal) -ge 0) ('Grund Prozess im beschreibbaren Ordner: ' + $g)
    $namen = @(@('AnyDesk', 'AnyDesk'), @('TeamViewer_Service.exe', 'TeamViewer'), @('rustdesk.exe', 'RustDesk'), @('remoting_host.exe', 'Chrome Remotedesktop'),
        @('ScreenConnect.ClientService.exe', 'ScreenConnect (ConnectWise Control)'), @('UltraViewer_Desktop.exe', 'UltraViewer'))
    foreach ($n in $namen) { Assert-WaechterGleich $n[1] (Get-SystemFernwartungName -Text $n[0]) ('Fernwartung: ' + $n[0]) }
    foreach ($n in @('Radmin VPN 1.4', 'Radmin Viewer 3', 'LogMeIn Hamachi', 'Notepad++', 'Discord', 'chrome.exe', 'quickassist.exe')) {
        Assert-WaechterGleich $null (Get-SystemFernwartungName -Text $n) ('keine Fernwartung: ' + $n)
    }
    Assert-WaechterGleich 'Windows-Remotehilfe (Quick Assist)' (Get-SystemFernwartungName -Text 'QuickAssist.exe' -MitProzess) 'Remotehilfe zaehlt nur als Prozess'
}

Register-WaechterTest -Gruppe 'System' -Name 'Hilfen: am Rand nur ASCII-Leerraum gekuerzt - U+00A0/U+2003 machen Proxy, Treiber-Ereignis, Defender-Ressource, Symbolpfad und Defender-Ausnahme nicht harmlos' -Skript {
    $nb = [string][char]0xA0; $em = [string][char]0x2003
    $ar = [string][char]0x0661
    foreach ($s in @(('127.0.0.1:8888' + $nb), ($nb + 'localhost:8080'), ('localhost' + $em), ('http=127.0.0.1:3128;https=' + $nb + '[::1]:3128'),
            ('127.0.0.' + $ar + ':8080'), ('localhost:' + $ar), $nb)) {
        Assert-WaechterFalsch (Get-SystemProxyLokal $s) ('nicht lokal: ' + (ConvertTo-WaechterAnzeigeText $s))
    }
    foreach ($s in @('  127.0.0.1:8888  ', "localhost:8080`n", "`t<local>`r`n", ' http=127.0.0.1:3128 ; https=[::1]:3128 ')) {
        Assert-WaechterWahr (Get-SystemProxyLokal $s) ('lokal mit ASCII-Leerraum: ' + (ConvertTo-WaechterAnzeigeText $s))
    }
    foreach ($b in @('C:\WaechterTest\a.sys', '"C:\WaechterTest\a.sys" ', ("`t" + 'C:\WaechterTest\a.SYS' + "`r`n"))) {
        Assert-WaechterWahr (Get-SystemIstTreiberEreignis (New-TestSystem7045 -Dienst 'WaechterTestTrim' -Bild $b -Typ '')) ('Treiber: ' + (ConvertTo-WaechterAnzeigeText $b))
    }
    foreach ($b in @(('C:\WaechterTest\a.sys' + $nb), (' "C:\WaechterTest\a.sys' + $nb + '" '), ('C:\WaechterTest\a.sys' + $em))) {
        Assert-WaechterFalsch (Get-SystemIstTreiberEreignis (New-TestSystem7045 -Dienst 'WaechterTestTrim' -Bild $b -Typ '')) ('kein Treiber-Name: ' + (ConvertTo-WaechterAnzeigeText $b))
    }
    Assert-WaechterGleichExakt ('C:\WaechterTest\x.exe' + $nb) (Get-SystemPfadAusRessource ('file:_C:\WaechterTest\x.exe' + $nb)) 'Ressource: U+00A0 am Ende bleibt'
    Assert-WaechterGleichExakt 'C:\WaechterTest\x.exe' (Get-SystemPfadAusRessource "  file:_C:\WaechterTest\x.exe `t") 'Ressource: ASCII-Leerraum am Rand faellt weg'
    Assert-WaechterGleich $null (Get-SystemPfadAusRessource ($nb + 'file:_C:\WaechterTest\x.exe')) 'Ressource: U+00A0 vorn ist keine Ressource'
    foreach ($s in @(('C:\WaechterTest\b.exe' + $nb + ',0'), ('C:\WaechterTest\b.exe,' + $nb + '0'), ('C:\WaechterTest\b.exe,' + $ar), ('"C:\WaechterTest\a.exe' + $nb + '",0'))) {
        Assert-WaechterGleich $null (Get-SystemSymbolPfad $s) ('DisplayIcon ohne eindeutige .exe: ' + (ConvertTo-WaechterAnzeigeText $s))
    }
    Assert-WaechterGleichExakt 'C:\WaechterTest\b.exe' (Get-SystemSymbolPfad "C:\WaechterTest\b.exe, 0 `t") 'DisplayIcon mit ASCII-Leerraum um den Index'
    Assert-WaechterGleichExakt 'C:\WaechterTest\a.exe' (Get-SystemSymbolPfad ' "C:\WaechterTest\a.exe",0 ') 'DisplayIcon mit Leerzeichen am Rand'
    $faelle = @(
        @('Pfad', ('C:\Windows' + $nb), 'Kritisch'), @('Prozess', ('powershell.exe' + $nb), 'Kritisch'), @('Endung', ($em + 'exe'), 'Kritisch'),
        @('Pfad', ('C:\Program Files\WaechterTest' + $nb), 'Hoch'), @('Pfad', ($nb + 'C:\Users\Public\WaechterTest'), 'Hoch'))
    foreach ($fall in $faelle) {
        $b = Get-SystemAusschlussSchwere -Art $fall[0] -Wert $fall[1]
        $text = $fall[0] + ' ' + (ConvertTo-WaechterAnzeigeText $fall[1])
        Assert-WaechterGleich $fall[2] $b.Schwere ('Schwere ' + $text)
        Assert-WaechterWahr ($b.Unsichtbar -eq $true) ('als getarnt markiert: ' + $text)
        Assert-WaechterWahr ($b.Grund.IndexOf('Leerzeichen-Ersatz am Rand', [System.StringComparison]::Ordinal) -ge 0) ('Grund nennt die Tarnung: ' + $text + ': ' + $b.Grund)
    }
    foreach ($fall in @(@('Pfad', '  C:\Program Files\WaechterTest  ', 'Mittel'), @('Prozess', "`tspiel.exe`r`n", 'Mittel'))) {
        $b = Get-SystemAusschlussSchwere -Art $fall[0] -Wert $fall[1]
        Assert-WaechterGleich $fall[2] $b.Schwere ('ASCII-Leerraum am Rand ist keine Tarnung: ' + (ConvertTo-WaechterAnzeigeText $fall[1]))
        Assert-WaechterWahr ($b.Unsichtbar -ne $true) ('nicht als getarnt markiert: ' + (ConvertTo-WaechterAnzeigeText $fall[1]))
    }
    $__tsPref = [pscustomobject]@{ MAPSReporting = 2; SubmitSamplesConsent = 1; PUAProtection = 1; ExclusionExtension = $null; ExclusionIpAddress = $null
        ExclusionPath = @(('C:\Windows' + $nb), '  C:\Program Files\WaechterTest  ', $nb); ExclusionProcess = @("`tspiel.exe`r`n") }
    $d = Get-SystemDefenderLeer
    & {
        function Get-MpComputerStatus { [CmdletBinding()] param() }
        function Get-MpPreference { [CmdletBinding()] param() return $__tsPref }
        function Get-MpThreat { [CmdletBinding()] param() }
        Get-SystemDefenderAusCmdlets -Daten $d
    }
    Assert-WaechterGleich 0 $d.Fehler.Count ('keine Fehler: ' + ($d.Fehler -join '; '))
    Assert-WaechterWahr ($d.AusschluesseLesbar -eq $true) 'Ausnahmen lesbar'
    $pf = $d.Ausschluesse['Pfad']
    Assert-WaechterGleich 3 $pf.Count 'Pfad-Ausnahmen'
    Assert-WaechterGleichExakt ('C:\Windows' + $nb) $pf[0] 'Ausnahme mit U+00A0 am Ende bleibt exakt'
    Assert-WaechterGleichExakt 'C:\Program Files\WaechterTest' $pf[1] 'ASCII-Leerraum am Rand faellt weg'
    Assert-WaechterGleichExakt $nb $pf[2] 'Eintrag nur aus U+00A0 bleibt'
    Assert-WaechterGleichExakt 'spiel.exe' ($d.Ausschluesse['Prozess'][0]) 'Prozess ohne Tab und Zeilenende'
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemDefenderBewertung -Kontext $k -Daten $d }
    Test-TestSystemAlleGueltig $f
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Defender-Ausschluss' -Name ('C:\Windows' + $nb)
    Assert-TestSystemFund -Fund $x -Schwere 'Kritisch' -Indikatoren @('defender-ausschluss', 'ausschluss-pfad', 'unsichtbare-zeichen')
    Assert-WaechterWahr ($x.Titel.IndexOf('<U+00A0>', [System.StringComparison]::Ordinal) -ge 0) ('Titel zeigt das Zeichen: ' + $x.Titel)
    Assert-WaechterWahr ($x.Empfehlung.IndexOf((Join-WaechterTestText @('Mp', 'Preference')), [System.StringComparison]::Ordinal) -lt 0) ('nur der Klickweg, kein Befehl: ' + $x.Empfehlung)
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Defender-Ausschluss' -Name 'C:\Program Files\WaechterTest'
    Assert-TestSystemFund -Fund $x -Schwere 'Mittel'
    Assert-WaechterFalsch (@($x.Indikatoren) -contains 'unsichtbare-zeichen') 'ASCII-Leerraum ist keine Tarnung'
    [void](Get-TestSystemFund -Funde $f -Kategorie 'Defender-Ausschluss' -Name $nb)
    Assert-WaechterGleich 4 @($f | Where-Object { $_.Kategorie -eq 'Defender-Ausschluss' }).Count 'Defender-Ausnahmen: 3 Pfade, 1 Prozess'
}

Register-WaechterTest -Gruppe 'System' -Name 'Defender-Status (Modus Status): feste Schluessel, Typen, Zeiten als Text' -Skript {
    $k = New-WaechterKontext -Modus Status -KeineFragen
    $uhr = [System.Diagnostics.Stopwatch]::StartNew()
    $s = Get-WaechterDefenderStatus -Kontext $k
    $ms = $uhr.ElapsedMilliseconds
    Assert-WaechterWahr ($s -is [System.Collections.Specialized.OrderedDictionary]) 'Rueckgabe ist eine geordnete Hashtable'
    $ist = [System.Collections.Generic.List[string]]::new()
    foreach ($schl in $s.Keys) { $ist.Add([string]$schl) }
    $erwartet = 'echtzeit,verhalten,manipulationsschutz,cloud,pua,probenUebermittlung,signaturVersion,signaturAlterTage,letzterSchnellscan,letzterVollscan,aktiveBedrohungen'
    Assert-WaechterWahr ($erwartet -ceq ($ist.ToArray() -join ',')) ('Schluessel und Reihenfolge: ' + ($ist.ToArray() -join ','))
    foreach ($n in @('echtzeit', 'verhalten', 'manipulationsschutz', 'cloud', 'pua', 'probenUebermittlung')) {
        Assert-WaechterWahr ($null -eq $s[$n] -or $s[$n] -is [bool]) ($n + ' ist bool oder $null')
    }
    Assert-WaechterWahr ($null -eq $s['signaturVersion'] -or $s['signaturVersion'] -is [string]) 'signaturVersion ist Text oder $null'
    foreach ($n in @('signaturAlterTage', 'aktiveBedrohungen')) { Assert-WaechterWahr ($null -eq $s[$n] -or $s[$n] -is [int]) ($n + ' ist int oder $null') }
    foreach ($n in @('letzterSchnellscan', 'letzterVollscan')) {
        Assert-WaechterWahr ($null -eq $s[$n] -or ($s[$n] -is [string] -and $s[$n] -match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}$')) ($n + ' als Text yyyy-MM-ddTHH:mm:ss: ' + $s[$n])
    }
    $json = ConvertTo-Json -InputObject $s -Compress
    Assert-WaechterWahr ($json -notmatch '\\/Date\(') ('keine DateTime-Werte im JSON: ' + $json)
    Assert-WaechterWahr ($null -ne $s['echtzeit']) 'Echtzeitschutz ist auf diesem PC ermittelbar'
    Assert-WaechterWahr ($ms -lt 15000) ('Dauer ' + $ms + ' ms (Ziel: wenige Sekunden)')
}

Register-WaechterTest -Gruppe 'System' -Name 'B2 Defender: Aenderungen aus Ereignis 5007 (abgeschwaecht, Ausnahme, wieder eingeschaltet)' -Skript {
    $t = Get-TestSystemTeile
    $jetzt = Get-Date
    $ev = @(
        (New-TestSystem5007 -Zeit $jetzt.AddDays(-2) -Unterpfad 'Features\TamperProtection' -Alt '0x5' -Neu '0x4'),
        (New-TestSystem5007 -Zeit $jetzt.AddDays(-2) -Unterpfad 'Spynet\SpynetReporting' -Alt '0x2' -Neu '0x0'),
        (New-TestSystem5007 -Zeit $jetzt.AddDays(-1) -Unterpfad ($t.Ausschluss + 'Paths\C:\Users\Public\WaechterTest') -Neu '0x0'),
        (New-TestSystem5007 -Zeit $jetzt.AddDays(-1) -Unterpfad ('Real-Time Protection\' + $t.Echtzeit) -Alt '0x1' -Neu '0x0'),
        (New-TestSystemEreignis -Id 5001 -Zeit $jetzt))
    $a = Get-SystemDefenderAenderungen -Ereignisse $ev
    Assert-WaechterGleich 4 $a.Count 'Anzahl ausgewerteter 5007-Ereignisse'
    Assert-WaechterGleich 'Manipulationsschutz' $a[0].Einstellung 'Einstellung 1'
    Assert-WaechterWahr $a[0].Abgeschwaecht 'TamperProtection 0x5 -> 0x4 ist abgeschwaecht'
    Assert-WaechterGleich 'Cloud' $a[1].Einstellung 'Einstellung 2'
    Assert-WaechterWahr $a[1].Abgeschwaecht 'SpynetReporting 2 -> 0 ist abgeschwaecht'
    Assert-WaechterGleich 'Ausschluss' $a[2].Einstellung 'Einstellung 3'
    Assert-WaechterGleich 'Pfad' $a[2].AusschlussArt 'Art der Ausnahme'
    Assert-WaechterGleich 'C:\Users\Public\WaechterTest' $a[2].Ausschluss 'Wert der Ausnahme'
    Assert-WaechterWahr $a[2].Hinzugefuegt 'Ausnahme wurde hinzugefuegt'
    Assert-WaechterGleich 'Echtzeit' $a[3].Einstellung 'Einstellung 4'
    Assert-WaechterFalsch $a[3].Abgeschwaecht 'Echtzeitschutz wieder eingeschaltet ist keine Abschwaechung'
}

Register-WaechterTest -Gruppe 'System' -Name 'B2 Defender: Bewertung, kuerzlich abgeschaltet, Ausnahmen, anderer Virenschutz' -Skript {
    $t = Get-TestSystemTeile
    $jetzt = Get-Date
    $aend = Get-SystemDefenderAenderungen -Ereignisse @(
        (New-TestSystem5007 -Zeit $jetzt.AddDays(-2) -Unterpfad 'Features\TamperProtection' -Alt '0x5' -Neu '0x4'),
        (New-TestSystem5007 -Zeit $jetzt.AddDays(-2) -Unterpfad 'Spynet\SpynetReporting' -Alt '0x2' -Neu '0x0'),
        (New-TestSystem5007 -Zeit $jetzt.AddDays(-1) -Unterpfad ($t.Ausschluss + 'Paths\C:\Users\Public\WaechterTest') -Neu '0x0'))
    $d = Get-SystemDefenderLeer
    $d.Quelle = 'Test'; $d.Echtzeit = $true; $d.Verhalten = $true; $d.Manipulationsschutz = $false
    $d.Cloud = $false; $d.MapsWert = 0; $d.Proben = $false; $d.ProbenWert = 2; $d.Pua = $false; $d.PuaWert = 0
    $d.SignaturVersion = '1.400.0.0'; $d.SignaturAlterTage = 12
    $d.AusschluesseLesbar = $true
    $d.Ausschluesse = @{ Pfad = @('C:\Users\Public\WaechterTest', 'D:\Spiele'); Endung = @('exe'); Prozess = @(); IP = @() }
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemDefenderBewertung -Kontext $k -Daten $d -Aenderungen $aend }
    Test-TestSystemAlleGueltig $f
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Defender' -Name 'IsTamperProtected'
    Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('defender-manipulationsschutz-aus', 'kuerzlich-abgeschaltet') -Aktion 'Keine'
    Assert-WaechterGleich 'Defender:Manipulationsschutz' $x.Ort 'Ort Manipulationsschutz'
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Defender' -Name 'MAPSReporting'
    Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('kuerzlich-abgeschaltet')
    Assert-WaechterGleich '0' $x.Wert 'Rohwert MAPSReporting'
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Defender' -Name 'SubmitSamplesConsent') -Schwere 'Niedrig'
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Defender' -Name 'PUAProtection') -Schwere 'Niedrig'
    Assert-TestSystemKeinFund -Funde $f -Kategorie 'Defender' -Name 'RealTimeProtectionEnabled' -Nachricht 'Echtzeitschutz ist an'
    Assert-TestSystemKeinFund -Funde $f -Kategorie 'Defender' -Name 'BehaviorMonitorEnabled' -Nachricht 'Verhaltensueberwachung ist an'
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Defender' -Indikator 'signaturen-veraltet') -Schwere 'Mittel'
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Defender-Ausschluss' -Name 'C:\Users\Public\WaechterTest'
    Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('defender-ausschluss', 'ausschluss-pfad', 'kuerzlich-hinzugefuegt')
    Assert-WaechterGleich 'Defender:Ausschluss:Pfad' $x.Ort 'Ort Ausnahme'
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Defender-Ausschluss' -Name 'D:\Spiele'
    Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('defender-ausschluss', 'ausschluss-pfad')
    Assert-WaechterWahr ($x.Beschreibung.IndexOf('Jedes Programm kann dort Dateien ablegen, die Defender dann nicht prueft', [System.StringComparison]::Ordinal) -ge 0) ('Grund im Fundtext: ' + $x.Beschreibung)
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Defender-Ausschluss' -Name 'exe') -Schwere 'Kritisch' -Indikatoren @('ausschluss-endung')
    Assert-WaechterGleich 8 $f.Count 'Anzahl Funde'
    $d2 = Get-SystemDefenderLeer
    $d2.Echtzeit = $false; $d2.Verhalten = $false; $d2.Manipulationsschutz = $false; $d2.AndereAV = [string[]]@('Testvirenschutz')
    $k2 = New-TestSystemKontext
    $f2 = Get-TestSystemFunde { Find-SystemDefenderBewertung -Kontext $k2 -Daten $d2 }
    Test-TestSystemAlleGueltig $f2
    Assert-WaechterGleich 3 $f2.Count 'drei Funde bei anderem Virenschutz'
    foreach ($y in $f2) {
        Assert-WaechterGleich 'Info' $y.Schwere ('anderer Virenschutz: ' + $y.Name)
        Assert-WaechterWahr ($y.Beschreibung -match 'Testvirenschutz') 'Name des anderen Virenschutzes im Text'
    }
}

Register-WaechterTest -Gruppe 'System' -Name 'B2 Defender: Gruppenrichtlinien und Richtlinien-Ausnahmen (Test-Schluessel)' -Skript {
    $t = Get-TestSystemTeile
    $basis = New-WaechterTestRegistrySchluessel -Name 'SysDefRichtlinie'
    Set-WaechterTestRegistryWert -Schluessel $basis -Name $t.AntiSpy -Wert 1 -Art DWord
    Set-WaechterTestRegistryWert -Schluessel $basis -Name 'ServiceKeepAlive' -Wert 1 -Art DWord
    $rt = New-WaechterTestRegistrySchluessel -Name 'SysDefRichtlinie\Real-Time Protection'
    Set-WaechterTestRegistryWert -Schluessel $rt -Name $t.Echtzeit -Wert 1 -Art DWord
    $sp = New-WaechterTestRegistrySchluessel -Name 'SysDefRichtlinie\Spynet'
    Set-WaechterTestRegistryWert -Schluessel $sp -Name 'SpynetReporting' -Wert 0 -Art DWord
    $ex = New-WaechterTestRegistrySchluessel -Name ('SysDefRichtlinie\' + $t.Ausschluss + 'Processes')
    Set-WaechterTestRegistryWert -Schluessel $ex -Name 'powershell.exe' -Wert 0 -Art DWord
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemDefenderRichtlinien -Kontext $k -Basis $basis }
    Test-TestSystemAlleGueltig $f
    foreach ($paar in @(@($basis, $t.AntiSpy), @($rt, $t.Echtzeit), @($sp, 'SpynetReporting'))) {
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Defender' -Name $paar[1]
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('defender-richtlinie') -Aktion 'RegistryWert'
        Assert-WaechterGleich $paar[0] $x.Ort ('Ort ' + $paar[1])
        Assert-WaechterGleich $paar[0] $x.Aktion.Schluessel ('Aktion.Schluessel ' + $paar[1])
        Assert-WaechterGleich $paar[1] $x.Aktion.Name ('Aktion.Name ' + $paar[1])
    }
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Defender-Ausschluss' -Name 'powershell.exe'
    Assert-TestSystemFund -Fund $x -Schwere 'Kritisch' -Indikatoren @('defender-ausschluss', 'defender-richtlinie') -Aktion 'RegistryWert'
    Assert-WaechterGleich 4 $f.Count 'harmlose Richtlinie (ServiceKeepAlive) bleibt still'
}

Register-WaechterTest -Gruppe 'System' -Name 'B9 Ereignisse: 5001/5010, 5007, 1116 (Datei noch da), 7045, 104, 1102' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB9'
    try {
        $t = Get-TestSystemTeile
        $jetzt = Get-Date
        $erkannt = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($ordner, 'erkannt.exe'))
        $dienstExe = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($ordner, 'dienst.exe'))
        $def = [System.Collections.Generic.List[object]]::new()
        $def.Add((New-TestSystemEreignis -Id 5001 -Zeit $jetzt.AddDays(-1)))
        $def.Add((New-TestSystemEreignis -Id 5001 -Zeit $jetzt.AddDays(-3)))
        $def.Add((New-TestSystemEreignis -Id 5010 -Zeit $jetzt.AddDays(-20)))
        $def.Add((New-TestSystem5007 -Zeit $jetzt.AddDays(-2) -Unterpfad ($t.Ausschluss + 'Paths\C:\Users\Public\WaechterTest') -Neu '0x0'))
        $def.Add((New-TestSystem5007 -Zeit $jetzt.AddDays(-2) -Unterpfad 'Features\TamperProtection' -Alt '0x5' -Neu '0x4'))
        $eig = [System.Collections.Generic.List[string]]::new()
        for ($i = 0; $i -lt 22; $i++) { $eig.Add('') }
        $eig[6] = '2147999999'; $eig[7] = 'Test:Win32/WaechterTest.A'; $eig[21] = ('file:_' + $erkannt)
        $def.Add((New-TestSystemEreignis -Id 1116 -Zeit $jetzt.AddDays(-1) -Eigenschaften $eig.ToArray()))
        $sys = [System.Collections.Generic.List[object]]::new()
        $sys.Add((New-TestSystemEreignis -Id 7045 -Zeit $jetzt.AddDays(-1) -Eigenschaften @('WaechterTestDienstA', 'C:\Users\Public\WaechterTest\dienst.exe', 'Kernelmodustreiber')))
        $sys.Add((New-TestSystemEreignis -Id 7045 -Zeit $jetzt.AddDays(-1) -Eigenschaften @('WaechterTestDienstB', ('"' + $dienstExe + '" --dienst'), 'Benutzermodusdienst')))
        $sys.Add((New-TestSystemEreignis -Id 7045 -Zeit $jetzt.AddDays(-1) -Eigenschaften @('WaechterTestDienstC', ((Get-SystemBekannterOrdner -Art System32) + '\svchost.exe -k netsvcs'), 'Benutzermodusdienst')))
        $sys.Add((New-TestSystemEreignis -Id 104 -Zeit $jetzt.AddDays(-4) -Eigenschaften @('Test', 'TESTPC', 'Application')))
        $ereignisse = @{ Defender = $def.ToArray(); System = $sys.ToArray(); PowerShell = @()
            Security = @((New-TestSystemEreignis -Id 1102 -Zeit $jetzt.AddDays(-4) -Eigenschaften @('Test'))) }
        $d = Get-SystemDefenderLeer; $d.Echtzeit = $true; $d.Manipulationsschutz = $true
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemEreignisBewertung -Kontext $k -Ereignisse $ereignisse -Defender $d }
        Test-TestSystemAlleGueltig $f
        $ortDef = 'Ereignis:Microsoft-Windows-Windows Defender/Operational:'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Ort ($ortDef + '5001')
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('defender-abgeschaltet', 'ereignisprotokoll')
        Assert-WaechterWahr ($x.Beschreibung -match '2 Mal') 'Anzahl im Text'
        Assert-WaechterWahr ($x.Beschreibung -match 'wieder eingeschaltet') 'Hinweis: Schutz ist wieder an'
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Ort ($ortDef + '5010')) -Schwere 'Mittel'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Defender-Ausschluss' -Name 'C:\Users\Public\WaechterTest'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('kuerzlich-hinzugefuegt')
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'Manipulationsschutz'
        Assert-TestSystemFund -Fund $x -Schwere 'Mittel'
        Assert-WaechterGleich ($ortDef + '5007') $x.Ort 'Ort 5007'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Defender-Verlauf'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('defender-erkennung', 'datei-noch-vorhanden') -Aktion 'Datei'
        Assert-WaechterWahr ($x.Ort -ieq $erkannt) ('Ort ist die erkannte Datei: ' + $x.Ort)
        Assert-WaechterWahr ([string]$x.Aktion.Pfad -ieq $erkannt) 'Aktion.Pfad'
        Assert-WaechterWahr (-not [string]::IsNullOrEmpty([string]$x.Daten.DateiHash)) 'DateiHash fuer die Quarantaene'
        Assert-TestSystemKeinFund -Funde $f -Name 'WaechterTestDienstA' -Nachricht 'Treiber-Ereignis gehoert zur Treiber-Pruefung (B13)'
        if (Test-WaechterBenutzerPfad $dienstExe) {
            Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTestDienstB') -Schwere 'Hoch' -Indikatoren @('benutzerpfad')
        }
        Assert-TestSystemKeinFund -Funde $f -Name 'WaechterTestDienstC' -Nachricht 'Dienst aus System32'
        $td = New-TestSystemTreiberDaten; $td.Installationen = $sys.ToArray()
        $kt = New-TestSystemKontext
        $ft = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $kt -Daten $td }
        Test-TestSystemAlleGueltig $ft
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $ft -Kategorie 'Treiber' -Name 'WaechterTestDienstA') -Schwere 'Hoch' -Indikatoren @('kernel-treiber', 'treiber-installiert', 'treiber-benutzerordner')
        foreach ($n in @('WaechterTestDienstB', 'WaechterTestDienstC')) { Assert-TestSystemKeinFund -Funde $ft -Name $n -Nachricht ('Benutzermodus-Dienst ' + $n + ' gehoert zu B9') }
        Assert-WaechterGleich 1 $ft.Count 'B13: nur DienstA'
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'Eventlog') -Schwere 'Mittel' -Indikatoren @('protokoll-geloescht')
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'Security') -Schwere 'Hoch' -Indikatoren @('protokoll-geloescht')
        $d2 = Get-SystemDefenderLeer; $d2.Manipulationsschutz = $false
        $k2 = New-TestSystemKontext
        $ev2 = @{ Defender = @((New-TestSystem5007 -Zeit $jetzt.AddDays(-2) -Unterpfad 'Features\TamperProtection' -Alt '0x5' -Neu '0x4')); System = @(); PowerShell = @(); Security = @() }
        $f2 = Get-TestSystemFunde { Find-SystemEreignisBewertung -Kontext $k2 -Ereignisse $ev2 -Defender $d2 }
        Assert-WaechterGleich 0 $f2.Count 'keine Doppelmeldung zum aktuellen Zustand'
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B9 Ereignis 4104: fremder Skriptblock Mittel, Engine-Ordner und harmlose Bloecke still' -Skript {
    $t = Get-TestSystemTeile
    $fremd = '$d = ' + $t.B64 + '($x); ' + $t.Iex + ' ([Text.Encoding]::UTF8.GetString($d)); Write-Output test'
    $b = Test-WaechterBefehl -Text $fremd -MaxLaenge 300000
    Assert-WaechterWahr ($b.Punkte -ge 50) ('Vorbedingung: Testtext hat mindestens 50 Punkte (' + $b.Punkte + ')')
    $jetzt = Get-Date
    $neu = { param([string]$Text, [string]$Pfad, [string]$Block) @{ Defender = @(); System = @(); Security = @()
            PowerShell = @((New-TestSystemEreignis -Id 4104 -Zeit $jetzt.AddHours(-2) -Eigenschaften @('1', '1', $Text, $Block, $Pfad))) } }
    $k = New-TestSystemKontext
    $basis = ([string]$k.Basisordner).TrimEnd('\')
    $ev = & $neu $fremd ($basis + '\modules\Fremd.ps1') '{11111111-1111-1111-1111-111111111111}'
    $f = Get-TestSystemFunde { Find-SystemEreignisBewertung -Kontext $k -Ereignisse $ev }
    Assert-WaechterGleich 0 $f.Count 'Skriptblock aus dem Engine-Ordner'
    $k = New-TestSystemKontext
    $ev = & $neu $fremd 'C:\Users\Public\WaechterTest\lader.ps1' '{22222222-2222-2222-2222-222222222222}'
    $f = Get-TestSystemFunde { Find-SystemEreignisBewertung -Kontext $k -Ereignisse $ev }
    Test-TestSystemAlleGueltig $f
    Assert-WaechterGleich 1 $f.Count 'ein Fund fuer den fremden Skriptblock'
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Indikator 'skriptblock-warnung'
    Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Aktion 'Keine'
    Assert-WaechterGleich 'C:\Users\Public\WaechterTest\lader.ps1' $x.Name 'Name = Skriptpfad'
    Assert-WaechterGleich 'Ereignis:Microsoft-Windows-PowerShell/Operational:4104' $x.Ort 'Ort 4104'
    Assert-WaechterFalsch $x.Daten.ZielExistiert 'Skriptdatei existiert nicht mehr'
    $k = New-TestSystemKontext
    $ev = & $neu $fremd '' '{33333333-3333-3333-3333-333333333333}'
    $f = Get-TestSystemFunde { Find-SystemEreignisBewertung -Kontext $k -Ereignisse $ev }
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'Skriptblock') -Schwere 'Mittel'
    $k = New-TestSystemKontext
    $ev = & $neu 'Write-Output test; Get-Date' 'C:\Users\Public\WaechterTest\harmlos.ps1' '{44444444-4444-4444-4444-444444444444}'
    $f = Get-TestSystemFunde { Find-SystemEreignisBewertung -Kontext $k -Ereignisse $ev }
    Assert-WaechterGleich 0 $f.Count 'harmloser Skriptblock'
}

Register-WaechterTest -Gruppe 'System' -Name 'B9 Ereignis 4104: Kopie dieser Engine an anderem Ort (gleich still, andere Version Info, fremde Datei Mittel)' -Skript {
    $t = Get-TestSystemTeile
    $kodiert = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes('Write-Output test'))
    $zeilen = [System.Collections.Generic.List[string]]::new()
    $zeilen.Add('function Get-WaechterTestKopieAufruf {')
    $zeilen.Add('    # Testkopie: setzt eine Befehlszeile nur als Text zusammen')
    $zeilen.Add('    param([string]$Ordner = ''C:\Users\Public\WaechterTest'')')
    $zeilen.Add('    $teile = [System.Collections.Generic.List[string]]::new()')
    for ($i = 1; $i -le 12; $i++) { $zeilen.Add(('    $teile.Add(''Write-Output test ' + $i.ToString('00') + ''')')) }
    $zeilen.Add(('    $aufruf = ''powershell.exe -NoProfile ' + $t.Versteckt + ' ' + $t.Umgehen + ' ' + $t.Enc + ' ' + $kodiert + ''''))
    $zeilen.Add('    return $aufruf')
    $zeilen.Add('}')
    $gleich = $zeilen.ToArray() -join "`n"
    $b = Test-WaechterBefehl -Text $gleich -MaxLaenge 300000
    Assert-WaechterWahr ($b.Punkte -ge 50) ('Vorbedingung: der Block allein hat mindestens 50 Punkte (' + $b.Punkte + ')')
    $anders = [System.Collections.Generic.List[string]]::new($zeilen)
    $anders[0] = $anders[0] + ' # andere Version'
    $aehnlich = $anders.ToArray() -join "`n"
    $b = Test-WaechterBefehl -Text $aehnlich -MaxLaenge 300000
    Assert-WaechterWahr ($b.Punkte -ge 50) ('Vorbedingung: der veraenderte Block hat mindestens 50 Punkte (' + $b.Punkte + ')')
    $jetzt = Get-Date
    $neu = { param([string]$Text, [string]$Block, [string]$Pfad) New-TestSystemEreignis -Id 4104 -Zeit $jetzt.AddHours(-2) -Eigenschaften @('1', '1', $Text, $Block, $Pfad) }
    $kopie = 'C:\Program Files\WaechterTestKopie\engine\lib\Common.ps1'
    $alt = 'C:\Program Files\WaechterTestAlt\engine\lib\Common.ps1'
    $ordner = New-WaechterTestOrdner -Name 'SysB9Engine'
    try {
        $inhalt = '# Test-Engine-Datei fuer B9 4104 (nur Text, wird nie ausgefuehrt)' + "`r`n`r`n" + ($zeilen.ToArray() -join "`r`n") + "`r`n`r`n" + '# Ende der Test-Engine-Datei' + "`r`n"
        [void](Set-TestSystemText -Pfad ([System.IO.Path]::Combine($ordner, 'lib\Common.ps1')) -Text $inhalt)
        $k = New-TestSystemKontext
        $k.Basisordner = $ordner
        Assert-WaechterGleichExakt 'Gleich' (Get-SystemEigenerSkriptblock -Kontext $k -Pfad $kopie -Text $gleich -Cache (Get-SystemTabelle)) 'woertliche Kopie'
        Assert-WaechterGleichExakt 'Aehnlich' (Get-SystemEigenerSkriptblock -Kontext $k -Pfad $alt -Text $aehnlich -Cache (Get-SystemTabelle)) 'veraenderte Kopie'
        $ev = @{ Defender = @(); System = @(); Security = @(); PowerShell = @(
                (& $neu $gleich '{55555555-5555-5555-5555-555555555555}' $kopie),
                (& $neu $aehnlich '{66666666-6666-6666-6666-666666666666}' $alt)) }
        $f = Get-TestSystemFunde { Find-SystemEreignisBewertung -Kontext $k -Ereignisse $ev }
        Test-TestSystemAlleGueltig $f
        Assert-WaechterGleich 1 $f.Count 'nur die veraenderte Kopie wird gemeldet'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Indikator 'engine-kopie'
        Assert-TestSystemFund -Fund $x -Schwere 'Info'
        Assert-WaechterGleich $alt $x.Name 'Name = Pfad der Kopie'
        $k = New-TestSystemKontext
        $k.Basisordner = $ordner
        $ev = @{ Defender = @(); System = @(); Security = @(); PowerShell = @((& $neu $gleich '{77777777-7777-7777-7777-777777777777}' 'C:\Users\Public\WaechterTest\lader.ps1')) }
        $f = Get-TestSystemFunde { Find-SystemEreignisBewertung -Kontext $k -Ereignisse $ev }
        Test-TestSystemAlleGueltig $f
        Assert-WaechterGleich 1 $f.Count 'derselbe Block aus einer fremden Datei'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Indikator 'skriptblock-warnung' -Name 'C:\Users\Public\WaechterTest\lader.ps1'
        Assert-TestSystemFund -Fund $x -Schwere 'Mittel'
        Assert-WaechterFalsch (@($x.Indikatoren) -contains 'engine-kopie') 'fremde Datei ist keine Engine-Kopie'
        $k = New-TestSystemKontext
        $ev = @{ Defender = @(); System = @(); Security = @(); PowerShell = @((& $neu $gleich '{88888888-8888-8888-8888-888888888888}' $kopie)) }
        $f = Get-TestSystemFunde { Find-SystemEreignisBewertung -Kontext $k -Ereignisse $ev }
        Test-TestSystemAlleGueltig $f
        Assert-WaechterGleich 1 $f.Count 'gleicher Dateiname ohne passenden Engine-Code'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Indikator 'skriptblock-warnung' -Name $kopie
        Assert-TestSystemFund -Fund $x -Schwere 'Mittel'
        Assert-WaechterFalsch (@($x.Indikatoren) -contains 'engine-kopie') 'der Dateiname allein macht keine Engine-Kopie'
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B3 Prozesse: Namensimitation, Tippfehler, Mining-Port; Systemprozesse und Chromecast still' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB3'
    try {
        $werkzeug = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($ordner, 'werkzeug.exe'))
        $svc = [System.IO.Path]::Combine((Get-SystemBekannterOrdner -Art System32), 'svchost.exe')
        $exp = [System.IO.Path]::Combine((Get-SystemBekannterOrdner -Art Windows), 'explorer.exe')
        $p = [System.Collections.Generic.List[object]]::new()
        $p.Add((New-TestSystemProzess -ProzessId 900000021 -Name 'svchost.exe' -Pfad 'C:\Users\Public\WaechterTest\svchost.exe' -Befehl 'C:\Users\Public\WaechterTest\svchost.exe -k WaechterTest'))
        $p.Add((New-TestSystemProzess -ProzessId 900000023 -Name 'scvhost.exe' -Pfad 'C:\Users\Public\WaechterTest\scvhost.exe' -Befehl 'C:\Users\Public\WaechterTest\scvhost.exe'))
        $p.Add((New-TestSystemProzess -ProzessId 900000025 -Name 'svchost.exe' -Pfad $svc -Befehl ($svc + ' -k netsvcs -p')))
        $p.Add((New-TestSystemProzess -ProzessId 900000027 -Name 'explorer.exe' -Pfad $exp -Befehl $exp))
        $p.Add((New-TestSystemProzess -ProzessId 900000029 -Name 'werkzeug.exe' -Pfad $werkzeug -Befehl ('"' + $werkzeug + '"')))
        $p.Add((New-TestSystemProzess -ProzessId 900000031 -Name 'mediaplayer.exe' -Pfad 'C:\Program Files\WaechterTest\mediaplayer.exe' -Befehl 'mediaplayer.exe'))
        $v = @(
            [pscustomobject]@{ Pid = 900000029; LokalAdresse = '192.168.1.20'; LokalPort = 50123; ZielAdresse = '203.0.113.10'; ZielPort = 3333; Zustand = 'Established' },
            [pscustomobject]@{ Pid = 900000031; LokalAdresse = '192.168.1.20'; LokalPort = 50124; ZielAdresse = '192.168.1.50'; ZielPort = 8009; Zustand = 'Established' },
            [pscustomobject]@{ Pid = 900000027; LokalAdresse = '192.168.1.20'; LokalPort = 50125; ZielAdresse = '192.168.1.50'; ZielPort = 8008; Zustand = 'Established' })
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemProzessBewertung -Kontext $k -Prozesse $p.ToArray() -Verbindungen $v }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Prozess' -Indikator 'namensimitation'
        Assert-TestSystemFund -Fund $x -Schwere 'Kritisch' -Indikatoren @('datei-fehlt')
        Assert-WaechterGleich 'C:\Users\Public\WaechterTest\svchost.exe' $x.Ort 'Ort = Programmpfad'
        Assert-WaechterGleich 900000021 $x.Daten.Pid 'Daten.Pid'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Prozess' -Indikator 'tippfehler-name'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch'
        Assert-WaechterGleich 'scvhost.exe' $x.Name 'Name Tippfehler-Prozess'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Prozess' -Indikator 'miner-port'
        Assert-TestSystemFund -Fund $x -Schwere 'Kritisch' -Indikatoren @('unsigniert-benutzerpfad')
        Assert-WaechterWahr ($x.Ort -ieq $werkzeug) ('Ort Mining-Prozess: ' + $x.Ort)
        Assert-WaechterWahr ([string]$x.Daten.Hinweis -match '203\.0\.113\.10:3333') 'Verbindung im Hinweis'
        if (Test-WaechterBenutzerPfad $werkzeug) { Assert-WaechterGleich 'Datei' $x.Aktion.Typ 'unsigniertes Programm im Benutzerordner: Aktion Datei' }
        foreach ($o in @($svc, $exp, 'C:\Program Files\WaechterTest\mediaplayer.exe')) { Assert-TestSystemKeinFund -Funde $f -Ort $o -Nachricht ('legitimer Prozess ' + $o) }
        Assert-WaechterGleich 3 $f.Count 'genau drei Prozess-Funde'
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B3 Prozesse: Claude-App (Hilfsskript Info, Sitzung Niedrig, gefaelschte App nicht herabgestuft)' -Skript {
    $claude = $null
    foreach ($pr in @(Get-Process -Name 'claude' -ErrorAction SilentlyContinue)) {
        $pp = $null; try { $pp = [string]$pr.Path } catch { }
        if ($pp -and (Test-WaechterClaudeApp -Pfad $pp)) { $claude = $pp; break }
    }
    if (-not $claude) { Skip-WaechterTest 'keine echte Claude-App (claude.exe von Anthropic) gefunden' }
    $kk = Get-SystemKonstanten
    $t = Get-TestSystemTeile
    $sys32 = [Environment]::GetFolderPath([Environment+SpecialFolder]::System)
    $psExe = [System.IO.Path]::Combine($sys32, 'WindowsPowerShell\v1.0\powershell.exe')
    $cmdExe = [System.IO.Path]::Combine($sys32, 'cmd.exe')
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.Append($kk.ClaudeHilfVorspann)
    foreach ($m in $kk.ClaudeHilfMerkmale) { [void]$sb.Append("`n# ").Append($m) }
    for ($i = 0; $i -lt 20; $i++) { [void]$sb.Append("`n# Write-Output test") }
    $b64 = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($sb.ToString()))
    $hilf = $psExe + ' -NoProfile -NonInteractive -NoLogo ' + $t.Enc + ' ' + $b64
    Assert-WaechterWahr (Get-SystemIstClaudeHilfsskript -Pfad $psExe -Befehl $hilf) 'Vorbedingung: Hilfsskript wird erkannt'
    $jetzt = Get-Date
    $liste = @(
        (New-TestSystemProzess -ProzessId 900000011 -Name 'claude.exe' -Pfad $claude -Befehl ('"' + $claude + '"') -Start $jetzt.AddMinutes(-30)),
        (New-TestSystemProzess -ProzessId 900000013 -ElternId 900000011 -Name 'powershell.exe' -Pfad $psExe -Befehl $hilf -Start $jetzt.AddMinutes(-1)))
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemProzessBewertung -Kontext $k -Prozesse $liste }
    Test-TestSystemAlleGueltig $f
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Prozess' -Indikator 'claude-hilfsskript'
    Assert-TestSystemFund -Fund $x -Schwere 'Info' -Aktion 'Keine'
    Assert-WaechterGleich 900000013 $x.Daten.Pid 'Pid des Hilfsskripts'
    Assert-TestSystemKeinFund -Funde $f -Name 'claude.exe' -Nachricht 'echte Claude-App'
    $liste = @(
        (New-TestSystemProzess -ProzessId 900000041 -Name 'claude.exe' -Pfad 'C:\Users\Public\WaechterTest\claude.exe' -Start $jetzt.AddMinutes(-30)),
        (New-TestSystemProzess -ProzessId 900000043 -ElternId 900000041 -Name 'powershell.exe' -Pfad $psExe -Befehl $hilf -Start $jetzt.AddMinutes(-1)))
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemProzessBewertung -Kontext $k -Prozesse $liste }
    Test-TestSystemAlleGueltig $f
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Prozess' -Name 'powershell.exe'
    Assert-WaechterWahr ((Get-WaechterSchwereRang $x.Schwere) -ge (Get-WaechterSchwereRang 'Mittel')) ('gefaelschte Claude-App: Schwere ' + $x.Schwere)
    Assert-WaechterFalsch (@($x.Indikatoren) -contains 'claude-hilfsskript') 'kein Claude-Hinweis bei Faelschung'
    $sitzung = '"' + $psExe + '" -NoProfile ' + $t.Versteckt + ' ' + $t.Umgehen + ' -Command "Write-Output test"'
    $bs = Test-WaechterBefehl -Text $sitzung
    Assert-WaechterWahr ($bs.Punkte -ge 25 -and $bs.Punkte -lt 50) ('Vorbedingung: 25 bis 49 Punkte (' + $bs.Punkte + ')')
    $liste = @(
        (New-TestSystemProzess -ProzessId 900000051 -Name 'claude.exe' -Pfad $claude -Befehl ('"' + $claude + '"') -Start $jetzt.AddMinutes(-30)),
        (New-TestSystemProzess -ProzessId 900000053 -ElternId 900000051 -Name 'cmd.exe' -Pfad $cmdExe -Befehl ($cmdExe + ' /d /s /c "Write-Output test"') -Start $jetzt.AddMinutes(-2)),
        (New-TestSystemProzess -ProzessId 900000055 -ElternId 900000053 -Name 'powershell.exe' -Pfad $psExe -Befehl $sitzung -Start $jetzt.AddMinutes(-1)))
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemProzessBewertung -Kontext $k -Prozesse $liste }
    Test-TestSystemAlleGueltig $f
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Prozess' -Indikator 'claude-sitzung'
    Assert-TestSystemFund -Fund $x -Schwere 'Niedrig' -Aktion 'Keine'
    Assert-WaechterGleich 900000055 $x.Daten.Pid 'Pid des Sitzungsbefehls'
    Assert-WaechterWahr ([string]$x.Daten.Vorfahren -match 'claude\.exe') ('Vorfahren: ' + $x.Daten.Vorfahren)
}

Register-WaechterTest -Gruppe 'System' -Name 'B3/B9 Freigaben exakt: Claude-Hilfsskript und Engine-Skriptblock nur in genau der Form des Erzeugers (U+00A0/U+2003 vorn oder hinten heben die Freigabe auf)' -Skript {
    $kk = Get-SystemKonstanten
    $t = Get-TestSystemTeile
    $psExe = [System.IO.Path]::Combine(([Environment]::GetFolderPath([Environment+SpecialFolder]::System)), 'WindowsPowerShell\v1.0\powershell.exe')
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.Append($kk.ClaudeHilfVorspann)
    foreach ($m in $kk.ClaudeHilfMerkmale) { [void]$sb.Append("`n# ").Append($m) }
    for ($i = 0; $i -lt 20; $i++) { [void]$sb.Append("`n# Write-Output test") }
    $b64 = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($sb.ToString()))
    $echt = $psExe + ' -NoProfile -NonInteractive -NoLogo ' + $t.Enc + ' ' + $b64
    Assert-WaechterWahr (Get-SystemIstClaudeHilfsskript -Pfad $psExe -Befehl $echt) 'Form der App wird erkannt'
    $nbsp = [string][char]0xA0; $em = [string][char]0x2003
    $falsch = [ordered]@{
        'U+00A0 vorn' = ($nbsp + $echt)
        'U+00A0 hinten' = ($echt + $nbsp)
        'U+2003 vorn' = ($em + $echt)
        'U+2003 hinten' = ($echt + $em)
        'Leerzeichen hinten' = ($echt + ' ')
        'Zeilenumbruch hinten' = ($echt + "`n")
        'U+00A0 vor dem Base64-Teil' = ($echt.Replace((' ' + $b64), ($nbsp + $b64)))
        'Tab statt Leerzeichen' = ($echt.Replace(' -NoLogo', ("`t" + '-NoLogo')))
        'Schalter klein geschrieben' = ($echt.Replace('-NoProfile', '-noprofile'))
        'Pfad in Anfuehrungszeichen' = ('"' + $psExe + '"' + $echt.Substring($psExe.Length))
        'anderer Pfad als der des Prozesses' = ([regex]::Replace($echt, '(?i)\\System32\\', '\SysWOW64\'))
    }
    foreach ($n in $falsch.Keys) {
        Assert-WaechterFalsch ([string]::Equals([string]$falsch[$n], $echt, [System.StringComparison]::Ordinal)) ('Vorbedingung: Variante weicht ab (' + $n + ')')
        Assert-WaechterFalsch (Get-SystemIstClaudeHilfsskript -Pfad $psExe -Befehl $falsch[$n]) ('keine Freigabe: ' + $n)
    }
    $k = New-TestSystemKontext
    $teil = Get-TestSystemEngineAuszug -Datei ([System.IO.Path]::Combine(([string]$k.Basisordner), 'lib\Common.ps1'))
    $gleich = $teil.ToArray() -join "`n"
    $kopie = 'C:\Program Files\WaechterTestKopie\engine\lib\Common.ps1'
    Assert-WaechterGleichExakt 'Gleich' (Get-SystemEigenerSkriptblock -Kontext $k -Pfad $kopie -Text $gleich -Cache (Get-SystemTabelle)) 'woertlicher Auszug'
    foreach ($z in @($nbsp, $em)) {
        $code = 'U+{0:X4}' -f [int][char]$z
        $r = Get-SystemEigenerSkriptblock -Kontext $k -Pfad $kopie -Text ($z + $gleich + $z) -Cache (Get-SystemTabelle)
        Assert-WaechterFalsch ([string]::Equals($r, 'Gleich', [System.StringComparison]::Ordinal)) ($code + ' vor und hinter dem Text: ' + $r)
        $jede = ($teil.ToArray() | ForEach-Object { $z + $_ + $z }) -join "`n"
        $r = Get-SystemEigenerSkriptblock -Kontext $k -Pfad $kopie -Text $jede -Cache (Get-SystemTabelle)
        Assert-WaechterGleichExakt '' $r ($code + ' vor und hinter jeder Zeile: weder Gleich noch Aehnlich')
    }
}

Register-WaechterTest -Gruppe 'System' -Name 'B4 Getarnte Dateien: Bild mit Programmkopf, doppelte Endung, Wurzelordner, Temp-Treiber; echte Bilder still' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB4'
    try {
        $app = [System.IO.Path]::Combine($ordner, 'appdata')
        $ms = [System.IO.Path]::Combine($app, 'Microsoft')
        $temp = [System.IO.Path]::Combine($ordner, 'temp')
        $tarn = [System.IO.Path]::Combine($temp, 'wu_cache_test')
        $neu = [System.IO.Path]::Combine($temp, 'neu')
        [void](New-TestSystemPe -Pfad ([System.IO.Path]::Combine($ms, 'Hintergrund.jpeg')))
        [void](New-TestSystemJpeg -Pfad ([System.IO.Path]::Combine($ms, 'Foto.jpeg')))
        [void](New-TestSystemPe -Pfad ([System.IO.Path]::Combine($ms, 'Klein.png')) -Groesse 1024)
        [void](Set-TestSystemText -Pfad ([System.IO.Path]::Combine($ms, 'notiz.txt')) -Text 'Write-Output test')
        [void](Set-TestSystemText -Pfad ([System.IO.Path]::Combine($app, 'Rechnung.pdf.exe')) -Text 'Write-Output test')
        $direkt = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($app, 'direkt.exe'))
        [void](New-TestSystemPe -Pfad ([System.IO.Path]::Combine($tarn, 'lader.exe')))
        [void](New-TestSystemPe -Pfad ([System.IO.Path]::Combine($tarn, 'treiber.sys')))
        [void](New-TestSystemPe -Pfad ([System.IO.Path]::Combine($neu, 'werkzeug.exe')))
        $orte = @(
            [pscustomobject]@{ Wurzel = $app; Tiefe = 3; Auslassen = [string[]]@(); Paare = [string[]]@(); NurNeu = $false; Art = 'AppData' },
            [pscustomobject]@{ Wurzel = $temp; Tiefe = 2; Auslassen = [string[]]@(); Paare = [string[]]@(); NurNeu = $false; Art = 'Temp' })
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemGetarnteDateien -Kontext $k -Orte $orte -Wurzelordner @($app, $temp) }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Getarnte Datei' -Name 'Hintergrund.jpeg'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('pe-getarnt', 'getarnte-endung') -Aktion 'Datei'
        Assert-WaechterWahr (-not [string]::IsNullOrEmpty([string]$x.Daten.DateiHash)) 'DateiHash'
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Getarnte Datei' -Name 'Rechnung.pdf.exe') -Schwere 'Hoch' -Indikatoren @('doppelte-endung')
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Verdaechtige Datei' -Name 'direkt.exe') -Schwere 'Hoch' -Indikatoren @('programm-in-wurzelordner', 'unsigniert-benutzerpfad') -Aktion 'Datei'
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Verdaechtige Datei' -Name 'treiber.sys') -Schwere 'Hoch' -Indikatoren @('treiber-in-temp', 'tarnordner', 'treiber-lader-muster')
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Verdaechtige Datei' -Name 'lader.exe') -Schwere 'Hoch' -Indikatoren @('neues-programm-temp', 'tarnordner', 'treiber-lader-muster')
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Verdaechtige Datei' -Name 'werkzeug.exe') -Schwere 'Mittel' -Indikatoren @('neues-programm-temp')
        foreach ($n in @('Foto.jpeg', 'Klein.png', 'notiz.txt')) { Assert-TestSystemKeinFund -Funde $f -Name $n -Nachricht ('harmlose Datei ' + $n) }
        Assert-WaechterGleich 6 $f.Count 'Anzahl Funde'
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $direkt -Schwere 'Hoch') 'gemeldete Datei ist fuer andere Pruefungen (als Hoch) registriert'
        Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $direkt -Schwere 'Kritisch') 'ein spaeterer Kritisch-Fund zur Datei bliebe sichtbar'
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B4 Temp-Ordner: LocalAppData\Temp, TMP und TEMP verglichen und je einmal geprueft; im Netz oder auf allgemeinem Ordner nicht angefasst, ein Hinweis' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysTemp'
    try {
        $o = [System.StringComparison]::OrdinalIgnoreCase
        $std = ConvertTo-WaechterNormPfad (Get-SystemBekannterOrdner -Art Temp) -OhneUmgebung
        $lad = Get-SystemBekannterOrdner -Art LocalAppData
        $winTemp = ConvertTo-WaechterNormPfad ([System.IO.Path]::Combine((Get-SystemBekannterOrdner -Art Windows), 'Temp')) -OhneUmgebung
        Assert-WaechterWahr (-not [string]::IsNullOrEmpty($std)) 'Vorbedingung: <LocalAppData>\Temp bekannt'
        $pruefe = {
            param([object]$Erg, [string[]]$Ordner, [string[]]$Aus, [string]$Fall)
            Assert-WaechterGleich $Ordner.Count $Erg.Ordner.Count ('Anzahl Temp-Ordner: ' + $Fall + ' (' + ($Erg.Ordner -join ' ; ') + ')')
            for ($i = 0; $i -lt $Ordner.Count; $i++) { Assert-WaechterGleichExakt $Ordner[$i] $Erg.Ordner[$i] ('Temp-Ordner ' + $i + ': ' + $Fall) }
            $ist = [System.Collections.Generic.List[string]]::new()
            foreach ($a in $Erg.Ausgelassen) { $ist.Add(([string]$a.Variable + '|' + [string]$a.Wert + '|' + [string]$a.Art)) }
            Assert-WaechterGleichExakt ($Aus -join ' ; ') ($ist.ToArray() -join ' ; ') ('Ausgelassen: ' + $Fall)
        }
        $sortiert = { param([string[]]$Pfade) return , [string[]]@($Pfade | Sort-Object -Property @{ Expression = { $_.Length }; Descending = $true }) }
        $gleich = @(($std.ToUpperInvariant() + '\'), (($lad + '\Temp\..\Temp').Replace('\', '/')), ($lad + '\.\Temp'), ('  ' + $std + ' '),
            ([string][char]34 + $std + [char]34), '', '   ')
        foreach ($v in $gleich) {
            & $pruefe (Get-SystemTempOrdner -Temp $v) @($std) @() ('TEMP [' + $v + ']')
            & $pruefe (Get-SystemTempOrdner -Tmp $v) @($std) @() ('TMP [' + $v + ']')
        }
        $eigen = [System.IO.Path]::Combine($ordner, 'eigenes\tmp')
        $eigen2 = [System.IO.Path]::Combine($ordner, 'tmp2')
        [void][System.IO.Directory]::CreateDirectory($eigen)
        [void][System.IO.Directory]::CreateDirectory($eigen2)
        $eigenN = ConvertTo-WaechterNormPfad $eigen -OhneUmgebung
        $eigen2N = ConvertTo-WaechterNormPfad $eigen2 -OhneUmgebung
        foreach ($v in @(($eigen + '\'), $winTemp, 'C:\WaechterTestTmp')) {
            $n = ConvertTo-WaechterNormPfad $v -OhneUmgebung
            & $pruefe (Get-SystemTempOrdner -Temp $v) (& $sortiert @($std, $n)) @() ('eigener TEMP ' + $v)
            & $pruefe (Get-SystemTempOrdner -Tmp $v) (& $sortiert @($std, $n)) @() ('eigener TMP ' + $v)
        }
        & $pruefe (Get-SystemTempOrdner -Temp $eigen -Tmp $eigen2) (& $sortiert @($std, $eigenN, $eigen2N)) @() 'TEMP und TMP verschieden'
        & $pruefe (Get-SystemTempOrdner -Temp $eigen -Tmp ($eigen.ToUpperInvariant() + '\')) (& $sortiert @($std, $eigenN)) @() 'TMP = TEMP (andere Schreibweise)'
        & $pruefe (Get-SystemTempOrdner -Temp '' -MitWindows) (& $sortiert @($std, $winTemp)) @() 'mit Windows\Temp'
        & $pruefe (Get-SystemTempOrdner -Temp ($winTemp + '\') -MitWindows) (& $sortiert @($std, $winTemp)) @() 'TEMP = Windows\Temp, mit Windows\Temp'
        $netzFaelle = [System.Collections.Generic.List[string]]::new()
        foreach ($v in @('\\203.0.113.10\temp', '//203.0.113.10/temp', '\\?\UNC\203.0.113.10\temp', 'file://203.0.113.10/temp', '\\localhost\c$\Temp')) { $netzFaelle.Add($v) }
        $frei = Get-TestSystemFreiesLaufwerk
        if ($frei) { $netzFaelle.Add($frei + ':\Temp') }
        $__tsNormEcht = ${function:ConvertTo-WaechterNormPfad}
        $__tsNormAufrufe = [System.Collections.Generic.List[string]]::new()
        & {
            function ConvertTo-WaechterNormPfad { param([AllowNull()][string]$Pfad, [switch]$OhneUmgebung) $__tsNormAufrufe.Add([string]$Pfad); return (& $__tsNormEcht -Pfad $Pfad -OhneUmgebung) }
            function Test-WaechterNetzLaufwerk { param([Parameter(Mandatory = $true)][string]$Buchstabe) return ($null -ne $frei -and [string]::Equals($Buchstabe.Substring(0, 1), $frei, [System.StringComparison]::OrdinalIgnoreCase)) }
            foreach ($v in $netzFaelle) {
                $__tsNormAufrufe.Clear()
                & $pruefe (Get-SystemTempOrdner -Temp $v) @($std) @('TEMP|' + $v + '|Netz') ('TEMP im Netz ' + $v)
                & $pruefe (Get-SystemTempOrdner -Tmp $v -Temp $eigen) (& $sortiert @($std, $eigenN)) @('TMP|' + $v + '|Netz') ('TMP im Netz, TEMP eigen ' + $v)
                & $pruefe (Get-SystemTempOrdner -Tmp $v -Temp $v) @($std) @('TEMP und TMP|' + $v + '|Netz') ('TMP = TEMP im Netz ' + $v)
                foreach ($a in $__tsNormAufrufe) { Assert-WaechterFalsch ([string]::Equals($a, $v, [System.StringComparison]::Ordinal)) ('Netzwerkpfad normalisiert: ' + $v) }
            }
        }
        $allg = @($std.Substring(0, 3), (Get-SystemBekannterOrdner -Art Windows), (Get-SystemBekannterOrdner -Art Profil), (Get-SystemBekannterOrdner -Art Benutzer),
            ($lad + '\'), [System.IO.Path]::GetDirectoryName($lad), (Get-SystemBekannterOrdner -Art Programme), (Get-SystemBekannterOrdner -Art ProgramData), 'Temp', '\Temp')
        foreach ($v in $allg) {
            & $pruefe (Get-SystemTempOrdner -Temp $v) @($std) @('TEMP|' + $v + '|Allgemein') ('TEMP allgemein ' + $v)
            & $pruefe (Get-SystemTempOrdner -Tmp $v) @($std) @('TMP|' + $v + '|Allgemein') ('TMP allgemein ' + $v)
        }
        $__tsTempEcht = ${function:Get-SystemTempOrdner}
        $__tsTempWert = $eigen; $__tsTmpWert = $eigen2
        function Get-SystemTempOrdner { param([AllowNull()][string]$Temp, [AllowNull()][string]$Tmp, [switch]$MitWindows) return (& $__tsTempEcht -Temp $__tsTempWert -Tmp $__tsTmpWert -MitWindows:$MitWindows) }
        $__tsLog = [System.Collections.Generic.List[object]]::new()
        $mitLog = {
            param([scriptblock]$Block)
            $__tsLog.Clear()
            & {
                function Write-WaechterStatus { param([Parameter(Position = 0)][AllowEmptyString()][string]$Text, [Parameter(Position = 1)][string]$Typ = 'Info', [Nullable[int]]$Prozent = $null, [switch]$Erzwingen) if (-not [string]::Equals($Typ, 'Fortschritt', [System.StringComparison]::Ordinal)) { $__tsLog.Add(($Typ + ': ' + $Text)) } }
                & $Block
            }
        }
        $tempWurzeln = { param([object[]]$Orte) $l = [System.Collections.Generic.List[string]]::new(); foreach ($x in $Orte) { if ([string]::Equals([string]$x.Art, 'Temp', [System.StringComparison]::Ordinal)) { $l.Add([string]$x.Wurzel) } }; return , [string[]]$l.ToArray() }
        foreach ($admin in @($false, $true)) {
            $fall = ' (Admin: ' + $admin + ')'
            $k = New-TestSystemKontext
            $k.IstAdmin = $admin
            $box = @{}
            & $mitLog { $box.Orte = Get-SystemDateiOrte -Kontext $k; $box.Zwei = Get-SystemDateiOrte -Kontext $k }
            $orte = $box.Orte
            $erwartet = & $sortiert @($std, $eigenN, $eigen2N)
            if ($admin) { $erwartet = & $sortiert @($std, $eigenN, $eigen2N, $winTemp) }
            Assert-WaechterGleichExakt ($erwartet -join ' ; ') ((& $tempWurzeln $orte) -join ' ; ') ('Temp-Wurzeln' + $fall)
            for ($i = 0; $i -lt $orte.Count; $i++) {
                $istTemp = [string]::Equals([string]$orte[$i].Art, 'Temp', [System.StringComparison]::Ordinal)
                Assert-WaechterGleich ($i -lt $erwartet.Count) $istTemp ('Temp-Wurzeln stehen vorn: ' + $orte[$i].Wurzel + $fall)
                if ($istTemp) { Assert-WaechterGleich 2 $orte[$i].Tiefe ('Tiefe der Temp-Wurzel ' + $orte[$i].Wurzel + $fall) }
            }
            if ($admin) { Assert-WaechterGleich 0 $__tsLog.Count ('Admin: kein Hinweis (' + ($__tsLog -join ' | ') + ')') }
            else {
                Assert-WaechterGleich 1 $__tsLog.Count ('ohne Admin: genau ein Hinweis je Lauf (' + ($__tsLog -join ' | ') + ')')
                Assert-WaechterWahr (Test-TestSystemWarnung -Warnungen $__tsLog -Teile @('Info: ', $winTemp, 'Administratorrechten')) ('Hinweis Windows\Temp: ' + ($__tsLog -join ' | '))
            }
            $wurzeln = Get-SystemWurzelordner -Kontext $k
            foreach ($t in $erwartet) { Assert-WaechterEnthaelt $wurzeln $t ('Temp-Ordner unter den Wurzelordnern' + $fall) }
            if (-not $admin) { Assert-WaechterFalsch ($wurzeln -contains $winTemp) 'ohne Admin: Windows\Temp kein Wurzelordner' }
        }
        Assert-WaechterFalsch ((Get-SystemWurzelordner) -contains $winTemp) 'ohne Kontext: Windows\Temp kein Wurzelordner'
        $__tsTmpWert = ''
        $k = New-TestSystemKontext
        $box = @{}
        & $mitLog { $box.Orte = Get-SystemDateiOrte -Kontext $k }
        $orte = $box.Orte
        Assert-WaechterGleichExakt $eigenN ([string]$orte[0].Wurzel) 'eigener TEMP als erste Wurzel'
        [void](New-TestSystemPe -Pfad ([System.IO.Path]::Combine($eigen, 'neu\werkzeug.exe')))
        [void](New-TestSystemPe -Pfad ([System.IO.Path]::Combine($eigen, 'direkt.exe')))
        $nurEigen = [object[]]@($orte[0])
        $f = Get-TestSystemFunde { Find-SystemGetarnteDateien -Kontext $k -Orte $nurEigen -Wurzelordner $wurzeln }
        Test-TestSystemAlleGueltig $f
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Verdaechtige Datei' -Name 'werkzeug.exe') -Schwere 'Mittel' -Indikatoren @('neues-programm-temp')
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Verdaechtige Datei' -Name 'direkt.exe') -Schwere 'Hoch' -Indikatoren @('programm-in-wurzelordner')
        Assert-WaechterGleich 2 $f.Count 'Anzahl Funde im eigenen TEMP'
        $netz = '\\203.0.113.10\temp'
        $profil = Get-SystemBekannterOrdner -Art Profil
        $faelle = @(
            @{ Temp = $netz; Tmp = ''; Erwartet = @(, @('Die Variable TEMP zeigt ins Netz', 'Netzwerkpfad, nicht geprueft', '203.0.113.10')) },
            @{ Temp = $profil; Tmp = ''; Erwartet = @(, @('Die Variable TEMP zeigt auf', 'kein eigener Temp-Ordner')) },
            @{ Temp = $netz; Tmp = $netz; Erwartet = @(, @('Die Variablen TEMP und TMP zeigen ins Netz', 'Netzwerkpfad, nicht geprueft')) },
            @{ Temp = $netz; Tmp = $profil; Erwartet = @(@('Die Variable TMP zeigt auf', 'kein eigener Temp-Ordner'), @('Die Variable TEMP zeigt ins Netz', 'Netzwerkpfad, nicht geprueft')) })
        foreach ($h in $faelle) {
            $__tsTempWert = [string]$h.Temp; $__tsTmpWert = [string]$h.Tmp
            $fall = ' (TEMP ' + $h.Temp + ', TMP ' + $h.Tmp + ')'
            $k2 = New-TestSystemKontext
            $k2.IstAdmin = $false
            $box2 = @{}
            & $mitLog { $box2.Eins = Get-SystemDateiOrte -Kontext $k2; $box2.Zwei = Get-SystemDateiOrte -Kontext $k2 }
            $warn = [System.Collections.Generic.List[string]]::new()
            foreach ($z in $__tsLog) { if (([string]$z).StartsWith('Warnung: ', [System.StringComparison]::Ordinal)) { $warn.Add([string]$z) } }
            Assert-WaechterGleich $h.Erwartet.Count $warn.Count ('Hinweise je Lauf' + $fall + ': ' + ($__tsLog -join ' | '))
            foreach ($teile in $h.Erwartet) { Assert-WaechterWahr (Test-TestSystemWarnung -Warnungen $warn -Teile ([string[]]$teile)) ('Hinweistext ' + ($teile -join ' + ') + $fall + ': ' + ($warn -join ' | ')) }
            Assert-WaechterGleich ($h.Erwartet.Count + 1) $__tsLog.Count ('dazu genau ein Info-Hinweis zu Windows\Temp' + $fall)
            $temps = [System.Collections.Generic.List[string]]::new()
            foreach ($x in $box2.Eins) {
                Assert-WaechterFalsch (([string]$x.Wurzel).StartsWith('\\', [System.StringComparison]::Ordinal)) ('keine Netz-Wurzel: ' + $x.Wurzel + $fall)
                if ([string]::Equals([string]$x.Art, 'Temp', [System.StringComparison]::Ordinal)) { $temps.Add([string]$x.Wurzel) }
            }
            Assert-WaechterGleichExakt $std ($temps.ToArray() -join ' ; ') ('nur der Standard-Temp-Ordner als Temp-Wurzel' + $fall)
            $wurzeln2 = Get-SystemWurzelordner -Kontext $k2
            foreach ($v in @($netz, $profil)) { Assert-WaechterFalsch ($wurzeln2 -contains $v) ('nicht unter den Wurzelordnern: ' + $v + $fall) }
        }
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B4/B5: Dateien und Ordner mit mehrdeutigem Namen (Punkt, Leerzeichen, U+00A0 am Ende) sind ein Fund Hoch mit exaktem Pfad, nie geoeffnet, je Eintrag einmal' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB4Mehrdeutig'
    try {
        $nb = [string][char]0xA0
        $o = [System.StringComparison]::Ordinal
        $wurzel = [System.IO.Path]::Combine($ordner, 'wurzel')
        $leer = [System.IO.Path]::Combine($ordner, 'leer')
        [void][System.IO.Directory]::CreateDirectory($leer)
        $x = '\\?\' + $wurzel
        [void](New-TestSystemPe -Pfad ($x + '\neu\werkzeug.exe.'))
        [void](New-TestSystemPe -Pfad ($x + '\cache' + $nb + '\drin.exe'))
        [System.IO.File]::WriteAllText(($x + '\notiz.txt '), 'Write-Output test')
        [void](Set-TestSystemText -Pfad ([System.IO.Path]::Combine($wurzel, 'neu\ok.txt')) -Text 'Write-Output test')
        $erwartet = @(
            @{ Pfad = ($wurzel + '\neu\werkzeug.exe.'); Ordner = $false; Zeichen = 'U+002E' },
            @{ Pfad = ($wurzel + '\cache' + $nb); Ordner = $true; Zeichen = 'U+00A0' },
            @{ Pfad = ($wurzel + '\notiz.txt '); Ordner = $false; Zeichen = 'U+0020' })
        $orte = @([pscustomobject]@{ Wurzel = $wurzel; Tiefe = 2; Auslassen = [string[]]@(); Paare = [string[]]@(); NurNeu = $false; Art = 'Temp' })
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemGetarnteDateien -Kontext $k -Orte $orte -Wurzelordner @($wurzel) -SperrlisteAus $false }
        Test-TestSystemAlleGueltig $f
        foreach ($e in $erwartet) {
            $fall = ConvertTo-WaechterAnzeigeText $e.Pfad
            $y = Get-TestSystemFund -Funde $f -Kategorie 'Getarnte Datei' -Ort $e.Pfad
            Assert-TestSystemFund -Fund $y -Schwere 'Hoch' -Indikatoren @('mehrdeutiger-name', 'nicht-geprueft') -Aktion 'Keine'
            Assert-WaechterGleichExakt ('\\?\' + $e.Pfad) ([string]$y.Daten.ExaktPfad) ('Daten.ExaktPfad: ' + $fall)
            Assert-WaechterGleich $e.Ordner ([bool]$y.Daten.IstOrdner) ('Daten.IstOrdner: ' + $fall)
            Assert-WaechterWahr ([bool]$y.Daten.NichtGeprueft) ('Daten.NichtGeprueft: ' + $fall)
            Assert-WaechterWahr ($y.Beschreibung.IndexOf($e.Zeichen, $o) -ge 0) ('Grund nennt das Zeichen ' + $e.Zeichen + ': ' + $y.Beschreibung)
            $titel = 'Dateiname nicht eindeutig'; if ($e.Ordner) { $titel = 'Ordnername nicht eindeutig' }
            Assert-WaechterWahr ($y.Titel.StartsWith($titel, $o)) ('Titel: ' + $y.Titel)
            if (Get-Command -Name 'Test-WaechterFundExaktZiel' -ErrorAction SilentlyContinue) {
                Assert-WaechterGleich (-not $e.Ordner) (Test-WaechterFundExaktZiel $y) ('Quarantaene ueber den exakten Pfad nur fuer Dateien: ' + $fall)
            }
        }
        Assert-WaechterWahr ((Get-TestSystemFund -Funde $f -Kategorie 'Getarnte Datei' -Ort ($wurzel + '\cache' + $nb)).Titel.IndexOf('<U+00A0>', $o) -ge 0) 'Titel zeigt U+00A0 sichtbar'
        Assert-TestSystemKeinFund -Funde $f -Name 'drin.exe' -Nachricht 'Ordner mit mehrdeutigem Namen wird nicht durchsucht'
        Assert-WaechterGleich 3 $f.Count 'Anzahl Funde (je Eintrag einer)'
        $sys32 = Get-SystemBekannterOrdner -Art System32
        $f = Get-TestSystemFunde { Find-SystemDllSideloading -Kontext $k -Wurzeln @($wurzel) -WindowsOrdner $leer -System32 $sys32 }
        Assert-WaechterGleich 0 $f.Count 'B5 im selben Lauf: schon gemeldet'
        $k2 = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemDllSideloading -Kontext $k2 -Wurzeln @($wurzel) -WindowsOrdner $leer -System32 $sys32 }
        Test-TestSystemAlleGueltig $f
        Assert-WaechterGleich 3 $f.Count 'B5 in einem neuen Lauf'
        foreach ($y in $f) { Assert-WaechterGleichExakt 'B5 DLL-Sideloading' ([string]$y.Daten.Quelle) ('Quelle: ' + $y.Titel) }
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B5 DLL-Sideloading: System-DLL-Name im Programmordner, fremde DLL im Windows-Ordner, acpimof.dll hoechstens Info' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB5'
    try {
        $sys32 = Get-SystemBekannterOrdner -Art System32
        $winEcht = Get-SystemBekannterOrdner -Art Windows
        Assert-WaechterWahr ([System.IO.File]::Exists(([System.IO.Path]::Combine($sys32, 'version.dll')))) 'Vorbedingung: version.dll in System32'
        $programme = [System.IO.Path]::Combine($ordner, 'Programme')
        $win = [System.IO.Path]::Combine($ordner, 'Windows')
        [void](New-TestSystemPe -Pfad ([System.IO.Path]::Combine($programme, 'App\version.dll')) -Dll)
        [void](New-TestSystemPe -Pfad ([System.IO.Path]::Combine($programme, 'App\meinplugin.dll')) -Dll)
        [void](New-TestSystemPe -Pfad ([System.IO.Path]::Combine($win, 'profapi.dll')) -Dll)
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemDllSideloading -Kontext $k -Wurzeln @($programme) -WindowsOrdner $win -System32 $sys32 }
        Test-TestSystemAlleGueltig $f
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'DLL-Sideloading' -Name 'version.dll') -Schwere 'Hoch' -Indikatoren @('sideload-name', 'system-dll-name', 'unsigniert') -Aktion 'Datei'
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'DLL-Sideloading' -Name 'profapi.dll') -Schwere 'Kritisch' -Indikatoren @('dll-im-windows-ordner', 'sideload-name') -Aktion 'Datei'
        Assert-TestSystemKeinFund -Funde $f -Name 'meinplugin.dll' -Nachricht 'DLL ohne Windows-Namen'
        Assert-WaechterGleich 2 $f.Count 'Anzahl Funde'
        if ([System.IO.File]::Exists(([System.IO.Path]::Combine($winEcht, 'acpimof.dll')))) {
            $k2 = New-TestSystemKontext
            $f2 = Get-TestSystemFunde { Find-SystemDllSideloading -Kontext $k2 -Wurzeln @() -WindowsOrdner $winEcht -System32 $sys32 }
            Test-TestSystemAlleGueltig $f2
            foreach ($y in $f2) { if ($y.Name -ieq 'acpimof.dll') { Assert-WaechterGleich 'Info' $y.Schwere 'acpimof.dll im echten Windows-Ordner' } }
        }
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B6 hosts: Sperre von Update-Seite, Umleitung, Uebersicht, harmlose Datei, umgeleiteter Speicherort' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB6'
    try {
        $sperrHost = Join-WaechterTestText @('windows', 'update.com')
        $bankHost = Join-WaechterTestText @('pay', 'pal.com')
        $zeilen = @('# Testdatei', '127.0.0.1 localhost', ('0.0.0.0 ' + $sperrHost), ('203.0.113.5 ' + $bankHost + ' # Test'), '0.0.0.0 werbung.example.invalid', '203.0.113.6 intranet.example.invalid')
        $hosts = Set-TestSystemText -Pfad ([System.IO.Path]::Combine($ordner, 'hosts')) -Text (($zeilen -join "`r`n") + "`r`n")
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemHostsBewertung -Kontext $k -Pfad $hosts }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'hosts' -Name $sperrHost
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('hosts-sperre-sicherheit') -Aktion 'DateiBereinigen'
        Assert-WaechterGleich 3 $x.Zeile 'Zeile der Sperre'
        Assert-WaechterGleich 'Zeilen' $x.Aktion.Methode 'Bereinigungsmethode'
        Assert-WaechterWahr ([string]$x.Aktion.Pfad -ieq $hosts) 'Aktion.Pfad = hosts-Datei'
        Assert-WaechterGleich '3' (@($x.Aktion.Details.Zeilen) -join ',') 'zu entfernende Zeile'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'hosts' -Name $bankHost
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('hosts-umleitung') -Aktion 'DateiBereinigen'
        Assert-WaechterGleich 4 $x.Zeile 'Zeile der Umleitung'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'hosts' -Name 'Uebersicht'
        Assert-TestSystemFund -Fund $x -Schwere 'Info' -Aktion 'Keine'
        Assert-WaechterWahr ($x.Beschreibung -match '2 weitere') 'zwei sonstige Eintraege'
        Assert-WaechterGleich 3 $f.Count 'Anzahl Funde'
        $harmlos = [System.IO.Path]::Combine($ordner, 'harmlos')
        $h2 = Set-TestSystemText -Pfad ([System.IO.Path]::Combine($harmlos, 'hosts')) -Text ("# nur Standard`r`n127.0.0.1 localhost`r`n::1 localhost`r`n")
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemHostsBewertung -Kontext $k -Pfad $h2 }
        Assert-WaechterGleich 0 $f.Count 'harmlose hosts-Datei'
        $s = New-WaechterTestRegistrySchluessel -Name 'SysHosts\Parameters'
        Set-WaechterTestRegistryWert -Schluessel $s -Name 'DataBasePath' -Wert $harmlos -Art ExpandString
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemHosts -Kontext $k -Schluessel $s }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'hosts' -Indikator 'hosts-pfad-umgeleitet'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Aktion 'RegistryWert'
        Assert-WaechterGleich 'DataBasePath' $x.Name 'Name'
        Assert-WaechterGleich $s $x.Aktion.Schluessel 'Aktion.Schluessel'
        Assert-WaechterGleich 1 $f.Count 'umgeleitete, aber harmlose hosts-Datei: nur der Speicherort'
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B6 hosts Regex-Zeitlimit: lange Leerraum-Folgen kosten nur lineare Zeit, ein abgelaufenes Zeitlimit wird Elementfehler und nie still sauber' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB6Zeit'
    try {
        $bankHost = Join-WaechterTestText @('pay', 'pal.com')
        $andererHost = Join-WaechterTestText @('face', 'book.com')
        $lang = [string]::new([char]' ', 150000)
        $zeilen = @(('203.0.113.5 a.example.invalid' + $lang + 'b.example.invalid' + $lang + 'c.example.invalid'), ('203.0.113.7 ' + $bankHost + $lang + '# Test'))
        $hosts = Set-TestSystemText -Pfad ([System.IO.Path]::Combine($ordner, 'hosts')) -Text (($zeilen -join "`r`n") + "`r`n")
        $k = New-TestSystemKontext
        $uhr = [System.Diagnostics.Stopwatch]::StartNew()
        $r = Invoke-TestSystemMitLog { Find-SystemHostsBewertung -Kontext $k -Pfad $hosts; Write-SystemElementFehlerSumme -Kontext $k }
        $uhr.Stop()
        Test-TestSystemAlleGueltig $r.Funde
        Assert-WaechterGleich 0 $r.Warnungen.Count ('kein Elementfehler: ' + ($r.Warnungen -join ' | '))
        $x = Get-TestSystemFund -Funde $r.Funde -Kategorie 'hosts' -Name $bankHost
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('hosts-umleitung') -Aktion 'DateiBereinigen'
        Assert-WaechterGleich 2 $x.Zeile 'Zeile der Umleitung'
        $x = Get-TestSystemFund -Funde $r.Funde -Kategorie 'hosts' -Name 'Uebersicht'
        Assert-WaechterWahr ($x.Beschreibung -match '1 weitere') ('erste Zeile als sonstiger Eintrag gezaehlt: ' + $x.Beschreibung)
        Assert-WaechterGleich 2 $r.Funde.Count 'Umleitung und Uebersicht'
        Assert-WaechterWahr ($uhr.Elapsed.TotalSeconds -lt 2) ('linear statt quadratisch: ' + $uhr.Elapsed.TotalSeconds + ' s')
        $__tsB6Konst = (Get-SystemKonstanten).Clone()
        $__tsB6Konst.HostsZeile = New-WaechterRegex -MitGrossKlein -Zeitlimit ([TimeSpan]::FromMilliseconds(20)) -Muster '^(?:(?:a|aa)+b|([0-9.]+)[\x20\t]+([^#]*))'
        $zeilen = @(('203.0.113.8 ' + $bankHost), [string]::new([char]'a', 40), ('203.0.113.9 ' + $andererHost))
        $hosts2 = Set-TestSystemText -Pfad ([System.IO.Path]::Combine($ordner, 'zeit\hosts')) -Text (($zeilen -join "`r`n") + "`r`n")
        $k = New-TestSystemKontext
        $uhr = [System.Diagnostics.Stopwatch]::StartNew()
        $r = Invoke-TestSystemMitLog {
            function Get-SystemKonstanten { return $__tsB6Konst }
            Find-SystemHostsBewertung -Kontext $k -Pfad $hosts2
            Write-SystemElementFehlerSumme -Kontext $k
        }
        $uhr.Stop()
        Test-TestSystemAlleGueltig $r.Funde
        Assert-WaechterWahr (Test-TestSystemWarnung $r.Warnungen @('B6 hosts', 'uebersprungen')) ('Elementfehler: ' + ($r.Warnungen -join ' | '))
        Assert-WaechterGleich 1 $r.Warnungen.Count ('genau ein Elementfehler: ' + ($r.Warnungen -join ' | '))
        $x = Get-TestSystemFund -Funde $r.Funde -Kategorie 'hosts' -Name $bankHost
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('hosts-umleitung') -Aktion 'DateiBereinigen'
        Assert-WaechterGleich 1 $x.Zeile 'Fund vor dem Zeitlimit bleibt'
        Assert-WaechterGleich 1 $r.Funde.Count ('nach dem Zeitlimit keine weitere Zeile: ' + (($r.Funde | ForEach-Object { [string]$_.Name }) -join ', '))
        Assert-WaechterWahr ($uhr.Elapsed.TotalSeconds -lt 2) ('ein Zeitlimit, nicht eines je Zeile: ' + $uhr.Elapsed.TotalSeconds + ' s')
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B7 Proxy: fremder Server, PAC-Skript von IP-Adresse und als Datei, WinHTTP; lokaler Proxy still' -Skript {
    $s1 = New-WaechterTestRegistrySchluessel -Name 'SysProxy\Eins'
    Set-WaechterTestRegistryWert -Schluessel $s1 -Name 'ProxyEnable' -Wert 1 -Art DWord
    Set-WaechterTestRegistryWert -Schluessel $s1 -Name 'ProxyServer' -Wert '203.0.113.7:8080'
    Set-WaechterTestRegistryWert -Schluessel $s1 -Name 'AutoConfigURL' -Wert 'http://203.0.113.8/proxy.pac'
    $wh = New-WaechterTestRegistrySchluessel -Name 'SysProxy\WinHttp'
    $proxyText = '203.0.113.9:3128'
    $roh = [System.Collections.Generic.List[byte]]::new()
    foreach ($z in @(0x28, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0)) { $roh.Add([byte]$z) }
    foreach ($z in [BitConverter]::GetBytes([int]$proxyText.Length)) { $roh.Add($z) }
    foreach ($z in [System.Text.Encoding]::ASCII.GetBytes($proxyText)) { $roh.Add($z) }
    foreach ($z in @(0, 0, 0, 0)) { $roh.Add([byte]$z) }
    Set-WaechterTestRegistryWert -Schluessel $wh -Name 'WinHttpSettings' -Wert ([byte[]]$roh.ToArray()) -Art Binary
    Assert-WaechterGleich $proxyText (Get-SystemWinHttpProxy -Schluessel $wh) 'WinHTTP-Proxy aus dem Binaerwert'
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemProxy -Kontext $k -Schluessel $s1 -WinHttpSchluessel $wh }
    Test-TestSystemAlleGueltig $f
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Proxy' -Indikator 'proxy-gesetzt'
    Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Aktion 'RegistryWert'
    Assert-WaechterGleich 'ProxyServer' $x.Aktion.Name 'Aktion.Name'
    Assert-WaechterGleich $s1 $x.Aktion.Schluessel 'Aktion.Schluessel'
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Proxy' -Indikator 'pac-ip-adresse') -Schwere 'Hoch' -Indikatoren @('pac-skript') -Aktion 'RegistryWert'
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Proxy' -Indikator 'winhttp-proxy'
    Assert-TestSystemFund -Fund $x -Schwere 'Mittel'
    Assert-WaechterGleich $proxyText $x.Wert 'WinHTTP-Proxy als Wert'
    Assert-WaechterGleich 3 $f.Count 'Anzahl Funde'
    $s2 = New-WaechterTestRegistrySchluessel -Name 'SysProxy\Zwei'
    Set-WaechterTestRegistryWert -Schluessel $s2 -Name 'ProxyEnable' -Wert 1 -Art DWord
    Set-WaechterTestRegistryWert -Schluessel $s2 -Name 'ProxyServer' -Wert '127.0.0.1:8888'
    Set-WaechterTestRegistryWert -Schluessel $s2 -Name 'AutoConfigURL' -Wert 'file://C:/Users/Public/WaechterTest/proxy.pac'
    $leer = New-WaechterTestRegistrySchluessel -Name 'SysProxy\Leer'
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemProxy -Kontext $k -Schluessel $s2 -WinHttpSchluessel $leer }
    Test-TestSystemAlleGueltig $f
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Proxy' -Indikator 'pac-datei') -Schwere 'Hoch'
    Assert-TestSystemKeinFund -Funde $f -Indikator 'proxy-gesetzt' -Nachricht 'lokaler Proxy'
    Assert-WaechterGleich 1 $f.Count 'nur das PAC-Skript'
}

Register-WaechterTest -Gruppe 'System' -Name 'B7 Firewall: Profil aus, Regel fuer unsigniertes und fuer geloeschtes Programm; Block- und Systemregeln still' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB7'
    try {
        $server = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($ordner, 'server.exe'))
        $basis = New-WaechterTestRegistrySchluessel -Name 'SysFirewall'
        foreach ($p in @(@('DomainProfile', 0), @('StandardProfile', 1), @('PublicProfile', 1))) {
            $s = New-WaechterTestRegistrySchluessel -Name ('SysFirewall\' + $p[0])
            Set-WaechterTestRegistryWert -Schluessel $s -Name 'EnableFirewall' -Wert ([int]$p[1]) -Art DWord
        }
        $regeln = New-WaechterTestRegistrySchluessel -Name 'SysFirewall\FirewallRules'
        Set-WaechterTestRegistryWert -Schluessel $regeln -Name 'WaechterRegel1' -Wert ('v2.30|Action=Allow|Active=TRUE|Dir=In|Protocol=6|App=' + $server + '|Name=WaechterTest Server|')
        Set-WaechterTestRegistryWert -Schluessel $regeln -Name 'WaechterRegel2' -Wert 'v2.30|Action=Allow|Active=TRUE|Dir=In|Protocol=6|App=C:\Users\Public\WaechterTest\weg.exe|Name=WaechterTest Weg|'
        Set-WaechterTestRegistryWert -Schluessel $regeln -Name 'WaechterRegel3' -Wert 'v2.30|Action=Block|Active=TRUE|Dir=In|App=C:\Users\Public\WaechterTest\block.exe|Name=WaechterTest Block|'
        Set-WaechterTestRegistryWert -Schluessel $regeln -Name 'WaechterRegel4' -Wert ('v2.30|Action=Allow|Active=TRUE|Dir=In|App=' + (Get-SystemBekannterOrdner -Art System32) + '\svchost.exe|Name=WaechterTest System|')
        $richtlinie = New-WaechterTestRegistrySchluessel -Name 'SysFirewallRichtlinie'
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemFirewall -Kontext $k -Basis $basis -Richtlinie $richtlinie }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Firewall' -Indikator 'firewall-aus'
        $andere = @(Get-SystemAndereFirewall)
        if ($andere.Count -gt 0) { Assert-TestSystemFund -Fund $x -Schwere 'Info' } else { Assert-TestSystemFund -Fund $x -Schwere 'Hoch' }
        Assert-WaechterGleich ($basis + '\DomainProfile') $x.Ort 'Ort Profil'
        if (Test-WaechterBenutzerPfad $server) {
            Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Firewall' -Name 'WaechterRegel1') -Schwere 'Mittel' -Indikatoren @('firewall-regel', 'unsigniert-benutzerpfad')
        }
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Firewall' -Name 'WaechterRegel2') -Schwere 'Niedrig' -Indikatoren @('verwaist')
        foreach ($n in @('WaechterRegel3', 'WaechterRegel4')) { Assert-TestSystemKeinFund -Funde $f -Name $n -Nachricht ('Regel ' + $n) }
        $aus = 0; foreach ($y in $f) { if (@($y.Indikatoren) -contains 'firewall-aus') { $aus++ } }
        Assert-WaechterGleich 1 $aus 'nur das ausgeschaltete Profil'
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B8 Browser-Richtlinien: Chrome (Test-Schluessel) und Firefox policies.json' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB8'
    try {
        $chrome = New-WaechterTestRegistrySchluessel -Name 'SysBrowser\Google\Chrome'
        $force = New-WaechterTestRegistrySchluessel -Name 'SysBrowser\Google\Chrome\ExtensionInstallForcelist'
        $id = 'abcdefghijklmnopabcdefghijklmnop'
        Set-WaechterTestRegistryWert -Schluessel $force -Name '1' -Wert ($id + ';https://example.invalid/update.xml')
        Set-WaechterTestRegistryWert -Schluessel $chrome -Name 'HomepageLocation' -Wert 'https://example.invalid/start'
        Set-WaechterTestRegistryWert -Schluessel $chrome -Name 'BookmarkBarEnabled' -Wert 1 -Art DWord
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemBrowserRichtlinien -Kontext $k -Schluessel @($chrome) }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Browser-Manipulation' -Indikator 'erweiterung-erzwungen'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Aktion 'RegistryWert'
        Assert-WaechterWahr ($x.Titel -match 'Google Chrome') 'Browsername im Titel'
        Assert-WaechterWahr ($x.Beschreibung -match 'nicht aus dem offiziellen Web Store') 'fremde Update-Adresse im Text'
        Assert-WaechterGleich $force $x.Aktion.Schluessel 'Aktion.Schluessel'
        Assert-WaechterGleich '1' $x.Aktion.Name 'Aktion.Name'
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Browser-Manipulation' -Name 'HomepageLocation') -Schwere 'Mittel' -Indikatoren @('browser-richtlinie')
        Assert-WaechterGleich 2 $f.Count 'harmlose Richtlinie (BookmarkBarEnabled) bleibt still'
        $pol = Set-TestSystemText -Pfad ([System.IO.Path]::Combine($ordner, 'policies.json')) -Text '{"policies":{"Extensions":{"Install":["https://example.invalid/addon.xpi"]}}}'
        $ok = Set-TestSystemText -Pfad ([System.IO.Path]::Combine($ordner, 'ok\policies.json')) -Text '{"policies":{"DisableTelemetry":true}}'
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemFirefoxRichtlinien -Kontext $k -Dateien @($pol, $ok) -Schluessel @() }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Browser-Manipulation' -Name 'policies.json'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('erweiterung-erzwungen') -Aktion 'Datei'
        Assert-WaechterWahr ($x.Ort -ieq $pol) 'Ort = policies.json'
        Assert-WaechterWahr (-not [string]::IsNullOrEmpty([string]$x.Daten.DateiHash)) 'DateiHash'
        Assert-WaechterGleich 1 $f.Count 'harmlose policies.json bleibt still'
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B8 Browser-Erweiterungen: fremde Quelle, Startparameter, Store mit starken Rechten, deaktiviert; Bestandteile still' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB8Erw'
    try {
        $profil = [System.IO.Path]::Combine($ordner, 'Default')
        $ids = @{ A = ('a' * 32); B = ('b' * 32); C = ('c' * 32); D = ('d' * 32); E = ('e' * 32); F = ('f' * 32) }
        $json = '{"extensions":{"settings":{' +
            '"' + $ids.A + '":{"location":4,"state":1,"path":"","manifest":{"name":"Test Entpackt","version":"1.0","permissions":["<all_urls>","storage"]}},' +
            '"' + $ids.B + '":{"location":8,"state":1,"manifest":{"name":"Test Startparameter","version":"1.0","permissions":["tabs"],"host_permissions":["<all_urls>"]}},' +
            '"' + $ids.C + '":{"location":1,"from_webstore":true,"state":1,"manifest":{"name":"Test Debugger","version":"2.0","permissions":["debugger"]}},' +
            '"' + $ids.D + '":{"location":5,"state":1,"manifest":{"name":"Browser-Bestandteil","permissions":["<all_urls>","debugger"]}},' +
            '"' + $ids.E + '":{"location":1,"from_webstore":true,"state":1,"manifest":{"name":"Test Harmlos","permissions":["storage"]}},' +
            '"' + $ids.F + '":{"location":4,"state":0,"manifest":{"name":"Test Deaktiviert","permissions":["<all_urls>"]}}' +
            '}}}'
        [void](Set-TestSystemText -Pfad ([System.IO.Path]::Combine($profil, 'Secure Preferences')) -Text $json)
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemErweiterungBewertung -Kontext $k -ProfilPfad $profil -Browser 'Google Chrome' -Url 'chrome://extensions' }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Browser-Manipulation' -Name $ids.A
        Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('erweiterung-fremde-quelle') -Aktion 'Keine'
        Assert-WaechterGleich 'Test Entpackt' $x.Wert 'Anzeigename als Wert'
        Assert-WaechterGleich ([System.IO.Path]::Combine($profil, ('Extensions\' + $ids.A))) $x.Ort 'Ort = Erweiterungsordner'
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Browser-Manipulation' -Name $ids.B) -Schwere 'Hoch' -Indikatoren @('erweiterung-fremde-quelle')
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Browser-Manipulation' -Name $ids.C) -Schwere 'Info' -Indikatoren @('erweiterung-starke-rechte')
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Browser-Manipulation' -Name $ids.F
        Assert-TestSystemFund -Fund $x -Schwere 'Niedrig' -Indikatoren @('deaktiviert')
        Assert-WaechterWahr ($x.Daten.Deaktiviert -eq $true) 'Daten.Deaktiviert'
        foreach ($n in @($ids.D, $ids.E)) { Assert-TestSystemKeinFund -Funde $f -Name $n -Nachricht 'Bestandteil bzw. harmlose Store-Erweiterung' }
        Assert-WaechterGleich 4 $f.Count 'Anzahl Funde'
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B8 Discord: Injektion Hoch, Token-Diebstahl Kritisch, Client-Mod Mittel, resources Hoch; Standard still' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB8Discord'
    try {
        $t = Get-TestSystemTeile
        $std = "module.exports = require('./core.asar');"
        $basis = [System.IO.Path]::Combine($ordner, 'Discord')
        $index = [System.IO.Path]::Combine($basis, 'app-1.0.9000\modules\discord_desktop_core-1\discord_desktop_core\index.js')
        [void](Set-TestSystemText -Pfad $index -Text ($std + "`nconsole.log('Write-Output test');`n"))
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemDiscordIndex -Kontext $k -Pfad $index -Variante 'Discord' }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Verdaechtige Datei' -Indikator 'discord-injektion'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Aktion 'DateiBereinigen'
        Assert-WaechterGleich 'index.js' $x.Name 'Name'
        Assert-WaechterGleich 2 $x.Zeile 'erste fremde Zeile'
        Assert-WaechterGleich '2' (@($x.Aktion.Details.Zeilen) -join ',') 'zu entfernende Zeilen'
        [void](Set-TestSystemText -Pfad $index -Text ($std + "`nfetch('" + $t.Webhook + "', { method: 'POST' });`n"))
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemDiscordIndex -Kontext $k -Pfad $index -Variante 'Discord' }
        Test-TestSystemAlleGueltig $f
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Verdaechtige Datei' -Indikator 'discord-token-diebstahl') -Schwere 'Kritisch'
        [void](Set-TestSystemText -Pfad $index -Text ("require('C:/Users/Public/WaechterTest/vencord/patcher.js');`n" + $std + "`n"))
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemDiscordIndex -Kontext $k -Pfad $index -Variante 'Discord' }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Verdaechtige Datei' -Indikator 'client-mod'
        Assert-TestSystemFund -Fund $x -Schwere 'Mittel'
        Assert-WaechterGleich 1 $x.Zeile 'Mod-Zeile'
        [void](Set-TestSystemText -Pfad $index -Text ($std + "`r`n"))
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemDiscordIndex -Kontext $k -Pfad $index -Variante 'Discord' }
        Assert-WaechterGleich 0 $f.Count 'unveraenderte index.js'
        $appOrdner = [System.IO.Path]::Combine($basis, 'app-1.0.9000\resources\app')
        [void](Set-TestSystemText -Pfad ([System.IO.Path]::Combine($appOrdner, 'index.js')) -Text "console.log('Write-Output test');")
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemDiscordBewertung -Kontext $k -Ordner @($basis) }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Verdaechtige Datei' -Indikator 'discord-resources'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch'
        Assert-WaechterWahr ($x.Ort -ieq $appOrdner) ('Ort = resources\app: ' + $x.Ort)
        Assert-WaechterGleich 1 $f.Count 'nur resources\app (index.js ist unveraendert)'
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B8: U+00A0/U+2003 machen Discord-Startdatei, Store-Adresse und ProxyMode nicht harmlos; ASCII-Leerraum bleibt still' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB8Trim'
    try {
        $nb = [string][char]0xA0; $em = [string][char]0x2003
        $std = "module.exports = require('./core.asar');"
        $index = [System.IO.Path]::Combine($ordner, 'Discord\app-1.0.9000\modules\discord_desktop_core-1\discord_desktop_core\index.js')
        $pruefe = {
            param([string]$Text)
            [void](Set-TestSystemText -Pfad $index -Text $Text)
            $kk = New-TestSystemKontext
            $ff = Get-TestSystemFunde { Find-SystemDiscordIndex -Kontext $kk -Pfad $index -Variante 'Discord' }
            Test-TestSystemAlleGueltig $ff
            return , $ff
        }
        $f = & $pruefe ("`t" + $std + "  `r`n   `n`t`n")
        Assert-WaechterGleich 0 $f.Count 'Standardzeile mit ASCII-Leerraum'
        foreach ($t in @(($nb + $std + "`n"), ($std + $em))) {
            $f = & $pruefe $t
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Verdaechtige Datei' -Indikator 'discord-injektion'
            Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Aktion 'Keine'
            Assert-WaechterGleich 1 $x.Zeile ('Zeile 1: ' + (ConvertTo-WaechterAnzeigeText $t))
        }
        $f = & $pruefe ($std + "`n" + $nb + "`n" + $em + "`n")
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Verdaechtige Datei' -Indikator 'discord-injektion'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Aktion 'DateiBereinigen'
        Assert-WaechterGleich '2,3' (@($x.Aktion.Details.Zeilen) -join ',') 'zu entfernende Zeilen'
        $store = 'https://clients2.google.com/service/update2/crx'
        $chrome = New-WaechterTestRegistrySchluessel -Name 'SysTrimA\Google\Chrome'
        $force = New-WaechterTestRegistrySchluessel -Name 'SysTrimA\Google\Chrome\ExtensionInstallForcelist'
        Set-WaechterTestRegistryWert -Schluessel $force -Name '1' -Wert (('a' * 32) + ';' + $nb + $store)
        Set-WaechterTestRegistryWert -Schluessel $force -Name '2' -Wert (('b' * 32) + ' ; ' + $store + "`t")
        Set-WaechterTestRegistryWert -Schluessel $chrome -Name 'ProxyMode' -Wert ('system' + $nb)
        $edge = New-WaechterTestRegistrySchluessel -Name 'SysTrimB\Microsoft\Edge'
        Set-WaechterTestRegistryWert -Schluessel $edge -Name 'ProxyMode' -Wert ' system '
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemBrowserRichtlinien -Kontext $k -Schluessel @($chrome, $edge) }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Browser-Manipulation' -Name '1'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('erweiterung-erzwungen')
        Assert-WaechterWahr ($x.Beschreibung -match 'nicht aus dem offiziellen Web Store') ('U+00A0 vor der Store-Adresse: ' + $x.Beschreibung)
        Assert-WaechterWahr ($x.Beschreibung.IndexOf('<U+00A0>', [System.StringComparison]::Ordinal) -ge 0) ('Zeichen im Text sichtbar: ' + $x.Beschreibung)
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Browser-Manipulation' -Name '2'
        Assert-WaechterFalsch ($x.Beschreibung -match 'nicht aus dem offiziellen Web Store') ('Store-Adresse mit ASCII-Leerraum: ' + $x.Beschreibung)
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Browser-Manipulation' -Name 'ProxyMode'
        Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('browser-richtlinie')
        Assert-WaechterWahr ($x.Titel -match 'Google Chrome') ('ProxyMode-Fund aus Chrome: ' + $x.Titel)
        Assert-WaechterWahr ($x.Beschreibung.IndexOf('<U+00A0>', [System.StringComparison]::Ordinal) -ge 0) ('Zeichen im Text sichtbar: ' + $x.Beschreibung)
        Assert-WaechterGleich 3 $f.Count 'ProxyMode " system " (Edge) bleibt still'
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B10 Skript-Schutz (AMSI) und Konten (UAC, versteckte Konten, Administratoren)' -Skript {
    $aus = New-WaechterTestRegistrySchluessel -Name 'SysWsh\Aus'
    Set-WaechterTestRegistryWert -Schluessel $aus -Name 'AmsiEnable' -Wert 0 -Art DWord
    $an = New-WaechterTestRegistrySchluessel -Name 'SysWsh\An'
    Set-WaechterTestRegistryWert -Schluessel $an -Name 'AmsiEnable' -Wert 1 -Art DWord
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemSkriptSchutz -Kontext $k -Schluessel @($aus, $an) }
    Test-TestSystemAlleGueltig $f
    Assert-WaechterGleich 1 $f.Count 'nur AmsiEnable=0'
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Skript-Schutz' -Indikator 'amsi-aus'
    Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Aktion 'RegistryWert'
    Assert-WaechterGleich $aus $x.Aktion.Schluessel 'Aktion.Schluessel'
    Assert-WaechterGleich 'HKCU' $x.Daten.Quelle 'Quelle'
    $r1 = New-WaechterTestRegistrySchluessel -Name 'SysKonten\UacAus'
    Set-WaechterTestRegistryWert -Schluessel $r1 -Name 'EnableLUA' -Wert 0 -Art DWord
    $r2 = New-WaechterTestRegistrySchluessel -Name 'SysKonten\OhneRueckfrage'
    Set-WaechterTestRegistryWert -Schluessel $r2 -Name 'EnableLUA' -Wert 1 -Art DWord
    Set-WaechterTestRegistryWert -Schluessel $r2 -Name 'ConsentPromptBehaviorAdmin' -Wert 0 -Art DWord
    $r3 = New-WaechterTestRegistrySchluessel -Name 'SysKonten\Standard'
    Set-WaechterTestRegistryWert -Schluessel $r3 -Name 'EnableLUA' -Wert 1 -Art DWord
    Set-WaechterTestRegistryWert -Schluessel $r3 -Name 'ConsentPromptBehaviorAdmin' -Wert 5 -Art DWord
    $ul = New-WaechterTestRegistrySchluessel -Name 'SysKonten\UserList'
    Set-WaechterTestRegistryWert -Schluessel $ul -Name 'WaechterGeist' -Wert 0 -Art DWord
    Set-WaechterTestRegistryWert -Schluessel $ul -Name 'WaechterFehlt' -Wert 0 -Art DWord
    Set-WaechterTestRegistryWert -Schluessel $ul -Name 'WaechterSichtbar' -Wert 1 -Art DWord
    $ulLeer = New-WaechterTestRegistrySchluessel -Name 'SysKonten\UserListLeer'
    $mitglieder = @(
        [pscustomobject]@{ Name = 'WaechterGeist'; Sid = 'S-1-5-21-1000-2000-3000-1001'; Pfad = 'WinNT://WORKGROUP/TESTPC/WaechterGeist' },
        [pscustomobject]@{ Name = 'Ich'; Sid = 'S-1-5-21-1000-2000-3000-1002'; Pfad = 'WinNT://WORKGROUP/TESTPC/Ich' },
        [pscustomobject]@{ Name = 'Administrator'; Sid = 'S-1-5-21-1000-2000-3000-500'; Pfad = 'WinNT://WORKGROUP/TESTPC/Administrator' })
    $konten = [string[]]@('WaechterGeist', 'Ich', 'Administrator', 'WaechterSichtbar')
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemKonten -Kontext $k -Richtlinie $r1 -UserList $ul -Mitglieder $mitglieder -Konten $konten -EigeneSid 'S-1-5-21-1000-2000-3000-1002' }
    Test-TestSystemAlleGueltig $f
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Benutzerkonto' -Indikator 'uac-aus') -Schwere 'Hoch'
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Benutzerkonto' -Name 'WaechterGeist' -Ort $ul) -Schwere 'Hoch' -Indikatoren @('verstecktes-konto', 'administrator')
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Benutzerkonto' -Name 'WaechterFehlt') -Schwere 'Niedrig' -Indikatoren @('verwaist')
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Benutzerkonto' -Name 'WaechterGeist' -Ort 'Konto:Administratoren') -Schwere 'Info'
    foreach ($n in @('Ich', 'Administrator', 'WaechterSichtbar')) { Assert-TestSystemKeinFund -Funde $f -Name $n -Nachricht ('Konto ' + $n) }
    Assert-WaechterGleich 4 $f.Count 'Anzahl Funde'
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemKonten -Kontext $k -Richtlinie $r2 -UserList $ulLeer -Mitglieder @() -Konten @() }
    Assert-WaechterGleich 1 $f.Count 'nur die Admin-Rueckfrage'
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Benutzerkonto' -Indikator 'uac-ohne-rueckfrage') -Schwere 'Mittel'
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemKonten -Kontext $k -Richtlinie $r3 -UserList $ulLeer -Mitglieder @() -Konten @() }
    Assert-WaechterGleich 0 $f.Count 'Standardeinstellungen'
}

Register-WaechterTest -Gruppe 'System' -Name 'B11 Zertifikate: Proxy-Name und neu Mittel, Analysewerkzeug Info; Entwickler-localhost und fremd ausgestellte still' -Skript {
    $jetzt = Get-Date
    $alt = $jetzt.AddDays(-400)
    $devOid = '1.3.6.1.4.1.311.84.1.1'
    $wurzel = 'Cert:\CurrentUser\Root\'
    $z = @(
        (New-TestSystemZertifikat -Subject 'CN=WaechterTest Proxy CA' -Ab $alt -Daumen ('a1' * 20)),
        (New-TestSystemZertifikat -Subject 'CN=WaechterTest Neu, O=Test' -Ab $jetzt.AddDays(-1) -Daumen ('b2' * 20)),
        (New-TestSystemZertifikat -Subject 'CN=DO_NOT_TRUST_FiddlerRoot, O=DO_NOT_TRUST' -Ab $alt -Daumen ('c3' * 20)),
        (New-TestSystemZertifikat -Subject 'CN=localhost' -Ab $jetzt.AddDays(-1) -Daumen ('d4' * 20) -Oid $devOid -Ca $false),
        (New-TestSystemZertifikat -Subject 'CN=WaechterTest Blatt' -Issuer 'CN=WaechterTest Wurzel' -Ab $jetzt.AddDays(-1) -Daumen ('e5' * 20)),
        (New-TestSystemZertifikat -Subject 'CN=WaechterTest Alt' -Ab $alt -Daumen ('f6' * 20)),
        (New-TestSystemZertifikat -Subject 'CN=localhost' -Ab $alt -Daumen ('a7' * 20) -Oid $devOid -Ca $true),
        (New-TestSystemZertifikat -Subject 'CN=localhost' -Ab $alt -Daumen ('b8' * 20) -Oid $devOid))
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemZertifikate -Kontext $k -Zertifikate $z -Einbau @{} -MsListe @() }
    Test-TestSystemAlleGueltig $f
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Name 'WaechterTest Proxy CA'
    Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('stammzertifikat', 'zertifikat-name') -Aktion 'Keine'
    Assert-WaechterGleich ($wurzel + ('A1' * 20)) $x.Ort 'Ort mit Fingerabdruck'
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Name 'WaechterTest Neu') -Schwere 'Mittel' -Indikatoren @('zertifikat-neu')
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Name 'DO_NOT_TRUST_FiddlerRoot') -Schwere 'Info' -Indikatoren @('analysewerkzeug')
    Assert-TestSystemKeinFund -Funde $f -Ort ($wurzel + ('D4' * 20)) -Nachricht 'Entwicklerzertifikat localhost (CA=false, Entwickler-OID)'
    foreach ($n in @('WaechterTest Blatt', 'WaechterTest Alt')) { Assert-TestSystemKeinFund -Funde $f -Name $n -Nachricht ('Zertifikat ' + $n) }
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Ort ($wurzel + ('A7' * 20))
    Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('stammzertifikat', 'localhost-ca') -Aktion 'Keine'
    Assert-WaechterGleich 'localhost' $x.Name 'Name localhost-CA'
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Ort ($wurzel + ('B8' * 20))
    Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('stammzertifikat', 'localhost-ca') -Aktion 'Keine'
    Assert-WaechterWahr ($x.Beschreibung -match 'IIS Express') 'Hinweis auf Entwicklerwerkzeuge wie IIS Express'
    Assert-WaechterGleich 5 $f.Count 'Anzahl Funde'
}

Register-WaechterTest -Gruppe 'System' -Name 'B11 Zertifikate localhost: CA-Recht (auch doppelt/unlesbar) Hoch, ohne BasicConstraints Mittel, fremde Namen aus RawData Hoch, .NET-Entwicklerzertifikat still' -Skript {
    $alt = (Get-Date).AddDays(-400)
    $devOid = '1.3.6.1.4.1.311.84.1.1'
    $wurzel = 'Cert:\CurrentUser\Root\'
    $bcJa = [byte[]]@(0x30, 0x03, 0x01, 0x01, 0xFF); $bcNein = [byte[]]@(0x30, 0x00)
    $bank = 'dns:*.bank' + '.example'
    $netNamen = @('dns:localhost', 'dns:*.dev.localhost', 'dns:*.dev.internal', 'dns:host.docker.internal', 'dns:host.containers.internal')
    $lh = New-TestSystemSan -Namen @('dns:localhost')
    $nullByte = New-TestSystemDer -Tag 0x30 -Teile @(, (New-TestSystemDer -Tag 0x82 -Teile @(, [System.Text.Encoding]::ASCII.GetBytes(('localhost' + [char]0 + '.bank' + '.example')))))
    $faelle = [ordered]@{
        '01' = @('still', @(), @(@{ Ca = $false; San = @('dns:localhost', 'dns:*.localhost', 'dns:app.dev.localhost', 'dns:*.app.localhost', 'ip:127.0.0.1', 'ip:::1') }))
        '02' = @('still', @(), @(@{ Ca = $false; San = $netNamen }))
        '03' = @('still', @(), @(@{ Ca = $false; San = @('dns:LOCALHOST', 'dns:*.LOCALHOST', 'dns:HOST.DOCKER.INTERNAL') }))
        '04' = @('still', @(), @(@{ Ca = $false }))
        '05' = @('Hoch', @('localhost-ca'), @(@{ Ca = $true; San = @('dns:localhost') }))
        '06' = @('Mittel', @('localhost-ca'), @(@{ San = @('dns:localhost') }))
        '07' = @('Hoch', @('localhost-ca', 'localhost-fremde-namen'), @(@{ San = @('dns:localhost', $bank) }))
        '08' = @('Hoch', @('localhost-fremde-namen'), @(@{ Ca = $false; San = @('dns:localhost', $bank, ('dns:bank' + '.example')) }))
        '09' = @('Hoch', @('localhost-fremde-namen'), @(@{ Ca = $false; San = @('dns:localhost', 'ip:127.0.0.2') }))
        '10' = @('Hoch', @('localhost-fremde-namen'), @(@{ Ca = $false; San = @('dns:localhost', 'url:https://localhost/') }))
        '11' = @('Hoch', @('localhost-fremde-namen'), @(@{ Ca = $false; San = @('dns:localhost', 'upn:test@example.invalid') }))
        '12' = @('Hoch', @('localhost-fremde-namen'), @(@{ Ca = $false; San = @('dns:localhost', 'dns:f*.localhost') }))
        '13' = @('Hoch', @('localhost-fremde-namen'), @(@{ Ca = $false; San = @('dns:localhost', 'dns:x.*.localhost') }))
        '14' = @('Hoch', @('localhost-fremde-namen'), @(@{ Ca = $false; San = @('dns:localhost', 'dns:*') }))
        '15' = @('Hoch', @('localhost-fremde-namen'), @(@{ Ca = $false; San = @('dns:localhost', ('dns:localhost.evil' + '.example')) }))
        '16' = @('Hoch', @('localhost-fremde-namen'), @(@{ Ca = $false; San = @('dns:localhost', 'dns:foo.internal') }))
        '17' = @('Hoch', @('localhost-fremde-namen'), @(@{ Ca = $false; SanRoh = [byte[]]@(0x30, 0x03, 0x82, 0x05, 0x41) }))
        '18' = @('Hoch', @('localhost-fremde-namen'), @(@{ Ca = $false; San = @('dns:localhost') }, @{ San = @($bank) }))
        '19' = @('Hoch', @('localhost-ca'), @(@{ BcRoh = $bcJa; BcCa = $true }, @{ BcRoh = $bcNein; BcCa = $false; San = @('dns:localhost') }))
        '20' = @('Hoch', @('localhost-ca'), @(@{ BcRoh = $bcNein; BcCa = $false }, @{ BcRoh = $bcNein; BcCa = $false; San = @('dns:localhost') }))
        '21' = @('Hoch', @('localhost-ca'), @(@{ BcRoh = [byte[]]@(0x30, 0x05, 0x01); BcCa = 'kaputt'; San = @('dns:localhost') }))
        '22' = @('Hoch', @('localhost-ca'), @(@{ BcRoh = $bcJa; San = @('dns:localhost') }))
        '25' = @('Hoch', @('localhost-fremde-namen'), @(@{ Ca = $false; SanRoh = $nullByte }))
        '26' = @('Hoch', @('localhost-fremde-namen'), @(@{ Ca = $false; SanRoh = [byte[]]@(0x30, 0x00) }))
        '27' = @('Hoch', @('localhost-fremde-namen'), @(@{ Ca = $false; SanRoh = [byte[]]($lh + [byte[]]@(0)) }))
    }
    $z = [System.Collections.Generic.List[object]]::new()
    foreach ($nr in $faelle.Keys) {
        $erw = [System.Collections.Generic.List[object]]::new()
        $erw.Add((New-TestSystemErweiterung -Oid $devOid -Roh ([byte[]]@(0x02))))
        foreach ($teil in $faelle[$nr][2]) {
            if ($teil.ContainsKey('Ca')) {
                $roh = $bcNein; if ($teil.Ca) { $roh = $bcJa }
                $erw.Add((New-TestSystemErweiterung -Oid '2.5.29.19' -Roh $roh -MitCa -Ca ([bool]$teil.Ca)))
            }
            if ($teil.ContainsKey('BcRoh')) {
                if ($teil.ContainsKey('BcCa')) { $erw.Add((New-TestSystemErweiterung -Oid '2.5.29.19' -Roh $teil.BcRoh -MitCa -Ca $teil.BcCa)) }
                else { $erw.Add((New-TestSystemErweiterung -Oid '2.5.29.19' -Roh $teil.BcRoh)) }
            }
            if ($teil.ContainsKey('San')) { $erw.Add((New-TestSystemErweiterung -Oid '2.5.29.17' -Roh (New-TestSystemSan -Namen $teil.San))) }
            if ($teil.ContainsKey('SanRoh')) { $erw.Add((New-TestSystemErweiterung -Oid '2.5.29.17' -Roh $teil.SanRoh)) }
        }
        $z.Add((New-TestSystemZertifikat -Subject 'CN=localhost' -Ab $alt -Daumen ($nr * 20) -Erweiterungen $erw.ToArray()))
    }
    $attrappe = New-TestSystemErweiterung -Oid '2.5.29.17' -Roh (New-TestSystemSan -Namen @('dns:localhost', $bank))
    $attrappe | Add-Member -MemberType ScriptMethod -Name 'Format' -Value { param($mehrzeilig) 'DNS-Name=localhost' }
    $z.Add((New-TestSystemZertifikat -Subject 'CN=localhost' -Ab $alt -Daumen ('23' * 20) -Erweiterungen @((New-TestSystemErweiterung -Oid $devOid -Roh ([byte[]]@(0x02))), (New-TestSystemErweiterung -Oid '2.5.29.19' -Roh $bcNein -MitCa -Ca $false), $attrappe)))
    $faelle['23'] = @('Hoch', @('localhost-fremde-namen'), @())
    $z.Add((New-TestSystemZertifikat -Subject 'CN=localhost' -Ab $alt -Daumen ('24' * 20) -Ca $false -Erweiterungen @(, (New-TestSystemErweiterung -Oid '2.5.29.17' -Roh (New-TestSystemSan -Namen $netNamen)))))
    $faelle['24'] = @('Hoch', @('localhost-fremde-namen'), @())
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemZertifikate -Kontext $k -Zertifikate $z.ToArray() -Einbau @{} -MsListe @() }
    Test-TestSystemAlleGueltig $f
    $hoch = 0
    foreach ($nr in $faelle.Keys) {
        $ort = $wurzel + ($nr * 20)
        if ([string]$faelle[$nr][0] -ceq 'still') { Assert-TestSystemKeinFund -Funde $f -Ort $ort -Nachricht ('Fall ' + $nr); continue }
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Ort $ort
        Assert-TestSystemFund -Fund $x -Schwere ([string]$faelle[$nr][0]) -Indikatoren (@('stammzertifikat') + @($faelle[$nr][1])) -Aktion 'Keine'
        $hoch++
    }
    Assert-WaechterGleich $hoch $f.Count 'je Fall hoechstens ein Fund'
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Ort ($wurzel + ('08' * 20))
    Assert-WaechterWahr ($x.Beschreibung.Contains('(Name *.bank.example, Name bank.example)')) ('fremde Namen im Text: ' + $x.Beschreibung)
    $typ = 'System.Security.Cryptography.X509Certificates.CertificateRequest' -as [type]
    if ($null -ne $typ) {
        $echte = [System.Collections.Generic.List[object]]::new()
        foreach ($fall in @(@{ Ca = $false; Namen = @('dns:localhost', 'ip:::1') }, @{ Ca = $true; Namen = @('dns:localhost') }, @{ Ca = $false; Namen = @('dns:localhost', $bank) })) {
            $ec = [System.Security.Cryptography.ECDsaCng]::new(256)
            try {
                $req = [System.Security.Cryptography.X509Certificates.CertificateRequest]::new('CN=localhost', $ec, [System.Security.Cryptography.HashAlgorithmName]::SHA256)
                $req.CertificateExtensions.Add([System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension]::new([bool]$fall.Ca, $false, 0, $true))
                $req.CertificateExtensions.Add([System.Security.Cryptography.X509Certificates.X509Extension]::new($devOid, [byte[]]@(0x02), $false))
                $req.CertificateExtensions.Add([System.Security.Cryptography.X509Certificates.X509Extension]::new('2.5.29.17', (New-TestSystemSan -Namen $fall.Namen), $false))
                $echte.Add($req.CreateSelfSigned([DateTimeOffset]::Now.AddDays(-400), [DateTimeOffset]::Now.AddDays(300)))
            } finally { $ec.Dispose() }
        }
        $f = Get-TestSystemFunde { Find-SystemZertifikate -Kontext $k -Zertifikate $echte.ToArray() -Einbau @{} -MsListe @() }
        Assert-TestSystemKeinFund -Funde $f -Ort ($wurzel + $echte[0].Thumbprint) -Nachricht 'echtes Entwicklerzertifikat'
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Ort ($wurzel + $echte[1].Thumbprint)) -Schwere 'Hoch' -Indikatoren @('localhost-ca')
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Ort ($wurzel + $echte[2].Thumbprint)) -Schwere 'Hoch' -Indikatoren @('localhost-fremde-namen')
        foreach ($c in $echte) { $c.Dispose() }
    }
}

Register-WaechterTest -Gruppe 'System' -Name 'B11 Zertifikate Einbauzeit: zurueckdatiert und frisch eingebaut Mittel; Microsoft-Liste, abgelaufen, alt eingebaut still; ohne Liste nur eigene Speicher' -Skript {
    $jetzt = Get-Date
    $alt = $jetzt.AddDays(-400)
    $wurzel = 'Cert:\CurrentUser\Root\'
    $z = @(
        (New-TestSystemZertifikat -Subject 'CN=WaechterTest Eins' -Ab $alt -Daumen ('e1' * 20)),
        (New-TestSystemZertifikat -Subject 'CN=WaechterTest Zwei' -Ab $alt -Daumen ('e2' * 20)),
        (New-TestSystemZertifikat -Subject 'CN=WaechterTest Drei' -Ab $alt.AddYears(-5) -Daumen ('e3' * 20) -Bis $jetzt.AddDays(-10)),
        (New-TestSystemZertifikat -Subject 'CN=WaechterTest Vier' -Ab $alt -Daumen ('e4' * 20)),
        (New-TestSystemZertifikat -Subject 'CN=WaechterTest Fuenf' -Ab $alt -Daumen ('e5' * 20)),
        (New-TestSystemZertifikat -Subject 'CN=DO_NOT_TRUST_FiddlerRoot, O=DO_NOT_TRUST' -Ab $alt -Daumen ('e6' * 20)),
        (New-TestSystemZertifikat -Subject 'CN=localhost' -Ab $alt -Daumen ('e7' * 20) -Oid '1.3.6.1.4.1.311.84.1.1' -Ca $false))
    $frisch = $jetzt.AddDays(-2)
    $einbau = @{}
    foreach ($d in @('E1', 'E2', 'E3', 'E6', 'E7')) { $einbau[$d * 20] = @{ Zeit = $frisch; ZeitOhneWindows = $null; Speicher = 'Computer' } }
    $einbau['E4' * 20] = @{ Zeit = $alt.AddDays(10); ZeitOhneWindows = $alt.AddDays(10); Speicher = 'Benutzer' }
    $einbau['E5' * 20] = @{ Zeit = $frisch; ZeitOhneWindows = $frisch; Speicher = 'Benutzer' }
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemZertifikate -Kontext $k -Zertifikate $z -Einbau $einbau -MsListe @(('E2' * 20)) }
    Test-TestSystemAlleGueltig $f
    foreach ($d in @('E1', 'E5')) {
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Ort ($wurzel + ($d * 20))
        Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('stammzertifikat', 'zertifikat-neu')
        Assert-WaechterWahr ($x.Beschreibung -match 'eingetragen') ('Einbauzeit im Text: ' + $x.Beschreibung)
        Assert-WaechterWahr (-not [string]::IsNullOrEmpty([string]$x.Daten.Einbauzeit)) 'Daten.Einbauzeit'
    }
    foreach ($d in @('E2', 'E3', 'E4', 'E7')) { Assert-TestSystemKeinFund -Funde $f -Ort ($wurzel + ($d * 20)) -Nachricht ('Einbauzeit ' + $d) }
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Ort ($wurzel + ('E6' * 20))) -Schwere 'Info' -Indikatoren @('analysewerkzeug')
    Assert-WaechterGleich 3 $f.Count 'Anzahl Funde mit Liste'
    $f = Get-TestSystemFunde { Find-SystemZertifikate -Kontext $k -Zertifikate $z -Einbau $einbau -MsListe $null }
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Ort ($wurzel + ('E5' * 20))) -Schwere 'Mittel' -Indikatoren @('zertifikat-neu')
    foreach ($d in @('E1', 'E2', 'E3', 'E4', 'E7')) { Assert-TestSystemKeinFund -Funde $f -Ort ($wurzel + ($d * 20)) -Nachricht ('ohne Liste ' + $d) }
    Assert-WaechterGleich 2 $f.Count 'Anzahl Funde ohne Liste'
}

Register-WaechterTest -Gruppe 'System' -Name 'B11 Zertifikate: Einbauzeit aus der Registry (RegQueryInfoKey) und Fingerabdruecke aus einer Vertrauensliste (CTL)' -Skript {
    $daumen = 'AB' * 20
    $pfad = New-WaechterTestRegistrySchluessel -Name ('B11Einbau\' + $daumen)
    $unter = $pfad.Substring(6, $pfad.Length - 6 - $daumen.Length - 1)
    $speicher = @(@{ Name = 'Test-Speicher'; Hive = [Microsoft.Win32.RegistryHive]::CurrentUser; Pfad = $unter; Windows = $false })
    $k = New-TestSystemKontext
    $e = Get-SystemZertEinbau -Kontext $k -Fingerabdruecke @($daumen.ToLowerInvariant(), ('CD' * 20)) -Speicher $speicher
    Assert-WaechterWahr $e.ContainsKey($daumen) 'Fingerabdruck gefunden (gross)'
    Assert-WaechterWahr (-not $e.ContainsKey('CD' * 20)) 'fehlender Fingerabdruck nicht in der Tabelle'
    $t = $e[$daumen].Zeit
    Assert-WaechterWahr ($null -ne $t -and [Math]::Abs(((Get-Date) - [datetime]$t).TotalMinutes) -lt 10) ('Schreibzeit jetzt: ' + $t)
    Assert-WaechterGleich ([string]$t) ([string]$e[$daumen].ZeitOhneWindows) 'Speicher, den Windows nicht pflegt'
    Assert-WaechterGleich 'Test-Speicher' ([string]$e[$daumen].Speicher) 'Speichername'
    $sha1 = [byte[]](1..20); $sha2 = [byte[]](101..120)
    $subjekte = New-TestSystemDer -Tag 0x30 -Teile @(
        (New-TestSystemDer -Tag 0x30 -Teile @((New-TestSystemDer -Tag 0x04 -Teile @(, $sha1)), (New-TestSystemDer -Tag 0x31))),
        (New-TestSystemDer -Tag 0x30 -Teile @(, (New-TestSystemDer -Tag 0x04 -Teile @(, $sha2)))))
    $ctl = New-TestSystemDer -Tag 0x30 -Teile @((New-TestSystemDer -Tag 0x30 -Teile @(, (New-TestSystemDer -Tag 0x06 -Teile @(, [byte[]]@(0x2B, 0x06))))),
        (New-TestSystemDer -Tag 0x17 -Teile @(, [System.Text.Encoding]::ASCII.GetBytes('261201000000Z'))), $subjekte)
    $eci = New-TestSystemDer -Tag 0x30 -Teile @((New-TestSystemDer -Tag 0x06 -Teile @(, [byte[]]@(0x2B, 0x06, 0x01))), (New-TestSystemDer -Tag 0xA0 -Teile @(, $ctl)))
    $sd = New-TestSystemDer -Tag 0x30 -Teile @((New-TestSystemDer -Tag 0x02 -Teile @(, [byte[]]@(1))), (New-TestSystemDer -Tag 0x31), $eci)
    $ci = New-TestSystemDer -Tag 0x30 -Teile @((New-TestSystemDer -Tag 0x06 -Teile @(, [byte[]]@(0x2A, 0x86))), (New-TestSystemDer -Tag 0xA0 -Teile @(, $sd)))
    $m = Get-SystemCtlFingerabdruecke -Roh $ci
    Assert-WaechterGleich 2 $m.Count 'zwei Fingerabdruecke'
    Assert-WaechterWahr ($m.Contains([BitConverter]::ToString($sha1).Replace('-', '')) -and $m.Contains([BitConverter]::ToString($sha2).Replace('-', '').ToLowerInvariant())) 'Fingerabdruecke (ohne Gross/Klein)'
    $kaputt = $false
    try { [void](Get-SystemCtlFingerabdruecke -Roh ([byte[]]@(0x30, 0x05, 0x06, 0x01))) } catch { $kaputt = $true }
    Assert-WaechterWahr $kaputt 'kaputte Liste wirft (Elementfehler beim Aufrufer)'
}

Register-WaechterTest -Gruppe 'System' -Name 'B11 Stammliste: echte Microsoft-Liste gueltig, veraenderte Kopie Hoch (stammliste-veraendert) mit Rueckfallregel, unlesbare Liste nur Elementfehler' -Skript {
    $basis = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
    $schl = $null; $roh = $null
    try {
        $schl = $basis.OpenSubKey('SOFTWARE\Microsoft\SystemCertificates\AuthRoot\AutoUpdate', $false)
        if ($null -ne $schl) { $roh = $schl.GetValue('EncodedCtl') }
    } finally {
        if ($null -ne $schl) { $schl.Close() }
        $basis.Close()
    }
    if (-not ($roh -is [byte[]]) -or $roh.Length -lt 1000) { Skip-WaechterTest 'Auf diesem PC gibt es keine Microsoft-Stammzertifikatliste (EncodedCtl), z.B. weil automatische Stammzertifikat-Updates aus sind.' }
    $wurzelOrt = 'Cert:\CurrentUser\Root\'
    $p = Test-SystemCtlSignatur -Roh $roh
    Assert-WaechterWahr ($p.Gueltig -eq $true) ('echte Liste gueltig: ' + [string]$p.Grund)
    $k = New-TestSystemKontext
    $ms = Get-SystemZertMsListe -Kontext $k -Roh $roh
    Assert-WaechterWahr ($null -ne $ms.Menge -and $ms.Menge.Count -gt 50 -and $ms.Veraendert -eq $false) 'echte Liste zaehlt'
    $f = Get-TestSystemFunde { Find-SystemZertifikate -Kontext $k -Zertifikate @() -Einbau @{} }
    Assert-WaechterGleich 0 $f.Count 'echte Liste: kein Fund'
    $p = Test-SystemCtlSignatur -Roh $roh -Wurzeln @()
    Assert-WaechterWahr ($p.Gueltig -eq $true) ('echte Liste ohne Speicher Root gueltig: ' + [string]$p.Grund)
    $k0 = Get-SystemKonstanten
    $ohneMs = [System.Collections.Generic.List[object]]::new()
    $weg = 0
    foreach ($w in (Get-SystemZertWurzelnComputer)) {
        $h = ''
        try { $h = Get-SystemZertSpkiHash -Zert $w } catch { $h = '' }
        if ($h -and $k0.MsWurzelSpki.Contains($h)) { $weg++ } else { $ohneMs.Add($w) }
    }
    Assert-WaechterWahr ($weg -ge 1) ('Vorbedingung: mindestens eine Microsoft-Wurzel aus dem Speicher genommen (' + $weg + ')')
    Assert-TestSystemStammliste -Roh $roh -Wurzeln $ohneMs.ToArray() -Fall 'echte Liste, Microsoft-Wurzel nicht im Speicher'
    $mitKey = [System.Security.Cryptography.RSACng]::new(2048)
    $mitZert = $null
    try {
        $mitZert = New-TestSystemZertGlied -Name 'CN=WaechterTest Mitsignierer, O=WaechterTest' -Schluessel $mitKey
        $mitRoh = Add-TestSystemCtlSignierer -Roh $roh -Signierer $mitZert
        $mitCms = New-Object System.Security.Cryptography.Pkcs.SignedCms
        $mitCms.Decode($mitRoh)
        Assert-WaechterGleich 2 $mitCms.SignerInfos.Count 'Vorbedingung: zwei Signierer'
        Assert-WaechterWahr (([string]$mitCms.SignerInfos[0].Certificate.Subject).IndexOf('WaechterTest Mitsignierer', [System.StringComparison]::Ordinal) -ge 0) 'Vorbedingung: der fremde Signierer steht vorn'
        $p = Test-SystemCtlSignatur -Roh $mitRoh -Wurzeln @()
        Assert-WaechterWahr ($p.Gueltig -eq $true) ('echte Liste mit weiterem Signierer gueltig: ' + [string]$p.Grund)
        Assert-TestSystemStammliste -Roh $mitRoh -Wurzeln (Get-SystemZertWurzelnComputer) -Fall 'echte Liste mit weiterem Signierer'
    } finally {
        if ($null -ne $mitZert) { $mitZert.Dispose() }
        $mitKey.Dispose()
    }
    $mitte = [int]($roh.Length / 2)
    foreach ($pos in @($mitte, ($roh.Length - 1))) {
        $kopie = [byte[]]$roh.Clone()
        $kopie[$pos] = [byte]($kopie[$pos] -bxor 0x01)
        $p = Test-SystemCtlSignatur -Roh $kopie
        Assert-WaechterWahr ($p.Gueltig -eq $false) ('veraenderte Kopie (Byte ' + $pos + ') ungueltig')
        Assert-WaechterWahr ([string]$p.Grund -match 'passen nicht') ('Grund (Byte ' + $pos + '): ' + [string]$p.Grund)
    }
    $kopie = [byte[]]$roh.Clone(); $kopie[$mitte] = [byte]($kopie[$mitte] -bxor 0x01)
    $jetzt = Get-Date
    $alt = $jetzt.AddDays(-400); $frisch = $jetzt.AddDays(-2)
    $z = @(
        (New-TestSystemZertifikat -Subject 'CN=WaechterTest Computer' -Ab $alt -Daumen ('f1' * 20)),
        (New-TestSystemZertifikat -Subject 'CN=WaechterTest Benutzer' -Ab $alt -Daumen ('f2' * 20)))
    $einbau = @{}
    $einbau['F1' * 20] = @{ Zeit = $frisch; ZeitOhneWindows = $null; Speicher = 'Computer' }
    $einbau['F2' * 20] = @{ Zeit = $frisch; ZeitOhneWindows = $frisch; Speicher = 'Benutzer' }
    $k = New-TestSystemKontext
    $ms = Get-SystemZertMsListe -Kontext $k -Roh $kopie
    Assert-WaechterWahr ($null -eq $ms.Menge -and $ms.Veraendert -eq $true) 'veraenderte Liste zaehlt nicht'
    $f = Get-TestSystemFunde { Find-SystemZertifikate -Kontext $k -Zertifikate $z -Einbau $einbau }
    Test-TestSystemAlleGueltig $f
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Indikator 'stammliste-veraendert'
    Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('stammliste-veraendert')
    Assert-WaechterWahr ($x.Beschreibung -match 'Stammzertifikate' -and $x.Beschreibung -match 'veraendert' -and $x.Beschreibung -match 'passen nicht') ('Text: ' + $x.Beschreibung)
    Assert-WaechterWahr ([string]$x.Aktion.Typ -eq 'Keine' -or $null -eq $x.Aktion) 'keine Aktion'
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Ort ($wurzelOrt + ('F2' * 20))) -Schwere 'Mittel' -Indikatoren @('zertifikat-neu')
    Assert-TestSystemKeinFund -Funde $f -Ort ($wurzelOrt + ('F1' * 20)) -Nachricht 'Rueckfallregel: Computer-Speicher zaehlt ohne Liste nicht'
    Assert-WaechterGleich 2 $f.Count 'Stammliste und Benutzer-Zertifikat'
    $f = Get-TestSystemFunde { Find-SystemZertifikate -Kontext $k -Zertifikate @() -Einbau @{} }
    Assert-WaechterGleich 0 $f.Count 'Fund nur einmal je Lauf'
    $k = New-TestSystemKontext
    $r = Invoke-TestSystemMitLog { [void](Get-SystemZertMsListe -Kontext $k -Roh ([byte[]]@(0x30, 0x03, 0x02, 0x01, 0x01))); Find-SystemZertifikate -Kontext $k -Zertifikate @() -Einbau @{} }
    Assert-WaechterGleich 0 $r.Funde.Count 'Pruefung nicht moeglich: kein Fund'
    Assert-WaechterWahr (Test-TestSystemWarnung -Warnungen $r.Warnungen -Teile @('B11', 'Stammzertifikatliste')) ('Elementfehler: ' + ($r.Warnungen -join ' | '))
    $ms = Get-SystemZertMsListe -Kontext $k
    Assert-WaechterWahr ($null -eq $ms.Menge -and $ms.Veraendert -eq $false -and $ms.FremdeWurzel -eq $false) 'nicht pruefbare Liste zaehlt nicht'
    Add-Type -AssemblyName System.Security
    $cms = New-Object System.Security.Cryptography.Pkcs.SignedCms
    $cms.Decode($roh)
    $signer = $cms.SignerInfos[0].Certificate
    $ca = $null
    foreach ($c in $cms.Certificates) { if (-not (Test-SystemBytesGleich ([byte[]]$c.RawData) ([byte[]]$signer.RawData))) { $ca = $c } }
    Assert-WaechterWahr ($null -ne $ca) 'Zwischenzertifikat steht in der Liste'
    $wurzel = $null
    foreach ($w in (Get-SystemZertWurzelnComputer)) { if (Test-SystemBytesGleich ([byte[]]$w.SubjectName.RawData) ([byte[]]$ca.IssuerName.RawData)) { $wurzel = $w } }
    Assert-WaechterWahr ($null -ne $wurzel) 'Wurzel steht im Speicher Root'
    Assert-WaechterWahr ((Test-SystemZertGlied -Zert $signer -Aussteller $ca) -eq $true) 'Signierer <- Zwischenzertifikat'
    Assert-WaechterWahr ((Test-SystemZertGlied -Zert $ca -Aussteller $wurzel) -eq $true) 'Zwischenzertifikat <- Wurzel'
    Assert-WaechterWahr ((Test-SystemZertGlied -Zert $signer -Aussteller $wurzel) -eq $false) 'falscher Aussteller: nachweislich falsch'
    $kaputt = [byte[]]$ca.RawData.Clone(); $kaputt[200] = [byte]($kaputt[200] -bxor 0x01)
    Assert-WaechterWahr ((Test-SystemZertGlied -Zert ([pscustomobject]@{ RawData = $kaputt }) -Aussteller $wurzel) -eq $false) 'veraendertes Zwischenzertifikat: nachweislich falsch'
    $direkt = $false
    foreach ($w in (Get-SystemKonstanten).MsWurzeln) { if ((Test-SystemZertSignatur -Teile (Get-SystemZertTeile -Zert $ca) -Spki ([byte[]]$w.Spki)) -eq $true) { $direkt = $true } }
    Assert-WaechterWahr $direkt 'Zwischenzertifikat <- gepinnter Schluessel (DER)'
    Assert-WaechterWahr ((Test-SystemZertMicrosoft -Zert $signer) -and (Test-SystemZertMicrosoft -Zert $wurzel)) 'Organisation Microsoft Corporation'
    Assert-WaechterWahr (Test-SystemZertZweck -Zert $signer -Oid '1.3.6.1.4.1.311.10.3.9') 'Zweck: Signatur der Stammliste'
    Assert-WaechterWahr (-not (Test-SystemZertZweck -Zert $wurzel -Oid '1.3.6.1.4.1.311.10.3.9')) 'Wurzel ohne diesen Zweck'
    $x5 = 'System.Security.Cryptography.X509Certificates.X500DistinguishedName'
    $faelle = @(
        @{ Name = 'CN="WaechterTest, O=Microsoft Corporation", O=WaechterTest'; Erwartet = $false },
        @{ Name = 'CN=WaechterTest, O=Microsoft Corporation, O=WaechterTest'; Erwartet = $false },
        @{ Name = 'CN=WaechterTest, O=Microsoft Corporation'; Erwartet = $true },
        @{ Name = 'CN=WaechterTest, O="Microsoft Corporation "'; Erwartet = $false })
    foreach ($fall in $faelle) {
        $n = New-Object $x5 ([string]$fall.Name)
        $ist = Test-SystemZertMicrosoft -Zert ([pscustomobject]@{ SubjectName = $n })
        Assert-WaechterGleich $fall.Erwartet $ist ('Organisation aus DER: ' + $fall.Name + ' -> ' + $n.Name)
    }
}

Register-WaechterTest -Gruppe 'System' -Name 'B11 Stammliste: die Kette muss am gepinnten Schluessel (SPKI-SHA-256) enden, eine falsche Kette ergibt stammliste-fremde-wurzel mit Rueckfallregel' -Skript {
    $k0 = Get-SystemKonstanten
    Assert-WaechterGleich 3 $k0.MsWurzelSpki.Count 'drei gepinnte Microsoft-Wurzeln'
    $vorgabe = @('3B1EFD3A66EA28B16697394703A72CA340A05BD5', '8F43288AD272F3103B6FB1428485EA3014C0BCFE', 'CDD4EEAE6000AC7F40C3802C171E30148030C072')
    $echteWurzeln = Get-SystemZertWurzelnComputer
    $erwartet = @('C9905B0EE01202293CA026E64F08412442C5504C06E44CA7E9726D61F20E4089', '02376D0908AC23041CC7D666D9DAF192554F7FC36317AA9CB800908616B28AF8',
        'DF530BAC9FCD914C252C2FBDCEDDC6183D4AE8C680AD65F03E204861DD7B1C73')
    Assert-WaechterGleich 3 $k0.MsWurzeln.Count 'drei gepinnte Schluessel (DER)'
    for ($i = 0; $i -lt 3; $i++) {
        $der = [byte[]]$k0.MsWurzeln[$i].Spki
        Assert-WaechterGleichExakt $erwartet[$i] (Get-SystemSha256Hex -Daten $der) ('SHA-256 des gepinnten DER: ' + $k0.MsWurzeln[$i].Name)
        $rp = Get-SystemSpkiRsa -Spki $der
        Assert-WaechterWahr ($null -ne $rp -and ([byte[]]$rp.Modulus).Length -eq 512) ('RSA 4096: ' + $k0.MsWurzeln[$i].Name)
    }
    foreach ($fp in $vorgabe) {
        $c = $null
        foreach ($w in $echteWurzeln) { if ([string]::Equals([string]$w.Thumbprint, $fp, [System.StringComparison]::OrdinalIgnoreCase)) { $c = $w } }
        if ($null -eq $c) { continue }
        Assert-WaechterWahr ($k0.MsWurzelSpki.Contains((Get-SystemZertSpkiHash -Zert $c))) ('SPKI der Wurzel ' + $fp + ' ist gepinnt')
        $gleich = $false
        foreach ($w in $k0.MsWurzeln) { if (Test-SystemBytesGleich ([byte[]](Get-SystemZertTeile -Zert $c).Spki) ([byte[]]$w.Spki)) { $gleich = $true } }
        Assert-WaechterWahr $gleich ('DER des Schluessels der Wurzel ' + $fp + ' ist gepinnt')
        Assert-WaechterGleichExakt (Get-SystemZertSpkiHash -Zert $c) (Get-SystemZertSpkiHash -Zert ([pscustomobject]@{ RawData = [byte[]]$c.RawData })) ('nur RawData: ' + $fp)
    }
    $kaputtWirft = $false
    try { [void](Get-SystemZertSpkiHash -Zert ([pscustomobject]@{ RawData = [byte[]]@(0x30, 0x03, 0x02, 0x01, 0x01) })) } catch { $kaputtWirft = $true }
    Assert-WaechterWahr $kaputtWirft 'unlesbares Zertifikat: SPKI wirft'
    $basis = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
    $schl = $null; $roh = $null
    try {
        $schl = $basis.OpenSubKey('SOFTWARE\Microsoft\SystemCertificates\AuthRoot\AutoUpdate', $false)
        if ($null -ne $schl) { $roh = $schl.GetValue('EncodedCtl') }
    } finally {
        if ($null -ne $schl) { $schl.Close() }
        $basis.Close()
    }
    Add-Type -AssemblyName System.Security
    if ($roh -is [byte[]] -and $roh.Length -ge 1000) {
        $cms = New-Object System.Security.Cryptography.Pkcs.SignedCms
        $cms.Decode($roh)
        $signer = $cms.SignerInfos[0].Certificate
        $ca = $null
        foreach ($c in $cms.Certificates) { if (-not (Test-SystemBytesGleich ([byte[]]$c.RawData) ([byte[]]$signer.RawData))) { $ca = $c } }
        $wurzel = $null
        foreach ($w in $echteWurzeln) { if (Test-SystemBytesGleich ([byte[]]$w.SubjectName.RawData) ([byte[]]$ca.IssuerName.RawData)) { $wurzel = $w } }
        Assert-WaechterWahr ($null -ne $wurzel) 'Wurzel der echten Liste steht im Speicher Root'
        Assert-WaechterWahr ($vorgabe -contains ([string]$wurzel.Thumbprint).ToUpperInvariant()) ('Wurzel der echten Liste gehoert zur Vorgabe: ' + $wurzel.Thumbprint)
        Assert-WaechterWahr ($k0.MsWurzelSpki.Contains((Get-SystemZertSpkiHash -Zert $wurzel))) 'Wurzel der echten Liste ist gepinnt'
        Assert-WaechterFalsch ($k0.MsWurzelSpki.Contains((Get-SystemZertSpkiHash -Zert $ca))) 'Zwischenzertifikat nicht gepinnt'
        Assert-WaechterFalsch ($k0.MsWurzelSpki.Contains((Get-SystemZertSpkiHash -Zert $signer))) 'Signierer nicht gepinnt'
        Assert-WaechterWahr ((Test-SystemCtlSignatur -Roh $roh).Gueltig -eq $true) 'echte Liste bleibt gueltig'
    }
    $wegwerfen = [System.Collections.Generic.List[object]]::new()
    try {
        $sha256 = [System.Security.Cryptography.HashAlgorithmName]::SHA256
        $pkcs1 = [System.Security.Cryptography.RSASignaturePadding]::Pkcs1
        $jetzt = [DateTimeOffset]::UtcNow
        $falsch = @{}
        $faelle = @(
            @{ Name = 'CN=WaechterTest Wurzel, O=Microsoft Corporation'; Microsoft = $true; Schwere = 'Mittel' },
            @{ Name = 'CN=WaechterTest Wurzel, O=WaechterTest'; Microsoft = $false; Schwere = 'Hoch' })
        foreach ($fall in $faelle) {
            $wName = [string]$fall.Name
            $wKey = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($wKey)
            $wReq = New-Object System.Security.Cryptography.X509Certificates.CertificateRequest($wName, $wKey, $sha256, $pkcs1)
            $wReq.CertificateExtensions.Add((New-Object System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension($true, $false, 0, $true)))
            $fw = $wReq.CreateSelfSigned($jetzt.AddDays(-1), $jetzt.AddDays(30)); $wegwerfen.Add($fw)
            $sKey = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($sKey)
            $sReq = New-Object System.Security.Cryptography.X509Certificates.CertificateRequest('CN=WaechterTest Listen-Signierer, O=Microsoft Corporation', $sKey, $sha256, $pkcs1)
            $eku = New-Object System.Security.Cryptography.OidCollection
            [void]$eku.Add((New-Object System.Security.Cryptography.Oid('1.3.6.1.4.1.311.10.3.9')))
            $sReq.CertificateExtensions.Add((New-Object System.Security.Cryptography.X509Certificates.X509EnhancedKeyUsageExtension($eku, $false)))
            $ohne = $sReq.Create($fw, $jetzt.AddDays(-1), $jetzt.AddDays(29), ([byte[]]@(0x57, 0x54, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06))); $wegwerfen.Add($ohne)
            $fs = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]::CopyWithPrivateKey($ohne, $sKey); $wegwerfen.Add($fs)
            $ci = New-Object System.Security.Cryptography.Pkcs.ContentInfo((New-Object System.Security.Cryptography.Oid('1.3.6.1.4.1.311.10.1')), ([byte[]]@(0x30, 0x03, 0x02, 0x01, 0x01)))
            $fcms = New-Object System.Security.Cryptography.Pkcs.SignedCms($ci, $false)
            $cs = New-Object System.Security.Cryptography.Pkcs.CmsSigner($fs)
            $cs.IncludeOption = [System.Security.Cryptography.X509Certificates.X509IncludeOption]::EndCertOnly
            [void]$cs.Certificates.Add($fw)
            $fcms.ComputeSignature($cs, $true)
            $fRoh = $fcms.Encode()
            Assert-WaechterWahr (Test-SystemZertMicrosoft -Zert $fs) 'falscher Signierer traegt O=Microsoft Corporation'
            Assert-WaechterWahr (Test-SystemZertZweck -Zert $fs -Oid '1.3.6.1.4.1.311.10.3.9') 'falscher Signierer traegt den Zweck der Stammliste'
            Assert-WaechterFalsch ($k0.MsWurzelSpki.Contains((Get-SystemZertSpkiHash -Zert $fw))) ('falsche Wurzel nicht gepinnt: ' + $wName)
            $p = Test-SystemCtlSignatur -Roh $fRoh -Wurzeln @($fw)
            Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -eq $true) ('fremde Wurzel (' + $wName + '): ' + [string]$p.Grund)
            Assert-WaechterGleichExakt (Get-SystemZertSpkiHash -Zert $fw) ([string]$p.Spki) ('SPKI der fremden Wurzel (' + $wName + ')')
            Assert-WaechterWahr (([string]$p.Wurzel).IndexOf('WaechterTest Wurzel', [System.StringComparison]::Ordinal) -ge 0) ('Name der Wurzel: ' + [string]$p.Wurzel)
            Assert-WaechterGleich $fall.Microsoft ($p.NenntMicrosoft -eq $true) ('nennt Microsoft (' + $wName + ')')
            Assert-WaechterWahr (([string]$p.Grund).IndexOf('nicht in der festen Liste', [System.StringComparison]::Ordinal) -ge 0) ('Grund: ' + [string]$p.Grund)
            Assert-WaechterGleichExakt 'Wurzel' ([string]$p.Art) ('Art (' + $wName + ')')
            $falsch[$wName] = @{ Roh = $fRoh; Wurzel = $fw; Signierer = $fs }
        }
        foreach ($fall in $faelle) {
            $fx = $falsch[[string]$fall.Name]
            $mitFalscher = [System.Collections.Generic.List[object]]::new()
            foreach ($w in $echteWurzeln) { $mitFalscher.Add($w) }
            $mitFalscher.Add($fx.Wurzel)
            Assert-TestSystemStammliste -Roh ([byte[]]$fx.Roh) -Wurzeln $mitFalscher.ToArray() -Schwere ([string]$fall.Schwere) -Art 'Wurzel' `
                -Ende @('WaechterTest Wurzel', ('(SPKI-SHA-256 ' + (Get-SystemZertSpkiHash -Zert $fx.Wurzel) + ')')) -Fall ('fremde Wurzel ' + $fall.Name)
        }
        $fx = $falsch['CN=WaechterTest Wurzel, O=WaechterTest']
        $bytes = [byte[]]$fx.Wurzel.RawData.Clone()
        $bytes[$bytes.Length - 1] = [byte]($bytes[$bytes.Length - 1] -bxor 0x01)
        $kaputteWurzel = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new($bytes); $wegwerfen.Add($kaputteWurzel)
        Assert-WaechterWahr ((Test-SystemZertGlied -Zert $kaputteWurzel -Aussteller $kaputteWurzel) -eq $false) 'Vorbedingung: Eigensignatur nachweislich kaputt'
        $ci = New-Object System.Security.Cryptography.Pkcs.ContentInfo((New-Object System.Security.Cryptography.Oid('1.3.6.1.4.1.311.10.1')), ([byte[]]@(0x30, 0x03, 0x02, 0x01, 0x01)))
        $dcms = New-Object System.Security.Cryptography.Pkcs.SignedCms($ci, $false)
        $cs = New-Object System.Security.Cryptography.Pkcs.CmsSigner($fx.Signierer)
        $cs.IncludeOption = [System.Security.Cryptography.X509Certificates.X509IncludeOption]::EndCertOnly
        $dcms.ComputeSignature($cs, $true)
        $p = Test-SystemCtlSignatur -Roh ($dcms.Encode()) -Wurzeln @($kaputteWurzel)
        Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -ne $true -and ([string]$p.Grund).IndexOf('falsch signiert', [System.StringComparison]::Ordinal) -ge 0) ('kaputte Eigensignatur: ' + [string]$p.Grund)
    } finally { foreach ($x in $wegwerfen) { try { $x.Dispose() } catch { } } }
    $x5 = 'System.Security.Cryptography.X509Certificates.X500DistinguishedName'
    $faelleMs = @(
        @{ Name = 'CN=Microsoft Root Certificate Authority 2010, O=Microsoft Corporation, L=Redmond, S=Washington, C=US'; Erwartet = $true },
        @{ Name = 'DC=com, DC=microsoft, CN=Microsoft Root Certificate Authority'; Erwartet = $true },
        @{ Name = 'CN=WaechterTest Wurzel, O=microsoft test'; Erwartet = $true },
        @{ Name = 'CN=WaechterTest Wurzel, O=WaechterTest'; Erwartet = $false },
        @{ Name = 'CN=WaechterTest Wurzel, OU=Microsoft Corporation, DC=microsoft'; Erwartet = $false },
        @{ Name = ('CN=Micro' + [char]0x17F + 'oft Wurzel, O=WaechterTest'); Erwartet = $false },
        @{ Name = ('CN=M' + [char]0x131 + 'crosoft Wurzel, O=WaechterTest'); Erwartet = $false })
    foreach ($fall in $faelleMs) {
        $n = New-Object $x5 ([string]$fall.Name)
        $ist = Test-SystemNameNenntMicrosoft -Roh ([byte[]]$n.RawData)
        Assert-WaechterGleich $fall.Erwartet $ist ('nennt Microsoft: ' + (ConvertTo-WaechterAnzeigeText $n.Name))
    }
    Assert-WaechterWahr ((Test-SystemNameNenntMicrosoft -Roh $null) -eq $false) 'ohne Name: kein Nachweis'
    Assert-WaechterWahr ((Test-SystemNameNenntMicrosoft -Roh ([byte[]]@(0x30, 0x03, 0x02, 0x01, 0x01))) -eq $false) 'unlesbarer Name: kein Nachweis'
}

Register-WaechterTest -Gruppe 'System' -Name 'B11 Stammliste: fehlender Aussteller, Nicht-RSA-Glied oder zu lange Kette ergibt stammliste-fremde-wurzel; bei mehreren Signierern das schwerste Urteil' -Skript {
    $echteWurzeln = Get-SystemZertWurzelnComputer
    $pkcs1 = [System.Security.Cryptography.RSASignaturePadding]::Pkcs1
    $signerName = 'CN=WaechterTest Listen-Signierer, O=Microsoft Corporation'
    $kp = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]
    $wegwerfen = [System.Collections.Generic.List[object]]::new()
    try {
        $rsa = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($rsa)
        $gen = [System.Security.Cryptography.X509Certificates.X509SignatureGenerator]::CreateForRSA($rsa, $pkcs1)
        $mittelSigner = $null
        foreach ($fall in @(
                @{ Aussteller = 'CN=WaechterTest Fehlt, O=Microsoft Corporation'; Schwere = 'Mittel'; Microsoft = $true },
                @{ Aussteller = 'CN=WaechterTest Fehlt, O=WaechterTest'; Schwere = 'Hoch'; Microsoft = $false })) {
            $z = New-TestSystemZertGlied -Name $signerName -Schluessel $rsa -Aussteller ([string]$fall.Aussteller) -Generator $gen -Liste; $wegwerfen.Add($z)
            $zs = $kp::CopyWithPrivateKey($z, $rsa); $wegwerfen.Add($zs)
            $roh = New-TestSystemCtlListe -Signierer $zs
            $p = Test-SystemCtlSignatur -Roh $roh -Wurzeln $echteWurzeln
            Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -eq $true) ('Aussteller fehlt (' + $fall.Aussteller + '): ' + [string]$p.Grund)
            Assert-WaechterGleichExakt 'Aussteller' ([string]$p.Art) 'Art Aussteller'
            Assert-WaechterGleichExakt '' ([string]$p.Spki) 'Schluessel des fehlenden Ausstellers unbekannt'
            Assert-WaechterGleich $fall.Microsoft ($p.NenntMicrosoft -eq $true) ('Ausstellername nennt Microsoft: ' + $fall.Aussteller)
            Assert-TestSystemStammliste -Roh $roh -Wurzeln $echteWurzeln -Schwere ([string]$fall.Schwere) -Art 'Aussteller' -Ende @('WaechterTest Fehlt', 'Schluessel unbekannt') -Fall ('Aussteller fehlt, ' + $fall.Schwere)
            if ($fall.Microsoft) { $mittelSigner = $zs }
        }
        $ec = [System.Security.Cryptography.ECDsaCng]::new(256); $wegwerfen.Add($ec)
        $ecWurzel = New-TestSystemZertGlied -Name 'CN=WaechterTest EC-Wurzel, O=WaechterTest' -Schluessel $ec -Ca; $wegwerfen.Add($ecWurzel)
        $ecGen = [System.Security.Cryptography.X509Certificates.X509SignatureGenerator]::CreateForECDsa($ec)
        $z = New-TestSystemZertGlied -Name $signerName -Schluessel $rsa -Aussteller $ecWurzel.SubjectName -Generator $ecGen -Liste -Nummer 2; $wegwerfen.Add($z)
        $ecSigner = $kp::CopyWithPrivateKey($z, $rsa); $wegwerfen.Add($ecSigner)
        Assert-WaechterWahr ($null -eq (Test-SystemZertGlied -Zert $ecSigner -Aussteller $ecWurzel)) 'Glied mit ECDSA-Signatur: nicht pruefbar'
        Assert-WaechterWahr ($null -eq (Test-SystemZertGlied -Zert $ecWurzel -Aussteller $ecWurzel)) 'ECDSA-Wurzel: nicht pruefbar'
        $ecRoh = New-TestSystemCtlListe -Signierer $ecSigner -Mit @($ecWurzel)
        $ecSpki = Get-SystemZertSpkiHash -Zert $ecWurzel
        $p = Test-SystemCtlSignatur -Roh $ecRoh -Wurzeln $echteWurzeln
        Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -eq $true -and $p.NenntMicrosoft -eq $false) ('ECDSA: ' + [string]$p.Grund)
        Assert-WaechterGleichExakt 'Verfahren' ([string]$p.Art) 'Art Verfahren'
        Assert-WaechterGleichExakt $ecSpki ([string]$p.Spki) 'SPKI der EC-Wurzel'
        Assert-TestSystemStammliste -Roh $ecRoh -Wurzeln $echteWurzeln -Schwere 'Hoch' -Art 'Verfahren' -Ende @('WaechterTest EC-Wurzel', ('(SPKI-SHA-256 ' + $ecSpki + ')')) -Fall 'ECDSA-Glied'
        $glieder = [System.Collections.Generic.List[object]]::new()
        $oben = New-TestSystemZertGlied -Name 'CN=WaechterTest Microsoft Kette 0, O=Microsoft Corporation' -Schluessel $rsa -Ca; $wegwerfen.Add($oben); $glieder.Add($oben)
        for ($i = 1; $i -le 8; $i++) {
            $g = New-TestSystemZertGlied -Name ('CN=WaechterTest Microsoft Kette ' + $i + ', O=Microsoft Corporation') -Schluessel $rsa -Aussteller $oben.SubjectName -Generator $gen -Ca -Nummer (10 + $i)
            $wegwerfen.Add($g); $glieder.Add($g); $oben = $g
        }
        $z = New-TestSystemZertGlied -Name $signerName -Schluessel $rsa -Aussteller $glieder[8].SubjectName -Generator $gen -Liste -Nummer 3; $wegwerfen.Add($z)
        $langSigner = $kp::CopyWithPrivateKey($z, $rsa); $wegwerfen.Add($langSigner)
        $langRoh = New-TestSystemCtlListe -Signierer $langSigner -Mit $glieder.ToArray()
        $p = Test-SystemCtlSignatur -Roh $langRoh -Wurzeln $echteWurzeln
        Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -eq $true -and $p.NenntMicrosoft -eq $false) ('zu lange Kette: ' + [string]$p.Grund)
        Assert-WaechterGleichExakt 'Laenge' ([string]$p.Art) 'Art Laenge'
        Assert-TestSystemStammliste -Roh $langRoh -Wurzeln $echteWurzeln -Schwere 'Hoch' -Art 'Laenge' -Ende @('WaechterTest Microsoft Kette 1', 'laenger als 8 Glieder') -Fall 'zu lange Kette'
        $z = New-TestSystemZertGlied -Name $signerName -Schluessel $rsa -Aussteller $glieder[6].SubjectName -Generator $gen -Liste -Nummer 4; $wegwerfen.Add($z)
        $kurzSigner = $kp::CopyWithPrivateKey($z, $rsa); $wegwerfen.Add($kurzSigner)
        $p = Test-SystemCtlSignatur -Roh (New-TestSystemCtlListe -Signierer $kurzSigner -Mit $glieder.ToArray()) -Wurzeln $echteWurzeln
        Assert-WaechterWahr ($p.FremdeWurzel -eq $true -and $p.NenntMicrosoft -eq $true) ('Kette mit 8 Gliedern bis zur Wurzel: ' + [string]$p.Grund)
        Assert-WaechterGleichExakt 'Wurzel' ([string]$p.Art) 'Art Wurzel an der Grenze'
        $varianten = [System.Collections.Generic.List[object]]::new()
        $varianten.Add((Add-TestSystemCtlSignierer -Roh $ecRoh -Signierer $mittelSigner))
        $varianten.Add((Add-TestSystemCtlSignierer -Roh (New-TestSystemCtlListe -Signierer $mittelSigner) -Signierer $ecSigner -Mit @($ecWurzel)))
        foreach ($v in $varianten) {
            $p = Test-SystemCtlSignatur -Roh ([byte[]]$v) -Wurzeln $echteWurzeln
            Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -eq $true -and $p.NenntMicrosoft -eq $false -and [string]$p.Art -eq 'Verfahren') ('zwei Signierer, schwerstes Urteil Hoch: ' + [string]$p.Art + ' ' + [string]$p.Grund)
        }
        $fremdKey = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($fremdKey)
        $fremdZert = New-TestSystemZertGlied -Name 'CN=WaechterTest Fremder Signierer, O=WaechterTest' -Schluessel $fremdKey; $wegwerfen.Add($fremdZert)
        $p = Test-SystemCtlSignatur -Roh (Add-TestSystemCtlSignierer -Roh ([byte[]]$varianten[0]) -Signierer $fremdZert) -Wurzeln $echteWurzeln
        Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -ne $true -and ([string]$p.Grund).IndexOf('nicht mit dem Zertifikat signiert', [System.StringComparison]::Ordinal) -ge 0) ('nachweislich ungueltig geht vor: ' + [string]$p.Grund)
    } finally { foreach ($x in $wegwerfen) { try { $x.Dispose() } catch { } } }
}

Register-WaechterTest -Gruppe 'System' -Name 'B11 Stammliste: unlesbare Namen (ungueltige Bytefolge) liefern $null statt einer Ausnahme und werden Hoch gemeldet' -Skript {
    $echteWurzeln = Get-SystemZertWurzelnComputer
    $pkcs1 = [System.Security.Cryptography.RSASignaturePadding]::Pkcs1
    $kp = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]
    $ord = [System.StringComparison]::Ordinal
    $cnOid = [byte[]]@(0x55, 0x04, 0x03); $oOid = [byte[]]@(0x55, 0x04, 0x0A)
    $utf8 = [System.Text.Encoding]::UTF8
    $kaputt = [byte[]]@(0x57, 0x54, 0xC3, 0x28)
    $signerName = 'CN=WaechterTest Listen-Signierer, O=Microsoft Corporation'
    $wegwerfen = [System.Collections.Generic.List[object]]::new()
    try {
        foreach ($fall in @(
                @{ Tag = 0x0C; Wert = $kaputt; Art = 'UTF8String' },
                @{ Tag = 0x13; Wert = [byte[]]@(0x57, 0x54, 0xE9); Art = 'PrintableString' },
                @{ Tag = 0x1E; Wert = [byte[]]@(0x00, 0x57, 0x00); Art = 'BMPString' })) {
            $dn = New-TestSystemDn @(@($cnOid, 0x0C, $utf8.GetBytes('WaechterTest')), @($oOid, [int]$fall.Tag, [byte[]]$fall.Wert))
            $w = 'unveraendert'; $wurf = $null
            try { $w = Get-SystemDerNamenWerte -Roh ([byte[]]$dn.RawData) -Oid $oOid } catch { $wurf = $_ }
            Assert-WaechterWahr ($null -eq $wurf) ('kein Wurf (' + $fall.Art + '): ' + [string]$wurf)
            Assert-WaechterWahr ($null -eq $w) ('unlesbar -> $null (' + $fall.Art + ')')
            $cn = Get-SystemDerNamenWerte -Roh ([byte[]]$dn.RawData) -Oid $cnOid
            Assert-WaechterWahr ($null -ne $cn -and $cn.Count -eq 1 -and [string]::Equals([string]$cn[0], 'WaechterTest', $ord)) ('CN bleibt lesbar (' + $fall.Art + ')')
            Assert-WaechterFalsch (Test-SystemZertMicrosoft -Zert ([pscustomobject]@{ SubjectName = $dn })) ('unlesbare Organisation ist kein Nachweis fuer Microsoft (' + $fall.Art + ')')
        }
        $nurCn = New-TestSystemDn @(, @($cnOid, 0x0C, $kaputt))
        Assert-WaechterFalsch (Test-SystemNameNenntMicrosoft -Roh ([byte[]]$nurCn.RawData)) 'unlesbarer CN nennt nicht Microsoft'
        $kS = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($kS)
        $dn2 = New-TestSystemDn @(@($cnOid, 0x0C, $utf8.GetBytes('WaechterTest Signierer')), @($oOid, 0x0C, $kaputt))
        $s2 = New-TestSystemZertGlied -Name $dn2 -Schluessel $kS -Liste -Nummer 2; $wegwerfen.Add($s2)
        $roh2 = New-TestSystemCtlListe -Signierer $s2
        $p = Test-SystemCtlSignatur -Roh $roh2 -Wurzeln $echteWurzeln
        Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -ne $true -and ([string]$p.Grund).IndexOf('nicht mit dem Zertifikat signiert', $ord) -ge 0) ('P2: ' + [string]$p.Grund)
        Assert-TestSystemStammliste -Roh $roh2 -Wurzeln $echteWurzeln -Veraendert -Grund 'nicht mit dem Zertifikat signiert' -Fall 'P2 Organisation des Signierers unlesbar'
        $kR3 = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($kR3)
        $r3 = New-TestSystemZertGlied -Name $nurCn -Schluessel $kR3 -Ca -Nummer 3; $wegwerfen.Add($r3)
        $gen3 = [System.Security.Cryptography.X509Certificates.X509SignatureGenerator]::CreateForRSA($kR3, $pkcs1)
        $s3 = New-TestSystemZertGlied -Name $signerName -Schluessel $kS -Aussteller $r3.SubjectName -Generator $gen3 -Liste -Nummer 4; $wegwerfen.Add($s3)
        $s3k = $kp::CopyWithPrivateKey($s3, $kS); $wegwerfen.Add($s3k)
        $roh3 = New-TestSystemCtlListe -Signierer $s3k -Mit @($r3)
        $spki3 = Get-SystemZertSpkiHash -Zert $r3
        $p = Test-SystemCtlSignatur -Roh $roh3 -Wurzeln $echteWurzeln
        Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -eq $true -and $p.NenntMicrosoft -eq $false) ('P3: ' + [string]$p.Grund)
        Assert-WaechterGleichExakt 'Wurzel' ([string]$p.Art) 'P3: Art Wurzel'
        Assert-WaechterGleichExakt $spki3 ([string]$p.Spki) 'P3: SPKI der Wurzel'
        Assert-TestSystemStammliste -Roh $roh3 -Wurzeln $echteWurzeln -Schwere 'Hoch' -Art 'Wurzel' -Ende @(('(SPKI-SHA-256 ' + $spki3 + ')')) -Fall 'P3 CN der Wurzel unlesbar'
        $kA4 = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($kA4)
        $gen4 = [System.Security.Cryptography.X509Certificates.X509SignatureGenerator]::CreateForRSA($kA4, $pkcs1)
        $s4 = New-TestSystemZertGlied -Name $signerName -Schluessel $kS -Aussteller $nurCn -Generator $gen4 -Liste -Nummer 5; $wegwerfen.Add($s4)
        $s4k = $kp::CopyWithPrivateKey($s4, $kS); $wegwerfen.Add($s4k)
        $roh4 = New-TestSystemCtlListe -Signierer $s4k
        $p = Test-SystemCtlSignatur -Roh $roh4 -Wurzeln $echteWurzeln
        Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -eq $true -and $p.NenntMicrosoft -eq $false) ('P4: ' + [string]$p.Grund)
        Assert-WaechterGleichExakt 'Aussteller' ([string]$p.Art) 'P4: Art Aussteller'
        Assert-TestSystemStammliste -Roh $roh4 -Wurzeln $echteWurzeln -Schwere 'Hoch' -Art 'Aussteller' -Ende @('Schluessel unbekannt') -Fall 'P4 Name des fehlenden Ausstellers unlesbar'
        $s5 = New-TestSystemZertGlied -Name $signerName -Schluessel $kS -Liste -Nummer 6; $wegwerfen.Add($s5)
        $roh5 = New-TestSystemCtlListe -Signierer $s5
        & {
            function Test-SystemZertZweck { throw 'WaechterTest: unerwarteter Aufbau' }
            $p = Test-SystemCtlSignatur -Roh $roh5 -Wurzeln $echteWurzeln
            Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -ne $true -and ([string]$p.Grund).IndexOf('unerwartet aufgebaut', $ord) -ge 0) ('Ausnahme nach gueltiger Signatur: ' + [string]$p.Grund)
            Assert-TestSystemStammliste -Roh $roh5 -Wurzeln $echteWurzeln -Veraendert -Grund 'unerwartet aufgebaut' -Fall 'Ausnahme nach gueltiger Signatur'
        }
        & {
            function Test-SystemZertZweck { throw ([System.Text.RegularExpressions.RegexMatchTimeoutException]::new('WaechterTest', 'x', [TimeSpan]::FromSeconds(2))) }
            $wurf = $null
            try { [void](Test-SystemCtlSignatur -Roh $roh5 -Wurzeln $echteWurzeln) } catch { $wurf = $_ }
            Assert-WaechterWahr ($null -ne $wurf -and (Test-WaechterZeitlimitFehler $wurf)) ('Zeitlimit wird weitergegeben: ' + [string]$wurf)
            $k5 = New-TestSystemKontext
            $r5 = Invoke-TestSystemMitLog { [void](Get-SystemZertMsListe -Kontext $k5 -Roh $roh5); Find-SystemZertifikate -Kontext $k5 -Zertifikate @() -Einbau @{} }
            Assert-WaechterGleich 0 $r5.Funde.Count 'Zeitlimit: kein Fund'
            Assert-WaechterWahr (Test-TestSystemWarnung -Warnungen $r5.Warnungen -Teile @('B11', 'Stammzertifikatliste')) ('Zeitlimit: Elementfehler: ' + ($r5.Warnungen -join ' | '))
            $ms5 = Get-SystemZertMsListe -Kontext $k5
            Assert-WaechterWahr ($null -eq $ms5.Menge -and $ms5.Veraendert -eq $false -and $ms5.FremdeWurzel -eq $false) 'Zeitlimit: die Liste zaehlt nicht'
        }
    } finally { foreach ($x in $wegwerfen) { try { $x.Dispose() } catch { } } }
}

Register-WaechterTest -Gruppe 'System' -Name 'B11 Kettenbau: Liste vor Speicher, scheitert ein Kandidat, folgt der naechste; hoechstens 8 Kandidaten je Glied und 64 Pruefungen je Signierer' -Skript {
    $pkcs1 = [System.Security.Cryptography.RSASignaturePadding]::Pkcs1
    $kp = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]
    $ord = [System.StringComparison]::Ordinal
    $kaputtDn = New-TestSystemDn @(, @([byte[]]@(0x55, 0x04, 0x03), 0x0C, [byte[]]@(0x57, 0x54, 0xC3, 0x28)))
    $wegwerfen = [System.Collections.Generic.List[object]]::new()
    try {
        $kF = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($kF)
        $genF = [System.Security.Cryptography.X509Certificates.X509SignatureGenerator]::CreateForRSA($kF, $pkcs1)
        $basis = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
        $schl = $null; $echt = $null
        try {
            $schl = $basis.OpenSubKey('SOFTWARE\Microsoft\SystemCertificates\AuthRoot\AutoUpdate', $false)
            if ($null -ne $schl) { $echt = $schl.GetValue('EncodedCtl') }
        } finally {
            if ($null -ne $schl) { $schl.Close() }
            $basis.Close()
        }
        if ($echt -is [byte[]] -and $echt.Length -ge 1000) {
            Add-Type -AssemblyName System.Security
            $cms = New-Object System.Security.Cryptography.Pkcs.SignedCms
            $cms.Decode($echt)
            $sig = $cms.SignerInfos[0].Certificate
            $zw = $null
            foreach ($c in $cms.Certificates) { if (Test-SystemBytesGleich ([byte[]]$c.SubjectName.RawData) ([byte[]]$sig.IssuerName.RawData)) { $zw = $c } }
            Assert-WaechterWahr ($null -ne $zw) 'Vorbedingung: das Zwischenglied steht in der echten Liste'
            $f8b = New-TestSystemZertGlied -Name $zw.SubjectName -Schluessel $zw.PublicKey -Aussteller $kaputtDn -Generator $genF -Ca -Nummer 81; $wegwerfen.Add($f8b)
            $f8c = New-TestSystemZertGlied -Name $zw.SubjectName -Schluessel $zw.PublicKey -Aussteller 'CN=WaechterTest Fremd' -Generator $genF -Nummer 82; $wegwerfen.Add($f8c)
            $f8d = New-TestSystemZertGlied -Name $zw.SubjectName -Schluessel $zw.PublicKey -Aussteller 'CN=WaechterTest Fremd' -Generator $genF -Ca -Nummer 83; $wegwerfen.Add($f8d)
            foreach ($fall in @(@{ Id = 'P8b'; Z = $f8b }, @{ Id = 'P8c'; Z = $f8c }, @{ Id = 'P8d'; Z = $f8d })) {
                Assert-WaechterWahr ((Test-SystemZertGlied -Zert $sig -Aussteller $fall.Z) -eq $true) ('Vorbedingung ' + $fall.Id + ': die Attrappe hat den Schluessel des Zwischenglieds')
                $p = Test-SystemCtlSignatur -Roh $echt -Wurzeln @($fall.Z)
                Assert-WaechterWahr ($p.Gueltig -eq $true) ($fall.Id + ': die echte Liste bleibt gueltig: ' + [string]$p.Art + ' ' + [string]$p.Grund)
            }
            Assert-TestSystemStammliste -Roh $echt -Wurzeln @($f8b, $f8c, $f8d) -Fall 'echte Liste, drei Attrappen im Speicher'
        }
        $kR = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($kR)
        $kI = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($kI)
        $kS = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($kS)
        $kD = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($kD)
        $kX = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($kX)
        $genR = [System.Security.Cryptography.X509Certificates.X509SignatureGenerator]::CreateForRSA($kR, $pkcs1)
        $genI = [System.Security.Cryptography.X509Certificates.X509SignatureGenerator]::CreateForRSA($kI, $pkcs1)
        $genX = [System.Security.Cryptography.X509Certificates.X509SignatureGenerator]::CreateForRSA($kX, $pkcs1)
        $wurzel = New-TestSystemZertGlied -Name 'CN=WaechterTest Pin-Wurzel, O=WaechterTest' -Schluessel $kR -Ca; $wegwerfen.Add($wurzel)
        $iName = 'CN=WaechterTest Listen-CA, O=WaechterTest'
        $zwischen = New-TestSystemZertGlied -Name $iName -Schluessel $kI -Aussteller $wurzel.SubjectName -Generator $genR -Ca -Nummer 2; $wegwerfen.Add($zwischen)
        $s = New-TestSystemZertGlied -Name 'CN=WaechterTest Listen-Signierer, O=Microsoft Corporation' -Schluessel $kS -Aussteller $zwischen.SubjectName -Generator $genI -Liste -Nummer 3; $wegwerfen.Add($s)
        $signer = $kp::CopyWithPrivateKey($s, $kS); $wegwerfen.Add($signer)
        $mitKette = New-TestSystemCtlListe -Signierer $signer -Mit @($zwischen)
        $ohneKette = New-TestSystemCtlListe -Signierer $signer
        $__tsPinKonst = (Get-SystemKonstanten).Clone()
        $__tsPinKonst.MsWurzeln = @(@{ Name = 'WaechterTest Pin-Wurzel'; Spki = [byte[]](Get-SystemZertTeile -Zert $wurzel).Spki })
        function Get-SystemKonstanten { return $__tsPinKonst }
        $gueltig = {
            param([byte[]]$Roh, [AllowEmptyCollection()][object[]]$Speicher, [string]$Fall)
            $u = Test-SystemCtlSignatur -Roh $Roh -Wurzeln $Speicher
            Assert-WaechterWahr ($u.Gueltig -eq $true) ($Fall + ': gueltig erwartet, Urteil: ' + [string]$u.Art + ' ' + [string]$u.Grund)
        }
        & $gueltig $mitKette @() 'Zwischenglied in der Liste'
        & $gueltig $ohneKette @($zwischen) 'Zwischenglied nur im Speicher'
        $p = Test-SystemCtlSignatur -Roh $ohneKette -Wurzeln @()
        Assert-WaechterWahr ($p.FremdeWurzel -eq $true -and [string]$p.Art -eq 'Aussteller') ('ohne Zwischenglied: ' + [string]$p.Art + ' ' + [string]$p.Grund)
        $ohneCa = New-TestSystemZertGlied -Name $iName -Schluessel $kI -Aussteller 'CN=WaechterTest Fremd' -Generator $genF -Nummer 11; $wegwerfen.Add($ohneCa)
        $fehlt = New-TestSystemZertGlied -Name $iName -Schluessel $kI -Aussteller 'CN=WaechterTest Fremd' -Generator $genF -Ca -Nummer 12; $wegwerfen.Add($fehlt)
        $unlesbar = New-TestSystemZertGlied -Name $iName -Schluessel $kI -Aussteller $kaputtDn -Generator $genF -Ca -Nummer 13; $wegwerfen.Add($unlesbar)
        $anderer = New-TestSystemZertGlied -Name $iName -Schluessel $kD -Aussteller $wurzel.SubjectName -Generator $genR -Ca -Nummer 14; $wegwerfen.Add($anderer)
        foreach ($fall in @(@{ Name = 'ohne CA-Recht'; Z = $ohneCa }, @{ Name = 'Aussteller fehlt'; Z = $fehlt }, @{ Name = 'Ausstellername unlesbar'; Z = $unlesbar }, @{ Name = 'anderer Schluessel'; Z = $anderer })) {
            & $gueltig $mitKette @($fall.Z) ('Liste vor Speicher, Attrappe ' + $fall.Name)
            & $gueltig $ohneKette @($fall.Z, $zwischen) ('naechster Kandidat nach der Attrappe ' + $fall.Name)
        }
        & $gueltig $ohneKette @($ohneCa, $fehlt, $unlesbar, $anderer, $zwischen) 'naechster Kandidat nach vier Attrappen'
        & {
            function New-SystemCtlFremd { throw 'WaechterTest: unerwarteter Aufbau' }
            & $gueltig $ohneKette @($fehlt, $zwischen) 'naechster Kandidat nach einer Ausnahme'
            $p = Test-SystemCtlSignatur -Roh $ohneKette -Wurzeln @($fehlt)
            Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -ne $true -and ([string]$p.Grund).IndexOf('unerwartet aufgebaut', $ord) -ge 0) ('Ausnahme ohne weiteren Kandidaten: ' + [string]$p.Grund)
        }
        & {
            function New-SystemCtlFremd { throw ([System.Text.RegularExpressions.RegexMatchTimeoutException]::new('WaechterTest', 'x', [TimeSpan]::FromSeconds(2))) }
            $wurf = $null
            try { [void](Test-SystemCtlSignatur -Roh $ohneKette -Wurzeln @($fehlt, $zwischen)) } catch { $wurf = $_ }
            Assert-WaechterWahr ($null -ne $wurf -and (Test-WaechterZeitlimitFehler $wurf)) ('Zeitlimit in der Kette wird weitergegeben: ' + [string]$wurf)
        }
        $p = Test-SystemCtlSignatur -Roh $ohneKette -Wurzeln @($ohneCa)
        Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -ne $true -and ([string]$p.Grund).IndexOf('das das nicht darf', $ord) -ge 0) ('nur ohne CA-Recht: ' + [string]$p.Grund)
        $p = Test-SystemCtlSignatur -Roh $ohneKette -Wurzeln @($ohneCa, $fehlt)
        Assert-WaechterWahr ($p.FremdeWurzel -eq $true -and [string]$p.Art -eq 'Aussteller' -and $p.NenntMicrosoft -eq $false) ('die Kette darueber geht vor: ' + [string]$p.Art + ' ' + [string]$p.Grund)
        $p = Test-SystemCtlSignatur -Roh $ohneKette -Wurzeln @($anderer)
        Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -ne $true -and ([string]$p.Grund).IndexOf('falsch signiert', $ord) -ge 0) ('nur anderer Schluessel: ' + [string]$p.Grund)
        $andere = [System.Collections.Generic.List[object]]::new()
        for ($i = 0; $i -lt 8; $i++) {
            $z = New-TestSystemZertGlied -Name $iName -Schluessel $kD -Aussteller $wurzel.SubjectName -Generator $genR -Ca -Nummer (20 + $i); $wegwerfen.Add($z); $andere.Add($z)
        }
        $sieben = [System.Collections.Generic.List[object]]::new()
        for ($i = 0; $i -lt 7; $i++) { $sieben.Add($andere[$i]) }
        $sieben.Add($zwischen)
        & $gueltig $ohneKette $sieben.ToArray() 'Zwischenglied als 8. Kandidat'
        $acht = [System.Collections.Generic.List[object]]::new()
        foreach ($z in $andere) { $acht.Add($z) }
        $acht.Add($zwischen)
        $p = Test-SystemCtlSignatur -Roh $ohneKette -Wurzeln $acht.ToArray()
        Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -ne $true -and ([string]$p.Grund).IndexOf('mehr als 8 fuer ein Glied', $ord) -ge 0) ('Zwischenglied als 9. Kandidat: ' + [string]$p.Grund)
        & $gueltig $mitKette $acht.ToArray() '8 Zertifikate mit dem Namen im Speicher, Zwischenglied in der Liste'
        Assert-TestSystemStammliste -Roh $ohneKette -Wurzeln $acht.ToArray() -Veraendert -Grund 'mehr als 8 fuer ein Glied' -Fall 'zu viele Kandidaten'
        $msFehlt = [System.Collections.Generic.List[object]]::new()
        $fremdFehlt = [System.Collections.Generic.List[object]]::new()
        for ($i = 0; $i -lt 9; $i++) {
            $z = New-TestSystemZertGlied -Name $iName -Schluessel $kI -Aussteller 'CN=WaechterTest Fehlt, O=Microsoft Corporation' -Generator $genF -Ca -Nummer (30 + $i); $wegwerfen.Add($z); $msFehlt.Add($z)
            $z = New-TestSystemZertGlied -Name $iName -Schluessel $kI -Aussteller 'CN=WaechterTest Fehlt, O=WaechterTest' -Generator $genF -Ca -Nummer (40 + $i); $wegwerfen.Add($z); $fremdFehlt.Add($z)
        }
        $p = Test-SystemCtlSignatur -Roh $ohneKette -Wurzeln $msFehlt.GetRange(0, 8).ToArray()
        Assert-WaechterWahr ($p.FremdeWurzel -eq $true -and $p.NenntMicrosoft -eq $true -and [string]$p.Art -eq 'Aussteller') ('8 Attrappen, Aussteller nennt Microsoft -> Mittel: ' + [string]$p.Art + ' ' + [string]$p.Grund)
        $p = Test-SystemCtlSignatur -Roh $ohneKette -Wurzeln $msFehlt.ToArray()
        Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -ne $true -and ([string]$p.Grund).IndexOf('mehr als 8', $ord) -ge 0) ('9 Attrappen, Aussteller nennt Microsoft -> ZuViele statt Mittel: ' + [string]$p.Grund)
        $p = Test-SystemCtlSignatur -Roh $ohneKette -Wurzeln $fremdFehlt.ToArray()
        Assert-WaechterWahr ($p.FremdeWurzel -eq $true -and $p.NenntMicrosoft -eq $false -and [string]$p.Art -eq 'Aussteller') ('9 Attrappen, fremder Aussteller -> Urteil der Kette darueber (Hoch): ' + [string]$p.Art + ' ' + [string]$p.Grund)
        $ebene2 = 'CN=WaechterTest Ebene 2, O=WaechterTest'
        $baum = [System.Collections.Generic.List[object]]::new()
        $oben = [System.Collections.Generic.List[object]]::new()
        for ($i = 0; $i -lt 8; $i++) {
            $z = New-TestSystemZertGlied -Name $iName -Schluessel $kI -Aussteller $ebene2 -Generator $genX -Ca -Nummer (50 + $i); $wegwerfen.Add($z); $baum.Add($z)
            $z = New-TestSystemZertGlied -Name $ebene2 -Schluessel $kX -Aussteller 'CN=WaechterTest Ebene 3, O=WaechterTest' -Generator $genF -Ca -Nummer (60 + $i); $wegwerfen.Add($z); $oben.Add($z)
        }
        $speicher7 = [System.Collections.Generic.List[object]]::new()
        for ($i = 0; $i -lt 7; $i++) { $speicher7.Add($baum[$i]) }
        foreach ($z in $oben) { $speicher7.Add($z) }
        $p = Test-SystemCtlSignatur -Roh $ohneKette -Wurzeln $speicher7.ToArray()
        Assert-WaechterWahr ($p.FremdeWurzel -eq $true -and [string]$p.Art -eq 'Aussteller' -and ([string]$p.Wurzel).IndexOf('Ebene 3', $ord) -ge 0) ('63 Pruefungen: ' + [string]$p.Art + ' ' + [string]$p.Wurzel + ' ' + [string]$p.Grund)
        $speicher8 = [System.Collections.Generic.List[object]]::new()
        foreach ($z in $baum) { $speicher8.Add($z) }
        foreach ($z in $oben) { $speicher8.Add($z) }
        $p = Test-SystemCtlSignatur -Roh $ohneKette -Wurzeln $speicher8.ToArray()
        Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -ne $true -and ([string]$p.Grund).IndexOf('mehr als 64', $ord) -ge 0) ('72 Pruefungen -> ZuViele: ' + [string]$p.Grund)
    } finally { foreach ($x in $wegwerfen) { try { $x.Dispose() } catch { } } }
}

Register-WaechterTest -Gruppe 'System' -Name 'B11 Stammliste: Signierer ohne Zertifikat oder mehr als 4 Signierer -> stammliste-veraendert, Wert EncodedCtl fehlt oder leer -> stammliste-fehlt' -Skript {
    $pkcs1 = [System.Security.Cryptography.RSASignaturePadding]::Pkcs1
    $kp = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]
    $ord = [System.StringComparison]::Ordinal
    $wegwerfen = [System.Collections.Generic.List[object]]::new()
    try {
        $kR = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($kR)
        $kS = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($kS)
        $kO = [System.Security.Cryptography.RSACng]::new(2048); $wegwerfen.Add($kO)
        $genR = [System.Security.Cryptography.X509Certificates.X509SignatureGenerator]::CreateForRSA($kR, $pkcs1)
        $wurzel = New-TestSystemZertGlied -Name 'CN=WaechterTest Listen-Wurzel, O=WaechterTest' -Schluessel $kR -Ca; $wegwerfen.Add($wurzel)
        $s = New-TestSystemZertGlied -Name 'CN=WaechterTest Listen-Signierer, O=Microsoft Corporation' -Schluessel $kS -Aussteller $wurzel.SubjectName -Generator $genR -Liste -Nummer 2; $wegwerfen.Add($s)
        $signer = $kp::CopyWithPrivateKey($s, $kS); $wegwerfen.Add($signer)
        $o = New-TestSystemZertGlied -Name 'CN=WaechterTest Listen-Signierer 2, O=Microsoft Corporation' -Schluessel $kO -Aussteller $wurzel.SubjectName -Generator $genR -Liste -Nummer 3; $wegwerfen.Add($o)
        $ohneSigner = $kp::CopyWithPrivateKey($o, $kO); $wegwerfen.Add($ohneSigner)
        $__tsH6Konst = (Get-SystemKonstanten).Clone()
        $__tsH6Konst.MsWurzeln = @(@{ Name = 'WaechterTest Listen-Wurzel'; Spki = [byte[]](Get-SystemZertTeile -Zert $wurzel).Spki })
        function Get-SystemKonstanten { return $__tsH6Konst }
        $gueltig = New-TestSystemCtlListe -Signierer $signer
        $p = Test-SystemCtlSignatur -Roh $gueltig -Wurzeln @()
        Assert-WaechterWahr ($p.Gueltig -eq $true) ('Vorbedingung: Liste mit Signierer und Zertifikat gueltig: ' + [string]$p.Grund)
        $ohneZ = New-TestSystemCtlListe -Signierer $signer -Mit @($wurzel) -OhneZertifikat
        Add-Type -AssemblyName System.Security
        $cms = New-Object System.Security.Cryptography.Pkcs.SignedCms
        $cms.Decode($ohneZ)
        Assert-WaechterWahr ($cms.SignerInfos.Count -eq 1 -and $null -eq $cms.SignerInfos[0].Certificate) 'Vorbedingung: ein Signierer ohne Zertifikat'
        $p = Test-SystemCtlSignatur -Roh $ohneZ -Wurzeln @()
        Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -ne $true -and ([string]$p.Grund).IndexOf('fehlt das Zertifikat', $ord) -ge 0) ('P6: ' + [string]$p.Grund)
        Assert-TestSystemStammliste -Roh $ohneZ -Wurzeln @() -Veraendert -Grund 'fehlt das Zertifikat' -Fall 'P6 Signierer ohne Zertifikat'
        $varianten = [System.Collections.Generic.List[object]]::new()
        $varianten.Add((Add-TestSystemCtlSignierer -Roh $gueltig -Signierer $ohneSigner -OhneZertifikat))
        $varianten.Add((Add-TestSystemCtlSignierer -Roh (New-TestSystemCtlListe -Signierer $ohneSigner -OhneZertifikat) -Signierer $signer))
        foreach ($v in $varianten) {
            $c = New-Object System.Security.Cryptography.Pkcs.SignedCms
            $c.Decode([byte[]]$v)
            $n = 0
            foreach ($si in $c.SignerInfos) { if ($null -eq $si.Certificate) { $n++ } }
            Assert-WaechterWahr ($c.SignerInfos.Count -eq 2 -and $n -eq 1) ('Vorbedingung: zwei Signierer, einer ohne Zertifikat (' + $c.SignerInfos.Count + '/' + $n + ')')
            $p = Test-SystemCtlSignatur -Roh ([byte[]]$v) -Wurzeln @()
            Assert-WaechterWahr ($p.Gueltig -eq $true) ('ein Signierer gilt, die Liste gilt: ' + [string]$p.Grund)
        }
        $vier = $gueltig
        for ($i = 0; $i -lt 3; $i++) { $vier = Add-TestSystemCtlSignierer -Roh $vier -Signierer $signer }
        $fuenf = Add-TestSystemCtlSignierer -Roh $vier -Signierer $signer
        foreach ($paar in @(@($vier, 4), @($fuenf, 5))) {
            $c = New-Object System.Security.Cryptography.Pkcs.SignedCms
            $c.Decode([byte[]]$paar[0])
            Assert-WaechterGleich $paar[1] $c.SignerInfos.Count ('Vorbedingung: ' + $paar[1] + ' Signierer')
        }
        $__tsH6Zahl = @{ Speicher = 0; Kette = 0 }
        $__tsH6Kette = ${function:Test-SystemCtlKette}
        & {
            function Get-SystemZertWurzelnComputer { $__tsH6Zahl['Speicher'] = $__tsH6Zahl['Speicher'] + 1; return , @() }
            function Test-SystemCtlKette {
                param([Parameter(Mandatory = $true)][object]$Signer, [Parameter(Mandatory = $true)][object]$Pool)
                $__tsH6Zahl['Kette'] = $__tsH6Zahl['Kette'] + 1
                return (& $__tsH6Kette -Signer $Signer -Pool $Pool)
            }
            $p = Test-SystemCtlSignatur -Roh $vier
            Assert-WaechterWahr ($p.Gueltig -eq $true) ('4 Signierer gueltig: ' + [string]$p.Grund)
            Assert-WaechterWahr ($__tsH6Zahl['Speicher'] -eq 1 -and $__tsH6Zahl['Kette'] -ge 1) ('4 Signierer: Speicher gelesen und Kette gebaut (' + $__tsH6Zahl['Speicher'] + '/' + $__tsH6Zahl['Kette'] + ')')
            $__tsH6Zahl['Speicher'] = 0; $__tsH6Zahl['Kette'] = 0
            $p = Test-SystemCtlSignatur -Roh $fuenf
            Assert-WaechterWahr ($p.Gueltig -eq $false -and $p.FremdeWurzel -ne $true -and ([string]$p.Grund).IndexOf('zu viele Signaturen', $ord) -ge 0) ('5 Signierer: ' + [string]$p.Grund)
            Assert-WaechterWahr ($__tsH6Zahl['Speicher'] -eq 0 -and $__tsH6Zahl['Kette'] -eq 0) ('5 Signierer: ohne Speicher und ohne Kettenbau (' + $__tsH6Zahl['Speicher'] + '/' + $__tsH6Zahl['Kette'] + ')')
        }
        Assert-TestSystemStammliste -Roh $fuenf -Wurzeln @() -Veraendert -Grund 'zu viele Signaturen' -Fall '5 Signierer'
        $alt = (Get-Date).AddDays(-400); $frisch = (Get-Date).AddDays(-2)
        $__tsH6Zert = @(
            (New-TestSystemZertifikat -Subject 'CN=WaechterTest Computer' -Ab $alt -Daumen ('f1' * 20)),
            (New-TestSystemZertifikat -Subject 'CN=WaechterTest Benutzer' -Ab $alt -Daumen ('f2' * 20)))
        $__tsH6Einbau = @{}
        $__tsH6Einbau['F1' * 20] = @{ Zeit = $frisch; ZeitOhneWindows = $null; Speicher = 'Computer' }
        $__tsH6Einbau['F2' * 20] = @{ Zeit = $frisch; ZeitOhneWindows = $frisch; Speicher = 'Benutzer' }
        $ort = 'Cert:\CurrentUser\Root\'
        foreach ($fall in @(@{ Name = 'Wert fehlt'; Leer = $false; Wie = 'fehlt' }, @{ Name = 'Wert leer'; Leer = $true; Wie = 'ist leer' })) {
            foreach ($aus in @($false, $true)) {
                $__tsH6Aus = $aus
                $__tsH6Roh = $null
                if ($fall.Leer) { $__tsH6Roh = [byte[]]::new(0) }
                $__tsH6K = New-TestSystemKontext
                $r = Invoke-TestSystemMitLog {
                    function Test-SystemStammlisteRichtlinieAus { return $__tsH6Aus }
                    [void](Get-SystemZertMsListe -Kontext $__tsH6K -Roh $__tsH6Roh)
                    Find-SystemZertifikate -Kontext $__tsH6K -Zertifikate $__tsH6Zert -Einbau $__tsH6Einbau
                }
                $f = $r.Funde
                Test-TestSystemAlleGueltig $f
                $txt = $fall.Name + ', Richtlinie ' + $aus
                $ms = Get-SystemZertMsListe -Kontext $__tsH6K
                Assert-WaechterFalsch (Test-TestSystemWarnung -Warnungen $r.Warnungen -Teile @('B11')) ($txt + ': kein Elementfehler: ' + ($r.Warnungen -join ' | '))
                Assert-WaechterWahr ($null -eq $ms.Menge -and $ms.Veraendert -eq $false -and $ms.FremdeWurzel -eq $false) ($txt + ': die Liste zaehlt nicht')
                Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Ort ($ort + ('F2' * 20))) -Schwere 'Mittel' -Indikatoren @('zertifikat-neu')
                Assert-TestSystemKeinFund -Funde $f -Ort ($ort + ('F1' * 20)) -Nachricht ($txt + ': Rueckfallregel')
                if ($aus) {
                    Assert-WaechterFalsch ($ms.Fehlt -eq $true) ($txt + ': Fehlt nicht gesetzt')
                    Assert-TestSystemKeinFund -Funde $f -Indikator 'stammliste-fehlt' -Nachricht ($txt + ': mit Richtlinie still')
                    Assert-WaechterGleich 1 $f.Count ($txt + ': nur das Benutzer-Zertifikat')
                    continue
                }
                Assert-WaechterWahr ($ms.Fehlt -eq $true) ($txt + ': Fehlt gesetzt')
                $x = Get-TestSystemFund -Funde $f -Kategorie 'Zertifikat' -Indikator 'stammliste-fehlt'
                Assert-TestSystemFund -Fund $x -Schwere 'Niedrig' -Indikatoren @('stammliste-fehlt') -Aktion 'Keine'
                Assert-WaechterGleichExakt 'HKLM:\SOFTWARE\Microsoft\SystemCertificates\AuthRoot\AutoUpdate' ([string]$x.Ort) ($txt + ': Ort')
                Assert-WaechterGleichExakt ('der Wert EncodedCtl ' + $fall.Wie) ([string]$x.Daten.Grund) ($txt + ': Grund')
                Assert-WaechterWahr ($x.Beschreibung -match 'fehlt' -and $x.Beschreibung -match 'zurueckdatiert') ($txt + ': Text: ' + $x.Beschreibung)
                Assert-WaechterGleich 2 $f.Count ($txt + ': Stammliste und Benutzer-Zertifikat')
                $f2 = Get-TestSystemFunde { Find-SystemZertifikate -Kontext $__tsH6K -Zertifikate @() -Einbau @{} }
                Assert-WaechterGleich 0 $f2.Count ($txt + ': Fund nur einmal je Lauf')
            }
        }
        $pfad = New-WaechterTestRegistrySchluessel -Name 'SysListeRichtlinie'
        $unter = $pfad.Substring(6)
        Assert-WaechterFalsch (Test-SystemStammlisteRichtlinieAus -Hive CurrentUser -Pfad $unter) 'Wert fehlt: nicht abgeschaltet'
        Assert-WaechterFalsch (Test-SystemStammlisteRichtlinieAus -Hive CurrentUser -Pfad ($unter + '\Fehlt')) 'Schluessel fehlt: nicht abgeschaltet'
        foreach ($fall in @(
                @{ Wert = 1; Art = 'DWord'; Erwartet = $true },
                @{ Wert = 0; Art = 'DWord'; Erwartet = $false },
                @{ Wert = 2; Art = 'DWord'; Erwartet = $false },
                @{ Wert = '1'; Art = 'String'; Erwartet = $false },
                @{ Wert = [long]1; Art = 'QWord'; Erwartet = $false },
                @{ Wert = [byte[]]@(1, 0, 0, 0); Art = 'Binary'; Erwartet = $false })) {
            Set-WaechterTestRegistryWert -Schluessel $pfad -Name 'DisableRootAutoUpdate' -Wert $fall.Wert -Art $fall.Art
            Assert-WaechterGleich $fall.Erwartet (Test-SystemStammlisteRichtlinieAus -Hive CurrentUser -Pfad $unter) ('Richtlinie ' + $fall.Art + ' ' + [string]$fall.Wert)
        }
        Assert-WaechterWahr ((Test-SystemStammlisteRichtlinieAus) -is [bool]) 'echte Richtlinie (nur gelesen) ergibt einen Wahrheitswert'
    } finally { foreach ($x in $wegwerfen) { try { $x.Dispose() } catch { } } }
}

Register-WaechterTest -Gruppe 'System' -Name 'B12 Fernwartung: gefaelschtes AnyDesk, TeamViewer-Dienst, RustDesk installiert und im Autostart, Remotehilfe, NetSupport' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB12'
    try {
        $fake = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($ordner, 'AnyDesk.exe'))
        $pr = @((New-TestSystemProzess -ProzessId 900000061 -Name 'AnyDesk.exe' -Pfad $fake -Befehl ('"' + $fake + '"')))
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemFernwartung -Kontext $k -Prozesse $pr -Dienste @() -UninstallSchluessel @() -AutostartSchluessel @() -AutostartOrdner @() -DateiOrdner @() }
        Test-TestSystemAlleGueltig $f
        Assert-WaechterGleich 1 $f.Count 'ein Fund je Programm'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Fernwartung' -Indikator 'fernwartung-unsigniert'
        Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('fernwartung', 'fernwartung-laeuft') -Aktion 'Datei'
        Assert-WaechterWahr ($x.Ort -ieq $fake) ('Ort = Programmdatei: ' + $x.Ort)
        Assert-WaechterGleich 'AnyDesk.exe' $x.Name 'Name = Dateiname'
        Assert-WaechterWahr ([string]$x.Aktion.Pfad -ieq $fake) 'Aktion.Pfad'
        Assert-WaechterWahr (-not [string]::IsNullOrEmpty([string]$x.Daten.DateiHash)) 'DateiHash'
        Assert-WaechterWahr ($x.Beschreibung -match 'selbst installiert') 'Hinweis: nur behalten, wenn selbst installiert'
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $fake -Schwere 'Mittel') 'Datei fuer andere Pruefungen (als Mittel) registriert'
        Assert-WaechterFalsch (Test-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $fake -Schwere 'Hoch') 'ein spaeterer Hoch-Fund zur Datei bliebe sichtbar'
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemFernwartung -Kontext $k -Prozesse @() -Dienste @() -UninstallSchluessel @() -AutostartSchluessel @() -AutostartOrdner @() -DateiOrdner @($ordner) }
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Fernwartung' -Indikator 'fernwartung-unsigniert'
        Assert-WaechterWahr ($x.Beschreibung -match 'ohne Installation') 'Programmdatei ohne Installation im Text'
        $dienst = [pscustomobject]@{ Name = 'TeamViewer'; DisplayName = 'TeamViewer'; PathName = '"C:\Program Files\WaechterTestFehlt\TeamViewer\TeamViewer_Service.exe"'; StartMode = 'Auto'; State = 'Stopped' }
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemFernwartung -Kontext $k -Prozesse @() -Dienste @($dienst) -UninstallSchluessel @() -AutostartSchluessel @() -AutostartOrdner @() -DateiOrdner @() }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Fernwartung' -Indikator 'fernwartung'
        Assert-TestSystemFund -Fund $x -Schwere 'Info' -Aktion 'Keine'
        Assert-WaechterWahr ($x.Titel -match 'installiert: TeamViewer$') ('Titel: ' + $x.Titel)
        Assert-WaechterWahr ($x.Beschreibung -match 'startet mit Windows') 'Dienststart im Text'
        Assert-WaechterGleich 'TeamViewer_Service.exe' $x.Name 'Name = Dateiname'
        $un = New-WaechterTestRegistrySchluessel -Name 'SysFern\Uninstall'
        $rd = New-WaechterTestRegistrySchluessel -Name 'SysFern\Uninstall\RustDesk'
        Set-WaechterTestRegistryWert -Schluessel $rd -Name 'DisplayName' -Wert 'RustDesk'
        Set-WaechterTestRegistryWert -Schluessel $rd -Name 'DisplayVersion' -Wert '1.2.3'
        $vpn = New-WaechterTestRegistrySchluessel -Name 'SysFern\Uninstall\RadminVPN'
        Set-WaechterTestRegistryWert -Schluessel $vpn -Name 'DisplayName' -Wert 'Radmin VPN 1.4'
        $ham = New-WaechterTestRegistrySchluessel -Name 'SysFern\Uninstall\Hamachi'
        Set-WaechterTestRegistryWert -Schluessel $ham -Name 'DisplayName' -Wert 'LogMeIn Hamachi'
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemFernwartung -Kontext $k -Prozesse @() -Dienste @() -UninstallSchluessel @($un) -AutostartSchluessel @() -AutostartOrdner @() -DateiOrdner @() }
        Test-TestSystemAlleGueltig $f
        Assert-WaechterGleich 1 $f.Count 'nur RustDesk'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Fernwartung' -Ort $rd
        Assert-TestSystemFund -Fund $x -Schwere 'Info'
        Assert-WaechterGleich '' $x.Name 'Registry-Schluessel: Name leer'
        Assert-WaechterWahr ($x.Beschreibung -match '1\.2\.3') 'Version im Text'
        $run = New-WaechterTestRegistrySchluessel -Name 'SysFern\Run'
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'RustDeskStart' -Wert '"C:\Users\Public\WaechterTest\rustdesk.exe" --tray'
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemFernwartung -Kontext $k -Prozesse @() -Dienste @() -UninstallSchluessel @($un) -AutostartSchluessel @($run) -AutostartOrdner @() -DateiOrdner @() }
        Test-TestSystemAlleGueltig $f
        Assert-WaechterGleich 1 $f.Count 'RustDesk weiterhin ein Fund'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Fernwartung' -Indikator 'fernwartung-autostart-benutzerordner'
        Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Aktion 'Keine'
        Assert-WaechterGleich 'C:\Users\Public\WaechterTest\rustdesk.exe' $x.Ort 'Ort = Programmpfad aus dem Autostart'
        Assert-WaechterGleich 'rustdesk.exe' $x.Name 'Name = Dateiname'
        $pr = @((New-TestSystemProzess -ProzessId 900000063 -Name 'QuickAssist.exe'))
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemFernwartung -Kontext $k -Prozesse $pr -Dienste @() -UninstallSchluessel @() -AutostartSchluessel @() -AutostartOrdner @() -DateiOrdner @() }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Fernwartung' -Indikator 'fernwartung-laeuft'
        Assert-TestSystemFund -Fund $x -Schwere 'Info'
        Assert-WaechterWahr ($x.Titel -match 'laeuft: Windows-Remotehilfe') ('Titel: ' + $x.Titel)
        $ns = [System.IO.Path]::Combine($ordner, 'NetSupport')
        $client = Set-TestSystemText -Pfad ([System.IO.Path]::Combine($ns, 'client32.exe')) -Text 'Write-Output test'
        [void](Set-TestSystemText -Pfad ([System.IO.Path]::Combine($ns, 'PCICL32.DLL')) -Text 'Write-Output test')
        $ohne = Set-TestSystemText -Pfad ([System.IO.Path]::Combine($ordner, 'Anders\client32.exe')) -Text 'Write-Output test'
        Assert-WaechterGleich 'NetSupport Manager' (Get-SystemFernwartungName -Text 'client32.exe' -Pfad $client) 'client32.exe mit PCICL32.DLL'
        Assert-WaechterGleich $null (Get-SystemFernwartungName -Text 'client32.exe' -Pfad $ohne) 'client32.exe ohne PCICL32.DLL'
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B13 Treiber: Sperrliste (aus Mittel, Windows-10-Standard Niedrig, Windows 11/HVCI still) und Startoptionen (Testmodus Hoch, Signaturpruefung aus Kritisch)' -Skript {
    $ortCi = 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Config'
    $d = New-TestSystemTreiberDaten; $d.Sperrliste = 0
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
    Test-TestSystemAlleGueltig $f
    Assert-WaechterGleich 1 $f.Count 'nur die Sperrliste'
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Indikator 'treiber-sperrliste-aus'
    Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Aktion 'Keine'
    Assert-WaechterGleich $ortCi $x.Ort 'Ort Sperrliste'
    Assert-WaechterGleich 'VulnerableDriverBlocklistEnable' $x.Name 'Name Sperrliste'
    Assert-WaechterGleich '0' $x.Wert 'Wert Sperrliste'
    Assert-WaechterWahr ($x.Empfehlung -match 'Kernisolierung' -and $x.Empfehlung -match 'Sperrliste') ('Anleitung: ' + $x.Empfehlung)
    $d = New-TestSystemTreiberDaten; $d.Sperrliste = $null
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
    Test-TestSystemAlleGueltig $f
    Assert-WaechterGleich 1 $f.Count 'Windows-10-Standard'
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Indikator 'treiber-sperrliste-aus') -Schwere 'Niedrig' -Indikatoren @('windows-standard')
    $faelle = @(@{ Sperrliste = $null; Build = 22631 }, @{ Sperrliste = 1 }, @{ Sperrliste = 0; Hvci = 1 }, @{ Sperrliste = 0; SModus = 1 }, @{ Sperrliste = 0; SmartApp = 1 })
    foreach ($fall in $faelle) {
        $d = New-TestSystemTreiberDaten
        $text = [System.Collections.Generic.List[string]]::new()
        foreach ($n in @($fall.Keys)) { $d[$n] = $fall[$n]; $text.Add(($n + '=' + [string]$fall[$n])) }
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
        Assert-WaechterGleich 0 $f.Count ('still bei ' + ($text.ToArray() -join ', '))
    }
    $ortStart = 'HKLM:\SYSTEM\CurrentControlSet\Control'
    $faelle = @(
        @(' NOEXECUTE=OPTIN  TESTSIGNING', 'Hoch', 'treiber-testmodus', 'TESTSIGNING'),
        @(' NOEXECUTE=OPTIN  DISABLE_INTEGRITY_CHECKS', 'Kritisch', 'treiber-signaturpruefung-aus', 'DISABLE_INTEGRITY_CHECKS'),
        @('/NOINTEGRITYCHECKS /NOEXECUTE=OPTIN', 'Kritisch', 'treiber-signaturpruefung-aus', 'NOINTEGRITYCHECKS'))
    foreach ($fall in $faelle) {
        $d = New-TestSystemTreiberDaten; $d.StartOptionen = $fall[0]
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
        Test-TestSystemAlleGueltig $f
        Assert-WaechterGleich 1 $f.Count ('ein Fund bei "' + $fall[0] + '"')
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Indikator $fall[2]
        Assert-TestSystemFund -Fund $x -Schwere $fall[1] -Indikatoren @('startoption') -Aktion 'Keine'
        Assert-WaechterGleich $ortStart $x.Ort 'Ort Startoptionen'
        Assert-WaechterGleich 'SystemStartOptions' $x.Name 'Name Startoptionen'
        Assert-WaechterGleich $fall[3] $x.Wert 'Wert = die Option'
        Assert-WaechterWahr ($x.Empfehlung -match 'bcdedit') 'Anleitung mit bcdedit'
    }
    $d = New-TestSystemTreiberDaten; $d.StartOptionen = ' TESTSIGNING  DISABLE_INTEGRITY_CHECKS  TESTSIGNING'
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
    Assert-WaechterGleich 2 $f.Count 'beide Optionen, doppelte nur einmal'
    foreach ($s in @(' NOEXECUTE=OPTIN  FVEBOOT=2654208', ' NOEXECUTE=OPTOUT  NOVGA  REDIRECT', ' TESTSIGNINGX  NOINTEGRITYCHECKSX', '', $null)) {
        $d = New-TestSystemTreiberDaten; $d.StartOptionen = $s
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
        Assert-WaechterGleich 0 $f.Count ('harmlose Startoptionen "' + [string]$s + '"')
    }
}

Register-WaechterTest -Gruppe 'System' -Name 'B13 Treiber: installierte Treiber (7045) an auffaelligem Ort, getarnt oder nicht pruefbar Hoch, verschachtelte Variable Mittel, System32 und Dienste still' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB13'
    $p = [System.EnvironmentVariableTarget]::Process
    $variablen = @('WAECHTER_TEST_B13A', 'WAECHTER_TEST_B13B')
    try {
        [Environment]::SetEnvironmentVariable('WAECHTER_TEST_B13A', '%WAECHTER_TEST_B13B%', $p)
        [Environment]::SetEnvironmentVariable('WAECHTER_TEST_B13B', 'WaechterTest', $p)
        $frei = Get-WaechterTestFreiesLaufwerk
        $echt = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($ordner, 'b13echt.sys'))
        $echtBenutzer = (Get-SystemTreiberBenutzerMuster).IsMatch($echt)
        $ev = [System.Collections.Generic.List[object]]::new()
        $ev.Add((New-TestSystem7045 -Dienst 'WaechterTestB13Benutzer' -Bild 'C:\Users\Public\WaechterTest\b13benutzer.sys'))
        $ev.Add((New-TestSystem7045 -Dienst 'WaechterTestB13Temp' -Bild '%TEMP%\WaechterTest\b13temp.sys' -Typ 'kernel mode driver'))
        $ev.Add((New-TestSystem7045 -Dienst 'WaechterTestB13System' -Bild 'System32\drivers\WaechterTestB13System.sys'))
        $ev.Add((New-TestSystem7045 -Dienst 'WaechterTestB13Iqvw' -Bild '\SystemRoot\System32\drivers\iqvw64e.sys'))
        $ev.Add((New-TestSystem7045 -Dienst 'WaechterTestB13Wechsel' -Bild ('\??\' + $frei + ':\WaechterTest\b13wechsel.sys')))
        $ev.Add((New-TestSystem7045 -Dienst 'WaechterTestB13Netz' -Bild '\??\UNC\server.example.invalid\freigabe\b13netz.sys'))
        $ev.Add((New-TestSystem7045 -Dienst 'WaechterTestB13Getarnt' -Bild ('System32\drivers\WaechterTest' + [string][char]0x200D + 'B13.sys')))
        $ev.Add((New-TestSystem7045 -Dienst 'WaechterTestB13Verschachtelt' -Bild 'System32\drivers\%WAECHTER_TEST_B13A%\b13v.sys'))
        $ev.Add((New-TestSystem7045 -Dienst 'WaechterTestB13Dienst' -Bild 'C:\Users\Public\WaechterTest\b13dienst.exe' -Typ 'Benutzermodusdienst'))
        $ev.Add((New-TestSystem7045 -Dienst 'WaechterTestB13Doppelt' -Bild 'C:\Users\Public\WaechterTest\b13doppelt.sys' -Tage 10))
        $ev.Add((New-TestSystem7045 -Dienst 'WaechterTestB13Doppelt2' -Bild '"C:\Users\Public\WaechterTest\b13doppelt.sys"' -Tage 2))
        $ev.Add((New-TestSystem7045 -Dienst 'WaechterTestB13Bekannt' -Bild 'C:\Users\Public\WaechterTest\b13bekannt.sys'))
        $ev.Add((New-TestSystem7045 -Dienst 'WaechterTestB13Geraet' -Bild '\Device\HarddiskVolume99\WaechterTest\b13geraet.sys'))
        $ev.Add((New-TestSystem7045 -Dienst 'WaechterTestB13Nbsp' -Bild ('System32\drivers\WaechterTestB13Nbsp.sys' + [string][char]0xA0)))
        $ev.Add((New-TestSystem7045 -Dienst 'WaechterTestB13Echt' -Bild ('\??\' + $echt)))
        $d = New-TestSystemTreiberDaten
        $d.Installationen = $ev.ToArray()
        $d.LaufwerkTyp = @{ $frei = 'Removable' }
        $d.Geladen = [string[]]@(('\??\' + $echt))
        $k = New-TestSystemKontext
        [void](Register-WaechterGemeldet -Kontext $k -Art Dienst -Schluessel 'WaechterTestB13Bekannt' -Schwere 'Hoch')
        $f = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTestB13Benutzer'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('kernel-treiber', 'treiber-installiert', 'treiber-benutzerordner') -Aktion 'Keine'
        Assert-WaechterGleich 'Ereignis:System:7045' $x.Ort 'Ort 7045'
        Assert-WaechterGleich 'C:\Users\Public\WaechterTest\b13benutzer.sys' $x.Wert 'Wert = ImagePath'
        $tag = (Get-Date).AddDays(-1).ToString('dd.MM.yyyy', [System.Globalization.CultureInfo]::InvariantCulture)
        foreach ($teil in @($tag, 'WaechterTestB13Benutzer', 'C:\Users\Public\WaechterTest\b13benutzer.sys', 'geloescht')) {
            Assert-WaechterWahr ($x.Beschreibung.IndexOf($teil, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) ('Text nennt "' + $teil + '": ' + $x.Beschreibung)
        }
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Dienst -Schluessel 'WaechterTestB13Benutzer' -Schwere 'Hoch') 'Dienst fuer andere Pruefungen (als Hoch) registriert'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTestB13Temp'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('treiber-benutzerordner')
        $ziel = ConvertTo-WaechterNormPfad ([string](Expand-WaechterUmgebung -Text '%TEMP%\WaechterTest\b13temp.sys').Text) -OhneUmgebung
        Assert-WaechterGleich $ziel ([string]$x.Daten.Ziel) 'Ziel = ImagePath mit ersetztem %TEMP%'
        Assert-TestSystemKeinFund -Funde $f -Name 'WaechterTestB13System' -Nachricht 'Treiber in System32'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'iqvw64e.sys'
        Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('verwundbarer-treiber', 'treiber-installiert') -Aktion 'Keine'
        foreach ($teil in @('CVE-2015-2291', 'WaechterTestB13Iqvw', 'kein Dienst mehr', 'geloescht')) {
            Assert-WaechterWahr ($x.Beschreibung.IndexOf($teil, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) ('Text nennt "' + $teil + '": ' + $x.Beschreibung)
        }
        Assert-WaechterFalsch ($x.Beschreibung -match 'Sperrliste') 'Sperrliste an: kein Satz dazu'
        Assert-TestSystemKeinFund -Funde $f -Name 'WaechterTestB13Iqvw' -Nachricht '7045 meldet den verwundbaren Treiber nicht noch einmal'
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTestB13Wechsel') -Schwere 'Hoch' -Indikatoren @('treiber-wechsellaufwerk')
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTestB13Netz'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('netzwerkpfad')
        Assert-WaechterFalsch ([bool]$x.Daten.ZielExistiert) 'Netzwerkpfad nie angefasst'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTestB13Getarnt'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('unsichtbare-zeichen-pfad')
        Assert-WaechterWahr ($x.Beschreibung -match 'U\+200D') 'Zeichencode im Text'
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTestB13Verschachtelt') -Schwere 'Mittel' -Indikatoren @('verschachtelte-variable')
        Assert-TestSystemKeinFund -Funde $f -Name 'WaechterTestB13Dienst' -Nachricht 'Benutzermodus-Dienst gehoert zu B9'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTestB13Doppelt'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('treiber-benutzerordner')
        Assert-WaechterWahr ($x.Beschreibung -match '2 Mal' -and $x.Beschreibung -match 'WaechterTestB13Doppelt2') ('ein Fund fuer beide Ereignisse: ' + $x.Beschreibung)
        Assert-TestSystemKeinFund -Funde $f -Name 'WaechterTestB13Doppelt2' -Nachricht 'zweites Ereignis zur selben Datei'
        Assert-TestSystemKeinFund -Funde $f -Name 'WaechterTestB13Bekannt' -Nachricht 'Dienst schon von der Persistenz-Pruefung gemeldet'
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTestB13Geraet') -Schwere 'Hoch' -Indikatoren @('nicht-geprueft')
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTestB13Nbsp'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('nicht-geprueft')
        Assert-WaechterWahr ($x.Beschreibung -match 'nicht pruefbar') ('Grund aus Common im Text: ' + $x.Beschreibung)
        $erwartet = 10
        if ($echtBenutzer) {
            $erwartet = 11
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTestB13Echt'
            Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('treiber-benutzerordner', 'treiber-geladen')
            Assert-WaechterWahr ($x.Beschreibung -match 'noch vorhanden' -and $x.Beschreibung -match 'gerade im Windows-Kern geladen') ('vorhanden und geladen: ' + $x.Beschreibung)
            Assert-TestSystemKeinFund -Funde $f -Name 'b13echt.sys' -Nachricht 'geladener Treiber schon ueber 7045 gemeldet'
        }
        Assert-WaechterGleich $erwartet $f.Count 'Anzahl Funde'
        $d = New-TestSystemTreiberDaten; $d.InstallationenFehler = 'Zugriff verweigert (Test)'
        $k = New-TestSystemKontext
        $r = Invoke-TestSystemMitLog { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
        Assert-WaechterGleich 0 $r.Funde.Count 'ohne Ereignisse keine Funde'
        Assert-WaechterWahr (Test-TestSystemWarnung $r.Warnungen @('B13', '7045', 'Zugriff verweigert (Test)')) ('Warnung: ' + ($r.Warnungen -join ' | '))
    } finally {
        foreach ($n in $variablen) { [Environment]::SetEnvironmentVariable($n, $null, $p) }
        Remove-WaechterTestOrdner -Pfad $ordner
    }
}

Register-WaechterTest -Gruppe 'System' -Name 'B13 Treiber: geladene Treiber (Datei fehlt Hoch, Benutzerordner Hoch mit Quarantaene, DriverStore Niedrig, Geraetepfad, nicht aufloesbar Hoch; Windows-Kern, dump_ und Defender still)' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB13G'
    try {
        $win = [Environment]::GetFolderPath([Environment+SpecialFolder]::Windows)
        $pd = Get-SystemBekannterOrdner -Art ProgramData
        $echt = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($ordner, 'b13geladen.sys'))
        $echtBenutzer = (Get-SystemTreiberBenutzerMuster).IsMatch($echt)
        $d = New-TestSystemTreiberDaten
        $d.Geraete['\Device\HarddiskVolume99'] = $win.Substring(0, 2)
        $d.Geladen = [string[]]@(
            '\SystemRoot\system32\ntoskrnl.exe',
            '\SystemRoot\System32\drivers\WaechterTestB13Fehlt.sys',
            '\SystemRoot\System32\Drivers\dump_WaechterTestB13.sys',
            '\SystemRoot\System32\DriverStore\FileRepository\waechtertestb13.inf_amd64_0123456789abcdef\WaechterTestB13Store.sys',
            ('\Device\HarddiskVolume99' + $win.Substring(2) + '\System32\drivers\WaechterTestB13Volume.sys'),
            '\Device\HarddiskVolume98\WaechterTest\WaechterTestB13Unbekannt.sys',
            ('\??\' + $pd + '\Microsoft\Windows Defender\Definition Updates\{00000000-0000-0000-0000-000000000000}\WaechterTestB13Ksl.sys'),
            ('\??\' + $echt),
            'System32\drivers\WaechterTestB13Fehlt.sys')
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
        Test-TestSystemAlleGueltig $f
        Assert-TestSystemKeinFund -Funde $f -Name 'ntoskrnl.exe' -Nachricht 'Windows-Kern (vorhanden)'
        Assert-TestSystemKeinFund -Funde $f -Name 'dump_WaechterTestB13.sys' -Nachricht 'Kopie des Speicherabbild-Treibers'
        Assert-TestSystemKeinFund -Funde $f -Name 'WaechterTestB13Ksl.sys' -Nachricht 'Defender-Treiber nach einem Definitions-Update'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTestB13Fehlt.sys'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('kernel-treiber', 'treiber-geladen', 'treiber-datei-fehlt') -Aktion 'Keine'
        Assert-WaechterGleich ($win + '\System32\drivers\WaechterTestB13Fehlt.sys') $x.Ort 'Ort = Laufwerkspfad'
        Assert-WaechterWahr ($x.Beschreibung -match 'Process Explorer') 'Hinweis auf harmlose Werkzeuge'
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTestB13Store.sys') -Schwere 'Niedrig' -Indikatoren @('treiber-datei-fehlt', 'driverstore')
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTestB13Volume.sys'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('treiber-datei-fehlt')
        Assert-WaechterGleich ($win + '\System32\drivers\WaechterTestB13Volume.sys') $x.Ort 'Geraetepfad ueber die Laufwerkszuordnung'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTestB13Unbekannt.sys'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('nicht-geprueft')
        Assert-WaechterGleich '\Device\HarddiskVolume98\WaechterTest\WaechterTestB13Unbekannt.sys' $x.Ort 'nicht aufloesbar: Ort = Kernel-Name'
        $erwartet = 4
        if ($echtBenutzer) {
            $erwartet = 5
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'b13geladen.sys'
            Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('treiber-benutzerordner') -Aktion 'Datei'
            Assert-WaechterWahr ([string]$x.Aktion.Pfad -ieq $echt) 'Quarantaene-Ziel = Treiberdatei'
            Assert-WaechterWahr (-not [string]::IsNullOrEmpty([string]$x.Daten.DateiHash)) 'DateiHash'
            Assert-WaechterWahr ($x.Beschreibung -match 'nicht signiert') ('Signatur im Text: ' + $x.Beschreibung)
        }
        Assert-WaechterGleich $erwartet $f.Count 'Anzahl Funde (doppelter Eintrag nur einmal)'
        $d = New-TestSystemTreiberDaten; $d.Geladen = $null; $d.GeladenFehler = 'Systemfunktion nicht verfuegbar (Test)'
        $k = New-TestSystemKontext
        $r = Invoke-TestSystemMitLog { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
        Assert-WaechterGleich 0 $r.Funde.Count 'ohne Treiberliste keine Funde'
        Assert-WaechterWahr (Test-TestSystemWarnung $r.Warnungen @('B13', 'geladene Treiber', 'Systemfunktion nicht verfuegbar (Test)')) ('Warnung: ' + ($r.Warnungen -join ' | '))
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B13 Treiber: CodeIntegrity (blockierte Treiber Info, iqvw64e und unsigniert geladen Mittel; Programm-DLLs still; Protokoll unlesbar Warnung)' -Skript {
    $win = [Environment]::GetFolderPath([Environment+SpecialFolder]::Windows)
    $vol = '\Device\HarddiskVolume99'
    $jetzt = Get-Date
    $block = $vol + $win.Substring(2) + '\System32\drivers\WaechterTestB13Block.sys'
    $ci = [System.Collections.Generic.List[object]]::new()
    $ci.Add((New-TestSystemEreignis -Id 3077 -Zeit $jetzt.AddDays(-3) -Eigenschaften @('22', $block, '0', 'System', '0', '0')))
    $ci.Add((New-TestSystemEreignis -Id 3077 -Zeit $jetzt.AddDays(-1) -Eigenschaften @('22', $block, '0', 'System', '0', '0')))
    $ci.Add((New-TestSystemEreignis -Id 3033 -Zeit $jetzt.AddDays(-1) -Eigenschaften @('22', ($vol + '\Program Files\WaechterTest\waechtertest.dll'), '0', ($vol + '\Program Files\WaechterTest\app.exe'), '0')))
    $ci.Add((New-TestSystemEreignis -Id 3004 -Zeit $jetzt.AddDays(-2) -Eigenschaften @('22', ($vol + '\Users\Public\WaechterTest\waechtertest.dll'), '0', '0', '0', ($vol + '\Users\Public\WaechterTest\app.exe'))))
    $d = New-TestSystemTreiberDaten
    $d.Geraete[$vol] = $win.Substring(0, 2)
    $d.Ci = $ci.ToArray()
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
    Test-TestSystemAlleGueltig $f
    Assert-WaechterGleich 1 $f.Count 'ein Sammelfund (DLLs von Programmen zaehlen nicht)'
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Indikator 'treiber-blockiert'
    Assert-TestSystemFund -Fund $x -Schwere 'Info' -Indikatoren @('kernel-treiber', 'codeintegrity') -Aktion 'Keine'
    Assert-WaechterGleich 'Ereignis:Microsoft-Windows-CodeIntegrity/Operational' $x.Ort 'Ort CodeIntegrity'
    $pfad = $win + '\System32\drivers\WaechterTestB13Block.sys'
    Assert-WaechterWahr ($x.Beschreibung.IndexOf($pfad, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 -and $x.Beschreibung -match '2 Mal') ('Laufwerkspfad und Anzahl im Text: ' + $x.Beschreibung)
    $ci2 = @(
        (New-TestSystemEreignis -Id 3023 -Zeit $jetzt.AddDays(-5) -Eigenschaften @('22', ($vol + '\Users\Public\WaechterTest\iqvw64e.sys'), '0', '0', '0', 'System')),
        (New-TestSystemEreignis -Id 3001 -Zeit $jetzt.AddDays(-6) -Eigenschaften @('22', '\SystemRoot\System32\drivers\WaechterTestB13Unsigniert.sys', '0', '0', '0', 'System')))
    $d = New-TestSystemTreiberDaten; $d.Geraete[$vol] = $win.Substring(0, 2); $d.Ci = $ci2
    $k = New-TestSystemKontext
    $f = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
    Test-TestSystemAlleGueltig $f
    Assert-WaechterGleich 2 $f.Count 'blockiert + unsigniert geladen'
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Indikator 'treiber-blockiert') -Schwere 'Mittel' -Indikatoren @('verwundbarer-treiber')
    $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Indikator 'unsignierter-treiber-geladen'
    Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('codeintegrity')
    Assert-WaechterWahr ($x.Beschreibung -match 'WaechterTestB13Unsigniert\.sys') 'Dateiname im Text'
    $d = New-TestSystemTreiberDaten; $d.CiFehler = 'Zugriff verweigert (Test)'
    $k = New-TestSystemKontext
    $r = Invoke-TestSystemMitLog { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
    Assert-WaechterGleich 0 $r.Funde.Count 'ohne Protokoll keine Funde'
    Assert-WaechterWahr (Test-TestSystemWarnung $r.Warnungen @('CodeIntegrity', 'Zugriff verweigert (Test)')) ('Warnung: ' + ($r.Warnungen -join ' | '))
}

Register-WaechterTest -Gruppe 'System' -Name 'B13 Treiber: kaputtes Ereignis wird gemeldet statt still verworfen, die uebrigen werden bewertet' -Skript {
    $d = New-TestSystemTreiberDaten
    $kaputt1 = [pscustomobject]@{ Protokoll = 'Test'; Id = 'kein-zahlwert'; Zeit = (Get-Date); Stufe = 4; Eigenschaften = [string[]]@('x', 'y', 'Kernelmodustreiber') }
    $kaputt2 = [pscustomobject]@{ Protokoll = 'Test'; Id = 'auch-kaputt'; Zeit = (Get-Date); Stufe = 4; Eigenschaften = [string[]]@('x', 'y', 'Kernelmodustreiber') }
    $d.Installationen = @($kaputt1, (New-TestSystem7045 -Dienst 'WaechterTestB13Heil' -Bild 'C:\Users\Public\WaechterTest\b13heil.sys'), $kaputt2)
    $k = New-TestSystemKontext
    $r = Invoke-TestSystemMitLog { Find-SystemTreiberBewertung -Kontext $k -Daten $d; Write-SystemElementFehlerSumme -Kontext $k }
    Test-TestSystemAlleGueltig $r.Funde
    Assert-WaechterGleich 1 $r.Funde.Count 'das heile Ereignis wird trotzdem bewertet'
    Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $r.Funde -Kategorie 'Treiber' -Name 'WaechterTestB13Heil') -Schwere 'Hoch'
    Assert-WaechterWahr (Test-TestSystemWarnung $r.Warnungen @('B13 Treiber (Ereignis 7045)', 'uebersprungen', 'kein-zahlwert')) ('erster Fehler sofort mit Meldung: ' + ($r.Warnungen -join ' | '))
    Assert-WaechterWahr (Test-TestSystemWarnung $r.Warnungen @('B13 Treiber (Ereignis 7045)', 'insgesamt 2')) ('Summe am Ende: ' + ($r.Warnungen -join ' | '))
}

Register-WaechterTest -Gruppe 'System' -Name 'B11/B13 Systemfunktionen ueber die Fassaden (lib\Schutz.ps1): Treiberliste, Laufwerksziele, Registry-Schreibzeit; Fassade liefert $null -> kein zweiter Elementfehler, die Angabe fehlt' -Skript {
    $aus = @{}
    $sysLw = ([Environment]::GetFolderPath([Environment+SpecialFolder]::Windows)).Substring(0, 2).ToUpperInvariant()
    $k = New-TestSystemKontext
    $r = Invoke-TestSystemMitLog {
        function Get-WaechterDosGeraetZiel { param([string]$Laufwerk) return ('\Device\WaechterTestVolume' + $Laufwerk.Substring(0, 1).ToUpperInvariant()) }
        function Get-WaechterGeladeneTreiber { return [pscustomobject]@{ Treiber = [string[]]@('\SystemRoot\system32\ntoskrnl.exe', '\SystemRoot\System32\drivers\WaechterTest.sys'); Anzahl = 3; OhneName = 1; Fehler = $null } }
        $aus.A = Get-SystemGeladeneTreiber -Kontext $k
    }
    Assert-WaechterGleich 2 @($aus.A.Treiber).Count 'lesbare Treiber'
    Assert-WaechterWahr ($null -eq $aus.A.Fehler -and $aus.A.NativAus -eq $false) 'kein Fehler, Systemfunktionen da'
    Assert-WaechterGleich $sysLw ([string]$aus.A.Geraete['\Device\WaechterTestVolume' + $sysLw.Substring(0, 1)]) 'Geraet -> Laufwerk'
    Assert-WaechterWahr (Test-TestSystemWarnung $r.Warnungen @('B13 Treiber (geladene Treiber)', '1 geladene(r) Treiber ohne lesbaren Namen')) ('Elementfehler: ' + ($r.Warnungen -join ' | '))
    $k = New-TestSystemKontext
    $r = Invoke-TestSystemMitLog {
        function Get-WaechterDosGeraetZiel { param([string]$Laufwerk) return $null }
        function Get-WaechterGeladeneTreiber { return [pscustomobject]@{ Treiber = [string[]]@(); Anzahl = 5; OhneName = 5; Fehler = 'ohne lesbare Namen (Test)' } }
        $aus.B = Get-SystemGeladeneTreiber -Kontext $k
    }
    Assert-WaechterWahr ($null -eq $aus.B.Treiber -and [string]$aus.B.Fehler -eq 'ohne lesbare Namen (Test)' -and $aus.B.NativAus -eq $false) 'leere Liste: Fehler gesetzt'
    Assert-WaechterGleich 0 $aus.B.Geraete.Count 'kein Laufwerksziel'
    $k = New-TestSystemKontext
    $r = Invoke-TestSystemMitLog {
        function Get-WaechterDosGeraetZiel { param([string]$Laufwerk) return $null }
        function Get-WaechterGeladeneTreiber { return $null }
        $aus.C = Get-SystemGeladeneTreiber -Kontext $k
    }
    Assert-WaechterWahr ($null -eq $aus.C.Treiber -and $null -eq $aus.C.Fehler -and $aus.C.NativAus -eq $true) 'Fassade $null: NativAus'
    Assert-WaechterGleich 0 $r.Warnungen.Count ('kein zweiter Elementfehler: ' + ($r.Warnungen -join ' | '))
    $d = New-TestSystemTreiberDaten; $d.Geladen = $null; $d.GeladenNativAus = $true
    $k = New-TestSystemKontext
    $r = Invoke-TestSystemMitLog { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
    Assert-WaechterGleich 0 $r.Funde.Count 'ohne Treiberliste keine Funde'
    Assert-WaechterWahr (-not (Test-TestSystemWarnung $r.Warnungen @('geladene Treiber'))) ('keine zweite Warnung in B13: ' + ($r.Warnungen -join ' | '))
    $daumen = 'AC' * 20
    $pfad = New-WaechterTestRegistrySchluessel -Name ('B11Fassade\' + $daumen)
    $unter = $pfad.Substring(6, $pfad.Length - 6 - $daumen.Length - 1)
    $speicher = @(@{ Name = 'Test-Speicher'; Hive = [Microsoft.Win32.RegistryHive]::CurrentUser; Pfad = $unter; Windows = $false })
    $k = New-TestSystemKontext
    $r = Invoke-TestSystemMitLog {
        function Get-WaechterRegSchreibzeit { param([Microsoft.Win32.RegistryKey]$Schluessel) return $null }
        $aus.D = Get-SystemZertEinbau -Kontext $k -Fingerabdruecke @($daumen) -Speicher $speicher
    }
    Assert-WaechterWahr ($aus.D.ContainsKey($daumen) -and $null -eq $aus.D[$daumen].Zeit -and [string]$aus.D[$daumen].Speicher -eq 'Test-Speicher') 'Speicher bekannt, Zeit fehlt'
    Assert-WaechterGleich 0 $r.Warnungen.Count ('kein zweiter Elementfehler: ' + ($r.Warnungen -join ' | '))
    $k = New-TestSystemKontext
    $r = Invoke-TestSystemMitLog {
        function Get-WaechterRegSchreibzeit { param([Microsoft.Win32.RegistryKey]$Schluessel) throw 'Schreibzeit des Registry-Schluessels nicht lesbar (Windows-Fehler 5, Test)' }
        $aus.E = Get-SystemZertEinbau -Kontext $k -Fingerabdruecke @($daumen) -Speicher $speicher
    }
    Assert-WaechterWahr ($aus.E.ContainsKey($daumen) -and $null -eq $aus.E[$daumen].Zeit) 'Windows-Fehler: Zeit fehlt'
    Assert-WaechterWahr (Test-TestSystemWarnung $r.Warnungen @('B11 Zertifikate (Einbauzeit)', 'Windows-Fehler 5, Test')) ('Elementfehler beim Aufrufer: ' + ($r.Warnungen -join ' | '))
}

Register-WaechterTest -Gruppe 'System' -Name 'B4/B13 Versionsinfo: eigener Leser (PE32 und PE32+, alle Sprachtabellen, ohne Pfad und Anfuehrungszeichen; kaputte Dateien) und Abgleich mit der Liste (umbenannt nur bei fremdem Dateinamen)' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB13Ver'
    try {
        $info = New-TestSystemVersionsInfo -Tabellen @(
            @{ CompanyName = 'WaechterTest'; OriginalFilename = ' "C:\Pfad\WaechterOriginal.sys" '; InternalName = 'WaechterIntern' },
            @{ OriginalFilename = 'waechteroriginal.SYS'; FileDescription = 'WaechterTest' })
        foreach ($pe32 in @($false, $true)) {
            $p = New-TestSystemPeVersion -Pfad ([System.IO.Path]::Combine($ordner, ('WaechterVer' + [int]$pe32 + '.sys'))) -Version $info -Pe32:$pe32
            $r = Get-SystemPeVersionNamen -Pfad $p
            Assert-WaechterWahr ([bool]$r.Ok) ('lesbar (PE32 ' + $pe32 + '): ' + $r.Grund)
            Assert-WaechterGleich 2 @($r.Namen).Count ('zwei Namen, doppelte nur einmal: ' + (@($r.Namen) -join ', '))
            Assert-WaechterWahr (Get-SystemEnthalten -Liste $r.Namen -Wert 'WaechterOriginal.sys') ('OriginalFilename ohne Pfad und Anfuehrungszeichen: ' + (@($r.Namen) -join ', '))
            Assert-WaechterWahr (Get-SystemEnthalten -Liste $r.Namen -Wert 'WaechterIntern') 'InternalName'
        }
        $kaputt = [byte[]]$info.Clone(); $kaputt[0] = 0xFF; $kaputt[1] = 0xFF
        $r = Get-SystemPeVersionNamen -Pfad (New-TestSystemPeVersion -Pfad ([System.IO.Path]::Combine($ordner, 'WaechterKaputt.sys')) -Version $kaputt)
        Assert-WaechterWahr ([bool]$r.Ok -and @($r.Namen).Count -eq 0) ('kaputter Versionsblock: keine Namen (' + (@($r.Namen) -join ', ') + ')')
        $faelle = @(
            @((Set-TestSystemText -Pfad ([System.IO.Path]::Combine($ordner, 'WaechterText.sys')) -Text 'Write-Output test'), 'kein Programmkopf'),
            @((New-TestSystemPe -Pfad ([System.IO.Path]::Combine($ordner, 'WaechterStub.sys'))), 'beschaedigt'),
            @(([System.IO.Path]::Combine($ordner, 'WaechterFehlt.sys')), 'nicht vorhanden'))
        foreach ($fall in $faelle) {
            $r = Get-SystemPeVersionNamen -Pfad $fall[0]
            Assert-WaechterFalsch ([bool]$r.Ok) ('nicht lesbar: ' + $fall[0])
            Assert-WaechterWahr ([string]$r.Grund -match $fall[1]) ('Grund "' + $fall[1] + '": ' + $r.Grund)
        }
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
    $faelle = @(
        @('RTCore64.sys', @(), 'RTCore64.sys', $false),
        @('rtcore64.SYS', @(), 'RTCore64.sys', $false),
        @('WaechterX.sys', @('WaechterY', 'iqvw64e.sys'), 'iqvw64e.sys', $true),
        @('WaechterX.sys', @('IQVW64E'), 'iqvw64e.sys', $true),
        @('iqvw64e.sys', @('iQVW64.SYS'), 'iqvw64e.sys', $false),
        @('', @('gdrv.sys'), 'gdrv.sys', $true),
        @('WaechterX.sys', @('WaechterY.sys'), $null, $false),
        @('RTCore64.sys.bak', @(), $null, $false))
    foreach ($fall in $faelle) {
        $t = Get-SystemTreiberListeTreffer -Name $fall[0] -VersionNamen ([string[]]$fall[1])
        $text = [string]$fall[0] + ' / ' + (@($fall[1]) -join ',')
        if ($null -eq $fall[2]) { Assert-WaechterWahr ($null -eq $t) ('kein Treffer: ' + $text); continue }
        Assert-WaechterWahr ($null -ne $t) ('Treffer: ' + $text)
        Assert-WaechterGleichExakt $fall[2] ([string]$t.Eintrag.Name) ('Eintrag: ' + $text)
        Assert-WaechterGleich $fall[3] ([bool]$t.Umbenannt) ('umbenannt: ' + $text)
    }
    Assert-WaechterWahr (Get-SystemTreiberSperrlisteAus -Daten @{ Sperrliste = 0 }) 'Wert 0'
    foreach ($d in @(@{ Sperrliste = 1 }, @{ Sperrliste = $null }, @{ Sperrliste = 0; Hvci = 1 }, @{ Sperrliste = 0; SModus = 1 }, @{ Sperrliste = 0; SmartApp = 1 })) {
        Assert-WaechterFalsch (Get-SystemTreiberSperrlisteAus -Daten $d) ('nicht aus: ' + ((@($d.Keys) | ForEach-Object { [string]$_ + '=' + [string]$d[$_] }) -join ', '))
    }
}

Register-WaechterTest -Gruppe 'System' -Name 'B13 Treiber: verwundbare Treiber im Herstellerordner Mittel, ohne Dienst, ohne Datei oder im Benutzerordner Hoch, umbenannt Kritisch' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB13L'
    try {
        $herst = [System.IO.Path]::Combine($ordner, 'hersteller')
        $benutzer = [System.IO.Path]::Combine($ordner, 'benutzer')
        $rt = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($herst, 'RTCore64.sys'))
        $gd = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($herst, 'gdrv.sys'))
        $ring = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($benutzer, 'WinRing0x64.sys'))
        $tarn = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($herst, 'WaechterB13Tarn.sys'))
        $tarn2 = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($herst, 'WaechterB13Tarn2.sys'))
        $ntio = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($herst, 'NTIOLib_X64.sys'))
        $b4 = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($benutzer, 'iqvw64.sys'))
        $normal = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($herst, 'WaechterB13Normal.sys'))
        $capcom = [System.IO.Path]::Combine($herst, 'Capcom.sys')
        $rest = [System.IO.Path]::Combine($herst, 'mhyprot2.sys')
        $anders = [System.IO.Path]::Combine($ordner, 'anders\gdrv.sys')
        $rx = New-WaechterRegex -Muster ('^' + [regex]::Escape($benutzer) + '\\')
        $d = New-TestSystemTreiberDaten
        $d.Sperrliste = 0
        $d.BenutzerMuster = $rx
        $d.Versionen = @{ (ConvertTo-WaechterNormPfad $tarn -OhneUmgebung) = @('iqvw64e.sys'); (ConvertTo-WaechterNormPfad $tarn2 -OhneUmgebung) = @('DBUtil_2_3.Sys') }
        $d.Dienste = @(
            (New-TestSystemDienst -Name 'WaechterTestB13Rt' -Bild ('\??\' + $rt)),
            (New-TestSystemDienst -Name 'WaechterTestB13Gdrv' -Bild ('\??\' + $anders)),
            (New-TestSystemDienst -Name 'WaechterTestB13Ring' -Bild ('\??\' + $ring)),
            (New-TestSystemDienst -Name 'WaechterTestB13Tarn' -Bild ('\??\' + $tarn)),
            (New-TestSystemDienst -Name 'WaechterTestB13PersTarn' -Bild ('\??\' + $tarn2)),
            (New-TestSystemDienst -Name 'WaechterTestB13Pers' -Bild ('\??\' + $ntio)),
            (New-TestSystemDienst -Name 'WaechterTestB13B4' -Bild ('\??\' + $b4)),
            (New-TestSystemDienst -Name 'WaechterTestB13Normal' -Bild ('\??\' + $normal)),
            (New-TestSystemDienst -Name 'WaechterTestB13Rest' -Bild ('\??\' + $rest)))
        $d.Geladen = [string[]]@(('\??\' + $gd), ('\??\' + $capcom))
        $k = New-TestSystemKontext
        [void](Register-WaechterGemeldet -Kontext $k -Art Dienst -Schluessel 'WaechterTestB13Pers' -Schwere 'Hoch')
        [void](Register-WaechterGemeldet -Kontext $k -Art Dienst -Schluessel 'WaechterTestB13PersTarn' -Schwere 'Hoch')
        $k.Cache['System.TreiberListeGemeldet'] = Get-SystemMenge @((ConvertTo-WaechterNormPfad $b4 -OhneUmgebung))
        $f = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
        Test-TestSystemAlleGueltig $f
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Indikator 'treiber-sperrliste-aus') -Schwere 'Mittel'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'RTCore64.sys'
        Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('kernel-treiber', 'verwundbarer-treiber') -Aktion 'Keine'
        Assert-WaechterGleich (ConvertTo-WaechterNormPfad $rt -OhneUmgebung) ([string]$x.Ort) 'Ort = Treiberdatei'
        foreach ($teil in @('MSI Afterburner', 'CVE-2019-16098', 'WaechterTestB13Rt', 'ueblichen Ort', 'nicht signiert')) {
            Assert-WaechterWahr ($x.Beschreibung.IndexOf($teil, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) ('Text nennt "' + $teil + '": ' + $x.Beschreibung)
        }
        Assert-WaechterWahr ($x.Empfehlung -match 'Aktualisiere') ('Anleitung Programm aktualisieren: ' + $x.Empfehlung)
        Assert-WaechterWahr ([string]$x.Daten.Hinweis -match 'RTCore64\.sys') 'Listeneintrag in den Daten'
        Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $k -Art Dienst -Schluessel 'WaechterTestB13Rt' -Schwere 'Mittel') 'Dienst fuer andere Pruefungen (als Mittel) registriert'
        $treffer = @($f | Where-Object { [string]::Equals([string]$_.Name, 'gdrv.sys', [System.StringComparison]::Ordinal) })
        Assert-WaechterGleich 1 $treffer.Count 'gdrv.sys nur einmal (der Dienst-Rest ohne Datei bleibt still)'
        $x = $treffer[0]
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('treiber-geladen', 'treiber-ohne-dienst') -Aktion 'Datei'
        Assert-WaechterGleich (ConvertTo-WaechterNormPfad $gd -OhneUmgebung) ([string]$x.Ort) 'geladene Datei'
        Assert-WaechterWahr ($x.Beschreibung -match 'WaechterTestB13Gdrv' -and $x.Beschreibung -match 'andere Datei') ('Dienst zeigt woanders hin: ' + $x.Beschreibung)
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WinRing0x64.sys') -Schwere 'Hoch' -Indikatoren @('treiber-benutzerordner') -Aktion 'Datei'
        $treffer = @($f | Where-Object { [string]::Equals([string]$_.Name, 'Capcom.sys', [System.StringComparison]::Ordinal) })
        Assert-WaechterGleich 1 $treffer.Count 'Capcom.sys nur einmal'
        Assert-TestSystemFund -Fund $treffer[0] -Schwere 'Hoch' -Indikatoren @('verwundbarer-treiber', 'treiber-datei-fehlt', 'treiber-ohne-dienst') -Aktion 'Keine'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterB13Tarn.sys'
        Assert-TestSystemFund -Fund $x -Schwere 'Kritisch' -Indikatoren @('verwundbarer-treiber-umbenannt') -Aktion 'Datei'
        Assert-WaechterWahr ($x.Beschreibung -match 'iqvw64e\.sys' -and $x.Beschreibung -match 'falschem Namen') ('Versionsname im Text: ' + $x.Beschreibung)
        Assert-WaechterGleichExakt 'iqvw64e.sys' ([string]$x.Daten.Versionsname) 'Versionsname in den Daten'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterB13Tarn2.sys'
        Assert-TestSystemFund -Fund $x -Schwere 'Kritisch' -Indikatoren @('verwundbarer-treiber-umbenannt')
        Assert-WaechterWahr ($x.Beschreibung -match 'zusaetzlich als eigener Fund') ('Hinweis auf den Persistenz-Fund: ' + $x.Beschreibung)
        foreach ($y in $f) {
            if (-not (@($y.Indikatoren) -contains 'verwundbarer-treiber')) { continue }
            Assert-WaechterWahr ($y.Beschreibung -match 'Sperrliste fuer anfaellige Treiber ist auf diesem PC ausgeschaltet') ('Sperrliste im Text: ' + $y.Name)
            Assert-WaechterWahr ($y.Empfehlung -match 'Sperrliste') ('Sperrliste in der Empfehlung: ' + $y.Name)
        }
        foreach ($n in @('mhyprot2.sys', 'NTIOLib_X64.sys', 'iqvw64.sys', 'WaechterB13Normal.sys')) { Assert-TestSystemKeinFund -Funde $f -Name $n -Nachricht ('still: ' + $n) }
        Assert-WaechterGleich 7 $f.Count ('Anzahl Funde: ' + (($f | ForEach-Object { [string]$_.Name }) -join ', '))
        $d = New-TestSystemTreiberDaten
        $d.BenutzerMuster = $rx
        $d.Dienste = $null; $d.DiensteFehler = 'Zugriff verweigert (Test)'
        $d.Geladen = [string[]]@(('\??\' + $rt))
        $k = New-TestSystemKontext
        $r = Invoke-TestSystemMitLog { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
        Test-TestSystemAlleGueltig $r.Funde
        Assert-WaechterGleich 1 $r.Funde.Count 'ein Fund'
        $x = Get-TestSystemFund -Funde $r.Funde -Kategorie 'Treiber' -Name 'RTCore64.sys'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('treiber-geladen')
        Assert-WaechterWahr ($x.Beschreibung -match 'nicht pruefen') ('Dienste nicht pruefbar im Text: ' + $x.Beschreibung)
        Assert-WaechterFalsch ($x.Beschreibung -match 'Sperrliste' -or $x.Empfehlung -match 'Sperrliste') 'Sperrliste an: kein Satz'
        Assert-WaechterWahr (Test-TestSystemWarnung $r.Warnungen @('Treiber-Dienste', 'Zugriff verweigert (Test)')) ('Warnung: ' + ($r.Warnungen -join ' | '))
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'B4 Getarnte Dateien: verwundbare Treiber umbenannt Kritisch, im Benutzerordner Hoch, Herstellerordner still; B13 meldet sie nicht noch einmal' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysB4V'
    try {
        $app = [System.IO.Path]::Combine($ordner, 'appdata')
        $temp = [System.IO.Path]::Combine($ordner, 'temp')
        $herst = [System.IO.Path]::Combine($app, 'hersteller')
        $rt = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($temp, 'lader1\RTCore64.sys'))
        [void](New-TestSystemPe -Pfad ([System.IO.Path]::Combine($temp, 'lader1\werkzeug.exe')))
        $tarn = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($herst, 'WaechterB4Tarn.sys'))
        $capcom = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($herst, 'Capcom.sys'))
        $wurzel = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($app, 'mhyprot2.sys'))
        $schon = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($temp, 'gemeldet\WinRing0x64.sys'))
        $orte = @(
            [pscustomobject]@{ Wurzel = $app; Tiefe = 3; Auslassen = [string[]]@(); Paare = [string[]]@(); NurNeu = $false; Art = 'AppData' },
            [pscustomobject]@{ Wurzel = $temp; Tiefe = 2; Auslassen = [string[]]@(); Paare = [string[]]@(); NurNeu = $false; Art = 'Temp' })
        $rx = New-WaechterRegex -Muster ('^' + [regex]::Escape($temp) + '\\')
        $k = New-TestSystemKontext
        [void](Register-WaechterGemeldet -Kontext $k -Art Datei -Schluessel $schon -Schwere 'Hoch')
        $f = Get-TestSystemFunde { Find-SystemGetarnteDateien -Kontext $k -Orte $orte -Wurzelordner @($app, $temp) -Versionen @{ $tarn = @('gdrv.sys') } -SperrlisteAus $true -BenutzerMuster $rx }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterB4Tarn.sys'
        Assert-TestSystemFund -Fund $x -Schwere 'Kritisch' -Indikatoren @('verwundbarer-treiber', 'verwundbarer-treiber-umbenannt', 'getarnte-datei') -Aktion 'Datei'
        foreach ($teil in @('gdrv.sys', 'CVE-2018-19320', 'nicht signiert')) {
            Assert-WaechterWahr ($x.Beschreibung.IndexOf($teil, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) ('Text nennt "' + $teil + '": ' + $x.Beschreibung)
        }
        Assert-WaechterGleichExakt 'gdrv.sys' ([string]$x.Daten.Versionsname) 'Versionsname in den Daten'
        Assert-WaechterFalsch ($x.Empfehlung -match 'Kennst du') 'Kritisch: Quarantaene ohne Bedingung'
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'RTCore64.sys'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('verwundbarer-treiber', 'treiber-benutzerordner', 'treiber-lader-muster') -Aktion 'Datei'
        Assert-WaechterWahr ($x.Beschreibung -match 'unsigniertes Programm') ('Lader-Muster im Text: ' + $x.Beschreibung)
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Verdaechtige Datei' -Name 'werkzeug.exe'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('neues-programm-temp', 'treiber-lader-muster')
        Assert-WaechterWahr ($x.Beschreibung -match 'verwundbarer Treiber') ('Lader-Muster im Text: ' + $x.Beschreibung)
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Verdaechtige Datei' -Name 'mhyprot2.sys'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('programm-in-wurzelordner', 'verwundbarer-treiber')
        Assert-WaechterWahr ($x.Beschreibung -match 'CVE-2020-36603') ('Satz der Liste bei anderer Regel: ' + $x.Beschreibung)
        foreach ($y in $f) {
            if (-not (@($y.Indikatoren) -contains 'verwundbarer-treiber')) { continue }
            Assert-WaechterWahr ($y.Beschreibung -match 'Sperrliste fuer anfaellige Treiber ist auf diesem PC ausgeschaltet') ('Sperrliste im Text: ' + $y.Name)
            Assert-WaechterWahr ($y.Empfehlung -match 'Sperrliste') ('Sperrliste in der Empfehlung: ' + $y.Name)
        }
        Assert-TestSystemKeinFund -Funde $f -Name 'Capcom.sys' -Nachricht 'Herstellerordner: bewertet B13'
        Assert-TestSystemKeinFund -Funde $f -Name 'WinRing0x64.sys' -Nachricht 'schon von der Persistenz gemeldet'
        Assert-WaechterGleich 4 $f.Count ('Anzahl Funde: ' + (($f | ForEach-Object { [string]$_.Name }) -join ', '))
        $vermerkt = $k.Cache['System.TreiberListeGemeldet']
        foreach ($p in @($tarn, $rt, $wurzel)) { Assert-WaechterWahr ($vermerkt.Contains($p)) ('fuer B13 vermerkt: ' + $p) }
        $d = New-TestSystemTreiberDaten
        $d.BenutzerMuster = $rx
        $d.Versionen = @{ (ConvertTo-WaechterNormPfad $tarn -OhneUmgebung) = @('gdrv.sys') }
        $d.Dienste = @(
            (New-TestSystemDienst -Name 'WaechterTestB4Rt' -Bild ('\??\' + $rt)),
            (New-TestSystemDienst -Name 'WaechterTestB4Tarn' -Bild ('\??\' + $tarn)),
            (New-TestSystemDienst -Name 'WaechterTestB4Capcom' -Bild ('\??\' + $capcom)))
        $f = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
        Test-TestSystemAlleGueltig $f
        Assert-WaechterGleich 1 $f.Count ('nur Capcom.sys: ' + (($f | ForEach-Object { [string]$_.Name }) -join ', '))
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'Capcom.sys') -Schwere 'Mittel' -Indikatoren @('verwundbarer-treiber')
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

function Assert-TestSystemH8 {
    param([Parameter(Mandatory = $true)][string]$Fall, [Parameter(Mandatory = $true)][string]$Art, [Parameter(Mandatory = $true)][string]$Schluessel,
        [Parameter(Mandatory = $true)][string]$Schwere, [Parameter(Mandatory = $true)][scriptblock]$Lauf, [string]$DanachArt = '')
    $__tsLauf = $Lauf
    $__tsDanach = $Art; if ($DanachArt) { $__tsDanach = $DanachArt }
    $__tsK = New-TestSystemKontext
    $__tsF = Get-TestSystemFunde { & $__tsLauf $__tsK }
    Test-TestSystemAlleGueltig $__tsF
    Assert-WaechterGleich 1 $__tsF.Count ($Fall + ': ein Fund ohne fruehere Meldung')
    Assert-WaechterGleich $Schwere ([string]$__tsF[0].Schwere) ($Fall + ': Schwere ohne fruehere Meldung')
    $__tsRang = Get-WaechterSchwereRang $Schwere
    foreach ($__tsFrueher in @('Info', 'Niedrig', 'Mittel', 'Hoch', 'Kritisch')) {
        $__tsK = New-TestSystemKontext
        [void](Register-WaechterGemeldet -Kontext $__tsK -Art $Art -Schluessel $Schluessel -Schwere $__tsFrueher)
        $__tsF = Get-TestSystemFunde { & $__tsLauf $__tsK }
        Test-TestSystemAlleGueltig $__tsF
        $__tsText = $Fall + ', frueher ' + $Art + ' als ' + $__tsFrueher
        if ((Get-WaechterSchwereRang $__tsFrueher) -lt $__tsRang) {
            Assert-WaechterGleich 1 $__tsF.Count ($__tsText + ': ein leichterer frueherer Fund verdeckt den Fund nicht')
            Assert-WaechterGleich $Schwere ([string]$__tsF[0].Schwere) ($__tsText + ': Schwere')
            if (-not [string]::Equals($__tsDanach, 'Keine', [System.StringComparison]::Ordinal)) {
                Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $__tsK -Art $__tsDanach -Schluessel $Schluessel -Schwere $Schwere) ($__tsText + ': danach als ' + $Schwere + ' registriert')
            }
        } else {
            Assert-WaechterGleich 0 $__tsF.Count ($__tsText + ': ein mindestens so schwerer frueherer Fund verdeckt den Fund')
        }
    }
}

Register-WaechterTest -Gruppe 'System' -Name 'Doppelmeldungen nach Schwere: ein frueherer Info- oder Niedrig-Fund verdeckt keinen spaeteren Hoch-Fund, ein frueherer Hoch-Fund schon' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysH8'
    try {
        $h8Mehr = [System.IO.Path]::Combine($ordner, 'mehrdeutig') + '\h8.exe.'
        $h8Erg = [pscustomobject]@{ Mehrdeutig = @([pscustomobject]@{ Pfad = $h8Mehr; Name = 'h8.exe.'; IstOrdner = $false; Grund = 'Punkt am Ende'; ExaktPfad = ('\\?\' + $h8Mehr); IstLink = $false }) }
        Assert-TestSystemH8 -Fall 'mehrdeutiger Name' -Art Datei -Schluessel $h8Mehr -Schwere 'Hoch' -Lauf { param($kk) Find-SystemMehrdeutigeEintraege -Kontext $kk -Ergebnis $h8Erg -Pruefung 'Doppelmeldung-Test' }
        $h8Weg = 'C:\Users\Public\WaechterTest\waechterh8weg.exe'
        $h8Pr = @((New-TestSystemProzess -ProzessId 900000081 -Name 'waechterh8weg.exe' -Pfad $h8Weg -Befehl ('"' + $h8Weg + '"')))
        foreach ($h8Art in @('Datei', 'Prozess')) {
            Assert-TestSystemH8 -Fall 'B3 Prozess' -Art $h8Art -Schluessel $h8Weg -Schwere 'Hoch' -DanachArt 'Prozess' -Lauf { param($kk) Find-SystemProzessBewertung -Kontext $kk -Prozesse $h8Pr }
        }
        $h8Ev = @{ Defender = @(); PowerShell = @(); Security = @(); System = @((New-TestSystem7045 -Dienst 'WaechterTestH8Svc' -Bild 'C:\Users\Public\WaechterTest\h8svc.exe' -Typ 'Benutzermodusdienst')) }
        Assert-TestSystemH8 -Fall 'B9 Dienst 7045' -Art Dienst -Schluessel 'WaechterTestH8Svc' -Schwere 'Mittel' -DanachArt 'Keine' -Lauf { param($kk) Find-SystemEreignisBewertung -Kontext $kk -Ereignisse $h8Ev }
        $h8T1 = New-TestSystemTreiberDaten
        $h8T1.Installationen = @((New-TestSystem7045 -Dienst 'WaechterTestH8Treiber' -Bild 'C:\Users\Public\WaechterTest\h8treiber.sys'))
        Assert-TestSystemH8 -Fall 'B13 Treiber 7045' -Art Dienst -Schluessel 'WaechterTestH8Treiber' -Schwere 'Hoch' -Lauf { param($kk) Find-SystemTreiberBewertung -Kontext $kk -Daten $h8T1 }
        $h8Geladen = [System.IO.Path]::Combine($ordner, 'treiber\h8geladen.sys')
        $h8T2 = New-TestSystemTreiberDaten
        $h8T2.Geladen = [string[]]@(('\??\' + $h8Geladen))
        Assert-TestSystemH8 -Fall 'B13 geladener Treiber' -Art Datei -Schluessel $h8Geladen -Schwere 'Hoch' -Lauf { param($kk) Find-SystemTreiberBewertung -Kontext $kk -Daten $h8T2 }
        $h8Vw = [System.IO.Path]::Combine($ordner, 'treiber\Capcom.sys')
        $h8T3 = New-TestSystemTreiberDaten
        $h8T3.Geladen = [string[]]@(('\??\' + $h8Vw))
        Assert-TestSystemH8 -Fall 'B13 verwundbarer Treiber' -Art Datei -Schluessel $h8Vw -Schwere 'Hoch' -Lauf { param($kk) Find-SystemTreiberBewertung -Kontext $kk -Daten $h8T3 }
        $h8K = New-TestSystemKontext
        [void](Register-WaechterGemeldet -Kontext $h8K -Art Datei -Schluessel $h8Vw -Schwere 'Info')
        $h8F = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $h8K -Daten $h8T3 }
        Assert-WaechterWahr ($h8F.Count -eq 1 -and $h8F[0].Beschreibung -match 'zusaetzlich als eigener Fund') 'verwundbarer Treiber: Hinweis auf die fruehere leichtere Meldung'
        $h8F = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext (New-TestSystemKontext) -Daten $h8T3 }
        Assert-WaechterFalsch ($h8F[0].Beschreibung -match 'zusaetzlich als eigener Fund') 'verwundbarer Treiber: ohne fruehere Meldung kein Hinweis'
        $h8App = [System.IO.Path]::Combine($ordner, 'appdata')
        $h8Direkt = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($h8App, 'h8direkt.exe'))
        $h8Orte = @([pscustomobject]@{ Wurzel = $h8App; Tiefe = 2; Auslassen = [string[]]@(); Paare = [string[]]@(); NurNeu = $false; Art = 'AppData' })
        Assert-TestSystemH8 -Fall 'B4 Programm im AppData-Ordner' -Art Datei -Schluessel $h8Direkt -Schwere 'Hoch' -Lauf { param($kk) Find-SystemGetarnteDateien -Kontext $kk -Orte $h8Orte -Wurzelordner @($h8App) }
        $h8Fake = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($ordner, 'fw\AnyDesk.exe'))
        $h8FwPr = @((New-TestSystemProzess -ProzessId 900000083 -Name 'AnyDesk.exe' -Pfad $h8Fake -Befehl ('"' + $h8Fake + '"')))
        foreach ($h8Fall in @(@('Info', 'Datei'), @('Niedrig', 'Datei'), @('Mittel', 'Keine'), @('Kritisch', 'Keine'))) {
            $h8K = New-TestSystemKontext
            [void](Register-WaechterGemeldet -Kontext $h8K -Art Datei -Schluessel $h8Fake -Schwere $h8Fall[0])
            $h8F = Get-TestSystemFunde { Find-SystemFernwartung -Kontext $h8K -Prozesse $h8FwPr -Dienste @() -UninstallSchluessel @() -AutostartSchluessel @() -AutostartOrdner @() -DateiOrdner @() }
            Test-TestSystemAlleGueltig $h8F
            Assert-WaechterGleich 1 $h8F.Count ('Fernwartung, frueher ' + $h8Fall[0] + ': der Fund kommt')
            Assert-TestSystemFund -Fund $h8F[0] -Schwere 'Mittel' -Indikatoren @('fernwartung-unsigniert') -Aktion $h8Fall[1]
            Assert-WaechterWahr (Test-WaechterGemeldet -Kontext $h8K -Art Datei -Schluessel $h8Fake -Schwere 'Mittel') ('Fernwartung, frueher ' + $h8Fall[0] + ': danach mindestens als Mittel registriert')
        }
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'Firewall: App mit %VAR% an der Quelle einmal ersetzt (Benutzerpfad), %SystemRoot% still, verschachtelt Mittel' -Skript {
    $basis = New-WaechterTestRegistrySchluessel -Name 'SysEinmalFw'
    $regeln = New-WaechterTestRegistrySchluessel -Name 'SysEinmalFw\FirewallRules'
    $richtlinie = New-WaechterTestRegistrySchluessel -Name 'SysEinmalFwRichtlinie'
    try {
        Set-TestSystemUmgebung @{ WAECHTER_TEST_FW1 = '%WAECHTER_TEST_FW2%'; WAECHTER_TEST_FW2 = 'zwei' }
        $kopf = 'v2.30|Action=Allow|Active=TRUE|Dir=In|Protocol=6|'
        Set-WaechterTestRegistryWert -Schluessel $regeln -Name 'WaechterEinmalApp' -Wert ($kopf + 'App=%APPDATA%\WaechterTest\einmalfw.exe|Name=WaechterTest Einmal|')
        Set-WaechterTestRegistryWert -Schluessel $regeln -Name 'WaechterEinmalSys' -Wert ($kopf + 'App=%SystemRoot%\System32\svchost.exe|Name=WaechterTest Einmal System|')
        Set-WaechterTestRegistryWert -Schluessel $regeln -Name 'WaechterEinmalNest' -Wert ($kopf + 'App=C:\Users\Public\WaechterTest\%WAECHTER_TEST_FW1%\einmaln.exe|Name=WaechterTest Einmal Nest|')
        $erwartet = [string](ConvertTo-WaechterNormPfad ([string](Expand-WaechterUmgebung -Text '%APPDATA%\WaechterTest\einmalfw.exe').Text) -OhneUmgebung)
        Assert-WaechterWahr (Test-WaechterBenutzerPfad $erwartet) ('Vorbedingung: AppData ist ein Benutzerpfad (' + $erwartet + ')')
        & {
            $t = ' (echtes Common)'
            $k = New-TestSystemKontext
            $f = Get-TestSystemFunde { Find-SystemFirewall -Kontext $k -Basis $basis -Richtlinie $richtlinie }
            Test-TestSystemAlleGueltig $f
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Firewall' -Name 'WaechterEinmalApp'
            Assert-TestSystemFund -Fund $x -Schwere 'Niedrig' -Indikatoren @('firewall-regel', 'verwaist')
            Assert-WaechterGleich $erwartet ([string]$x.Daten.Ziel) ('App=%APPDATA%\x.exe einmal ersetzt' + $t)
            Assert-TestSystemKeinFund -Funde $f -Name 'WaechterEinmalSys' -Nachricht ('%SystemRoot% ist der Windows-Ordner' + $t)
            $n = Get-TestSystemFund -Funde $f -Kategorie 'Firewall' -Name 'WaechterEinmalNest'
            Assert-TestSystemFund -Fund $n -Schwere 'Mittel' -Indikatoren @('verschachtelte-variable')
            Assert-WaechterGleichExakt 'C:\Users\Public\WaechterTest\%WAECHTER_TEST_FW2%\einmaln.exe' ([string]$n.Daten.Ziel) ('verschachtelt: genau einmal ersetzt, der Rest bleibt Text' + $t)
            Assert-WaechterGleich 2 $f.Count ('nur die beiden Regeln im Benutzerbereich' + $t)
        }
    } finally { Set-TestSystemUmgebung @{ WAECHTER_TEST_FW1 = $null; WAECHTER_TEST_FW2 = $null } }
}

Register-WaechterTest -Gruppe 'System' -Name 'Autostart: Run REG_SZ mit %VAR% in beiden Lesarten, REG_EXPAND_SZ genau einmal (verschachtelt bleibt Text), cmd /c ersetzt selbst' -Skript {
    $run = New-WaechterTestRegistrySchluessel -Name 'SysEinmalRun'
    $fix = 'C:\Users\Public\WaechterTest'
    try {
        Set-TestSystemUmgebung @{ WAECHTER_TEST_R1 = 'eins'; WAECHTER_TEST_Q1 = '%WAECHTER_TEST_Q2%'; WAECHTER_TEST_Q2 = 'zwei' }
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'EinmalSz' -Wert ('"' + $fix + '\%WAECHTER_TEST_R1%\sz.exe" --tray') -Art String
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'EinmalExp' -Wert ('"' + $fix + '\%WAECHTER_TEST_R1%\exp.exe" --tray') -Art ExpandString
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'EinmalNest' -Wert ($fix + '\%WAECHTER_TEST_Q1%\svchost.exe') -Art ExpandString
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'EinmalCmd' -Wert ('cmd.exe /c start ' + $fix + '\%WAECHTER_TEST_Q1%\c.exe') -Art ExpandString
        & {
            $t = ' (echtes Common)'
            $k = New-TestSystemKontext
            $ref = Get-SystemReferenzPfade -Kontext $k -Prozesse @() -AutostartSchluessel @($run)
            $d = $ref.Dateien
            Assert-WaechterWahr ($d.Contains($fix + '\%WAECHTER_TEST_R1%\sz.exe')) ('REG_SZ: rohe Lesart' + $t)
            Assert-WaechterWahr ($d.Contains($fix + '\eins\sz.exe')) ('REG_SZ: einmal ersetzte Lesart' + $t)
            Assert-WaechterWahr ($ref.Ordner.Contains($fix + '\eins')) ('REG_SZ: Ordner der ersetzten Lesart' + $t)
            Assert-WaechterWahr ($d.Contains($fix + '\eins\exp.exe')) ('REG_EXPAND_SZ: einmal ersetzt' + $t)
            Assert-WaechterFalsch ($d.Contains($fix + '\%WAECHTER_TEST_R1%\exp.exe')) ('REG_EXPAND_SZ: keine rohe Lesart' + $t)
            Assert-WaechterWahr ($d.Contains($fix + '\%WAECHTER_TEST_Q2%\svchost.exe')) ('genau einmal ersetzt' + $t)
            Assert-WaechterFalsch ($d.Contains($fix + '\zwei\svchost.exe')) ('keine zweite Ersetzung' + $t)
            Assert-WaechterWahr ($d.Contains($fix + '\%WAECHTER_TEST_Q2%\c.exe')) ('cmd /c: nach Windows' + $t)
            Assert-WaechterWahr ($d.Contains($fix + '\zwei\c.exe')) ('cmd /c: nach cmd' + $t)
            Assert-WaechterFalsch ($ref.Laufend.Count -gt 0) ('keine laufenden Programme im Test' + $t)
        }
        $l = Get-SystemLesarten -Text ($fix + '\%WAECHTER_TEST_R1%\a.exe') -Art 'String'
        Assert-WaechterGleich 2 $l.Count 'REG_SZ: zwei Lesarten'
        Assert-WaechterGleichExakt ($fix + '\%WAECHTER_TEST_R1%\a.exe') ([string]$l[0].Text) 'REG_SZ: roh zuerst'
        Assert-WaechterGleichExakt ($fix + '\eins\a.exe') ([string]$l[1].Text) 'REG_SZ: dann einmal ersetzt'
        $l = Get-SystemLesarten -Text ($fix + '\%WAECHTER_TEST_Q1%\a.exe') -Art 'ExpandString'
        Assert-WaechterGleich 1 $l.Count 'REG_EXPAND_SZ: eine Lesart'
        Assert-WaechterWahr ([bool]$l[0].Verschachtelt) 'verschachtelte Variable erkannt'
        Assert-WaechterGleich 1 (Get-SystemLesarten -Text ($fix + '\a.exe') -Art 'String').Count 'ohne Variable: eine Lesart'
    } finally { Set-TestSystemUmgebung @{ WAECHTER_TEST_R1 = $null; WAECHTER_TEST_Q1 = $null; WAECHTER_TEST_Q2 = $null } }
}

Register-WaechterTest -Gruppe 'System' -Name 'Ereignis 7045: ImagePath einmal ersetzt (%SystemRoot% still, %VAR% im Benutzerordner gemeldet, verschachtelt Mittel)' -Skript {
    try {
        Set-TestSystemUmgebung @{ WAECHTER_TEST_S1 = 'C:\Users\Public\WaechterTest'; WAECHTER_TEST_Q1 = '%WAECHTER_TEST_Q2%'; WAECHTER_TEST_Q2 = 'zwei' }
        $typ = 'Benutzermodusdienst'
        $ev = @{ Defender = @(); PowerShell = @(); Security = @(); System = @(
                (New-TestSystem7045 -Dienst 'WaechterTestEinmalSys' -Bild '%SystemRoot%\System32\svchost.exe -k netsvcs' -Typ $typ),
                (New-TestSystem7045 -Dienst 'WaechterTestEinmalBenutzer' -Bild '%WAECHTER_TEST_S1%\einmaldienst.exe --dienst' -Typ $typ),
                (New-TestSystem7045 -Dienst 'WaechterTestEinmalNest' -Bild '"C:\Program Files\WaechterTest\%WAECHTER_TEST_Q1%\svchost.exe" -k test' -Typ $typ)) }
        & {
            $t = ' (echtes Common)'
            $k = New-TestSystemKontext
            $f = Get-TestSystemFunde { Find-SystemEreignisBewertung -Kontext $k -Ereignisse $ev }
            Test-TestSystemAlleGueltig $f
            Assert-TestSystemKeinFund -Funde $f -Name 'WaechterTestEinmalSys' -Nachricht ('%SystemRoot%\System32' + $t)
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTestEinmalBenutzer'
            Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('dienst-installiert', 'benutzerpfad')
            Assert-WaechterGleich 'C:\Users\Public\WaechterTest\einmaldienst.exe' ([string]$x.Daten.Ziel) ('Ziel einmal ersetzt' + $t)
            $n = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTestEinmalNest'
            Assert-TestSystemFund -Fund $n -Schwere 'Mittel' -Indikatoren @('verschachtelte-variable')
            Assert-WaechterGleichExakt 'C:\Program Files\WaechterTest\%WAECHTER_TEST_Q2%\svchost.exe' ([string]$n.Daten.Ziel) ('genau einmal ersetzt' + $t)
            Assert-WaechterWahr ($n.Titel -match 'verschachtelter Umgebungsvariable') ('Titel: ' + $n.Titel)
            Assert-WaechterGleich 2 $f.Count ('zwei Funde' + $t)
        }
    } finally { Set-TestSystemUmgebung @{ WAECHTER_TEST_S1 = $null; WAECHTER_TEST_Q1 = $null; WAECHTER_TEST_Q2 = $null } }
}

Register-WaechterTest -Gruppe 'System' -Name 'Ereignis 7045: verschachtelte Variable im sonstigen Argument Niedrig, im Ziel Mittel, in DLL/Skript des Laders oder bei cmd /c Hoch, eine Ebene kein Fund' -Skript {
    $lader = Join-WaechterTestText @('rund', 'll32')
    $skriptHost = Join-WaechterTestText @('wscr', 'ipt')
    try {
        Set-TestSystemUmgebung @{ WAECHTER_TEST_P7A = '%WAECHTER_TEST_P7B%'; WAECHTER_TEST_P7B = 'qa-b'; WAECHTER_TEST_P7U = 'C:\Users\Public\WaechterTest' }
        $typ = 'Benutzermodusdienst'
        $faelle = @(
            @('WaechterTestP1', '%SystemRoot%\System32\notepad.exe %WAECHTER_TEST_P7A%', 'Niedrig', 'Argument'),
            @('WaechterTestP1b', '%SystemRoot%\System32\svchost.exe -k %WAECHTER_TEST_P7A%', 'Niedrig', 'Argument'),
            @('WaechterTestP1c', '%SystemRoot%\System32\notepad.exe --log %SystemRoot%\%WAECHTER_TEST_P7A%\qa.log', 'Niedrig', 'Argument'),
            @('WaechterTestP2', '%SystemRoot%\%WAECHTER_TEST_P7A%\qadienst.exe', 'Mittel', 'Ziel'),
            @('WaechterTestP3', ('%SystemRoot%\System32\' + $lader + '.exe %SystemRoot%\%WAECHTER_TEST_P7A%\qa.dll,QaStart'), 'Hoch', 'Lade'),
            @('WaechterTestP4', ('"%SystemRoot%\System32\' + $skriptHost + '.exe" "%SystemRoot%\%WAECHTER_TEST_P7A%\qa b.vbs"'), 'Hoch', 'Lade'),
            @('WaechterTestP6', '%SystemRoot%\System32\cmd.exe /d/c %WAECHTER_TEST_P7A%', 'Hoch', 'Cmd'))
        $ev = @{ Defender = @(); PowerShell = @(); Security = @(); System = [System.Collections.Generic.List[object]]::new() }
        foreach ($fa in $faelle) { $ev.System.Add((New-TestSystem7045 -Dienst $fa[0] -Bild $fa[1] -Typ $typ)) }
        $ev.System.Add((New-TestSystem7045 -Dienst 'WaechterTestP5' -Bild '%SystemRoot%\System32\notepad.exe %WAECHTER_TEST_P7B%' -Typ $typ))
        $ev.System.Add((New-TestSystem7045 -Dienst 'WaechterTestP7' -Bild '%WAECHTER_TEST_P7U%\p7dienst.exe --log %WAECHTER_TEST_P7A%' -Typ $typ))
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemEreignisBewertung -Kontext $k -Ereignisse $ev }
        Test-TestSystemAlleGueltig $f
        foreach ($fa in $faelle) {
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name $fa[0]
            Assert-TestSystemFund -Fund $x -Schwere $fa[2] -Indikatoren @('dienst-installiert', 'verschachtelte-variable')
            Assert-WaechterWahr ($x.Titel -match 'verschachtelter Umgebungsvariable') ($fa[0] + ' Titel: ' + $x.Titel)
            Assert-WaechterFalsch ($x.Beschreibung.IndexOf('Benutzer- oder Temp-Ordnern', [System.StringComparison]::Ordinal) -ge 0) ($fa[0] + ': kein Satz zum Benutzerordner: ' + $x.Beschreibung)
            $ort = Get-SystemVerschachteltOrt -Text ([string](Expand-WaechterUmgebung -Text $fa[1]).Text) -Ziel ([string]$x.Daten.Ziel)
            Assert-WaechterGleichExakt $fa[3] ([string]$ort.Ort) ($fa[0] + ': Ort')
        }
        $p1 = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTestP1'
        Assert-WaechterWahr ($p1.Beschreibung.IndexOf('Ein Argument des Befehls', [System.StringComparison]::Ordinal) -ge 0) ('P1 Text zum Argument: ' + $p1.Beschreibung)
        $p3 = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTestP3'
        Assert-WaechterWahr ($p3.Beschreibung.IndexOf('%WAECHTER_TEST_P7B%\qa.dll', [System.StringComparison]::OrdinalIgnoreCase) -ge 0) ('P3 nennt den geladenen Pfad: ' + $p3.Beschreibung)
        Assert-TestSystemKeinFund -Funde $f -Name 'WaechterTestP5' -Nachricht 'P5 eine Ebene: normale Ersetzung'
        $p7 = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTestP7'
        Assert-TestSystemFund -Fund $p7 -Schwere 'Mittel' -Indikatoren @('dienst-installiert', 'benutzerpfad', 'verschachtelte-variable')
        Assert-WaechterWahr ($p7.Titel -match 'ungewoehnlichem Ort') ('P7 Titel nach dem Benutzerordner: ' + $p7.Titel)
        Assert-WaechterGleich 8 $f.Count 'acht Funde (P5 still)'
    } finally { Set-TestSystemUmgebung @{ WAECHTER_TEST_P7A = $null; WAECHTER_TEST_P7B = $null; WAECHTER_TEST_P7U = $null } }
}

Register-WaechterTest -Gruppe 'System' -Name 'Ereignis 7045 Lade-Regel: Variable am Anfang des Lade-Pfads (DLL, Skript, startbare Datei) mindestens Mittel, sonstige Argumente bleiben Argument' -Skript {
    $lader = Join-WaechterTestText @('rund', 'll32')
    $reg = Join-WaechterTestText @('regs', 'vr32')
    $wsh = Join-WaechterTestText @('wscr', 'ipt')
    $csh = Join-WaechterTestText @('cscr', 'ipt')
    $hta = Join-WaechterTestText @('msh', 'ta')
    $msi = Join-WaechterTestText @('msie', 'xec')
    try {
        Set-TestSystemUmgebung @{ WAECHTER_TEST_L64A = '%WAECHTER_TEST_L64B%'; WAECHTER_TEST_L64B = 'qa-b' }
        $v = '%WAECHTER_TEST_L64A%'
        $s32 = '%SystemRoot%\System32\'
        $ps = $s32 + 'WindowsPowerShell\v1.0\powershell.exe'
        $tw = 'C:\Users\Public\WaechterTest\'
        $faelle = @(
            @(($s32 + $lader + '.exe ' + $v + '\qa.dll,QaStart'), 'Lade', '\qa.dll'),
            @(($s32 + $wsh + '.exe ' + $v + '\qa.vbs'), 'Lade', '\qa.vbs'),
            @(($s32 + $lader + '.exe ' + $s32 + 'shell32.dll,Control_RunDLL ' + $v), 'Argument', ''),
            @(($s32 + $lader + '.exe /Users/Public/' + $v + '/qa,QaStart'), 'Lade', '/qa'),
            @(($s32 + $reg + '.exe /s ' + $v + '\qa'), 'Lade', '\qa'),
            @(($s32 + $reg + '.exe /s /i:' + $v + '\qa.txt ' + $s32 + 'qa.dll'), 'Lade', '\qa.txt'),
            @(($s32 + $csh + '.exe //nologo //B ' + $v + '\qa'), 'Lade', '\qa'),
            @(($s32 + $hta + '.exe ' + $v + '\qa'), 'Lade', '\qa'),
            @(($ps + ' -NoProfile -File ' + $v + '\qa'), 'Lade', '\qa'),
            @(($ps + ' -NoProfile -fi "' + $v + '\q a"'), 'Lade', '\q a'),
            @(($ps + ' -NoProfile -Command Write-Output ' + $v), 'Argument', ''),
            @(($s32 + $msi + '.exe /qn /i ' + $v + '\qa'), 'Lade', '\qa'),
            @(($s32 + $msi + '.exe /qn /package ' + $v + '\qa'), 'Lade', '\qa'),
            @(($s32 + $msi + '.exe /qn /i C:\Users\Public\qa.msi ZIEL=' + $v), 'Argument', ''),
            @(('"' + $tw + 'python.exe" -W ignore ' + $v + '\qa'), 'Lade', '\qa'),
            @(('"' + $tw + 'py.exe" -3 -c 1 ' + $v), 'Argument', ''),
            @(('"C:\Users\Public\Waechter Test\node.exe" --require ' + $v + '\haken app'), 'Lade', '\haken'),
            @(('"' + $tw + 'node.exe" -e 1 ' + $v), 'Argument', ''),
            @(('"' + $tw + 'java.exe" -Dx=1 -jar ' + $v + '\qa'), 'Lade', '\qa'),
            @(('"' + $tw + 'java.exe" -Dx=' + $v + ' -jar C:\Users\Public\qa.jar'), 'Argument', ''),
            @(($s32 + 'conhost.exe --width 80 ' + $v + '\qa'), 'Lade', '\qa'),
            @(($s32 + 'notepad.exe ' + $v + '\qa.exe'), 'Lade', '\qa.exe'),
            @(($s32 + 'notepad.exe ' + $v + '\qa.txt'), 'Argument', ''),
            @(($tw + 'qa.exe --log ' + $v), 'Ziel', ''),
            @(($tw + 'python.exe -W ignore ' + $v + '\qa'), 'Ziel', ''),
            @(('"' + $tw + 'qa.exe" --log ' + $v), 'Argument', ''))
        foreach ($fa in $faelle) {
            $text = [string](Expand-WaechterUmgebung -Text $fa[0]).Text
            $ort = Get-SystemVerschachteltOrt -Text $text -Ziel (Get-SystemPfadAusBefehl $text)
            Assert-WaechterGleichExakt $fa[1] ([string]$ort.Ort) ('Ort: ' + $fa[0])
            $unsicher = ($fa[1] -eq 'Ziel')
            Assert-WaechterGleich $unsicher ($ort.Unsicher -eq $true) ('Unsicher: ' + $fa[0])
            if ($fa[2]) {
                $soll = '%WAECHTER_TEST_L64B%' + $fa[2]
                Assert-WaechterWahr ([string]$ort.Pfad).EndsWith($soll, [System.StringComparison]::OrdinalIgnoreCase) ('Pfad ' + [string]$ort.Pfad + ' endet auf ' + $soll + ': ' + $fa[0])
            }
        }
        $ev = @{ Defender = @(); PowerShell = @(); Security = @(); System = [System.Collections.Generic.List[object]]::new() }
        $ev.System.Add((New-TestSystem7045 -Dienst 'WaechterTestL64a' -Bild ($s32 + $lader + '.exe ' + $v + '\qa.dll,QaStart') -Typ 'Benutzermodusdienst'))
        $ev.System.Add((New-TestSystem7045 -Dienst 'WaechterTestL64b' -Bild ($s32 + $wsh + '.exe ' + $v + '\qa.vbs') -Typ 'Benutzermodusdienst'))
        $ev.System.Add((New-TestSystem7045 -Dienst 'WaechterTestL64c' -Bild ($s32 + $lader + '.exe ' + $s32 + 'shell32.dll,Control_RunDLL ' + $v) -Typ 'Benutzermodusdienst'))
        $ev.System.Add((New-TestSystem7045 -Dienst 'WaechterTestL64d' -Bild ('%SystemRoot%\WaechterTestFehlt\qa.exe --log ' + $v) -Typ 'Benutzermodusdienst'))
        $ev.System.Add((New-TestSystem7045 -Dienst 'WaechterTestL64e' -Bild ('"%SystemRoot%\WaechterTestFehlt\qa.exe" --log ' + $v) -Typ 'Benutzermodusdienst'))
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemEreignisBewertung -Kontext $k -Ereignisse $ev }
        Test-TestSystemAlleGueltig $f
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTestL64d'
        Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('dienst-installiert', 'verschachtelte-variable')
        Assert-WaechterWahr ($x.Beschreibung.IndexOf('ohne Anfuehrungszeichen', [System.StringComparison]::Ordinal) -ge 0) ('L64d Text zum unsicheren Programmende: ' + $x.Beschreibung)
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTestL64e') -Schwere 'Niedrig' -Indikatoren @('verschachtelte-variable')
        foreach ($paar in @(@('WaechterTestL64a', '%WAECHTER_TEST_L64B%\qa.dll'), @('WaechterTestL64b', '%WAECHTER_TEST_L64B%\qa.vbs'))) {
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name $paar[0]
            Assert-WaechterWahr (@('Mittel', 'Hoch', 'Kritisch') -contains [string]$x.Schwere) ($paar[0] + ' mindestens Mittel: ' + $x.Schwere)
            Assert-WaechterEnthaelt $x.Indikatoren 'verschachtelte-variable' ($paar[0] + ' Indikator')
            Assert-WaechterWahr ($x.Beschreibung.IndexOf('laden oder ausfuehren soll', [System.StringComparison]::Ordinal) -ge 0) ($paar[0] + ' Text zum Lade-Pfad: ' + $x.Beschreibung)
            Assert-WaechterWahr ($x.Beschreibung.IndexOf($paar[1], [System.StringComparison]::OrdinalIgnoreCase) -ge 0) ($paar[0] + ' nennt den Pfad: ' + $x.Beschreibung)
        }
        $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTestL64c'
        Assert-TestSystemFund -Fund $x -Schwere 'Niedrig' -Indikatoren @('dienst-installiert', 'verschachtelte-variable')
        Assert-WaechterGleich 5 $f.Count 'fuenf Funde'
    } finally { Set-TestSystemUmgebung @{ WAECHTER_TEST_L64A = $null; WAECHTER_TEST_L64B = $null } }
}

Register-WaechterTest -Gruppe 'System' -Name 'Befehlszeilen: Tab trennt das Programm wie das Leerzeichen, Ereignis 7045 mit Tab im ImagePath trifft dieselbe Datei' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysTab'
    try {
        $tab = [string][char]9
        $exe = [System.IO.Path]::Combine($ordner, 'b051dienst.exe')
        New-TestSystemPe -Pfad $exe
        Assert-WaechterGleichExakt $exe ([string](Get-SystemPfadAusBefehl ($exe + $tab + '/x'))) 'Tab nach dem Programm'
        Assert-WaechterGleichExakt ([string](Get-SystemPfadAusBefehl ($exe + ' /x'))) ([string](Get-SystemPfadAusBefehl ($exe + $tab + '/x'))) 'Tab wie Leerzeichen'
        Assert-WaechterGleichExakt $exe ([string](Get-SystemPfadAusBefehl ($tab + $exe + $tab + $tab + ' /x'))) 'Tab am Rand, mehrere Trenner'
        $fehlt = [System.IO.Path]::Combine($ordner, 'fehlt.exe')
        Assert-WaechterGleichExakt $fehlt ([string](Get-SystemPfadAusBefehl ($fehlt + $tab + '/x'))) 'fehlendes Programm: Text bis zum Tab'
        Assert-WaechterWahr ((Get-SystemPfadeAusBefehl ($exe + $tab + '/x')) -contains $exe) 'alle Pfade der Zeile: Programm bis zum Tab'
        $typ = 'Benutzermodusdienst'
        $ev = @{ Defender = @(); PowerShell = @(); Security = @(); System = @(
                (New-TestSystem7045 -Dienst 'WaechterTestTab' -Bild ($exe + $tab + '/dienst') -Typ $typ),
                (New-TestSystem7045 -Dienst 'WaechterTestLeer' -Bild ($exe + ' /dienst') -Typ $typ)) }
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemEreignisBewertung -Kontext $k -Ereignisse $ev }
        Test-TestSystemAlleGueltig $f
        $mitTab = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTestTab'
        $mitLeer = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTestLeer'
        Assert-TestSystemFund -Fund $mitTab -Schwere 'Hoch' -Indikatoren @('dienst-installiert', 'benutzerpfad')
        Assert-WaechterGleichExakt $exe ([string]$mitTab.Daten.Ziel) 'Tab: Ziel ist die Datei bis zum Tab'
        Assert-WaechterWahr ([bool]$mitTab.Daten.ZielExistiert) 'Tab: Ziel existiert'
        Assert-WaechterGleichExakt ([string]$mitLeer.Schwere) ([string]$mitTab.Schwere) 'gleiche Schwere wie mit Leerzeichen'
        Assert-WaechterGleichExakt ([string]$mitLeer.Daten.Ziel) ([string]$mitTab.Daten.Ziel) 'gleiches Ziel wie mit Leerzeichen'
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'Fernwartung: Dienst-PathName (WMI, schon ersetzt) wird nicht noch einmal ersetzt; Run REG_SZ mit %VAR% im Benutzerordner Mittel' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysFernVar'
    $run = New-WaechterTestRegistrySchluessel -Name 'SysFernVar\Run'
    try {
        Set-TestSystemUmgebung @{ WAECHTER_TEST_X = 'anders'; WAECHTER_TEST_FW = 'C:\Users\Public\WaechterTest' }
        $woertlich = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($ordner, '%WAECHTER_TEST_X%\AnyDesk.exe'))
        $dienst = [pscustomobject]@{ Name = 'AnyDesk'; DisplayName = 'AnyDesk'; PathName = ('"' + $woertlich + '" --service'); StartMode = 'Auto'; State = 'Running' }
        Set-WaechterTestRegistryWert -Schluessel $run -Name 'RustDeskStart' -Wert '%WAECHTER_TEST_FW%\rustdesk.exe --tray' -Art String
        & {
            $t = ' (echtes Common)'
            $k = New-TestSystemKontext
            $f = Get-TestSystemFunde { Find-SystemFernwartung -Kontext $k -Prozesse @() -Dienste @($dienst) -UninstallSchluessel @() -AutostartSchluessel @() -AutostartOrdner @() -DateiOrdner @() }
            Test-TestSystemAlleGueltig $f
            Assert-WaechterGleich 1 $f.Count ('ein Fund' + $t)
            Assert-WaechterGleich $woertlich ([string]$f[0].Ort) ('Ort = Datei mit woertlichem %WAECHTER_TEST_X%' + $t)
            Assert-WaechterFalsch ([string]$f[0].Beschreibung -match '\\anders\\') ('kein zweites Mal ersetzt' + $t)
            Assert-TestSystemFund -Fund $f[0] -Schwere 'Mittel' -Indikatoren @('fernwartung', 'fernwartung-unsigniert') -Aktion 'Datei'
            Assert-WaechterGleich $woertlich ([string]$f[0].Aktion.Pfad) ('Aktion.Pfad = woertliche Datei' + $t)
            $k = New-TestSystemKontext
            $f = Get-TestSystemFunde { Find-SystemFernwartung -Kontext $k -Prozesse @() -Dienste @() -UninstallSchluessel @() -AutostartSchluessel @($run) -AutostartOrdner @() -DateiOrdner @() }
            Test-TestSystemAlleGueltig $f
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Fernwartung' -Indikator 'fernwartung-autostart-benutzerordner'
            Assert-TestSystemFund -Fund $x -Schwere 'Mittel'
            Assert-WaechterGleich 'C:\Users\Public\WaechterTest\rustdesk.exe' ([string]$x.Ort) ('Run REG_SZ: ersetzte Lesart ist der Ort' + $t)
        }
    } finally {
        Set-TestSystemUmgebung @{ WAECHTER_TEST_X = $null; WAECHTER_TEST_FW = $null }
        Remove-WaechterTestOrdner -Pfad $ordner
    }
}

Register-WaechterTest -Gruppe 'System' -Name 'Prozesse: cmd /c start %VAR% in beiden Lesarten (auch %APPDATA%), andere Befehlszeilen nur roh' -Skript {
    $fix = 'C:\Users\Public\WaechterTest'
    $cmdExe = [System.IO.Path]::Combine((Get-SystemBekannterOrdner -Art System32), 'cmd.exe')
    try {
        Set-TestSystemUmgebung @{ WAECHTER_TEST_C = 'sub'; WAECHTER_TEST_P = $fix }
        $appX = [string](ConvertTo-WaechterNormPfad ([string](Expand-WaechterUmgebung -Text '%APPDATA%\WaechterTest\einmalx.exe').Text) -OhneUmgebung)
        $pr = @(
            (New-TestSystemProzess -ProzessId 900000471 -Name 'cmd.exe' -Pfad $cmdExe -Befehl 'cmd /c start %APPDATA%\WaechterTest\einmalx.exe'),
            (New-TestSystemProzess -ProzessId 900000473 -Name 'cmd.exe' -Pfad $cmdExe -Befehl ('cmd.exe /c start ' + $fix + '\%WAECHTER_TEST_C%\einmaly.exe')),
            (New-TestSystemProzess -ProzessId 900000475 -Name 'einmalwerkzeug.exe' -Pfad ($fix + '\einmalwerkzeug.exe') -Befehl ('"' + $fix + '\einmalwerkzeug.exe" ' + $fix + '\%WAECHTER_TEST_C%\einmalz.dat')))
        & {
            $t = ' (echtes Common)'
            $k = New-TestSystemKontext
            $ref = Get-SystemReferenzPfade -Kontext $k -Prozesse $pr -AutostartSchluessel @()
            $l = $ref.Laufend
            Assert-WaechterWahr ($l.Contains($appX)) ('cmd /c start %APPDATA%\x.exe: ersetzte Lesart ' + $appX + $t)
            Assert-WaechterWahr ($l.Contains($fix + '\%WAECHTER_TEST_C%\einmaly.exe')) ('cmd /c: rohe Lesart' + $t)
            Assert-WaechterWahr ($l.Contains($fix + '\sub\einmaly.exe')) ('cmd /c: einmal ersetzt' + $t)
            Assert-WaechterWahr ($l.Contains($fix + '\%WAECHTER_TEST_C%\einmalz.dat')) ('anderes Programm: roh' + $t)
            Assert-WaechterFalsch ($l.Contains($fix + '\sub\einmalz.dat')) ('anderes Programm: nicht ersetzt' + $t)
            Assert-WaechterWahr ($l.Contains($cmdExe)) ('Programmpfad laeuft' + $t)
        }
        $bw = @(
            (New-TestSystemProzess -ProzessId 900000477 -Name 'cmd.exe' -Pfad $cmdExe -Befehl 'cmd.exe /c start %WAECHTER_TEST_P%\einmalbild.jpg'),
            (New-TestSystemProzess -ProzessId 900000479 -Name 'wscript.exe' -Pfad ([System.IO.Path]::Combine((Get-SystemBekannterOrdner -Art System32), 'wscript.exe')) -Befehl 'wscript.exe %WAECHTER_TEST_P%\einmalbild2.jpg'))
        & {
            $t = ' (echtes Common)'
            $k = New-TestSystemKontext
            $f = Get-TestSystemFunde { Find-SystemProzessBewertung -Kontext $k -Prozesse $bw }
            Test-TestSystemAlleGueltig $f
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Prozess' -Indikator 'getarnte-endung'
            Assert-TestSystemFund -Fund $x -Schwere 'Kritisch'
            Assert-WaechterGleich 900000477 $x.Daten.Pid ('cmd /c start mit %VAR%' + $t)
            foreach ($y in $f) { Assert-WaechterFalsch ([int]$y.Daten.Pid -eq 900000479) ('wscript: Zeile roh, kein Fund' + $t) }
        }
    } finally { Set-TestSystemUmgebung @{ WAECHTER_TEST_C = $null; WAECHTER_TEST_P = $null } }
}

Register-WaechterTest -Gruppe 'System' -Name 'cmd-Schalter wie cmd.exe erkannt: nur mit c, k oder r wird %VAR% ersetzt, andere Schalter und andere Programme bleiben roh' -Skript {
    $v = '%WAECHTER_TEST_C060%'
    $ziel = ' type "' + $v + '\inhalt.txt"'
    $cmdExe = [System.IO.Path]::Combine((Get-SystemBekannterOrdner -Art System32), 'cmd.exe')
    $ja = @('cmd.exe /d /c', 'cmd.exe /c', 'cmd.exe /d /r', 'cmd.exe /d/c', 'cmd.exe /q/c', 'cmd.exe /s/c', 'cmd.exe /v:on/c', 'cmd.exe /e:on/c',
        'cmd.exe /d/r', 'cmd.exe /D/C', 'cmd.exe /d,/c', 'cmd.exe /d;/c', 'cmd.exe /d=/c')
    foreach ($s in $ja) {
        Assert-WaechterWahr (Test-WaechterCmdBefehl -Befehl ($s + $ziel)) ('cmd-Befehl: ' + $s)
        Assert-WaechterWahr (Test-WaechterCmdBefehl -Befehl ($s + $ziel) -Programm $cmdExe) ('cmd-Befehl mit Programm: ' + $s)
    }
    Assert-WaechterFalsch (Test-Path -LiteralPath 'Function:\Test-SystemCmdBefehl') 'Test-SystemCmdBefehl ist entfernt'
    Assert-WaechterWahr (Test-WaechterCmdBefehl -Befehl ('cmd.exe /d /ctype "' + $v + '\inhalt.txt"')) 'V11 /d /ctype'
    Assert-WaechterWahr (Test-WaechterCmdBefehl -Befehl ('cmd.exe /d/ctype "' + $v + '\inhalt.txt"')) 'V12 /d/ctype'
    foreach ($s in @('cmd /d xyz /c', 'cmd /d /x /c', 'cmd /d "q" /c', 'cmd /d /qxyz/c', 'cmd /d x/c', 'cmd /d /t:0a/c', 'cmd /d /e:on/k',
            'cmd /d /q echo /c', 'cmd /d ,;= /c', 'cmd /d "/c"', 'cmd /d ///c', 'cmd/d/c', 'cmd,/c', 'cmd=/K', '"C:\Windows\System32\cmd.exe" /d /R',
            '"C:/Windows/System32/cmd.exe" /d /q', '(cmd /d/c')) {
        Assert-WaechterWahr (Test-WaechterCmdBefehl -Befehl ($s + $ziel)) ('cmd-Befehl (weitere Form): ' + $s)
    }
    foreach ($s in @('cmd.exe /d /q', 'cmd.exe /d /qc', 'cmd.exe /d //c', 'cmd.exe /d /:c', 'cmd.exe /d -c', 'cmd.exe /d /e:on',
            ('cmd.exe /d /' + [string][char]0x212A), ('cmd.exe /d /' + [string][char]0xFF43), ('cmd.exe /d /' + [string][char]0x0441))) {
        Assert-WaechterFalsch (Test-WaechterCmdBefehl -Befehl ($s + $ziel)) ('kein cmd-Befehl: ' + (ConvertTo-WaechterAnzeigeText $s))
        Assert-WaechterFalsch (Test-WaechterCmdBefehl -Befehl ($s + $ziel) -Programm $cmdExe) ('kein cmd-Befehl mit Programm: ' + (ConvertTo-WaechterAnzeigeText $s))
    }
    Assert-WaechterFalsch (Test-WaechterCmdBefehl -Befehl ('C:\Windows\notepad.exe /c ' + $v + '\inhalt.txt') -Programm 'C:\Windows\notepad.exe') 'N1 notepad /c'
    Assert-WaechterFalsch (Test-WaechterCmdBefehl -Befehl ('C:\tools\mycmd.exe /c ' + $v + '\inhalt.txt') -Programm 'C:\tools\mycmd.exe') 'N2 mycmd.exe /c'
    Assert-WaechterFalsch (Test-WaechterCmdBefehl -Befehl ('C:\cmd\tool.exe /c ' + $v + '\inhalt.txt') -Programm 'C:\cmd\tool.exe') 'N3 Ordner cmd'
    Assert-WaechterFalsch (Test-WaechterCmdBefehl -Befehl ('C:/cmd/tool.exe /d ' + $v + '\inhalt.txt') -Programm 'C:/cmd/tool.exe') 'Ordner cmd mit /: kein /c aus dem Pfad'
    Assert-WaechterFalsch (Test-WaechterCmdBefehl -Befehl ('cmdtool.exe /c ' + $v)) 'cmdtool ist nicht cmd'
    Assert-WaechterWahr (Test-WaechterCmdBefehl -Befehl ('/d/c' + $ziel) -Programm $cmdExe) 'Programm cmd.exe, Zeile beginnt mit /d/c'
    Assert-WaechterFalsch (Test-WaechterCmdBefehl -Befehl ('/d/c' + $ziel)) 'ohne Programm cmd.exe und ohne Wort cmd: kein cmd-Befehl'
    Assert-WaechterFalsch (Test-WaechterCmdBefehl -Befehl '' -Programm $cmdExe) 'leere Zeile'
    $fix = 'C:\Users\Public\WaechterTest\c060'
    try {
        Set-TestSystemUmgebung @{ WAECHTER_TEST_C060 = $fix }
        foreach ($s in @('cmd.exe /d /c', 'cmd.exe /d/c', 'cmd.exe /v:on/c', 'cmd.exe /d=/c', 'cmd.exe /D/C')) {
            $l = Get-SystemBefehlPfade -Befehl ($s + $ziel) -Programm $cmdExe
            Assert-WaechterWahr ($l -contains ($fix + '\inhalt.txt')) ('ersetzte Lesart bei ' + $s + ': ' + ($l -join ' | '))
        }
        $l = Get-SystemBefehlPfade -Befehl ('cmd.exe /d /q' + $ziel) -Programm $cmdExe
        Assert-WaechterFalsch ($l -contains ($fix + '\inhalt.txt')) ('/d /q: keine ersetzte Lesart: ' + ($l -join ' | '))
        $eltern = New-TestSystemProzess -ProzessId 900000601 -Name 'WINWORD.EXE'
        $skript = ' "' + $v + '\start.bat"'
        $pr = @($eltern,
            (New-TestSystemProzess -ProzessId 900000603 -ElternId 900000601 -Name 'cmd.exe' -Pfad $cmdExe -Befehl ('cmd.exe /d /c' + $skript)),
            (New-TestSystemProzess -ProzessId 900000605 -ElternId 900000601 -Name 'cmd.exe' -Pfad $cmdExe -Befehl ('cmd.exe /d/c' + $skript)),
            (New-TestSystemProzess -ProzessId 900000607 -ElternId 900000601 -Name 'cmd.exe' -Pfad $cmdExe -Befehl ('cmd.exe /d=/c' + $skript)),
            (New-TestSystemProzess -ProzessId 900000609 -ElternId 900000601 -Name 'cmd.exe' -Pfad $cmdExe -Befehl ('cmd.exe /d /q' + $skript)))
        $k = New-TestSystemKontext
        $f = Get-TestSystemFunde { Find-SystemProzessBewertung -Kontext $k -Prozesse $pr }
        Test-TestSystemAlleGueltig $f
        $proPid = @{}
        foreach ($x in $f) { if ($x.Kategorie -eq 'Prozess') { $proPid[[int]$x.Daten.Pid] = $x } }
        foreach ($id in @(900000603, 900000605, 900000607)) {
            $x = $proPid[$id]
            Assert-WaechterWahr ($null -ne $x) ('Fund fuer PID ' + $id)
            Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('eltern-office-browser', 'skript-im-benutzerpfad')
            Assert-WaechterWahr ($x.Beschreibung.IndexOf('Merkmale: gestartet von winword.exe, startet ein Skript aus einem Benutzerordner.', [System.StringComparison]::Ordinal) -ge 0) ('Laientext: ' + $x.Beschreibung)
            Assert-WaechterFalsch ($x.Beschreibung.IndexOf('zusaetzlich:', [System.StringComparison]::Ordinal) -ge 0) ('keine Indikatornamen im Text: ' + $x.Beschreibung)
            Assert-WaechterFalsch ($x.Beschreibung.IndexOf(':  ', [System.StringComparison]::Ordinal) -ge 0) ('keine leere Liste: ' + $x.Beschreibung)
        }
        Assert-WaechterFalsch ($proPid.ContainsKey(900000609)) '/d /q: cmd fuehrt nichts aus, nur der Elternprozess zaehlt -> kein Fund'
    } finally { Set-TestSystemUmgebung @{ WAECHTER_TEST_C060 = $null } }
}

function New-TestSystemUmgebungStand {
    param([Parameter(Mandatory = $true)][hashtable]$Werte)
    $t = (Get-WaechterSystemUmgebung).Werte
    foreach ($n in @($Werte.Keys)) { $t[[string]$n] = [string]$Werte[$n] }
    return [pscustomobject]@{ Werte = $t; Fehler = [string[]]@() }
}

Register-WaechterTest -Gruppe 'System' -Name 'Systemkontext: 7045, Defender-Ausschluss und Firewall bewerten die Lesarten von Systemkonto und Scanner, die schwerere zaehlt' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysDual'
    $basis = New-WaechterTestRegistrySchluessel -Name 'SysLesartFw'
    $regeln = New-WaechterTestRegistrySchluessel -Name 'SysLesartFw\FirewallRules'
    $richtlinie = New-WaechterTestRegistrySchluessel -Name 'SysLesartFwRichtlinie'
    $lader = Join-WaechterTestText @('rund', 'll32')
    $oi = [System.StringComparison]::OrdinalIgnoreCase
    $pub = 'C:\Users\Public\WaechterTest61'
    $prog = 'C:\Program Files\WaechterTest61'
    $mitPe = [System.IO.Path]::Combine($ordner, 'mitpe')
    $ohnePe = [System.IO.Path]::Combine($ordner, 'ohnepe')
    $leer = @{ WAECHTER_TEST_S61A = $null; WAECHTER_TEST_S61B = $null; WAECHTER_TEST_S61D = $null; WAECHTER_TEST_S61F = $null
        WAECHTER_TEST_S61G = $null; WAECHTER_TEST_S61X = $null; WAECHTER_TEST_S61Y = $null }
    try {
        foreach ($n in @('fw61a.exe', 'fw61b.exe', 'da61.exe')) { [void](New-TestSystemPe -Pfad ([System.IO.Path]::Combine($mitPe, $n))) }
        [void][System.IO.Directory]::CreateDirectory($ohnePe)
        $t61SysStand = New-TestSystemUmgebungStand @{ WAECHTER_TEST_S61A = $pub; WAECHTER_TEST_S61B = $prog; WAECHTER_TEST_S61D = 'C:\ProgramData'
            WAECHTER_TEST_S61F = $mitPe; WAECHTER_TEST_S61G = $ohnePe }
        Set-TestSystemUmgebung @{ WAECHTER_TEST_S61A = $prog; WAECHTER_TEST_S61B = $pub; WAECHTER_TEST_S61D = $prog
            WAECHTER_TEST_S61F = $ohnePe; WAECHTER_TEST_S61G = $mitPe; WAECHTER_TEST_S61X = $pub; WAECHTER_TEST_S61Y = $mitPe }
        $kopf = 'v2.30|Action=Allow|Active=TRUE|Dir=In|Protocol=6|'
        Set-WaechterTestRegistryWert -Schluessel $regeln -Name 'WaechterLesartSys' -Wert ($kopf + 'App=%WAECHTER_TEST_S61F%\fw61a.exe|Name=WaechterTest Lesart Sys|')
        Set-WaechterTestRegistryWert -Schluessel $regeln -Name 'WaechterLesartProz' -Wert ($kopf + 'App=%WAECHTER_TEST_S61G%\fw61b.exe|Name=WaechterTest Lesart Proz|')
        $typ = 'Benutzermodusdienst'
        $ev = @{ Defender = @(); PowerShell = @(); Security = @(); System = @(
                (New-TestSystem7045 -Dienst 'WaechterTest61Sys' -Bild '"%WAECHTER_TEST_S61A%\svc61.exe"' -Typ $typ),
                (New-TestSystem7045 -Dienst 'WaechterTest61Proz' -Bild '"%WAECHTER_TEST_S61B%\svc61b.exe"' -Typ $typ),
                (New-TestSystem7045 -Dienst 'WaechterTest61Arg' -Bild 'cmd /c start %WAECHTER_TEST_S61X%\a61.exe' -Typ $typ),
                (New-TestSystem7045 -Dienst 'WaechterTest61ArgDa' -Bild 'cmd /c start %WAECHTER_TEST_S61Y%\da61.exe' -Typ $typ),
                (New-TestSystem7045 -Dienst 'WaechterTest61Lader' -Bild ('%SystemRoot%\System32\' + $lader + '.exe %WAECHTER_TEST_S61X%\x61.dat,Start') -Typ $typ),
                (New-TestSystem7045 -Dienst 'WaechterTest61Log' -Bild ('"' + $prog + '\svc61c.exe" --log %WAECHTER_TEST_S61X%\x61.txt') -Typ $typ)) }
        & {
            function Get-WaechterSystemUmgebungStand { return $t61SysStand }
            $k = New-TestSystemKontext
            $f = Get-TestSystemFunde { Find-SystemEreignisBewertung -Kontext $k -Ereignisse $ev }
            Test-TestSystemAlleGueltig $f
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTest61Sys'
            Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('dienst-installiert', 'benutzerpfad')
            Assert-WaechterGleichExakt ($pub + '\svc61.exe') ([string]$x.Daten.Ziel) '7045: Ziel aus der Lesart des Systemkontos'
            Assert-WaechterGleichExakt 'Systemkonto' ([string]$x.Daten.Lesart) '7045: Lesart Systemkonto'
            Assert-WaechterGleichExakt ('"' + $prog + '\svc61.exe"') ([string]$x.Daten.LesartAndere) '7045: die andere Lesart steht in den Daten'
            Assert-WaechterFalsch ($x.Beschreibung.IndexOf('deines Benutzerkontos', $oi) -ge 0) ('7045 Systemkonto: kein Hinweissatz: ' + $x.Beschreibung)
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTest61Proz'
            Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('dienst-installiert', 'benutzerpfad')
            Assert-WaechterGleichExakt ($pub + '\svc61b.exe') ([string]$x.Daten.Ziel) '7045: Ziel aus der Lesart des Scanners (die schwerere)'
            Assert-WaechterGleichExakt 'Prozess' ([string]$x.Daten.Lesart) '7045: Lesart Prozess'
            Assert-WaechterWahr ($x.Beschreibung.IndexOf('deines Benutzerkontos', $oi) -ge 0) ('7045 Scanner: Hinweissatz: ' + $x.Beschreibung)
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTest61Arg'
            Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('dienst-installiert', 'benutzerpfad')
            Assert-WaechterWahr ($x.Beschreibung.IndexOf(($pub + '\a61.exe'), $oi) -ge 0 -and $x.Beschreibung.IndexOf('erst die Umgebungsvariable', $oi) -ge 0) ('cmd /c start %X%: Pfad im Text: ' + $x.Beschreibung)
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTest61ArgDa'
            Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('dienst-installiert', 'benutzerpfad')
            Assert-WaechterWahr ($x.Beschreibung.IndexOf('noch vorhanden', $oi) -ge 0) ('Datei im Argument vorhanden: ' + $x.Beschreibung)
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Ereignisprotokoll' -Name 'WaechterTest61Lader'
            Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('dienst-installiert', 'benutzerpfad')
            Assert-WaechterWahr ($x.Beschreibung.IndexOf(($pub + '\x61.dat'), $oi) -ge 0) ('Datei des Laders im Text: ' + $x.Beschreibung)
            Assert-TestSystemKeinFund -Funde $f -Name 'WaechterTest61Log' -Nachricht 'Protokolldatei im Argument: kein Fund'
            Assert-WaechterGleich 5 $f.Count ('fuenf Funde: ' + (($f | ForEach-Object { [string]$_.Name }) -join ', '))
            $b = Get-SystemAusschlussSchwere -Art Pfad -Wert '%WAECHTER_TEST_S61D%'
            Assert-WaechterGleichExakt 'Kritisch' ([string]$b.Schwere) 'Pfad: Systemkonto ProgramData (Kritisch) statt Programmordner des Scanners (Mittel)'
            Assert-WaechterGleichExakt 'Systemkonto' ([string]$b.Lesart) 'Pfad: Lesart Systemkonto'
            $b = Get-SystemAusschlussSchwere -Art Prozess -Wert '%WAECHTER_TEST_S61D%\tool61.exe'
            Assert-WaechterGleichExakt 'Hoch' ([string]$b.Schwere) 'Prozess: Programm unter ProgramData (Systemkonto) Hoch'
            $kd = New-TestSystemKontext
            $fd = Get-TestSystemFunde { Get-SystemAusschlussFund -Kontext $kd -Art Pfad -Wert '%WAECHTER_TEST_S61B%\sub' }
            Test-TestSystemAlleGueltig $fd
            Assert-WaechterGleich 1 $fd.Count 'ein Ausschluss-Fund'
            Assert-TestSystemFund -Fund $fd[0] -Schwere 'Hoch' -Indikatoren @('defender-ausschluss', 'ausschluss-pfad')
            Assert-WaechterGleichExakt 'Prozess' ([string]$fd[0].Daten.Lesart) 'Ausschluss: Lesart Prozess (Benutzerbereich schwerer als Programmordner)'
            Assert-WaechterGleichExakt ($prog + '\sub') ([string]$fd[0].Daten.LesartAndere) 'Ausschluss: die andere Lesart'
            Assert-WaechterWahr ($fd[0].Beschreibung.IndexOf('deines Benutzerkontos', $oi) -ge 0) ('Ausschluss Scanner: Hinweissatz: ' + $fd[0].Beschreibung)
            $kf = New-TestSystemKontext
            $ff = Get-TestSystemFunde { Find-SystemFirewall -Kontext $kf -Basis $basis -Richtlinie $richtlinie }
            Test-TestSystemAlleGueltig $ff
            $x = Get-TestSystemFund -Funde $ff -Kategorie 'Firewall' -Name 'WaechterLesartSys'
            Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('firewall-regel', 'unsigniert-benutzerpfad')
            Assert-WaechterGleich (ConvertTo-WaechterNormPfad ([System.IO.Path]::Combine($mitPe, 'fw61a.exe')) -OhneUmgebung) ([string]$x.Daten.Ziel) 'Firewall: Datei aus der Lesart des Systemkontos'
            Assert-WaechterGleichExakt 'Systemkonto' ([string]$x.Daten.Lesart) 'Firewall: Lesart Systemkonto'
            Assert-WaechterFalsch ($x.Beschreibung.IndexOf('deines Benutzerkontos', $oi) -ge 0) ('Firewall Systemkonto: kein Hinweissatz: ' + $x.Beschreibung)
            $x = Get-TestSystemFund -Funde $ff -Kategorie 'Firewall' -Name 'WaechterLesartProz'
            Assert-TestSystemFund -Fund $x -Schwere 'Mittel' -Indikatoren @('firewall-regel', 'unsigniert-benutzerpfad')
            Assert-WaechterGleich (ConvertTo-WaechterNormPfad ([System.IO.Path]::Combine($mitPe, 'fw61b.exe')) -OhneUmgebung) ([string]$x.Daten.Ziel) 'Firewall: Datei aus der Lesart des Scanners'
            Assert-WaechterGleichExakt 'Prozess' ([string]$x.Daten.Lesart) 'Firewall: Lesart Prozess'
            Assert-WaechterWahr ($x.Beschreibung.IndexOf('deines Benutzerkontos', $oi) -ge 0) ('Firewall Scanner: Hinweissatz: ' + $x.Beschreibung)
            Assert-WaechterGleich 2 $ff.Count 'zwei Firewall-Funde'
        }
    } finally {
        Set-TestSystemUmgebung $leer
        Remove-WaechterTestOrdner -Pfad $ordner
    }
}

Register-WaechterTest -Gruppe 'System' -Name 'Systemkontext Treiber: 7045 nach der schwereren Lesart; ein Dienst, der nur in der Umgebung des Scanners passt, macht aus Hoch kein Mittel' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysDualT'
    $oi = [System.StringComparison]::OrdinalIgnoreCase
    $pub = 'C:\Users\Public\WaechterTest61t'
    $prog = 'C:\Program Files\WaechterTest61t'
    try {
        $herst = [System.IO.Path]::Combine($ordner, 'hersteller')
        $benutzer = [System.IO.Path]::Combine($ordner, 'benutzer')
        $gd = New-TestSystemPe -Pfad ([System.IO.Path]::Combine($herst, 'gdrv.sys'))
        $t61TStand = New-TestSystemUmgebungStand @{ WAECHTER_TEST_T61A = $pub; WAECHTER_TEST_T61B = $prog }
        Set-TestSystemUmgebung @{ WAECHTER_TEST_T61A = $prog; WAECHTER_TEST_T61B = $pub; WAECHTER_TEST_T61V = $herst }
        & {
            function Get-WaechterSystemUmgebungStand { return $t61TStand }
            $d = New-TestSystemTreiberDaten
            $d.Installationen = @(
                (New-TestSystem7045 -Dienst 'WaechterTest61TSys' -Bild '%WAECHTER_TEST_T61A%\drv61a.sys'),
                (New-TestSystem7045 -Dienst 'WaechterTest61TProz' -Bild '%WAECHTER_TEST_T61B%\drv61b.sys'))
            $k = New-TestSystemKontext
            $f = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
            Test-TestSystemAlleGueltig $f
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTest61TSys'
            Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('kernel-treiber', 'treiber-installiert', 'treiber-benutzerordner')
            Assert-WaechterGleich ($pub + '\drv61a.sys') ([string]$x.Daten.Ziel) 'Treiber 7045: Pfad aus der Lesart des Systemkontos'
            Assert-WaechterGleichExakt 'Systemkonto' ([string]$x.Daten.Lesart) 'Treiber 7045: Lesart Systemkonto'
            Assert-WaechterFalsch ($x.Beschreibung.IndexOf('deines Benutzerkontos', $oi) -ge 0) ('Treiber Systemkonto: kein Hinweissatz: ' + $x.Beschreibung)
            $x = Get-TestSystemFund -Funde $f -Kategorie 'Treiber' -Name 'WaechterTest61TProz'
            Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('kernel-treiber', 'treiber-installiert', 'treiber-benutzerordner')
            Assert-WaechterGleich ($pub + '\drv61b.sys') ([string]$x.Daten.Ziel) 'Treiber 7045: Pfad aus der Lesart des Scanners'
            Assert-WaechterGleichExakt 'Prozess' ([string]$x.Daten.Lesart) 'Treiber 7045: Lesart Prozess'
            Assert-WaechterWahr ($x.Beschreibung.IndexOf('deines Benutzerkontos', $oi) -ge 0) ('Treiber Scanner: Hinweissatz: ' + $x.Beschreibung)
            Assert-WaechterGleich 2 $f.Count 'zwei Treiber-Funde'
            $d = New-TestSystemTreiberDaten
            $d.BenutzerMuster = New-WaechterRegex -Muster ('^' + [regex]::Escape($benutzer) + '\\')
            $d.Dienste = @((New-TestSystemDienst -Name 'WaechterTest61Koeder' -Bild '%WAECHTER_TEST_T61V%\gdrv.sys'))
            $d.Geladen = [string[]]@(('\??\' + $gd))
            $k = New-TestSystemKontext
            $f = Get-TestSystemFunde { Find-SystemTreiberBewertung -Kontext $k -Daten $d }
            Test-TestSystemAlleGueltig $f
            Assert-WaechterGleich 1 $f.Count ('ein Fund (der Dienst-Rest ohne Datei bleibt still): ' + (($f | ForEach-Object { [string]$_.Name }) -join ', '))
            $x = $f[0]
            Assert-WaechterGleichExakt 'gdrv.sys' ([string]$x.Name) 'Fund fuer die geladene Datei'
            Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('verwundbarer-treiber', 'treiber-geladen', 'treiber-ohne-dienst')
            Assert-WaechterWahr ($x.Beschreibung.IndexOf('WaechterTest61Koeder', $oi) -ge 0 -and $x.Beschreibung.IndexOf('nur mit den Umgebungsvariablen deines Benutzerkontos', $oi) -ge 0) ('Koeder-Dienst im Text: ' + $x.Beschreibung)
        }
    } finally {
        Set-TestSystemUmgebung @{ WAECHTER_TEST_T61A = $null; WAECHTER_TEST_T61B = $null; WAECHTER_TEST_T61V = $null }
        Remove-WaechterTestOrdner -Pfad $ordner
    }
}

Register-WaechterTest -Gruppe 'System' -Name 'Ordner: ProgramData und Oeffentlich aus Get-WaechterGemeinsamerOrdner, Ordner je Benutzer aus Get-WaechterBenutzerOrdner, bei Abweichung beide (Stubs)' -Skript {
    Assert-WaechterGleichExakt ([string](Get-WaechterGemeinsamerOrdner -Art ProgramData)).TrimEnd([char]'\') (Get-SystemBekannterOrdner -Art ProgramData) 'ProgramData aus der ProfileList'
    Assert-WaechterGleichExakt ([string](Get-WaechterGemeinsamerOrdner -Art Public)).TrimEnd([char]'\') (Get-SystemBekannterOrdner -Art Oeffentlich) 'Oeffentlich aus der ProfileList'
    $profil = Get-SystemBekannterOrdner -Art Profil
    $t77Start = ([string][Environment]::GetFolderPath('Startup')).ToUpperInvariant()
    & {
        function Get-WaechterBenutzerOrdner {
            param([string]$Art)
            if ([string]::Equals($Art, 'Desktop', [System.StringComparison]::OrdinalIgnoreCase)) { return 'C:\Users\Stub61\Desktop\' }
            if ([string]::Equals($Art, 'Startup', [System.StringComparison]::OrdinalIgnoreCase)) { return $t77Start }
            return $null
        }
        Assert-WaechterGleichExakt 'C:\Users\Stub61\Desktop' (Get-SystemBekannterOrdner -Art Desktop) 'Desktop aus dem Helfer, ohne \ am Ende'
        Assert-WaechterGleichExakt ($profil + '\AppData\Roaming') (Get-SystemBekannterOrdner -Art AppData) 'Helfer ohne Wert: Standardort unter dem Profil'
        Assert-WaechterGleichExakt ($profil + '\AppData\Local\Temp') (Get-SystemBekannterOrdner -Art Temp) 'Temp: Standardort'
        Assert-WaechterGleichExakt ($profil + '\Documents') (Get-SystemBekannterOrdner -Art Dokumente) 'Dokumente: Standardort'
        $beide = Get-SystemOrdnerBeide -Art Desktop
        Assert-WaechterGleich 2 $beide.Count ('Desktop weicht ab: beide Ordner (' + ($beide -join ' | ') + ')')
        Assert-WaechterGleichExakt 'C:\Users\Stub61\Desktop' ([string]$beide[0]) 'zuerst der Wert aus der Registry'
        Assert-WaechterGleichExakt ([string][Environment]::GetFolderPath('Desktop')).TrimEnd([char]'\') ([string]$beide[1]) 'dann GetFolderPath'
        Assert-WaechterGleich 1 (Get-SystemOrdnerBeide -Art Startup).Count 'gleicher Ordner in anderer Schreibweise: nur einmal'
        Assert-WaechterGleich 1 (Get-SystemOrdnerBeide -Art Programs).Count 'Helfer ohne Wert: nur GetFolderPath'
    }
}

Register-WaechterTest -Gruppe 'System' -Name 'B6 hosts: DataBasePath mit fehlendem Laufwerk, Geraeteform, Netzpfad oder verbotenen Zeichen Hoch mit Grund, Nullbytes nicht auswertbar, Standard still' -Skript {
    $ordner = New-WaechterTestOrdner -Name 'SysPfad'
    try {
        $lw = Get-TestSystemFreiesLaufwerk
        if (-not $lw) { Skip-WaechterTest 'kein freier Laufwerksbuchstabe fuer den Fall Q:\etc' }
        $bankHost = Join-WaechterTestText @('pay', 'pal.com')
        $mitDatei = [System.IO.Path]::Combine($ordner, 'umleitung')
        $hostsMit = Set-TestSystemText -Pfad ([System.IO.Path]::Combine($mitDatei, 'hosts')) -Text ("# Test`r`n203.0.113.5 " + $bankHost + "`r`n")
        $ohne = [System.IO.Path]::Combine($ordner, 'ohne')
        [void][System.IO.Directory]::CreateDirectory($ohne)
        $nullOrdner = [System.IO.Path]::Combine($ordner, 'nullbytes')
        [void][System.IO.Directory]::CreateDirectory($nullOrdner)
        $hostsNull = [System.IO.Path]::Combine($nullOrdner, 'hosts')
        $bytes = [System.Collections.Generic.List[byte]]::new()
        $bytes.AddRange([byte[]]@(0, 0, 0, 0))
        $bytes.AddRange([System.Text.Encoding]::ASCII.GetBytes('203.0.113.5 ' + $bankHost + "`r`n"))
        [System.IO.File]::WriteAllBytes($hostsNull, $bytes.ToArray())
        $etc = (Get-SystemBekannterOrdner -Art Windows) + '\System32\drivers\etc'
        $ord = [System.StringComparison]::Ordinal
        $pruefe = {
            param([string]$Fall, [AllowEmptyString()][string]$Wert)
            $s = New-WaechterTestRegistrySchluessel -Name ('SysHostsPfad\' + $Fall + '\Parameters')
            Set-WaechterTestRegistryWert -Schluessel $s -Name 'DataBasePath' -Wert $Wert -Art ExpandString
            $k = New-TestSystemKontext
            $r = Invoke-TestSystemMitLog { Find-SystemHosts -Kontext $k -Schluessel $s }
            Test-TestSystemAlleGueltig $r.Funde
            $r.Schluessel = $s
            return $r
        }
        $r = & $pruefe 'Laufwerk' ($lw + ':\etc')
        $x = Get-TestSystemFund -Funde $r.Funde -Kategorie 'hosts' -Indikator 'hosts-pfad-umgeleitet'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('nicht-geprueft') -Aktion 'RegistryWert'
        Assert-WaechterGleich $r.Schluessel $x.Aktion.Schluessel 'Aktion.Schluessel'
        Assert-WaechterGleichExakt ($lw + ':\etc\hosts') ([string]$x.Daten.Ziel) ('Ziel bei ' + $lw + ':\etc')
        Assert-WaechterGleichExakt ('das Laufwerk ' + $lw + ': gibt es auf diesem PC nicht') ([string]$x.Daten.Hinweis) ('Grund bei ' + $lw + ':\etc')
        Assert-WaechterWahr ($x.Beschreibung.IndexOf('nicht ausgewertet', $ord) -ge 0) ('Text: ' + $x.Beschreibung)
        Assert-WaechterGleich 1 $r.Funde.Count ($lw + ':\etc: nur der Speicherort')
        Assert-WaechterGleich 0 $r.Warnungen.Count ('keine Warnung: ' + ($r.Warnungen -join ' | '))
        $r = & $pruefe 'Geraet' ('\\.\' + $mitDatei)
        $x = Get-TestSystemFund -Funde $r.Funde -Kategorie 'hosts' -Indikator 'hosts-pfad-umgeleitet'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Aktion 'RegistryWert'
        Assert-TestSystemKeinFund -Funde @($x) -Indikator 'nicht-geprueft' -Nachricht 'Geraeteform: die Datei wurde gelesen'
        Assert-WaechterWahr ($x.Beschreibung.IndexOf('mitgeprueft', $ord) -ge 0) ('Text: ' + $x.Beschreibung)
        $y = Get-TestSystemFund -Funde $r.Funde -Kategorie 'hosts' -Name $bankHost
        Assert-TestSystemFund -Fund $y -Schwere 'Hoch' -Indikatoren @('hosts-umleitung') -Aktion 'DateiBereinigen'
        Assert-WaechterGleich $hostsMit ([string]$y.Ort) 'Ort: geprueft und normiert, nicht die Geraeteform'
        Assert-WaechterGleich $hostsMit ([string]$y.Aktion.Pfad) 'Aktion.Pfad: geprueft und normiert'
        Assert-WaechterGleich 2 $r.Funde.Count 'Geraeteform: Speicherort und Umleitung'
        Assert-WaechterGleich 0 $r.Warnungen.Count ('keine Warnung: ' + ($r.Warnungen -join ' | '))
        $r = & $pruefe 'EtcGeraet' ('\\.\' + $etc)
        $x = Get-TestSystemFund -Funde $r.Funde -Kategorie 'hosts' -Indikator 'hosts-pfad-umgeleitet'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Aktion 'RegistryWert'
        Assert-TestSystemKeinFund -Funde @($x) -Indikator 'netzwerkpfad' -Nachricht 'Geraeteform ist lokal'
        if ([System.IO.File]::Exists($etc + '\hosts')) { Assert-WaechterWahr ($x.Beschreibung.IndexOf('mitgeprueft', $ord) -ge 0) ('echte hosts-Datei mitgeprueft: ' + $x.Beschreibung) }
        $r = & $pruefe 'Ohne' $ohne
        $x = Get-TestSystemFund -Funde $r.Funde -Kategorie 'hosts' -Indikator 'hosts-pfad-umgeleitet'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('nicht-geprueft')
        Assert-WaechterGleichExakt 'die Datei gibt es dort nicht' ([string]$x.Daten.Hinweis) 'Grund: keine hosts-Datei im Ordner'
        Assert-WaechterGleich 1 $r.Funde.Count 'Ordner ohne Datei: nur der Speicherort'
        $r = & $pruefe 'Nullbytes' $nullOrdner
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $r.Funde -Kategorie 'hosts' -Indikator 'hosts-pfad-umgeleitet') -Schwere 'Hoch'
        $y = Get-TestSystemFund -Funde $r.Funde -Kategorie 'hosts' -Name 'Inhalt'
        Assert-TestSystemFund -Fund $y -Schwere 'Mittel' -Indikatoren @('nicht-geprueft')
        Assert-WaechterGleichExakt 'hosts-Datei nicht auswertbar' ([string]$y.Titel) 'Titel'
        Assert-WaechterGleichExakt 'sie enthaelt Nullbytes wie eine Programmdatei' ([string]$y.Daten.Hinweis) 'Grund: Nullbytes'
        Assert-WaechterGleich $hostsNull ([string]$y.Ort) 'Ort der unlesbaren Datei'
        Assert-TestSystemKeinFund -Funde $r.Funde -Name $bankHost -Nachricht 'Zeilen hinter Nullbytes'
        Assert-WaechterGleich 2 $r.Funde.Count 'Nullbytes: Speicherort und nicht auswertbar'
        foreach ($fall in @(
                @('Variable', '%ProgramData%\etc', 'der Wert enthaelt Umgebungsvariablen, die erst der Windows-Dienst einsetzt'),
                @('Zeichen', ($ordner + '\b054|zeichen'), 'der Pfad enthaelt Zeichen, die Windows in Namen nicht erlaubt'),
                @('Leer', '', 'der Wert ist leer'))) {
            $r = & $pruefe $fall[0] $fall[1]
            $x = Get-TestSystemFund -Funde $r.Funde -Kategorie 'hosts' -Indikator 'hosts-pfad-umgeleitet'
            Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('nicht-geprueft') -Aktion 'RegistryWert'
            Assert-WaechterGleichExakt $fall[2] ([string]$x.Daten.Hinweis) ('Grund: ' + $fall[0])
            Assert-WaechterGleichExakt '' ([string]$x.Daten.Ziel) ('kein Ziel: ' + $fall[0])
            Assert-WaechterGleich 1 $r.Funde.Count ('nur der Speicherort: ' + $fall[0])
            Assert-WaechterGleich 0 $r.Warnungen.Count ('keine Warnung (' + $fall[0] + '): ' + ($r.Warnungen -join ' | '))
        }
        $r = & $pruefe 'Netz' '\\203.0.113.10\freigabe\etc'
        $x = Get-TestSystemFund -Funde $r.Funde -Kategorie 'hosts' -Indikator 'hosts-pfad-umgeleitet'
        Assert-TestSystemFund -Fund $x -Schwere 'Hoch' -Indikatoren @('netzwerkpfad', 'nicht-geprueft')
        Assert-WaechterWahr ($x.Beschreibung.IndexOf('nicht geoeffnet', $ord) -ge 0) ('Text: ' + $x.Beschreibung)
        Assert-WaechterGleich 1 $r.Funde.Count 'Netzpfad: nur der Speicherort'
        foreach ($fall in @(@('Standard1', '%SystemRoot%\System32\drivers\etc'), @('Standard2', '%windir%\system32\drivers\etc\'), @('Standard3', $etc))) {
            $r = & $pruefe $fall[0] $fall[1]
            Assert-TestSystemKeinFund -Funde $r.Funde -Indikator 'hosts-pfad-umgeleitet' -Nachricht ('Standardform ' + $fall[1])
        }
    } finally { Remove-WaechterTestOrdner -Pfad $ordner }
}

Register-WaechterTest -Gruppe 'System' -Name 'Invoke-WaechterSystem: Q:\etc und eine werfende B6-Quelle kosten nur B6, alle spaeteren Quellen laufen (auch wenn Invoke-WaechterPruefung nicht faengt)' -Skript {
    $fehlerVorher = $script:WaechterPruefFehler.Count
    try {
        $lw = Get-TestSystemFreiesLaufwerk
        if (-not $lw) { Skip-WaechterTest 'kein freier Laufwerksbuchstabe fuer den Fall Q:\etc' }
        $__tsHostsSchluessel = New-WaechterTestRegistrySchluessel -Name 'SysHostsPfadLauf\Parameters'
        Set-WaechterTestRegistryWert -Schluessel $__tsHostsSchluessel -Name 'DataBasePath' -Wert ($lw + ':\etc') -Art ExpandString
        $__tsQuellen = [System.Collections.Generic.List[string]]::new()
        $__tsB6Wirft = $false
        $__tsHostsEcht = ${function:Find-SystemHosts}
        function Get-SystemDefenderDaten { $__tsQuellen.Add('Get-SystemDefenderDaten'); return (Get-SystemDefenderLeer) }
        function Get-SystemEreignisDaten { $__tsQuellen.Add('Get-SystemEreignisDaten'); return @{ Defender = @(); System = @(); PowerShell = @(); Security = @(); Fehler = @{} } }
        function Get-SystemDefenderNamen { $__tsQuellen.Add('Get-SystemDefenderNamen') }
        function Get-SystemDefenderAenderungen { $__tsQuellen.Add('Get-SystemDefenderAenderungen') }
        function Find-SystemDefenderBewertung { $__tsQuellen.Add('Find-SystemDefenderBewertung') }
        function Find-SystemDefenderRichtlinien { $__tsQuellen.Add('Find-SystemDefenderRichtlinien') }
        function Find-SystemDefenderVerlauf { $__tsQuellen.Add('Find-SystemDefenderVerlauf') }
        function Find-SystemProzesse { $__tsQuellen.Add('Find-SystemProzesse') }
        function Find-SystemGetarnteDateien { $__tsQuellen.Add('Find-SystemGetarnteDateien') }
        function Find-SystemDllSideloading { $__tsQuellen.Add('Find-SystemDllSideloading') }
        function Find-SystemHosts {
            param([psobject]$Kontext)
            $__tsQuellen.Add('Find-SystemHosts')
            if ($__tsB6Wirft) { throw 'Testfehler B6 (absichtlich)' }
            & $__tsHostsEcht -Kontext $Kontext -Schluessel $__tsHostsSchluessel
        }
        function Find-SystemProxy { $__tsQuellen.Add('Find-SystemProxy') }
        function Find-SystemFirewall { $__tsQuellen.Add('Find-SystemFirewall') }
        function Find-SystemBrowserRichtlinien { $__tsQuellen.Add('Find-SystemBrowserRichtlinien') }
        function Find-SystemFirefoxRichtlinien { $__tsQuellen.Add('Find-SystemFirefoxRichtlinien') }
        function Find-SystemBrowserVerknuepfungen { $__tsQuellen.Add('Find-SystemBrowserVerknuepfungen') }
        function Find-SystemErweiterungen { $__tsQuellen.Add('Find-SystemErweiterungen') }
        function Find-SystemDiscordBewertung { $__tsQuellen.Add('Find-SystemDiscordBewertung') }
        function Find-SystemEreignisBewertung { $__tsQuellen.Add('Find-SystemEreignisBewertung') }
        function Get-SystemTreiberDaten { $__tsQuellen.Add('Get-SystemTreiberDaten'); return @{} }
        function Find-SystemTreiberBewertung { $__tsQuellen.Add('Find-SystemTreiberBewertung') }
        function Find-SystemSkriptSchutz { $__tsQuellen.Add('Find-SystemSkriptSchutz') }
        function Find-SystemKonten { $__tsQuellen.Add('Find-SystemKonten') }
        function Find-SystemZertifikate { $__tsQuellen.Add('Find-SystemZertifikate') }
        function Find-SystemFernwartung {
            $__tsQuellen.Add('Find-SystemFernwartung')
            New-WaechterFund -Modul System -Kategorie 'Fernwartung' -Schwere 'Info' -Titel 'Testfund der letzten Quelle' -Beschreibung 'Nur fuer den Test.' `
                -Ort 'WaechterTest' -Name 'WaechterTestLetzte' -Wert '' -Empfehlung 'Keine Aktion noetig.'
        }
        $erwartet = (@('Get-SystemDefenderDaten', 'Get-SystemEreignisDaten', 'Get-SystemDefenderNamen', 'Get-SystemDefenderAenderungen',
                'Find-SystemDefenderBewertung', 'Find-SystemDefenderRichtlinien', 'Find-SystemDefenderVerlauf', 'Find-SystemProzesse',
                'Find-SystemGetarnteDateien', 'Find-SystemDllSideloading', 'Find-SystemHosts', 'Find-SystemProxy', 'Find-SystemFirewall',
                'Find-SystemBrowserRichtlinien', 'Find-SystemFirefoxRichtlinien', 'Find-SystemBrowserVerknuepfungen', 'Find-SystemErweiterungen',
                'Find-SystemDiscordBewertung', 'Find-SystemEreignisBewertung', 'Get-SystemTreiberDaten', 'Find-SystemTreiberBewertung',
                'Find-SystemSkriptSchutz', 'Find-SystemKonten', 'Find-SystemZertifikate', 'Find-SystemFernwartung') -join ',')
        $k = New-TestSystemKontext
        $r = Invoke-TestSystemMitLog { Invoke-WaechterSystem -Kontext $k }
        Test-TestSystemAlleGueltig $r.Funde
        Assert-WaechterGleichExakt $erwartet ($__tsQuellen.ToArray() -join ',') ($lw + ':\etc: alle Quellen in Reihenfolge')
        Assert-TestSystemFund -Fund (Get-TestSystemFund -Funde $r.Funde -Kategorie 'hosts' -Indikator 'hosts-pfad-umgeleitet') -Schwere 'Hoch' -Indikatoren @('nicht-geprueft')
        [void](Get-TestSystemFund -Funde $r.Funde -Kategorie 'Fernwartung' -Name 'WaechterTestLetzte')
        Assert-WaechterGleich 0 $r.Warnungen.Count ('keine Warnung: ' + ($r.Warnungen -join ' | '))
        Assert-WaechterGleich $fehlerVorher $script:WaechterPruefFehler.Count 'keine abgebrochene Pruefung'
        $__tsQuellen.Clear(); $__tsB6Wirft = $true
        $k = New-TestSystemKontext
        $r = Invoke-TestSystemMitLog { Invoke-WaechterSystem -Kontext $k }
        Assert-WaechterGleichExakt $erwartet ($__tsQuellen.ToArray() -join ',') 'B6 wirft: alle spaeteren Quellen laufen'
        Assert-TestSystemKeinFund -Funde $r.Funde -Kategorie 'hosts' -Nachricht 'B6 wirft vor jedem Fund'
        [void](Get-TestSystemFund -Funde $r.Funde -Kategorie 'Fernwartung' -Name 'WaechterTestLetzte')
        Assert-WaechterWahr (Test-TestSystemWarnung $r.Warnungen @('B6 hosts', 'Testfehler B6')) ('Warnung: ' + ($r.Warnungen -join ' | '))
        Assert-WaechterGleich ($fehlerVorher + 1) $script:WaechterPruefFehler.Count 'genau eine abgebrochene Pruefung'
        Assert-WaechterGleichExakt 'B6 hosts' ([string]$script:WaechterPruefFehler[$script:WaechterPruefFehler.Count - 1].Pruefung) 'abgebrochen ist B6'
        $__tsQuellen.Clear()
        $k = New-TestSystemKontext
        $r = & {
            function Invoke-WaechterPruefung { param([string]$Pruefung, [scriptblock]$Block) & $Block }
            Invoke-TestSystemMitLog { Invoke-WaechterSystem -Kontext $k }
        }
        Assert-WaechterGleichExakt $erwartet ($__tsQuellen.ToArray() -join ',') 'ohne try in Invoke-WaechterPruefung: alle spaeteren Quellen laufen'
        [void](Get-TestSystemFund -Funde $r.Funde -Kategorie 'Fernwartung' -Name 'WaechterTestLetzte')
        Assert-WaechterWahr (Test-TestSystemWarnung $r.Warnungen @('B6 hosts', 'Testfehler B6')) ('Warnung: ' + ($r.Warnungen -join ' | '))
    } finally {
        while ($script:WaechterPruefFehler.Count -gt $fehlerVorher) { $script:WaechterPruefFehler.RemoveAt($script:WaechterPruefFehler.Count - 1) }
    }
}

Register-WaechterTest -Gruppe 'System' -Name 'Echter Lauf (-Schnell und normal): Laufzeit, Vertrag, eindeutige Ids, bekannte Programme hoechstens Info' -Skript {
    $fehlerVorher = $script:WaechterPruefFehler.Count
    $anyDesk = $false
    foreach ($p in @((Get-SystemBekannterOrdner -Art Programme86), (Get-SystemBekannterOrdner -Art Programme))) { if ($p -and [System.IO.File]::Exists(([System.IO.Path]::Combine($p, 'AnyDesk\AnyDesk.exe')))) { $anyDesk = $true } }
    $laeufe = @(@('Schnell', $true, 25000), @('normal', $false, 60000))
    foreach ($lauf in $laeufe) {
        $k = New-WaechterKontext -Modus Scan -Schnell:([bool]$lauf[1]) -KeineFragen
        $uhr = [System.Diagnostics.Stopwatch]::StartNew()
        $f = Get-TestSystemFunde { Invoke-WaechterSystem -Kontext $k }
        $ms = $uhr.ElapsedMilliseconds
        Assert-WaechterWahr ($ms -lt [int]$lauf[2] * $script:TestZeitfaktor) ('Laufzeit ' + $lauf[0] + ': ' + $ms + ' ms (Ziel unter ' + ([int]$lauf[2] * $script:TestZeitfaktor) + ' ms)')
        $ids = [System.Collections.Generic.HashSet[string]]::new()
        $anyDeskFund = $false
        foreach ($x in $f) {
            Assert-WaechterFund -Fund $x -Modul 'System'
            Assert-WaechterWahr ($ids.Add([string]$x.Id)) ('doppelte Id ' + $x.Id)
            if ($x.Kategorie -eq 'Fernwartung' -and $x.Titel -match 'AnyDesk$') {
                $anyDeskFund = $true
                Assert-WaechterGleich 'Info' $x.Schwere ('AnyDesk (signiert) im Lauf ' + $lauf[0])
            }
            if ($x.Kategorie -eq 'Prozess' -and [string]$x.Name -ieq 'claude.exe') { Assert-WaechterGleich 'Info' $x.Schwere 'Claude-App' }
        }
        if ($anyDesk) { Assert-WaechterWahr $anyDeskFund ('installiertes AnyDesk wird als Fernwartung gemeldet (Lauf ' + $lauf[0] + ')') }
    }
    $neu = [System.Collections.Generic.List[string]]::new()
    for ($i = $fehlerVorher; $i -lt $script:WaechterPruefFehler.Count; $i++) { $neu.Add(([string]$script:WaechterPruefFehler[$i].Pruefung + ': ' + [string]$script:WaechterPruefFehler[$i].Fehler)) }
    Assert-WaechterGleich 0 $neu.Count ('abgebrochene Einzelpruefungen: ' + ($neu.ToArray() -join ' | '))
}
