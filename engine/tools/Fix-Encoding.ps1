[CmdletBinding()]
param(
    [string]$Wurzel,
    [switch]$Ersetzen,
    [switch]$Pruefen
)

if ([string]::IsNullOrWhiteSpace($Wurzel)) { $Wurzel = Split-Path -Parent $PSScriptRoot }
$Wurzel = (Resolve-Path -LiteralPath $Wurzel).Path

$utf8Bom = New-Object System.Text.UTF8Encoding($true)
$utf8Streng = New-Object System.Text.UTF8Encoding($false, $true)
$ansi = [System.Text.Encoding]::GetEncoding(1252)

$typo = @{
    0x2018 = "'"; 0x2019 = "'"; 0x201A = "'"; 0x201B = "'"
    0x201C = '"'; 0x201D = '"'; 0x201E = '"'; 0x201F = '"'
    0x2013 = '-'; 0x2014 = '-'; 0x2015 = '-'; 0x2212 = '-'
    0x00A0 = ' '; 0x2026 = '...'
}

$ausgeschlossen = @('\Quarantaene\', '\Berichte\', '\tests\fixtures\')
$geaendert = 0; $warnungen = 0; $fehler = 0

$dateien = New-Object System.Collections.Generic.List[System.IO.FileInfo]
$stapel = New-Object System.Collections.Generic.Stack[System.IO.DirectoryInfo]
$stapel.Push((New-Object System.IO.DirectoryInfo($Wurzel)))
while ($stapel.Count -gt 0) {
    $dir = $stapel.Pop()
    try {
        foreach ($f in $dir.EnumerateFiles()) {
            $ext = $f.Extension.ToLowerInvariant()
            if ($ext -eq '.ps1' -or $ext -eq '.psm1' -or $ext -eq '.psd1' -or $ext -eq '.cmd' -or $ext -eq '.bat') { $dateien.Add($f) }
        }
        foreach ($d in $dir.EnumerateDirectories()) {
            if (($d.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { continue }
            $pfadMitTrenner = $d.FullName + '\'
            $skip = $false
            foreach ($a in $ausgeschlossen) { if ($pfadMitTrenner.IndexOf($a, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { $skip = $true; break } }
            if (-not $skip) { $stapel.Push($d) }
        }
    } catch {
        Write-Host ("[WARN] Ordner nicht lesbar: {0} ({1})" -f $dir.FullName, $_.Exception.Message) -ForegroundColor Yellow
    }
}

foreach ($f in $dateien) {
    try {
        $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
        $ext = $f.Extension.ToLowerInvariant()
        if ($ext -eq '.cmd' -or $ext -eq '.bat') {
            $nichtAscii = 0
            foreach ($by in $bytes) { if ($by -gt 127) { $nichtAscii++ } }
            if ($nichtAscii -gt 0) {
                Write-Host ("[WARN] {0}: {1} Nicht-ASCII-Bytes in Batch-Datei (cmd liest OEM-Codepage, bitte ae/oe/ue verwenden)" -f $f.FullName, $nichtAscii) -ForegroundColor Yellow
                $warnungen++
            }
            continue
        }

        $hatBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
        $text = $null; $quelle = ''
        if ($hatBom) {
            $text = $utf8Bom.GetString($bytes, 3, $bytes.Length - 3); $quelle = 'UTF8-BOM'
        } elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) {
            $text = [System.Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2); $quelle = 'UTF16LE'
        } elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) {
            $text = [System.Text.Encoding]::BigEndianUnicode.GetString($bytes, 2, $bytes.Length - 2); $quelle = 'UTF16BE'
        } else {
            try { $text = $utf8Streng.GetString($bytes); $quelle = 'UTF8' }
            catch { $text = $ansi.GetString($bytes); $quelle = 'ANSI-1252' }
        }

        $zeilen = $text -split "`n"
        $typoGefunden = $false
        for ($i = 0; $i -lt $zeilen.Length; $i++) {
            $z = $zeilen[$i]
            foreach ($cp in $typo.Keys) {
                if ($z.IndexOf([char]$cp) -ge 0) {
                    $typoGefunden = $true
                    if (-not $Ersetzen) {
                        Write-Host ("[WARN] {0}:{1}: typografisches Zeichen U+{2:X4} gefunden (mit -Ersetzen automatisch korrigieren)" -f $f.FullName, ($i + 1), $cp) -ForegroundColor Yellow
                        $warnungen++
                    }
                }
            }
        }
        $neuerText = $text
        if ($typoGefunden -and $Ersetzen) {
            foreach ($cp in $typo.Keys) { $neuerText = $neuerText.Replace([string][char]$cp, $typo[$cp]) }
        }

        $mussSchreiben = (-not $hatBom) -or ($neuerText -ne $text)
        if ($mussSchreiben) {
            if ($Pruefen) {
                Write-Host ("[TODO] {0}: wuerde als UTF-8 mit BOM gespeichert (Quelle: {1})" -f $f.FullName, $quelle) -ForegroundColor Yellow
                $geaendert++
            } else {
                [System.IO.File]::WriteAllText($f.FullName, $neuerText, $utf8Bom)
                Write-Host ("[ OK ] {0}: als UTF-8 mit BOM gespeichert (Quelle: {1})" -f $f.FullName, $quelle) -ForegroundColor Green
                $geaendert++
            }
        }
    } catch {
        Write-Host ("[FEHL] {0}: {1}" -f $f.FullName, $_.Exception.Message) -ForegroundColor Red
        $fehler++
    }
}

Write-Host ("Fix-Encoding: {0} Dateien geprueft, {1} geaendert, {2} Warnungen, {3} Fehler." -f $dateien.Count, $geaendert, $warnungen, $fehler)
if ($fehler -gt 0) { exit 1 }
if ($Pruefen -and $geaendert -gt 0) { exit 1 }
exit 0
