$script:WaechterNtOk = 0
$script:WaechterNtPufferUeberlauf = -2147483643
$script:WaechterNtPufferZuKlein = -1073741789
$script:WaechterNtKeineWeiteren = -2147483622
$script:WaechterNtNameFehlt = -1073741772
$script:WaechterNativVersuche = 4
$script:WaechterNativMaxNameBytes = 65534

function script:New-WaechterNativTyp {
    $asm = [AppDomain]::CurrentDomain.DefineDynamicAssembly([System.Reflection.AssemblyName]::new('WaechterNativ'), [System.Reflection.Emit.AssemblyBuilderAccess]::Run)
    $mod = $asm.DefineDynamicModule('WaechterNativ')
    $tb = $mod.DefineType('WaechterNativ.Aufrufe', [System.Reflection.TypeAttributes]'Public, Sealed, Abstract')
    $attr = [System.Reflection.MethodAttributes]'Public, Static, PinvokeImpl, HideBySig'
    $nt = 'nt' + 'dll.dll'; $adv = 'adv' + 'api32.dll'; $psapi = 'ps' + 'api.dll'; $kern = 'kern' + 'el32.dll'
    $h = [Microsoft.Win32.SafeHandles.SafeRegistryHandle]; $u = [uint32]; $uRef = [uint32].MakeByRefType(); $z = [IntPtr]; $b = [byte[]]
    $defs = @(
        @('SchluesselInfo', $nt, ('Nt' + 'Query' + 'Key'), [int], [Type[]]@($h, $u, $b, $u, $uRef)),
        @('WertNachIndex', $nt, ('Nt' + 'Enumerate' + 'Value' + 'Key'), [int], [Type[]]@($h, $u, $u, $b, $u, $uRef)),
        @('WertNachName', $nt, ('Nt' + 'Query' + 'Value' + 'Key'), [int], [Type[]]@($h, $b, $u, $b, $u, $uRef)),
        @('SchluesselZeit', $adv, ('Reg' + 'Query' + 'Info' + 'Key' + 'W'), [int], [Type[]]@($h, $z, $z, $z, $z, $z, $z, $z, $z, $z, $z, [long].MakeByRefType())),
        @('TreiberBasen', $psapi, ('Enum' + 'Device' + 'Drivers'), [bool], [Type[]]@([IntPtr[]], $u, $uRef)),
        @('TreiberName', $psapi, ('Get' + 'Device' + 'Driver' + 'File' + 'Name' + 'W'), $u, [Type[]]@($z, $b, $u)),
        @('GeraetZiel', $kern, ('Query' + 'Dos' + 'Device' + 'W'), $u, [Type[]]@([string], $b, $u)),
        @('EintragSuchen', $kern, ('Find' + 'First' + 'File' + 'Ex' + 'W'), $z, [Type[]]@([string], [int], $b, [int], $z, $u)),
        @('SucheSchliessen', $kern, ('Find' + 'Close'), [bool], [Type[]]@($z)))
    foreach ($d in $defs) {
        $mb = $tb.DefinePInvokeMethod([string]$d[0], [string]$d[1], [string]$d[2], $attr, [System.Reflection.CallingConventions]::Standard,
            [Type]$d[3], [Type[]]$d[4], [System.Runtime.InteropServices.CallingConvention]::Winapi, [System.Runtime.InteropServices.CharSet]::Unicode)
        $mb.SetImplementationFlags([System.Reflection.MethodImplAttributes]::PreserveSig)
    }
    $sfh = [Microsoft.Win32.SafeHandles.SafeFileHandle]
    $imp = [System.Runtime.InteropServices.DllImportAttribute]
    $felder = [System.Reflection.FieldInfo[]]@($imp.GetField('EntryPoint'), $imp.GetField('CharSet'), $imp.GetField('CallingConvention'), $imp.GetField('SetLastError'))
    $loeschen = @(
        @('DateiOeffnen', $kern, ('Create' + 'File' + 'W'), $sfh, [Type[]]@([string], $u, $u, $z, $u, $u, $z)),
        @('DateiInfoLesen', $kern, ('Get' + 'File' + 'Information' + 'By' + 'Handle'), [bool], [Type[]]@($sfh, $b)),
        @('DateiInfoSetzen', $kern, ('Set' + 'File' + 'Information' + 'By' + 'Handle'), [bool], [Type[]]@($sfh, [int], $b, $u)))
    foreach ($d in $loeschen) {
        $mb = $tb.DefineMethod([string]$d[0], $attr, [Type]$d[3], [Type[]]$d[4])
        $mb.SetCustomAttribute([System.Reflection.Emit.CustomAttributeBuilder]::new($imp.GetConstructor([Type[]]@([string])), [object[]]@([string]$d[1]), $felder,
            [object[]]@([string]$d[2], [System.Runtime.InteropServices.CharSet]::Unicode, [System.Runtime.InteropServices.CallingConvention]::Winapi, $true)))
        $mb.SetImplementationFlags([System.Reflection.MethodImplAttributes]::PreserveSig)
    }
    return $tb.CreateType()
}

function script:Test-WaechterNativZuKlein {
    param([int]$Status)
    return ($Status -eq $script:WaechterNtPufferUeberlauf -or $Status -eq $script:WaechterNtPufferZuKlein)
}

function script:Get-WaechterNativStatusText {
    param([int]$Status)
    return ('Windows meldet Status 0x' + $Status.ToString('X8', [System.Globalization.CultureInfo]::InvariantCulture))
}

function script:ConvertFrom-WaechterNativUtf16 {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Puffer, [int]$Start, [int]$Laenge)
    if ($Laenge -le 0) { return '' }
    $zeichen = [char[]]::new(($Laenge + 1) -shr 1)
    [System.Buffer]::BlockCopy($Puffer, $Start, $zeichen, 0, $Laenge)
    return [string]::new($zeichen)
}

function script:ConvertTo-WaechterNativUtf16 {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text)
    $bytes = [byte[]]::new($Text.Length * 2)
    if ($Text.Length -gt 0) { [System.Buffer]::BlockCopy($Text.ToCharArray(), 0, $bytes, 0, $bytes.Length) }
    return , $bytes
}

function script:New-WaechterNativNamensStruktur {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name)
    if ($Name.Length * 2 -gt $script:WaechterNativMaxNameBytes) { throw ('Wertname zu lang (' + $Name.Length + ' Zeichen, hoechstens 32767)') }
    $bytes = ConvertTo-WaechterNativUtf16 -Text $Name
    $griff = [System.Runtime.InteropServices.GCHandle]::Alloc($bytes, [System.Runtime.InteropServices.GCHandleType]::Pinned)
    try {
        $zeiger = [long]0
        if ($bytes.Length -gt 0) { $zeiger = $griff.AddrOfPinnedObject().ToInt64() }
        $laenge = [BitConverter]::GetBytes([uint16]$bytes.Length)
        if ([IntPtr]::Size -eq 8) {
            $s = [byte[]]::new(16)
            [System.Buffer]::BlockCopy([BitConverter]::GetBytes($zeiger), 0, $s, 8, 8)
        } else {
            $s = [byte[]]::new(8)
            [System.Buffer]::BlockCopy([BitConverter]::GetBytes([uint32]$zeiger), 0, $s, 4, 4)
        }
        [System.Buffer]::BlockCopy($laenge, 0, $s, 0, 2)
        [System.Buffer]::BlockCopy($laenge, 0, $s, 2, 2)
        return @{ Struktur = $s; Griff = $griff }
    } catch { $griff.Free(); throw }
}

function script:Open-WaechterNativSchluessel {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad)
    $t = Split-WaechterRegPfad $Pfad
    if ($null -eq $t) { return @{ Schluessel = $null; Fehler = 'kein Registry-Pfad' } }
    if ([bool]$t.Gekuerzt) { return @{ Schluessel = $null; Fehler = 'Registry-Pfad laesst sich nicht exakt oeffnen (erst ohne Leerraum am Rand ein Registry-Pfad)' } }
    $unter = [string]$t.Unterpfad
    if ($unter.IndexOf([char]0) -ge 0 -or $unter.IndexOf('\\', [System.StringComparison]::Ordinal) -ge 0) {
        return @{ Schluessel = $null; Fehler = 'Registry-Pfad laesst sich nicht exakt oeffnen (NUL oder doppelter Trenner im Pfad)' }
    }
    $o = [System.StringComparison]::Ordinal
    $hive = $null
    if ([string]::Equals([string]$t.Hive, 'HKCU', $o)) { $hive = [Microsoft.Win32.RegistryHive]::CurrentUser }
    elseif ([string]::Equals([string]$t.Hive, 'HKLM', $o)) { $hive = [Microsoft.Win32.RegistryHive]::LocalMachine }
    elseif ([string]::Equals([string]$t.Hive, 'HKU', $o)) { $hive = [Microsoft.Win32.RegistryHive]::Users }
    elseif ([string]::Equals([string]$t.Hive, 'HKCR', $o)) { $hive = [Microsoft.Win32.RegistryHive]::ClassesRoot }
    if ($null -eq $hive) { return @{ Schluessel = $null; Fehler = 'kein Registry-Pfad' } }
    $basis = $null
    try {
        $basis = [Microsoft.Win32.RegistryKey]::OpenBaseKey($hive, [Microsoft.Win32.RegistryView]::Registry64)
        $k = $basis.OpenSubKey($unter, [Microsoft.Win32.RegistryKeyPermissionCheck]::ReadSubTree, [System.Security.AccessControl.RegistryRights]::QueryValues)
        return @{ Schluessel = $k; Fehler = $null }
    } catch {
        return @{ Schluessel = $null; Fehler = ('Schluessel nicht lesbar: ' + $_.Exception.Message) }
    } finally { if ($null -ne $basis) { $basis.Close() } }
}

function script:ConvertFrom-WaechterNativRegDaten {
    param([long]$Typ, [Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Daten)
    $n = $Daten.Length
    if ($Typ -eq 1 -or $Typ -eq 2) {
        $s = ConvertFrom-WaechterNativUtf16 -Puffer $Daten -Start 0 -Laenge $n
        if ($s.Length -gt 0 -and [int]$s[$s.Length - 1] -eq 0) { $s = $s.Substring(0, $s.Length - 1) }
        return $s
    }
    if ($Typ -eq 7) {
        $s = ConvertFrom-WaechterNativUtf16 -Puffer $Daten -Start 0 -Laenge $n
        if ($s.Length -gt 0 -and [int]$s[$s.Length - 1] -ne 0) { $s = $s + [char]0 }
        $teile = [System.Collections.Generic.List[string]]::new()
        $pos = 0
        while ($pos -lt $s.Length) {
            $nul = $s.IndexOf([char]0, $pos)
            if ($nul -gt $pos) { $teile.Add($s.Substring($pos, $nul - $pos)) }
            elseif ($nul -ne $s.Length - 1) { $teile.Add('') }
            $pos = $nul + 1
        }
        return , $teile.ToArray()
    }
    if ($Typ -eq 4 -and $n -le 4) {
        $b = [byte[]]::new(4)
        [System.Buffer]::BlockCopy($Daten, 0, $b, 0, $n)
        return [BitConverter]::ToInt32($b, 0)
    }
    if (($Typ -eq 4 -or $Typ -eq 11) -and $n -le 8) {
        $b = [byte[]]::new(8)
        [System.Buffer]::BlockCopy($Daten, 0, $b, 0, $n)
        return [BitConverter]::ToInt64($b, 0)
    }
    return , $Daten
}

function script:New-WaechterNativWertEintrag {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name, [AllowNull()][object]$Typ, [AllowNull()][object]$DatenLaenge,
        [AllowNull()][byte[]]$Daten, [bool]$Gekuerzt)
    $art = 'Unknown'
    if ($null -ne $Typ) {
        if ($Typ -eq 1) { $art = 'String' } elseif ($Typ -eq 2) { $art = 'ExpandString' } elseif ($Typ -eq 3) { $art = 'Binary' }
        elseif ($Typ -eq 4) { $art = 'DWord' } elseif ($Typ -eq 7) { $art = 'MultiString' } elseif ($Typ -eq 11) { $art = 'QWord' }
        elseif ($Typ -eq 0) { $art = 'None' }
    }
    $wert = $null
    if ($null -ne $Daten -and $null -ne $Typ) { $wert = ConvertFrom-WaechterNativRegDaten -Typ ([long]$Typ) -Daten $Daten }
    return [pscustomobject]@{
        Name = $Name; Anzeige = (ConvertTo-WaechterAnzeigeText $Name); HatNul = ($Name.IndexOf([char]0) -ge 0); Typ = $Typ; Art = $art
        DatenLaenge = $DatenLaenge; Gekuerzt = $Gekuerzt; Daten = $Daten; Wert = $wert
    }
}

function script:New-WaechterNativLesung {
    param([bool]$Ende, [AllowNull()][object]$Eintrag, [AllowNull()][object]$Fehler, [bool]$Abbruch)
    return @{ Ende = $Ende; Eintrag = $Eintrag; Fehler = $Fehler; Abbruch = $Abbruch }
}

function script:Read-WaechterNativWertKopf {
    param([Parameter(Mandatory = $true)][Microsoft.Win32.SafeHandles.SafeRegistryHandle]$Handle, [int]$Index, [switch]$MitLaenge)
    $typ = $script:WaechterNativTyp
    $groesse = 512
    $puffer = $null; $noetig = [uint32]0; $st = 0
    for ($versuch = 0; $versuch -lt $script:WaechterNativVersuche; $versuch++) {
        $puffer = [byte[]]::new($groesse)
        $noetig = [uint32]0
        $st = [int]$typ::WertNachIndex($Handle, [uint32]$Index, [uint32]0, $puffer, [uint32]$puffer.Length, [ref]$noetig)
        if ($st -eq $script:WaechterNtOk -or $st -eq $script:WaechterNtKeineWeiteren) { break }
        if (-not (Test-WaechterNativZuKlein $st)) { return (New-WaechterNativLesung -Fehler (Get-WaechterNativStatusText $st) -Abbruch $true) }
        if ([long]$noetig -le $groesse -or [long]$noetig -gt 12 + $script:WaechterNativMaxNameBytes) { return (New-WaechterNativLesung -Fehler ('unerwartete Groessenangabe (' + $noetig + ' Byte)')) }
        $groesse = [int]$noetig
    }
    if ($st -eq $script:WaechterNtKeineWeiteren) { return (New-WaechterNativLesung -Ende $true) }
    if ($st -ne $script:WaechterNtOk) { return (New-WaechterNativLesung -Fehler 'der Wert aendert sich laufend (Puffer reicht nach 4 Versuchen nicht)') }
    $laenge = [long]$noetig
    if ($laenge -lt 12 -or $laenge -gt $puffer.Length) { return (New-WaechterNativLesung -Fehler 'unerwartete Antwort (Kopf)') }
    $wertTyp = [long][BitConverter]::ToUInt32($puffer, 4)
    $nameLaenge = [long][BitConverter]::ToUInt32($puffer, 8)
    if (($nameLaenge % 2) -ne 0 -or 12 + $nameLaenge -gt $laenge) { return (New-WaechterNativLesung -Fehler 'unerwartete Antwort (Namenslaenge)') }
    $name = ConvertFrom-WaechterNativUtf16 -Puffer $puffer -Start 12 -Laenge ([int]$nameLaenge)
    if (-not $MitLaenge) { return (New-WaechterNativLesung -Eintrag (New-WaechterNativWertEintrag -Name $name -Typ $wertTyp -DatenLaenge $null -Daten $null -Gekuerzt $false)) }
    $kopf = [byte[]]::new(16)
    $n2 = [uint32]0
    $st2 = [int]$typ::WertNachIndex($Handle, [uint32]$Index, [uint32]2, $kopf, [uint32]$kopf.Length, [ref]$n2)
    $datenLaenge = $null
    if ($st2 -eq $script:WaechterNtOk) { $datenLaenge = [long][BitConverter]::ToUInt32($kopf, 8) }
    elseif ((Test-WaechterNativZuKlein $st2) -and [long]$n2 -ge 12) { $datenLaenge = [long]$n2 - 12 }
    return (New-WaechterNativLesung -Eintrag (New-WaechterNativWertEintrag -Name $name -Typ $wertTyp -DatenLaenge $datenLaenge -Daten $null -Gekuerzt $true))
}

function script:Read-WaechterNativWertNachIndex {
    param([Parameter(Mandatory = $true)][Microsoft.Win32.SafeHandles.SafeRegistryHandle]$Handle, [int]$Index, [switch]$NurNamen, [int]$MaxDaten = 0)
    if ($NurNamen) { return (Read-WaechterNativWertKopf -Handle $Handle -Index $Index) }
    $typ = $script:WaechterNativTyp
    $grenze = [long]24 + $script:WaechterNativMaxNameBytes + [Math]::Max(0, $MaxDaten)
    $groesse = [int][Math]::Min([long]4096, $grenze)
    $puffer = $null; $noetig = [uint32]0; $st = 0
    for ($versuch = 0; $versuch -lt $script:WaechterNativVersuche; $versuch++) {
        $puffer = [byte[]]::new($groesse)
        $noetig = [uint32]0
        $st = [int]$typ::WertNachIndex($Handle, [uint32]$Index, [uint32]1, $puffer, [uint32]$puffer.Length, [ref]$noetig)
        if ($st -eq $script:WaechterNtOk -or $st -eq $script:WaechterNtKeineWeiteren) { break }
        if (-not (Test-WaechterNativZuKlein $st)) { return (New-WaechterNativLesung -Fehler (Get-WaechterNativStatusText $st) -Abbruch $true) }
        if ([long]$noetig -le $groesse) { return (New-WaechterNativLesung -Fehler ('unerwartete Groessenangabe (' + $noetig + ' Byte)')) }
        if ([long]$noetig -gt $grenze) { return (Read-WaechterNativWertKopf -Handle $Handle -Index $Index -MitLaenge) }
        $groesse = [int]$noetig
    }
    if ($st -eq $script:WaechterNtKeineWeiteren) { return (New-WaechterNativLesung -Ende $true) }
    if ($st -ne $script:WaechterNtOk) { return (New-WaechterNativLesung -Fehler 'der Wert aendert sich laufend (Puffer reicht nach 4 Versuchen nicht)') }
    $laenge = [long]$noetig
    if ($laenge -lt 20 -or $laenge -gt $puffer.Length) { return (New-WaechterNativLesung -Fehler 'unerwartete Antwort (Kopf)') }
    $wertTyp = [long][BitConverter]::ToUInt32($puffer, 4)
    $datenStart = [long][BitConverter]::ToUInt32($puffer, 8)
    $datenLaenge = [long][BitConverter]::ToUInt32($puffer, 12)
    $nameLaenge = [long][BitConverter]::ToUInt32($puffer, 16)
    if (($nameLaenge % 2) -ne 0 -or 20 + $nameLaenge -gt $laenge) { return (New-WaechterNativLesung -Fehler 'unerwartete Antwort (Namenslaenge)') }
    if ($datenLaenge -gt 0 -and ($datenStart -lt 20 + $nameLaenge -or $datenStart + $datenLaenge -gt $laenge)) { return (New-WaechterNativLesung -Fehler 'unerwartete Antwort (Datenbereich)') }
    $name = ConvertFrom-WaechterNativUtf16 -Puffer $puffer -Start 20 -Laenge ([int]$nameLaenge)
    if ($datenLaenge -gt $MaxDaten) {
        return (New-WaechterNativLesung -Eintrag (New-WaechterNativWertEintrag -Name $name -Typ $wertTyp -DatenLaenge $datenLaenge -Daten $null -Gekuerzt $true))
    }
    $daten = [byte[]]::new([int]$datenLaenge)
    if ($datenLaenge -gt 0) { [System.Buffer]::BlockCopy($puffer, [int]$datenStart, $daten, 0, [int]$datenLaenge) }
    return (New-WaechterNativLesung -Eintrag (New-WaechterNativWertEintrag -Name $name -Typ $wertTyp -DatenLaenge $datenLaenge -Daten $daten -Gekuerzt $false))
}

function script:Get-WaechterNativRegWerte {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad, [switch]$NurNamen, [int]$MaxAnzahl = 65536,
        [int]$MaxDaten = 1048576, [long]$MaxGesamt = 67108864)
    $erg = [pscustomobject]@{ Vorhanden = $false; Vollstaendig = $false; Werte = [object[]]@(); Fehler = $null }
    $o = Open-WaechterNativSchluessel -Pfad $Pfad
    if ($null -eq $o.Schluessel) { $erg.Fehler = $o.Fehler; return $erg }
    $erg.Vorhanden = $true
    $liste = [System.Collections.Generic.List[object]]::new()
    $rest = $MaxGesamt
    $vollstaendig = $true
    try {
        $h = $o.Schluessel.Handle
        for ($index = 0; ; $index++) {
            if ($index -ge $MaxAnzahl) {
                $probe = Read-WaechterNativWertKopf -Handle $h -Index $index
                if (-not $probe.Ende) { $vollstaendig = $false; $erg.Fehler = ('mehr als ' + $MaxAnzahl + ' Werte, die weiteren wurden nicht gelesen') }
                break
            }
            $grenze = [long]$MaxDaten
            if ($rest -lt $grenze) { $grenze = [Math]::Max([long]0, $rest) }
            $r = Read-WaechterNativWertNachIndex -Handle $h -Index $index -NurNamen:$NurNamen -MaxDaten ([int]$grenze)
            if ($r.Ende) { break }
            if ($null -ne $r.Fehler) {
                $vollstaendig = $false
                if ($null -eq $erg.Fehler) { $erg.Fehler = ('Wert Nr. ' + $index + ': ' + $r.Fehler) }
                if ($r.Abbruch) { break }
                continue
            }
            $liste.Add($r.Eintrag)
            if ($null -ne $r.Eintrag.Daten) { $rest -= $r.Eintrag.Daten.Length }
        }
    } finally { $o.Schluessel.Close() }
    $erg.Werte = $liste.ToArray()
    $erg.Vollstaendig = $vollstaendig
    return $erg
}

function script:Get-WaechterNativRegWert {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Name,
        [int]$MaxDaten = 1048576)
    $erg = [pscustomobject]@{
        Vorhanden = $false; Gefunden = $false; Fehler = $null; Name = $Name; Anzeige = (ConvertTo-WaechterAnzeigeText $Name)
        HatNul = ($Name.IndexOf([char]0) -ge 0); Typ = $null; Art = $null; DatenLaenge = $null; Gekuerzt = $false; Daten = $null; Wert = $null
    }
    if ($Name.Length * 2 -gt $script:WaechterNativMaxNameBytes) { $erg.Fehler = ('Wertname zu lang (' + $Name.Length + ' Zeichen, hoechstens 32767)'); return $erg }
    if ($Name.Length -gt 0 -and [int]$Name[$Name.Length - 1] -eq 0) {
        $erg.Fehler = 'Wertname endet mit NUL: Windows wuerde einen anderen Wert lesen (Daten aus der Aufzaehlung nehmen)'; return $erg
    }
    $o = Open-WaechterNativSchluessel -Pfad $Pfad
    if ($null -eq $o.Schluessel) { $erg.Fehler = $o.Fehler; return $erg }
    $erg.Vorhanden = $true
    $typ = $script:WaechterNativTyp
    $us = $null
    try {
        $us = New-WaechterNativNamensStruktur -Name $Name
        $h = $o.Schluessel.Handle
        $grenze = [long]12 + [Math]::Max(0, $MaxDaten)
        $groesse = [int][Math]::Min([long]4096, $grenze)
        $puffer = $null; $noetig = [uint32]0; $st = 0
        $gross = $false
        for ($versuch = 0; $versuch -lt $script:WaechterNativVersuche; $versuch++) {
            $puffer = [byte[]]::new($groesse)
            $noetig = [uint32]0
            $st = [int]$typ::WertNachName($h, $us.Struktur, [uint32]2, $puffer, [uint32]$puffer.Length, [ref]$noetig)
            if ($st -eq $script:WaechterNtOk -or $st -eq $script:WaechterNtNameFehlt) { break }
            if (-not (Test-WaechterNativZuKlein $st)) { $erg.Fehler = (Get-WaechterNativStatusText $st); return $erg }
            if ([long]$noetig -le $groesse) { $erg.Fehler = ('unerwartete Groessenangabe (' + $noetig + ' Byte)'); return $erg }
            if ([long]$noetig -gt $grenze) { $gross = $true; break }
            $groesse = [int]$noetig
        }
        if ($st -eq $script:WaechterNtNameFehlt) { return $erg }
        $e = $null
        if ($gross) {
            $kopf = [byte[]]::new(12 + $Name.Length * 2 + 16)
            $n2 = [uint32]0
            $wertTyp = $null
            $st2 = [int]$typ::WertNachName($h, $us.Struktur, [uint32]0, $kopf, [uint32]$kopf.Length, [ref]$n2)
            if ($st2 -eq $script:WaechterNtOk -and [long]$n2 -ge 12) { $wertTyp = [long][BitConverter]::ToUInt32($kopf, 4) }
            $e = New-WaechterNativWertEintrag -Name $Name -Typ $wertTyp -DatenLaenge ([long]$noetig - 12) -Daten $null -Gekuerzt $true
        } elseif ($st -ne $script:WaechterNtOk) {
            $erg.Fehler = 'der Wert aendert sich laufend (Puffer reicht nach 4 Versuchen nicht)'; return $erg
        } else {
            $laenge = [long]$noetig
            if ($laenge -lt 12 -or $laenge -gt $puffer.Length) { $erg.Fehler = 'unerwartete Antwort (Kopf)'; return $erg }
            $wertTyp = [long][BitConverter]::ToUInt32($puffer, 4)
            $datenLaenge = [long][BitConverter]::ToUInt32($puffer, 8)
            if (12 + $datenLaenge -gt $laenge) { $erg.Fehler = 'unerwartete Antwort (Datenbereich)'; return $erg }
            $daten = [byte[]]::new([int]$datenLaenge)
            if ($datenLaenge -gt 0) { [System.Buffer]::BlockCopy($puffer, 12, $daten, 0, [int]$datenLaenge) }
            $gekuerzt = ($datenLaenge -gt $MaxDaten)
            if ($gekuerzt) { $daten = $null }
            $e = New-WaechterNativWertEintrag -Name $Name -Typ $wertTyp -DatenLaenge $datenLaenge -Daten $daten -Gekuerzt $gekuerzt
        }
        $erg.Gefunden = $true
        foreach ($feld in @('Typ', 'Art', 'DatenLaenge', 'Gekuerzt', 'Daten', 'Wert')) { $erg.$feld = $e.$feld }
        return $erg
    } finally {
        if ($null -ne $us) { $us.Griff.Free() }
        $o.Schluessel.Close()
    }
}

function script:Get-WaechterNativRegKernelName {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Pfad)
    $o = Open-WaechterNativSchluessel -Pfad $Pfad
    if ($null -eq $o.Schluessel) { return $null }
    try {
        $typ = $script:WaechterNativTyp
        $groesse = 1024
        for ($versuch = 0; $versuch -lt $script:WaechterNativVersuche; $versuch++) {
            $puffer = [byte[]]::new($groesse)
            $noetig = [uint32]0
            $st = [int]$typ::SchluesselInfo($o.Schluessel.Handle, [uint32]3, $puffer, [uint32]$puffer.Length, [ref]$noetig)
            if ($st -eq $script:WaechterNtOk) {
                $laenge = [long][BitConverter]::ToUInt32($puffer, 0)
                if ($laenge -le 0 -or ($laenge % 2) -ne 0 -or $laenge -gt $puffer.Length - 4) { return $null }
                return (ConvertFrom-WaechterNativUtf16 -Puffer $puffer -Start 4 -Laenge ([int]$laenge))
            }
            if (-not (Test-WaechterNativZuKlein $st) -or [long]$noetig -le $groesse -or [long]$noetig -gt 4 + $script:WaechterNativMaxNameBytes + 2) { return $null }
            $groesse = [int]$noetig
        }
        return $null
    } finally { $o.Schluessel.Close() }
}

function script:Get-WaechterNativRegSchreibzeit {
    param([Parameter(Mandatory = $true)][Microsoft.Win32.RegistryKey]$Schluessel)
    $typ = $script:WaechterNativTyp
    $h = $null
    try { $h = $Schluessel.Handle } catch { $h = $null }
    if ($null -eq $h -or $h.IsInvalid -or $h.IsClosed) { throw 'Schreibzeit des Registry-Schluessels nicht lesbar: der Schluessel ist geschlossen' }
    $name = [string]$Schluessel.Name
    $eigen = ($name.Length -gt 0 -and $name.IndexOf([char]'\') -lt 0)
    try {
        $z = [IntPtr]::Zero
        $ft = [long]0
        $r = [int]$typ::SchluesselZeit($h, $z, $z, $z, $z, $z, $z, $z, $z, $z, $z, [ref]$ft)
        if ($r -ne 0) { throw ('Schreibzeit des Registry-Schluessels nicht lesbar (Windows-Fehler ' + $r + ')') }
        $zeit = $null
        try { $zeit = [DateTime]::FromFileTime($ft) } catch { $zeit = $null }
        if ($null -eq $zeit) { throw ('Schreibzeit des Registry-Schluessels ungueltig (Rohwert ' + $ft + ')') }
        return $zeit
    } finally { if ($eigen) { $h.Dispose() } }
}

function script:Get-WaechterNativGeladeneTreiber {
    $typ = $script:WaechterNativTyp
    $erg = [pscustomobject]@{ Treiber = [string[]]@(); Anzahl = 0; OhneName = 0; Fehler = $null }
    $groesse = [IntPtr]::Size
    $basen = [IntPtr[]]::new(1024)
    $noetig = [uint32]0
    $ok = $false
    for ($versuch = 0; $versuch -lt $script:WaechterNativVersuche; $versuch++) {
        $noetig = [uint32]0
        $ok = [bool]$typ::TreiberBasen($basen, [uint32]($basen.Length * $groesse), [ref]$noetig)
        if (-not $ok -or [long]$noetig -le [long]$basen.Length * $groesse -or [long]$noetig -gt 1048576) { break }
        $basen = [IntPtr[]]::new([int][Math]::Ceiling([double]$noetig / $groesse) + 64)
    }
    if (-not $ok) { $erg.Fehler = 'Liste der geladenen Treiber nicht lesbar (die Systemfunktion meldet einen Fehler)'; return $erg }
    $gemeldet = [long][Math]::Floor([double]$noetig / $groesse)
    $anzahl = [int][Math]::Min([double]$gemeldet, [double]$basen.Length)
    if ($gemeldet -gt $anzahl) { $erg.Fehler = ('Liste der geladenen Treiber unvollstaendig (' + $anzahl + ' von ' + $gemeldet + ' Eintraegen gelesen)') }
    $liste = [System.Collections.Generic.List[string]]::new()
    $leer = 0
    $puffer = [byte[]]::new(2048)
    for ($i = 0; $i -lt $anzahl; $i++) {
        $n = [long]$typ::TreiberName($basen[$i], $puffer, [uint32]1024)
        if ($n -le 0) { $leer++; continue }
        $n = [Math]::Min($n, [long]1024)
        $liste.Add((ConvertFrom-WaechterNativUtf16 -Puffer $puffer -Start 0 -Laenge ([int]$n * 2)))
    }
    $erg.Treiber = $liste.ToArray()
    $erg.Anzahl = $anzahl
    $erg.OhneName = $leer
    if ($liste.Count -eq 0 -and $anzahl -gt 0 -and $null -eq $erg.Fehler) {
        $erg.Fehler = ('Liste der geladenen Treiber ohne lesbare Namen (' + $anzahl + ' Eintraege; ohne Administratorrechte gibt Windows die Namen eventuell nicht heraus)')
    }
    return $erg
}

function script:Get-WaechterNativDosGeraetZiel {
    param([Parameter(Mandatory = $true)][string]$Laufwerk)
    $typ = $script:WaechterNativTyp
    foreach ($zeichen in @(4096, 65536)) {
        $puffer = [byte[]]::new($zeichen * 2)
        $n = [long]$typ::GeraetZiel($Laufwerk, $puffer, [uint32]$zeichen)
        if ($n -le 0) { continue }
        $n = [Math]::Min($n, [long]$zeichen)
        $text = ConvertFrom-WaechterNativUtf16 -Puffer $puffer -Start 0 -Laenge ([int]$n * 2)
        $ende = $text.IndexOf([char]0)
        if ($ende -ge 0) { $text = $text.Substring(0, $ende) }
        if ($text.Length -eq 0) { return $null }
        return $text
    }
    return $null
}

function script:Get-WaechterNativVerzeichnisEintrag {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $typ = $script:WaechterNativTyp
    $erg = [pscustomobject]@{ Gefunden = $false; Name = $null; KurzName = $null; Attribute = [uint32]0; Kennung = [uint32]0 }
    $daten = [byte[]]::new(592)
    $suche = [IntPtr]::Zero
    try {
        $suche = [IntPtr]$typ::EintragSuchen($Pfad, 1, $daten, 0, [IntPtr]::Zero, [uint32]0)
        $wert = $suche.ToInt64()
        if ($wert -eq 0 -or $wert -eq -1) { return $erg }
        $erg.Gefunden = $true
        $erg.Attribute = [BitConverter]::ToUInt32($daten, 0)
        $erg.Kennung = [BitConverter]::ToUInt32($daten, 36)
        $lang = ConvertFrom-WaechterNativUtf16 -Puffer $daten -Start 44 -Laenge 520
        $ende = $lang.IndexOf([char]0)
        if ($ende -ge 0) { $erg.Name = $lang.Substring(0, $ende) }
        $kurz = ConvertFrom-WaechterNativUtf16 -Puffer $daten -Start 564 -Laenge 28
        $ende = $kurz.IndexOf([char]0)
        if ($ende -ge 0) { $erg.KurzName = $kurz.Substring(0, $ende) }
        return $erg
    } finally {
        $wert = $suche.ToInt64()
        if ($wert -ne 0 -and $wert -ne -1) { [void]$typ::SucheSchliessen($suche) }
    }
}

$script:WaechterNativDateiRechte = [uint32]2148597760
$script:WaechterNativDateiFreigabe = [uint32]1
$script:WaechterNativDateiVorhanden = [uint32]3
$script:WaechterNativDateiFlags = [uint32]2097152
$script:WaechterNativLoeschKlasse = 4

function script:Get-WaechterNativDateiFehlerText {
    param([int]$Code, [Parameter(Mandatory = $true)][string]$Was)
    $grund = 'Windows meldet einen Fehler'
    if ($Code -eq 2 -or $Code -eq 3) { $grund = 'nicht gefunden' }
    elseif ($Code -eq 5) { $grund = 'Zugriff verweigert (z.B. Ordner, schreibgeschuetzte Datei oder fehlende Rechte)' }
    elseif ($Code -eq 32) { $grund = 'ein anderes Programm hat die Datei so geoeffnet, dass sie nicht exklusiv zu haben ist' }
    elseif ($Code -eq 123) { $grund = 'ungueltiger Name' }
    return ($Was + ': ' + $grund + ' (Windows-Fehler ' + $Code + ')')
}

function script:Get-WaechterNativDateiArtFehler {
    param([uint32]$Attribute)
    if (($Attribute -band [uint32]16) -ne 0) { return 'Eintrag ist ein Ordner, keine Datei' }
    if (($Attribute -band [uint32]4456448) -ne 0) { return 'Datei liegt nur online (Cloud-Platzhalter), schon das Lesen laedt aus dem Netz' }
    if (($Attribute -band [uint32]1024) -ne 0) { return 'Eintrag ist ein Link oder hat einen anderen Reparse-Punkt (z.B. Cloud-Platzhalter)' }
    return $null
}

function script:Open-WaechterNativDateiAlleinig {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $typ = $script:WaechterNativTyp
    $erg = [pscustomobject]@{ Strom = $null; Fehler = $null; FehlerCode = $null; Attribute = [uint32]0; Groesse = [long]-1; Volume = [uint32]0; DateiIndex = [uint64]0; Links = [uint32]0 }
    $h = $typ::DateiOeffnen($Pfad, $script:WaechterNativDateiRechte, $script:WaechterNativDateiFreigabe, [IntPtr]::Zero, $script:WaechterNativDateiVorhanden, $script:WaechterNativDateiFlags, [IntPtr]::Zero)
    $code = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
    if ($null -eq $h -or $h.IsInvalid) {
        if ($null -ne $h) { $h.Dispose() }
        $erg.FehlerCode = $code
        $erg.Fehler = Get-WaechterNativDateiFehlerText -Code $code -Was 'Datei nicht exklusiv geoeffnet'
        return $erg
    }
    $behalten = $false
    try {
        $info = [byte[]]::new(52)
        if (-not [bool]$typ::DateiInfoLesen($h, $info)) {
            $code = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
            $erg.FehlerCode = $code
            $erg.Fehler = Get-WaechterNativDateiFehlerText -Code $code -Was 'Angaben zur geoeffneten Datei nicht lesbar'
            return $erg
        }
        $acht = [byte[]]::new(8)
        $erg.Attribute = [BitConverter]::ToUInt32($info, 0)
        $erg.Volume = [BitConverter]::ToUInt32($info, 28)
        [System.Buffer]::BlockCopy($info, 36, $acht, 0, 4); [System.Buffer]::BlockCopy($info, 32, $acht, 4, 4)
        $erg.Groesse = [BitConverter]::ToInt64($acht, 0)
        $erg.Links = [BitConverter]::ToUInt32($info, 40)
        [System.Buffer]::BlockCopy($info, 48, $acht, 0, 4); [System.Buffer]::BlockCopy($info, 44, $acht, 4, 4)
        $erg.DateiIndex = [BitConverter]::ToUInt64($acht, 0)
        $art = Get-WaechterNativDateiArtFehler -Attribute $erg.Attribute
        if ($null -ne $art) { $erg.Fehler = $art; return $erg }
        $erg.Strom = [System.IO.FileStream]::new($h, [System.IO.FileAccess]::Read, 65536, $false)
        $behalten = $true
        return $erg
    } finally { if (-not $behalten) { $h.Dispose() } }
}

function script:Set-WaechterNativLoeschmarke {
    param([Parameter(Mandatory = $true)][System.IO.FileStream]$Strom)
    $typ = $script:WaechterNativTyp
    $h = $Strom.SafeFileHandle
    $daten = [byte[]]@(1)
    if ([bool]$typ::DateiInfoSetzen($h, $script:WaechterNativLoeschKlasse, $daten, [uint32]1)) { return [pscustomobject]@{ Ok = $true; Fehler = $null; FehlerCode = $null } }
    $code = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
    return [pscustomobject]@{ Ok = $false; Fehler = (Get-WaechterNativDateiFehlerText -Code $code -Was 'Loeschmarke nicht gesetzt'); FehlerCode = $code }
}

function script:Get-WaechterNativDateiLinks {
    param([Parameter(Mandatory = $true)][System.IO.FileStream]$Strom)
    $typ = $script:WaechterNativTyp
    $info = [byte[]]::new(52)
    if ([bool]$typ::DateiInfoLesen($Strom.SafeFileHandle, $info)) {
        return [pscustomobject]@{ Ok = $true; Links = [BitConverter]::ToUInt32($info, 40); Fehler = $null; FehlerCode = $null }
    }
    $code = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
    return [pscustomobject]@{ Ok = $false; Links = [uint32]0; Fehler = (Get-WaechterNativDateiFehlerText -Code $code -Was 'Zahl der harten Links nicht lesbar'); FehlerCode = $code }
}

if (-not ($script:WaechterNativTyp -is [type])) { $script:WaechterNativTyp = New-WaechterNativTyp }
$script:WaechterNativGeladen = $true
