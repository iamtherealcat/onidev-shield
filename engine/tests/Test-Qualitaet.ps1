Register-WaechterTest -Gruppe 'Qualitaet' -Name 'Aendernde Systemfunktionen nur in lib\Nativ.ps1, CreateFileW und SetFileInformationByHandle je genau eine Aufrufstelle mit festen Werten' -Skript {
    $wurzel = Get-WaechterPfad -Art Basis
    $o = [System.StringComparison]::Ordinal
    $erg = Get-WaechterDateien -Wurzeln @($wurzel) -Erweiterungen @('.ps1', '.psm1') -OrdnerAuslassen @('fixtures', 'Quarantaene', 'Berichte', 'tests') -OhneAusschluesse
    Assert-WaechterWahr ($erg.Dateien.Count -ge 9) ('Engine-Dateien gefunden: ' + $erg.Dateien.Count)
    $emit = @('DefineDynamicAssembly', 'DefinePInvokeMethod', 'DefineMethod', 'SetCustomAttribute')
    $soll = @(
        @('DateiOeffnen', '$Pfad|$script:WaechterNativDateiRechte|$script:WaechterNativDateiFreigabe|[IntPtr]::Zero|$script:WaechterNativDateiVorhanden|$script:WaechterNativDateiFlags|[IntPtr]::Zero'),
        @('DateiInfoSetzen', '$h|$script:WaechterNativLoeschKlasse|$daten|[uint32]1'))
    $werte = @(
        @('script:WaechterNativDateiRechte', '[uint32]2148597760'), @('script:WaechterNativDateiFreigabe', '[uint32]1'),
        @('script:WaechterNativDateiVorhanden', '[uint32]3'), @('script:WaechterNativDateiFlags', '[uint32]2097152'),
        @('script:WaechterNativLoeschKlasse', '4'))
    $aufrufe = [System.Collections.Generic.List[string]]::new()
    $zuweisungen = [System.Collections.Generic.List[string]]::new()
    $nativGesehen = $false
    foreach ($f in $erg.Dateien) {
        $tok = $null; $err = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tok, [ref]$err)
        $istNativ = $f.FullName.EndsWith('\lib\Nativ.ps1', [System.StringComparison]::OrdinalIgnoreCase)
        if ($istNativ) { $nativGesehen = $true }
        foreach ($m in $ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.InvokeMemberExpressionAst] }, $true)) {
            $name = [string]$m.Member.Extent.Text
            if ($m.Member -is [System.Management.Automation.Language.StringConstantExpressionAst]) { $name = [string]$m.Member.Value }
            foreach ($e in $emit) {
                Assert-WaechterFalsch ([string]::Equals($name, $e, [System.StringComparison]::OrdinalIgnoreCase) -and -not $istNativ) ('Reflection.Emit ausserhalb von lib\Nativ.ps1: ' + $f.FullName + ' Zeile ' + $m.Extent.StartLineNumber)
            }
            foreach ($s in $soll) {
                if (-not [string]::Equals($name, [string]$s[0], [System.StringComparison]::OrdinalIgnoreCase)) { continue }
                $argTexte = [System.Collections.Generic.List[string]]::new()
                foreach ($a in $m.Arguments) { $argTexte.Add([string]$a.Extent.Text) }
                $aufrufe.Add(([string]$s[0] + '|' + $istNativ + '|' + $m.Static + '|' + ($argTexte.ToArray() -join '|')))
            }
        }
        foreach ($z in $ast.FindAll({ param($x) $x -is [System.Management.Automation.Language.AssignmentStatementAst] }, $true)) {
            if (-not ($z.Left -is [System.Management.Automation.Language.VariableExpressionAst])) { continue }
            $var = [string]$z.Left.VariablePath.UserPath
            foreach ($w in $werte) {
                if ([string]::Equals($var, [string]$w[0], [System.StringComparison]::OrdinalIgnoreCase)) { $zuweisungen.Add(([string]$w[0] + '|' + $istNativ + '|' + [string]$z.Right.Extent.Text)) }
            }
        }
    }
    Assert-WaechterWahr $nativGesehen 'lib\Nativ.ps1 gefunden'
    foreach ($s in $soll) {
        $treffer = [System.Collections.Generic.List[string]]::new()
        foreach ($a in $aufrufe) { if ($a.StartsWith([string]$s[0] + '|', $o)) { $treffer.Add($a) } }
        Assert-WaechterGleich 1 $treffer.Count ([string]$s[0] + ': genau eine Aufrufstelle (' + ($treffer.ToArray() -join ' / ') + ')')
        Assert-WaechterGleichExakt ([string]$s[0] + '|True|True|' + [string]$s[1]) $treffer[0] ([string]$s[0] + ': in lib\Nativ.ps1, statisch, feste Argumente')
    }
    foreach ($w in $werte) {
        $treffer = [System.Collections.Generic.List[string]]::new()
        foreach ($z in $zuweisungen) { if ($z.StartsWith([string]$w[0] + '|', $o)) { $treffer.Add($z) } }
        Assert-WaechterGleich 1 $treffer.Count ('$' + [string]$w[0] + ': genau eine Zuweisung (' + ($treffer.ToArray() -join ' / ') + ')')
        Assert-WaechterGleichExakt ([string]$w[0] + '|True|' + [string]$w[1]) $treffer[0] ('$' + [string]$w[0] + ': fester Wert in lib\Nativ.ps1')
    }
    $nativ = [System.IO.Path]::Combine($wurzel, 'lib\Nativ.ps1')
    $tok = $null; $err = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($nativ, [ref]$tok, [ref]$err)
    $fn = $ast.Find({ param($x) $x -is [System.Management.Automation.Language.FunctionDefinitionAst] -and
        ([string]::Equals([string]$x.Name, 'script:Set-WaechterNativLoeschmarke', [System.StringComparison]::OrdinalIgnoreCase) -or
         [string]::Equals([string]$x.Name, 'Set-WaechterNativLoeschmarke', [System.StringComparison]::OrdinalIgnoreCase)) }, $true)
    Assert-WaechterWahr ($null -ne $fn) 'Set-WaechterNativLoeschmarke in lib\Nativ.ps1'
    $daten = [System.Collections.Generic.List[string]]::new()
    foreach ($z in $fn.FindAll({ param($x) $x -is [System.Management.Automation.Language.AssignmentStatementAst] -and $x.Left -is [System.Management.Automation.Language.VariableExpressionAst] -and [string]::Equals([string]$x.Left.VariablePath.UserPath, 'daten', [System.StringComparison]::OrdinalIgnoreCase) }, $true)) { $daten.Add([string]$z.Right.Extent.Text) }
    Assert-WaechterGleichExakt '[byte[]]@(1)' ($daten.ToArray() -join ' / ') 'Loeschmarke: genau ein Byte mit dem Wert 1'
}
