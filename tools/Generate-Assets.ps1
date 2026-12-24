param(
    [string]$Wurzel = (Split-Path -Parent $PSScriptRoot),
    [string]$VorschauPfad
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationCore, PresentationFramework, WindowsBase

$Inv = [System.Globalization.CultureInfo]::InvariantCulture
$Utf8 = New-Object System.Text.UTF8Encoding($false)

$Marke = '#D6005C'
$Flaeche = '#FFFFFF'
$Tinte = '#161A23'

$Schild = 'M5 3l5.5 4.2C12.2 6.4 14 6 16 6s3.8.4 5.5 1.2L27 3l-1 7v5.5c0 7-4.4 11.5-10 13.5C10.4 27 6 22.5 6 15.5V10z'
$Haken = 'M11.2 16.6l3.3 3.3 6.4-6.8'
$HakenBreite = 2.6

$SymbolAusschnitt = New-Object System.Windows.Rect(2, 2, 28, 28)

function Pinsel([string]$farbe) {
    $b = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.ColorConverter]::ConvertFromString($farbe))
    $b.Freeze()
    return $b
}

function Schild-Zeichnung {
    $gruppe = New-Object System.Windows.Media.DrawingGroup
    $gruppe.Children.Add((New-Object System.Windows.Media.GeometryDrawing((Pinsel $Marke), $null, [System.Windows.Media.Geometry]::Parse($Schild))))
    $stift = New-Object System.Windows.Media.Pen((Pinsel $Flaeche), $HakenBreite)
    $stift.StartLineCap = [System.Windows.Media.PenLineCap]::Round
    $stift.EndLineCap = [System.Windows.Media.PenLineCap]::Round
    $stift.LineJoin = [System.Windows.Media.PenLineJoin]::Round
    $gruppe.Children.Add((New-Object System.Windows.Media.GeometryDrawing($null, $stift, [System.Windows.Media.Geometry]::Parse($Haken))))
    $gruppe.Freeze()
    return $gruppe
}

function Rendern([System.Windows.Media.Drawing]$zeichnung, [int]$groesse, [System.Windows.Rect]$ausschnitt, [string]$hintergrund) {
    $skala = $groesse / [Math]::Max($ausschnitt.Width, $ausschnitt.Height)
    $dv = New-Object System.Windows.Media.DrawingVisual
    $dc = $dv.RenderOpen()
    if ($hintergrund) {
        $dc.DrawRectangle((Pinsel $hintergrund), $null, (New-Object System.Windows.Rect(0, 0, $groesse, $groesse)))
    }
    $transform = New-Object System.Windows.Media.TransformGroup
    $transform.Children.Add((New-Object System.Windows.Media.TranslateTransform(-$ausschnitt.X, -$ausschnitt.Y)))
    $transform.Children.Add((New-Object System.Windows.Media.ScaleTransform($skala, $skala)))
    $dc.PushTransform($transform)
    $dc.DrawDrawing($zeichnung)
    $dc.Pop()
    $dc.Close()
    $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap($groesse, $groesse, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($dv)
    $rtb.Freeze()
    return $rtb
}

function Png-Bytes([System.Windows.Media.Imaging.BitmapSource]$bild) {
    $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($bild))
    $ms = New-Object System.IO.MemoryStream
    $enc.Save($ms)
    return , $ms.ToArray()
}

function Dib-Bytes([System.Windows.Media.Imaging.BitmapSource]$bild) {
    $w = $bild.PixelWidth
    $h = $bild.PixelHeight
    $bgra = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap($bild, [System.Windows.Media.PixelFormats]::Bgra32, $null, 0)
    $pixel = New-Object byte[] ($w * $h * 4)
    $bgra.CopyPixels($pixel, $w * 4, 0)
    $maskeZeile = [int]([Math]::Ceiling($w / 32.0) * 4)
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $bw.Write([uint32]40)
    $bw.Write([int32]$w)
    $bw.Write([int32]($h * 2))
    $bw.Write([uint16]1)
    $bw.Write([uint16]32)
    $bw.Write([uint32]0)
    $bw.Write([uint32]($w * $h * 4 + $maskeZeile * $h))
    $bw.Write([int32]0)
    $bw.Write([int32]0)
    $bw.Write([uint32]0)
    $bw.Write([uint32]0)
    for ($y = $h - 1; $y -ge 0; $y--) {
        $bw.Write($pixel, $y * $w * 4, $w * 4)
    }
    for ($y = $h - 1; $y -ge 0; $y--) {
        $zeile = New-Object byte[] $maskeZeile
        for ($x = 0; $x -lt $w; $x++) {
            if ($pixel[($y * $w + $x) * 4 + 3] -eq 0) {
                $zeile[[int][Math]::Floor($x / 8)] = $zeile[[int][Math]::Floor($x / 8)] -bor (0x80 -shr ($x % 8))
            }
        }
        $bw.Write($zeile)
    }
    $bw.Flush()
    return , $ms.ToArray()
}

function Ico-Schreiben([string]$pfad, [int[]]$groessen, $eintraege) {
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($ms)
    $bw.Write([uint16]0)
    $bw.Write([uint16]1)
    $bw.Write([uint16]$groessen.Count)
    $offset = 6 + 16 * $groessen.Count
    for ($i = 0; $i -lt $groessen.Count; $i++) {
        $g = $groessen[$i]
        $bw.Write([byte]($g % 256))
        $bw.Write([byte]($g % 256))
        $bw.Write([byte]0)
        $bw.Write([byte]0)
        $bw.Write([uint16]1)
        $bw.Write([uint16]32)
        $bw.Write([uint32]$eintraege[$i].Length)
        $bw.Write([uint32]$offset)
        $offset += $eintraege[$i].Length
    }
    foreach ($e in $eintraege) { $bw.Write([byte[]]$e) }
    $bw.Flush()
    [System.IO.File]::WriteAllBytes($pfad, $ms.ToArray())
}

function Text-Pfad([string]$text, [double]$groesse) {
    $familie = New-Object System.Windows.Media.FontFamily('Bahnschrift')
    $schnitt = New-Object System.Windows.Media.Typeface($familie, [System.Windows.FontStyles]::Normal, [System.Windows.FontWeights]::SemiBold, [System.Windows.FontStretches]::Normal)
    $ft = New-Object System.Windows.Media.FormattedText($text, $Inv, [System.Windows.FlowDirection]::LeftToRight, $schnitt, $groesse, [System.Windows.Media.Brushes]::Black, 1.0)
    $geo = $ft.BuildGeometry((New-Object System.Windows.Point(0, 0)))
    $pg = [System.Windows.Media.PathGeometry]::CreateFromGeometry($geo)
    $d = $pg.ToString($Inv)
    if ($d.StartsWith('F1') -or $d.StartsWith('F0')) { $d = $d.Substring(2) }
    $d = [regex]::Replace($d, '-?\d+\.\d+(E-?\d+)?', { param($m) ([Math]::Round([double]::Parse($m.Value, $Inv), 2)).ToString($Inv) })
    return @{ Daten = $d; Breite = $ft.WidthIncludingTrailingWhitespace; Hoehe = $ft.Height; Grenzen = $geo.Bounds }
}

$assets = Join-Path $Wurzel 'assets'
New-Item -ItemType Directory -Force -Path $assets | Out-Null
$zeichnung = Schild-Zeichnung

$svg = @"
<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32">
  <title>ONIDEV Shield</title>
  <path d="$Schild" fill="$Marke"/>
  <path d="$Haken" fill="none" stroke="$Flaeche" stroke-width="$($HakenBreite.ToString($Inv))" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
"@
[System.IO.File]::WriteAllText((Join-Path $assets 'logo.svg'), $svg, $Utf8)

$logoGroesse = 64.0
$logoSkala = $logoGroesse / 32.0
$text = Text-Pfad 'ONIDEV Shield' 36.0
$rand = 8.0
$textX = $rand + $logoGroesse + 20.0
$hoehe = $logoGroesse + 2 * $rand
$textY = $rand + ($logoGroesse - $text.Grenzen.Height) / 2 - $text.Grenzen.Y
$breite = [Math]::Ceiling($textX + $text.Grenzen.Right + $rand)
$wm = @"
<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="$breite" height="$([int]$hoehe)" viewBox="0 0 $breite $([int]$hoehe)">
  <title>ONIDEV Shield</title>
  <g transform="translate($($rand.ToString($Inv)) $($rand.ToString($Inv))) scale($($logoSkala.ToString($Inv)))">
    <path d="$Schild" fill="$Marke"/>
    <path d="$Haken" fill="none" stroke="$Flaeche" stroke-width="$($HakenBreite.ToString($Inv))" stroke-linecap="round" stroke-linejoin="round"/>
  </g>
  <path transform="translate($($textX.ToString($Inv)) $([Math]::Round($textY, 2).ToString($Inv)))" fill="$Tinte" d="$($text.Daten)"/>
</svg>
"@
[System.IO.File]::WriteAllText((Join-Path $assets 'logo-wordmark.svg'), $wm, $Utf8)

[System.IO.File]::WriteAllBytes((Join-Path $assets 'logo-256.png'), (Png-Bytes (Rendern $zeichnung 256 (New-Object System.Windows.Rect(0, 0, 32, 32)) $null)))

$icoGroessen = @(16, 20, 24, 32, 40, 48, 64, 256)
$icoEintraege = New-Object System.Collections.ArrayList
$icoBilder = New-Object System.Collections.ArrayList
foreach ($g in $icoGroessen) {
    $bild = Rendern $zeichnung $g $SymbolAusschnitt $null
    [void]$icoBilder.Add($bild)
    if ($g -ge 256) {
        [void]$icoEintraege.Add((Png-Bytes $bild))
    }
    else {
        [void]$icoEintraege.Add((Dib-Bytes $bild))
    }
}
Ico-Schreiben (Join-Path $assets 'app.ico') $icoGroessen $icoEintraege

if ($VorschauPfad) {
    $panel = New-Object System.Windows.Controls.StackPanel
    foreach ($hg in @('#F2F3F6', '#202020')) {
        $zeile = New-Object System.Windows.Controls.StackPanel
        $zeile.Orientation = 'Horizontal'
        $zeile.Background = Pinsel $hg
        for ($i = 0; $i -lt $icoGroessen.Count; $i++) {
            $g = $icoGroessen[$i]
            $img = New-Object System.Windows.Controls.Image
            $img.Source = $icoBilder[$i]
            $faktor = 3
            if ($g -ge 64) { $faktor = 1 }
            $img.Width = $g * $faktor
            $img.Height = $g * $faktor
            $img.Margin = '8'
            $img.VerticalAlignment = 'Center'
            [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($img, 'NearestNeighbor')
            [void]$zeile.Children.Add($img)
        }
        [void]$panel.Children.Add($zeile)
    }
    $panel.Measure((New-Object System.Windows.Size(2000, 2000)))
    $panel.Arrange((New-Object System.Windows.Rect(0, 0, $panel.DesiredSize.Width, $panel.DesiredSize.Height)))
    $panel.UpdateLayout()
    $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap([int]$panel.ActualWidth, [int]$panel.ActualHeight, 96, 96, [System.Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($panel)
    [System.IO.File]::WriteAllBytes($VorschauPfad, (Png-Bytes $rtb))
}

Write-Output 'Assets erzeugt:'
foreach ($name in @('logo.svg', 'logo-wordmark.svg', 'logo-256.png', 'app.ico')) {
    $datei = Get-Item -LiteralPath (Join-Path $assets $name)
    Write-Output ('  assets\{0} ({1:N0} Bytes)' -f $datei.Name, $datei.Length)
}
