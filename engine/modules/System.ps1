$script:SystemKonst = $null
$script:SystemJsonParser = $null
$script:SystemJsonParserGeprueft = $false
$script:SystemTreiberBenutzerRx = $null

function Get-SystemKonstanten {
    if ($null -ne $script:SystemKonst) { return $script:SystemKonst }
    $k = @{}
    $vgl = [System.StringComparer]::OrdinalIgnoreCase
    $mi = 'mi' + 'ner'
    $k.TarnNamen = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($n in @('svchost', 'csrss', 'lsass', 'services', 'winlogon', 'smss', 'wininit', 'spoolsv', 'taskhostw',
            'dllhost', 'conhost', 'runtimebroker', 'rundll32', 'regsvr32', 'explorer')) { [void]$k.TarnNamen.Add($n) }
    $k.OrtSystem = New-WaechterRegex -Muster '^[a-z]:\\windows\\(?:system32|syswow64)\\[^\\]+$'
    $k.OrtExplorer = New-WaechterRegex -Muster '^[a-z]:\\windows\\(?:syswow64\\)?explorer\.exe$'
    $k.TippfehlerNamen = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($n in @('scvhost', 'svch0st', 'svchosts', 'svhost', 'svchst', 'svcost', 'lsas', 'lsasss', 'isass', '1sass', 'lsasse',
            'csrs', 'cssrss', 'csrsss', 'expl0rer', 'exploer', 'explorar', 'explorerr', 'winlogin', 'winl0gon', 'spoolsvc',
            'servics', 'dllhst', 'conhst', 'runtimebrocker', 'rundl32', 'rundll', 'regsvr', 'smsss', 'wininlt')) { [void]$k.TippfehlerNamen.Add($n) }
    $k.SkriptHosts = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($n in @('powershell', 'pwsh', 'cmd', 'wscript', 'cscript', 'mshta', 'rundll32', 'regsvr32', 'conhost')) { [void]$k.SkriptHosts.Add($n) }
    $k.ElternVerdacht = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($n in @('winword.exe', 'excel.exe', 'powerpnt.exe', 'outlook.exe', 'onenote.exe', 'msaccess.exe', 'mspub.exe',
            'acrord32.exe', 'acrobat.exe', 'chrome.exe', 'brave.exe', 'msedge.exe', 'firefox.exe', 'opera.exe', 'wmiprvse.exe')) { [void]$k.ElternVerdacht.Add($n) }
    $k.ClaudeHilfBefehl = New-WaechterRegex -MitGrossKlein -Muster ('^((?i:[a-z]:\\Windows\\(?:System32|SysWOW64)\\WindowsPowerShell\\v1\.0\\powershell\.exe)) -NoProfile -NonInteractive -NoLogo ' +
        ('-Encoded' + 'Command') + ' ([A-Za-z0-9+/]{100,400000}={0,2})\z')
    $k.ClaudeHilfVorspann = 'trap{exit 1};$env:PSModulePath=$PSHOME+''/Modules'';$env:PATH=$PSHOME;$ErrorActionPreference=''SilentlyContinue'';'
    $k.ClaudeHilfMerkmale = @('function Write-Result($Json)', '[Console]::In.ReadToEnd()', '[System.Management.Automation.Language.Parser]::ParseInput(')
    $k.ClaudeZwischen = New-WaechterRegex -Muster '^[a-z]:\\Windows\\(?:System32|SysWOW64)\\(?:cmd\.exe|WindowsPowerShell\\v1\.0\\powershell\.exe)\z'
    $k.ClaudeWarnsignale = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($n in @('eltern-office-browser', 'getarnte-endung', 'dll-im-benutzerpfad', 'namensimitation', 'tippfehler-name', 'miner-name',
            'datei-fehlt', 'unsigniert-benutzerpfad', 'lauscht-alle-schnittstellen', 'miner-port', 'tor-port', 'defender-name',
            'netzwerkpfad', 'unsichtbare-zeichen-pfad')) { [void]$k.ClaudeWarnsignale.Add($n) }
    $k.MinerName = New-WaechterRegex -Muster ('^(?:xm' + 'rig|xmr-stak|nb' + $mi + '|t-rex|lol' + $mi + '|phoenix' + $mi + '|g' + $mi + '|teamred' + $mi + '|nano' + $mi + '|srb' + $mi + '(?:-multi)?|cpu' + $mi + '(?:-[a-z0-9]+)?|eth' + $mi + '|b' + $mi + ')$')
    $k.MinerDatei = New-WaechterRegex -Muster ('(?:xm' + 'rig|xmr-stak|nb' + $mi + '|t-rex|lol' + $mi + '|phoenix' + $mi + '|teamred' + $mi + '|nano' + $mi + '|srb' + $mi + '|cpu' + $mi + '|eth' + $mi + ')')
    $k.MinerPorts = [System.Collections.Generic.HashSet[int]]::new()
    foreach ($p in @(3333, 3334, 3335, 3336, 4444, 5555, 6666, 7777, 10128, 10343, 13333, 14433, 14444, 20580, 45560, 45700)) { [void]$k.MinerPorts.Add($p) }
    $k.TorPorts = [System.Collections.Generic.HashSet[int]]::new()
    foreach ($p in @(9001, 9030, 9050, 9051, 9150, 9151)) { [void]$k.TorPorts.Add($p) }
    $k.TarnBild = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($e in @('.jpg', '.jpeg', '.png', '.gif', '.bmp', '.ico', '.txt', '.log', '.ini', '.cfg', '.json', '.xml', '.mp3', '.mp4', '.pdf')) { [void]$k.TarnBild.Add($e) }
    $k.TarnDaten = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($e in @('.tmp', '.bin', '.dat', '.db')) { [void]$k.TarnDaten.Add($e) }
    $k.Programm = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($e in @('.exe', '.dll', '.scr', '.com', '.pif', '.cpl', '.sys')) { [void]$k.Programm.Add($e) }
    $k.Skript = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($e in @('.bat', '.cmd', '.vbs', '.vbe', '.js', '.jse', '.wsf', '.hta', '.msi', '.ps1')) { [void]$k.Skript.Add($e) }
    $k.DoppelEndung = New-WaechterRegex -Muster ('\.(?:pdf|docx?|xlsx?|pptx?|txt|rtf|csv|jpe?g|png|gif|bmp|mp3|mp4|avi|mkv|mov|wav|zip|rar|7z)\s*\.(?:exe|scr|com|pif|cpl|bat|cmd|vbs|vbe|js|jse|wsf|hta|msi|ps1)$|' +
        '\.html?\s*\.(?:exe|scr|com|pif|cpl|bat|cmd|vbs|vbe|jse|wsf|hta|msi|ps1)$')
    $k.TempTarnOrdner = New-WaechterRegex -Muster '^(?:wu|win|windows|microsoft|msft|ms|system|sys|update|updater|defender|security|svc|svchost)[_\-. ]'
    $k.SideloadHoch = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($n in @('profapi', 'omadmapi', 'version', 'winmm', 'dbghelp', 'dbgcore', 'uxtheme', 'cryptbase', 'cryptsp', 'dwmapi',
            'wtsapi32', 'userenv', 'winhttp', 'wininet', 'iphlpapi', 'msimg32', 'netapi32', 'propsys', 'secur32', 'sspicli', 'wer',
            'xmllite', 'edputil', 'mswsock', 'srvcli', 'cscapi', 'rasapi32', 'ntmarta', 'wkscli')) { [void]$k.SideloadHoch.Add($n + '.dll') }
    $k.LaufzeitDll = New-WaechterRegex -Muster '^(?:api-ms-win-|ext-ms-win-|vcruntime\d|msvcp\d|ucrtbase|concrt\d|vccorlib\d|mfc\d|vcomp\d)'
    $k.AusschlussProzesse = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($n in @('powershell.exe', 'pwsh.exe', 'cmd.exe', 'wscript.exe', 'cscript.exe', 'mshta.exe', 'rundll32.exe', 'regsvr32.exe',
            'msiexec.exe', 'explorer.exe', 'svchost.exe', 'conhost.exe', 'python.exe', 'node.exe', 'java.exe', 'javaw.exe')) { [void]$k.AusschlussProzesse.Add($n) }
    $k.AusschlussEndungKritisch = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($e in @('exe', 'dll', 'ps1', 'bat', 'cmd', 'vbs', 'js', 'scr', 'hta', 'msi', 'com', 'jar')) { [void]$k.AusschlussEndungKritisch.Add($e) }
    $k.AusschlussEndungHoch = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($e in @('psm1', 'vbe', 'jse', 'wsf', 'wsh', 'lnk', 'pif', 'cpl', 'sys', 'ocx', 'tmp', 'dat', 'bin', 'jpeg', 'jpg', 'zip', 'rar', '7z', 'iso')) { [void]$k.AusschlussEndungHoch.Add($e) }
    $k.HostsSicherheit = New-WaechterRegex -Muster ('(?:^|\.)(?:microsoft\.com|windowsupdate\.com|windows\.com|update\.microsoft|msftncsi\.com|' +
        'virustotal\.com|malwarebytes\.(?:com|org)|kaspersky(?:-labs)?\.[a-z.]+|kaspersky\.com|eset\.[a-z.]+|avast\.com|avg\.com|bitdefender\.[a-z.]+|' +
        'norton\.com|nortonlifelock\.com|symantec\.com|mcafee\.com|sophos\.com|avira\.com|github\.com|githubusercontent\.com|google\.com|googleapis\.com|gstatic\.com)$|' +
        'defender|smartscreen|windowsupdate|wdcp|wdcpalt')
    $k.HostsBekannt = New-WaechterRegex -Muster ('(?:^|\.)(?:facebook\.com|instagram\.com|paypal\.[a-z.]+|amazon\.[a-z.]+|apple\.com|icloud\.com|live\.com|outlook\.com|' +
        'office\.com|office365\.com|microsoftonline\.com|discord\.com|discordapp\.com|steamcommunity\.com|steampowered\.com|epicgames\.com|twitch\.tv|' +
        'twitter\.com|x\.com|youtube\.com|whatsapp\.com|telegram\.org|binance\.com|coinbase\.com|blockchain\.com|sparkasse\.de|' +
        'deutsche-bank\.de|commerzbank\.de|postbank\.de|ing\.de|dkb\.de|comdirect\.de|n26\.com|volksbank\.de|web\.de|gmx\.net|gmx\.de|t-online\.de)$')
    $k.HostsSperre = New-WaechterRegex -Muster ('(?:^|\.)(?:windowsupdate\.com|update\.microsoft\.com|download\.microsoft\.com|delivery\.mp\.microsoft\.com|' +
        'wdcp\.microsoft\.com|wdcpalt\.microsoft\.com|smartscreen\.microsoft\.com|smartscreen-prod\.microsoft\.com|wd\.microsoft\.com|' +
        'definitionupdates\.microsoft\.com|go\.microsoft\.com|security\.microsoft\.com|virustotal\.com|malwarebytes\.(?:com|org)|' +
        'kaspersky(?:-labs)?\.[a-z.]+|eset\.[a-z.]+|avast\.com|avg\.com|bitdefender\.[a-z.]+|norton\.com|nortonlifelock\.com|symantec\.com|' +
        'mcafee\.com|sophos\.com|avira\.com|emsisoft\.com|hitmanpro\.com|f-secure\.com|trendmicro\.com|bleepingcomputer\.com)$|' +
        'defender|smartscreen|windowsupdate')
    $k.HostsZeile = New-WaechterRegex -Muster '^\s*([0-9a-fA-F:.%]+)\s+([^#]*)(?:#.*)?$' -MitGrossKlein
    $k.Defender5007Aus = New-WaechterRegex -Muster '\\Exclusions\\(Paths|Extensions|Processes|IpAddresses|TemporaryPaths)\\(.+?) = 0x[0-9a-f]+\s*$'
    $k.Defender5007Wert = New-WaechterRegex -Muster '^(?:.*\\)?([^\\=]+?) = (\S*)\s*$'
    $k.Lokal = New-WaechterRegex -Muster '^(?:localhost|127\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}|::1|\[::1\]|0\.0\.0\.0|<local>)(?::[0-9]{1,5})?\z'
    $k.Paste = New-WaechterRegex -Muster '(?:pastebin\.com|paste\.ee|hastebin\.com|rentry\.co|ghostbin|transfer\.sh|temp\.sh|0x0\.st|gofile\.io|anonfiles|cdn\.discordapp\.com)'
    $k.BrowserSchalter = New-WaechterRegex -Muster '--(?:load-extension|remote-debugging-port|remote-debugging-pipe|disable-extensions-except)\b|(?:^|\s)"?https?://'
    $k.BrowserName = New-WaechterRegex -Muster '(?:chrome|brave|edge|firefox|opera|vivaldi|browser)'
    $k.RechteStark = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($r in @('debugger', 'nativeMessaging', 'management', 'proxy')) { [void]$k.RechteStark.Add($r) }
    $k.RechteMitBreit = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($r in @('cookies', 'webRequest', 'webRequestBlocking')) { [void]$k.RechteMitBreit.Add($r) }
    $k.BreitHost = New-WaechterRegex -Muster '^(?:<all_urls>|(?:\*|https?|wss?)://\*/.*)$'
    $k.StoreUpdate = New-WaechterRegex -Muster '^https://(?:clients2\.google\.com/service/update2/crx|edge\.microsoft\.com/extensionwebstorebase/v1/crx|extensionwebstorebase\.edgesv\.net/v1/crx)'
    $k.BrowserRichtlinie = New-WaechterRegex -Muster '^(?:ProxyServer|ProxyPacUrl|ProxySettings|HomepageLocation|NewTabPageLocation|DefaultSearchProviderSearchURL|DefaultSearchProviderNewTabURL)$'
    $k.DiscordStandard = New-WaechterRegex -Muster '^[\x20\t]*module\.exports[\x20\t]*=[\x20\t]*require\([\x20\t]*[''"]\./core\.asar[''"][\x20\t]*\)[\x20\t]*;?[\x20\t]*\z' -MitGrossKlein
    $k.DiscordMod = New-WaechterRegex -Muster '(?:betterdiscord|vencord|equicord|replugged|powercord|openasar|shelter)'
    $hook = 'web' + 'hooks'
    $k.DiscordGefahr = New-WaechterRegex -Muster ('(?:discord(?:app)?\.com/api/(?:v\d+/)?' + $hook + '|api\.telegram\.org|getToken|\btokens?\b|localStorage|' +
        'onBeforeRequest|onHeadersReceived|onCompleted|/users/@me|/auth/login|mfa/totp|billing|paypal|child_process|' + ('ev' + 'al') + '\()')
    $k.ZertVerdacht = New-WaechterRegex -Muster '(?:proxy|mitm|intercept|inspection|sniff)'
    $k.ZertWerkzeug = New-WaechterRegex -Muster '(?:fiddler|burp|portswigger|mkcert|mitmproxy|charles|telerik|httptoolkit)'
    $k.ZertDevNamen = @('*.dev.internal', 'host.docker.internal', 'host.containers.internal')
    $k.ZertEbene = New-WaechterRegex -Muster '^[a-z0-9_-]+\z'
    $msW = [System.Collections.Generic.List[object]]::new()
    $k.MsWurzelSpki = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($w in @(
            @{ Name = 'Microsoft Root Certificate Authority 2010'; Spki = (
                'MIICIjANBgkqhkiG9w0BAQEFAAOCAg8AMIICCgKCAgEAuQieKOTk7AZOUGizQcV76662jq+BuiJEH2U0aUy+cEAX8hZ7' +
                '4nn9hu0NOfQbqK2SkB7LPXaPWtm1kRAuPAWNim0kVOcf7Vatg7RQnBWlF3SIWSD8CMWEdtNo1G8oeM5cuPNQkET/42Nf' +
                'vqGaLJYVBNYH/h6EIeBCMRHEKDaUz1CkYp7J1qtxALJbDOaW1AoklvX/xtW3G9fLtyFirxLcoV034xr7GkaYwJvA52Mf' +
                'KgiTAn4eao7ynxiJ5CKForGEV0D/9Q7Yb5zt4kUxAc0X6X+wgUXjqiFAJqFyqqdPPAEFfu6DWLFeBmOZYpF4grcNkwwk' +
                'arQb2yfsX5UEP5NKMPWXGLOn+RmnkzMdAcjbIlJc1yXJRvmi+4dZQ76bYrGNLYZEGkaseGF+MAn6ronEQSoiZgOROUWc' +
                'x4sMqMoNL/tS6gz3YzMjnf6wH61n1qdQA8YEcGO1LLGGWkO3+675biluISFBJgaMycPusMKFk6G5hdnmMmxLTD/WXaPl' +
                'tZ13w5zAVbd0AOO4OKuDl1DhmkIkHcbAozDRGlrIUjT3c/HHGB8zrXrsy0Fg8yOUIMJIRaxcUcYugMLidxW9hYftNp2W' +
                'ke4AtaNw7J/jjYBog3a6r11wUiIW4mb7urPFwvc+L3emyt7BpsZITMM3USPTJ9e4TnCW8KFEdq94z5rhZhMCAwEAAQ==') },
            @{ Name = 'Microsoft Root Certificate Authority 2011'; Spki = (
                'MIICIjANBgkqhkiG9w0BAQEFAAOCAg8AMIICCgKCAgEAsoBBqjU4TRNyMmgiTbiy8f/VUrxsx/XSSow27tHCXH6Miq6v' +
                'EyhvwHPjOs7QJahaOm3vqLhZqxMjaM0MKYfRb4Bcj0R/XZABUlisUcVfKofc3NgKHcEDuXuwVuij3mRhwp7483y57A21' +
                'VP5MtmVPiPCcSJkMQgsJfDFZF3kGeCiNiTpMAyW+cWpcC+eEYKSZIuPSr4Skp/vRmO0Mqd6UieEOoNzAzpk96ghSu1Z5' +
                '5B+Euh64tMRJXE8xS4fd3QVnJpmA4HERo7ilQeKkU7n3MimDDBO/Nl4Es0tDRy9r4pEe05hP3UIHyOgdEvyZqWs+kn7I' +
                '1mk6/GS9tgmdyv0MC6Kbd2BLA5SkMGkS1kItwUFMytyq/Y9bg0aa2fyx0eOzyX9Ies0k8EGPXHTQrLAQIAZJt8ctIchX' +
                '49CG8wNo+9DOccGJmUpkAWz97DCRz0E8ksfluoYdYYTHX4M5Yq60ki9H8wv4VeugH1nQu3SbHtB25vLpBtcQ6Ppk3mnG' +
                'NZaIAvBGuD8nmW/LcYkpNfdIFgI1j9V5fE0Cz1/rioNPRXGI+akNTnLpwpwHz0kbTgQOY1GMXtgAwVUstsbgwmVOyTQ5' +
                '9ZyzxH7oYW4TXxXEX9l+7R3O7kTsyy6Gsew49nDtq1wTwdkPDceAslXtNPesm+TD2udHPKa1jzHfxUuv6/ECAwEAAQ==') },
            @{ Name = 'Microsoft Root Certificate Authority (2001)'; Spki = (
                'MIICIjANBgkqhkiG9w0BAQEFAAOCAg8AMIICCgKCAgEA8136gGfUWqepDCyQINA1CDx1hM23B4mcidrezsNg+pFoWp6U' +
                'cSkYdnzC4MgldpQOWPoENDbm36/3gLrpWAsrk+WdBeN3IpH3NGQ8IpEdXuEJkLwU/vx1WBnhebcHkqOuiFkI2J8HygNY' +
                '/GgpbTLX0qjLS/zhC0gyT+bruK1P5FxvE5SZ25XVdduoGreUkbR3W/VIDI9qeX0UcAR9ba+Q9dpw2Ee3v5svbOcFt+ER' +
                'YKx5kRR8xdam5OF+1cN+5ZLSPAC1NoLeeeFt87Vu+J8zyctSfXOYNtuLoWuilZebo97CTSb/BpZnJQbI56zk7hIzlTGZ' +
                'yDUITjTKeVPVtb5jMllANsClTgRNPdtbBzPkWL/vP1Nk2EJZNVf9D0V8JARNntY4dBGXIpDOaER0km/VS2+whuPHNkKg' +
                '0PzBwFr5o2G5MEdxlgoWsJHAQpXvEH8oauMqH7HkzQM/d3EExyD8SQ8dRYik18t+iK2OLexF28RRBMkq/OyGnpoRl1ve' +
                'zlOI5uK3/ayVwihA2+8EkN+BMznZskWlI4cGpVWJMbsGLWAOQRh9Hy61l8sR6xXVJKWU7xUUif1Lc/oyW/zRMwD5WWJw' +
                'BzLqLqtALXvK3SFnGzCZjxaqI6hB0bBuEZs2xN5AdJzhWGXBYB56WzjIj7sEJnzUFkDltmtsqob9AL/OwTUCAwEAAQ==') })) {
        $spki = [Convert]::FromBase64String([string]$w.Spki)
        $msW.Add(@{ Name = [string]$w.Name; Spki = $spki })
        [void]$k.MsWurzelSpki.Add((Get-SystemSha256Hex -Daten $spki))
    }
    $k.MsWurzeln = $msW.ToArray()
    $k.MicrosoftWort = New-WaechterRegex -Muster '[Mm][Ii][Cc][Rr][Oo][Ss][Oo][Ff][Tt]' -MitGrossKlein
    $fern = [System.Collections.Generic.List[object]]::new()
    foreach ($p in @(@('AnyDesk', 'anydesk'), @('TeamViewer', 'teamviewer'), @('RustDesk', 'rustdesk'), @('UltraViewer', 'ultraviewer'),
            @('Supremo', '\bsupremo'), @('AeroAdmin', 'aeroadmin'), @('Ammyy Admin', 'ammyy|\baa_v3\b'),
            @('ScreenConnect (ConnectWise Control)', 'screenconnect|connectwise control'), @('Splashtop', 'splashtop|\bsrservice\b|\bsrmanager\b|\bstrwinclt\b'),
            @('LogMeIn / GoTo', 'logmein(?! ?hamachi)|gotoassist|goto ?resolve'), @('Remote Utilities', 'remote utilities|\brutserv\b|\brfusclient\b'),
            @('NetSupport Manager', 'netsupport'), @('Atera', 'ateraagent|atera networks'), @('Zoho Assist', 'zoho ?assist|\bzaservice\b'),
            @('DWService', 'dwagent|dwservice'), @('Chrome Remotedesktop', 'chrome remote desktop|\bremoting_host\b'),
            @('Radmin', 'radmin(?! ?(?:vpn|viewer))|\brserver3\b'), @('VNC', 'tightvnc|ultravnc|realvnc|tigervnc|vnc server|\bvncserver\b|\bwinvnc\b|\btvnserver\b'))) {
        $fern.Add([pscustomobject]@{ Name = $p[0]; Rx = (New-WaechterRegex -Muster $p[1]); NurProzess = $false })
    }
    $fern.Add([pscustomobject]@{ Name = 'Windows-Remotehilfe (Quick Assist)'; Rx = (New-WaechterRegex -Muster '^quickassist\.exe$'); NurProzess = $true })
    $k.FernTools = $fern.ToArray()
    $k.DllEndungen = Get-SystemMenge @('.dll', '.ocx', '.cpl')
    $k.DllLader = Get-SystemMenge @('rundll32', 'regsvr32')
    $k.LadeErstes = Get-SystemMenge @('rundll32', 'regsvr32', 'wscript', 'cscript', 'mshta', 'conhost', 'python', 'pythonw', 'py', 'node')
    $k.LadeFile = Get-SystemMenge @('powershell', 'pwsh', 'powershell_ise')
    $k.LadePaket = Get-SystemMenge @('/i', '/package', '/a', '/x', '-i', '-package', '-a', '-x')
    $k.LadeJar = Get-SystemMenge @('java', 'javaw')
    $k.LadePython = Get-SystemMenge @('python', 'pythonw', 'py')
    $k.LadeMitWert = Get-SystemMengeExakt @('-W', '-X', '--check-hash-based-pycs', '-C', '--conditions', '--input-type', '--title',
        '--inspect-port', '--env-file', '--redirect-warnings', '--width', '--height', '--signal', '--server', '--vtmode', '--feature')
    $k.LadeNodeWert = Get-SystemMengeExakt @('-r', '--require', '--import', '--loader', '--experimental-loader')
    $k.LadeNodeEnde = Get-SystemMengeExakt @('-e', '--eval', '-p', '--print')
    $se = Get-SystemMenge @('.ps1', '.psm1', '.bat', '.cmd', '.vbs', '.vbe', '.js', '.jse', '.wsf', '.wsh', '.hta', '.msi', '.msp',
        '.jar', '.lnk', '.url', '.website', '.sct', '.wsc', '.appref-ms', '.application', '.reg', '.inf', '.chm', '.msc', '.gadget',
        '.ws', '.vb', '.psd1', '.ps1xml', '.appx', '.msix', '.appxbundle', '.msixbundle')
    foreach ($pe in $script:WaechterPeEndungen) { [void]$se.Add([string]$pe) }
    $k.StartEndungen = $se
    $k.WinlogonNamen = Get-SystemMenge @('Shell', 'Userinit', 'Taskman')
    $k.HostsLokal = Get-SystemMenge @('localhost', 'localhost.localdomain', 'local', 'broadcasthost', 'ip6-localhost', 'ip6-loopback')
    $k.SperrIp = Get-SystemMenge @('0.0.0.0', '::', '::1', '0:0:0:0:0:0:0:0', '0:0:0:0:0:0:0:1')
    $k.ProxyModusHarmlos = Get-SystemMenge @('direct', 'system', 'auto_detect', '')
    $k.DefenderAusNamen = Get-SystemMenge @('DisableAntiSpyware', 'DisableAntiVirus', 'DisableRoutinelyTakingAction')
    $k.SigSchlecht = Get-SystemMenge @('Unsigniert', 'Ungueltig', 'Manipuliert', 'NichtVertrauenswuerdig')
    $k.ProfilAuslassen = Get-SystemMenge @('System Profile', 'Guest Profile')
    $uz = [System.Collections.Generic.List[char]]::new()
    foreach ($r in @(@(0x200B, 0x200F), @(0x202A, 0x202E), @(0x2060, 0x2064), @(0x2066, 0x2069), @(0x00AD, 0x00AD), @(0x034F, 0x034F),
            @(0x115F, 0x1160), @(0x180E, 0x180E), @(0x3164, 0x3164), @(0xFE00, 0xFE0F), @(0xFEFF, 0xFEFF))) {
        for ($c = [int]$r[0]; $c -le [int]$r[1]; $c++) { $uz.Add([char]$c) }
    }
    $k.UnsichtbarZeichen = $uz.ToArray()
    $k.UnsichtbarMenge = [System.Collections.Generic.HashSet[char]]::new()
    foreach ($c in $k.UnsichtbarZeichen) { [void]$k.UnsichtbarMenge.Add($c) }
    $k.Unsichtbar = New-WaechterRegex -Muster '[\u200B-\u200F\u202A-\u202E\u2060-\u2064\u2066-\u2069\u00AD\u034F\u115F\u1160\u180E\u3164\uFE00-\uFE0F\uFEFF]' -MitGrossKlein
    $k.NetzGrund = [string]$script:WaechterNetzwerkPfadGrund
    if ([string]::IsNullOrEmpty($k.NetzGrund)) { $k.NetzGrund = 'Netzwerkpfad, nicht geprueft' }
    $k.HostsVariable = New-WaechterRegex -Muster '%([A-Za-z]+)%' -MitGrossKlein
    $k.HostsRestVariable = New-WaechterRegex -Muster '%[^%]+%' -MitGrossKlein
    $k.JsonLocker = New-WaechterRegex -Muster '("(?:\\.|[^"\\])*")|//[^\n]*|/\*[\s\S]*?\*/|,(?=\s*[\]}])' -MitGrossKlein
    $k.ErweiterungsId = New-WaechterRegex -Muster '^[a-p]{32}\z' -MitGrossKlein
    $k.TreiberTyp = New-WaechterRegex -Muster '(?:driver|treiber|kernel)'
    $k.DienstTyp = New-WaechterRegex -Muster '(?:service|dienst)'
    $k.TreiberListe = @(
        @{ Name = 'iqvw64e.sys'; Werkzeug = 'der Intel-Netzwerkdiagnose'; Beleg = ('CVE-2015-2291 (Intel-Ethernet-Diagnosetreiber vor Version 1.3.1.0, Kernel-Rechte ueber praeparierte Steueraufrufe); das Werkzeug ' + ('kd' + 'mapper') + ' laedt genau diese Datei.') }
        @{ Name = 'iqvw64.sys'; Werkzeug = 'der Intel-Netzwerkdiagnose'; Beleg = 'CVE-2015-2291 nennt IQVW64.sys vor Version 1.3.1.0 ausdruecklich (Kernel-Rechte ueber praeparierte Steueraufrufe).' }
        @{ Name = 'RTCore64.sys'; Werkzeug = 'MSI Afterburner bzw. RivaTuner'; Beleg = 'CVE-2019-16098: Jeder angemeldete Benutzer kann damit beliebigen Speicher, I/O-Ports und MSR lesen und schreiben (MSI Afterburner 4.6.2.15658).' }
        @{ Name = 'NTIOLib_X64.sys'; Werkzeug = 'MSI-Programmen (z.B. MSI Center, Dragon Center, Live Update)'; Beleg = 'CVE-2026-6102 (MSI Center 2.0.66.0, ZDI-26-430); der Zugriff auf den physischen Speicher ist seit 2016 veroeffentlicht (Exploit-DB 40426).' }
        @{ Name = 'dbutil_2_3.sys'; Werkzeug = 'Dells Firmware-Aktualisierung (dbutil 2.3)'; Beleg = 'CVE-2021-21551: Unzureichende Zugriffskontrolle erlaubt angemeldeten Benutzern, sich hoehere Rechte zu verschaffen.' }
        @{ Name = 'gdrv.sys'; Werkzeug = 'GIGABYTE-Programmen (APP Center, AORUS Graphics Engine, XTREME Gaming Engine, OC GURU II)'; Beleg = 'CVE-2018-19320: Der Treiber GDrv bietet jedem Programm Kopieren im Kernel-Speicher an.' }
        @{ Name = 'WinRing0x64.sys'; Werkzeug = 'WinRing0 (z.B. EVGA Precision X1, aeltere Luefter-, RGB- und Hardware-Monitor-Programme)'; Beleg = 'CVE-2020-14979: WinRing0x64.sys 1.2.0 gibt normalen Benutzern Zugriff auf Speicher, I/O-Ports und MSR.' }
        @{ Name = 'Capcom.sys'; Werkzeug = 'dem Spiel Street Fighter V von Capcom (2016)'; Beleg = 'Der Treiber fuehrt vom Programm uebergebenen Code im Windows-Kern aus und schaltet dafuer den Schutz SMEP ab (Exploit-DB 40451).' }
        @{ Name = 'mhyprot2.sys'; Werkzeug = 'dem Anti-Cheat von Genshin Impact (HoYoverse, frueher miHoYo)'; Beleg = 'CVE-2020-36603: Programme ohne Adminrechte koennen damit Code mit SYSTEM-Rechten ausfuehren.' })
    $k.TreiberListeDatei = Get-SystemTabelle
    $k.TreiberListeVersion = Get-SystemTabelle
    foreach ($e in $k.TreiberListe) {
        $k.TreiberListeDatei[[string]$e.Name] = $e
        $k.TreiberListeVersion[[string]$e.Name] = $e
        $k.TreiberListeVersion[([string]$e.Name).Substring(0, ([string]$e.Name).Length - 4)] = $e
    }
    $k.StartKritisch = Get-SystemMenge @('DISABLE_INTEGRITY_CHECKS', 'NOINTEGRITYCHECKS')
    $k.StartHoch = Get-SystemMenge @('TESTSIGNING')
    $k.TreiberKopie = New-WaechterRegex -Muster '^(?:dump|hiber)_'
    $k.TreiberLaufwerk = New-WaechterRegex -Muster '^[a-z]:\\'
    $k.TreiberWechsel = Get-SystemMenge @('Removable', 'CDRom', 'NoRootDirectory')
    $script:SystemKonst = $k
    return $k
}

function Get-SystemMenge {
    param([string[]]$Werte)
    $m = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($w in $Werte) { [void]$m.Add([string]$w) }
    return , $m
}

function Get-SystemMengeExakt {
    param([string[]]$Werte)
    $m = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)
    foreach ($w in $Werte) { [void]$m.Add([string]$w) }
    return , $m
}

function Get-SystemTabelle {
    return , ([hashtable]::new([System.StringComparer]::OrdinalIgnoreCase))
}

function Get-SystemGleich {
    param([AllowNull()][string]$A, [AllowNull()][string]$B)
    return [string]::Equals($A, $B, [System.StringComparison]::OrdinalIgnoreCase)
}

function Get-SystemEnthalten {
    param([AllowNull()][object[]]$Liste, [AllowNull()][string]$Wert)
    foreach ($x in $Liste) { if ([string]::Equals([string]$x, $Wert, [System.StringComparison]::OrdinalIgnoreCase)) { return $true } }
    return $false
}

function Get-SystemZugriff {
    param([AllowNull()][string]$Pfad)
    return (Get-WaechterNetzwerkPruefung -Pfad $Pfad)
}

function Get-SystemDateiDa {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $false }
    $np = Get-SystemZugriff $Pfad
    if (-not $np.Ok -or -not $np.Existiert) { return $false }
    $p = $Pfad; if ($np.Normiert) { $p = [string]$np.Normiert }
    try { return [System.IO.File]::Exists($p) } catch { return $false }
}

function Get-SystemDarfLesen {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $false }
    $np = Get-SystemZugriff $Pfad
    if (-not $np.Ok -or -not $np.Existiert -or $np.NurOnline) { return $false }
    $p = $Pfad; if ($np.Normiert) { $p = [string]$np.Normiert }
    try { return [System.IO.File]::Exists($p) } catch { return $false }
}

function Get-SystemOrdnerDa {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $false }
    $np = Get-SystemZugriff $Pfad
    if (-not $np.Ok -or -not $np.Existiert) { return $false }
    $p = $Pfad; if ($np.Normiert) { $p = [string]$np.Normiert }
    try { return [System.IO.Directory]::Exists($p) } catch { return $false }
}

function Get-SystemWurzelFrei {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [AllowNull()][string]$Pfad)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $false }
    $np = Get-SystemZugriff $Pfad
    if (-not $np.Ok) {
        if (-not $Kontext.Cache.ContainsKey('System.WurzelWarnung')) {
            $Kontext.Cache['System.WurzelWarnung'] = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        }
        if ($Kontext.Cache['System.WurzelWarnung'].Add($Pfad)) {
            Write-WaechterStatus -Typ Warnung ('Ordner ausgelassen: ' + (ConvertTo-WaechterAnzeigeText $Pfad) + ' (' + [string]$np.Grund + ')')
        }
        return $false
    }
    if (-not $np.Existiert) { return $false }
    $p = $Pfad; if ($np.Normiert) { $p = [string]$np.Normiert }
    try { return [System.IO.Directory]::Exists($p) } catch { return $false }
}

function Get-SystemPfadAusBefehl {
    param([AllowNull()][string]$Befehl)
    if ([string]::IsNullOrWhiteSpace($Befehl)) { return $null }
    $b = $Befehl.Trim($script:WaechterAsciiLeerraum)
    if ($b.Length -eq 0) { return $null }
    return (Get-WaechterPfadAusBefehl $b)
}

function Get-SystemPfadeAusBefehl {
    param([AllowNull()][string]$Befehl)
    $liste = [System.Collections.Generic.List[string]]::new()
    if ([string]::IsNullOrWhiteSpace($Befehl)) { return , $liste.ToArray() }
    foreach ($x in (Get-WaechterPfadeAusBefehl $Befehl)) {
        $y = [string]$x
        if ($y -and -not $liste.Contains($y)) { $liste.Add($y) }
    }
    return , $liste.ToArray()
}

function Get-SystemBefehlPfade {
    param([AllowNull()][string]$Befehl, [AllowNull()][string]$Programm)
    $liste = [System.Collections.Generic.List[string]]::new()
    if ([string]::IsNullOrWhiteSpace($Befehl)) { return , $liste.ToArray() }
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $texte = [System.Collections.Generic.List[string]]::new(); $texte.Add($Befehl)
    if ($Befehl.IndexOf([char]'%') -ge 0 -and (Test-WaechterCmdBefehl -Befehl $Befehl -Programm $Programm)) {
        $e = Expand-WaechterUmgebung -Text $Befehl
        if ($e.Geaendert) { $texte.Add([string]$e.Text) }
    }
    foreach ($t in $texte) { foreach ($x in (Get-SystemPfadeAusBefehl $t)) { if ($gesehen.Add($x)) { $liste.Add($x) } } }
    return , $liste.ToArray()
}

function Get-SystemLesarten {
    param([AllowNull()][string]$Text, [AllowNull()][string]$Art)
    $liste = [System.Collections.Generic.List[object]]::new()
    if ($null -eq $Text) { return , $liste.ToArray() }
    $e = Expand-WaechterUmgebung -Text $Text
    if (-not $e.Geaendert) {
        $liste.Add([pscustomobject]@{ Text = $Text; Ersetzt = $false; Verschachtelt = $false })
        return , $liste.ToArray()
    }
    if (-not [string]::Equals([string]$Art, 'ExpandString', [System.StringComparison]::Ordinal)) {
        $liste.Add([pscustomobject]@{ Text = $Text; Ersetzt = $false; Verschachtelt = $false })
    }
    $liste.Add([pscustomobject]@{ Text = [string]$e.Text; Ersetzt = $true; Verschachtelt = [bool]$e.Verschachtelt })
    return , $liste.ToArray()
}

function Get-SystemAutostartPfade {
    param([Parameter(Mandatory = $true)][psobject]$Wert)
    $liste = [System.Collections.Generic.List[object]]::new()
    $t = [string]$Wert.Wert
    if ([string]::IsNullOrWhiteSpace($t)) { return , $liste.ToArray() }
    foreach ($l in (Get-SystemLesarten -Text $t -Art ([string]$Wert.Art))) {
        $liste.Add([pscustomobject]@{ Haupt = (Get-SystemPfadAusBefehl $l.Text); Pfade = (Get-SystemBefehlPfade -Befehl $l.Text); Ersetzt = $l.Ersetzt; Verschachtelt = $l.Verschachtelt })
    }
    return , $liste.ToArray()
}

function Get-SystemBefehlArgumente {
    param([AllowNull()][string]$Text, [AllowNull()][string]$Ziel)
    $liste = [System.Collections.Generic.List[string]]::new()
    if ([string]::IsNullOrEmpty($Text)) { return , $liste.ToArray() }
    $oi = [System.StringComparison]::OrdinalIgnoreCase
    $trenn = [char[]]@([char]'\', [char]'/')
    $b = $Text.Trim([char[]]@([char]32, [char]9))
    $anfang = $b.Length
    if ($b.Length -gt 0 -and [int]$b[0] -eq 34) {
        $zu = $b.IndexOf([char]34, 1)
        if ($zu -gt 1) { $anfang = $zu + 1 }
    } elseif ($b.Length -gt 0) {
        $grenzen = [System.Collections.Generic.List[int]]::new()
        for ($i = 1; $i -lt $b.Length; $i++) {
            $c = [int]$b[$i]; $v = [int]$b[$i - 1]
            if (($c -eq 32 -or $c -eq 9) -and -not ($v -eq 32 -or $v -eq 9)) { $grenzen.Add($i) }
        }
        $grenzen.Add($b.Length)
        $anfang = $grenzen[0]
        if (-not [string]::IsNullOrEmpty($Ziel)) {
            $blatt = $Ziel.Substring($Ziel.LastIndexOfAny($trenn) + 1)
            for ($g = 0; $g -lt $grenzen.Count -and $g -lt 12; $g++) {
                $akku = $b.Substring(0, $grenzen[$g]).TrimEnd([char]',')
                $n = $akku.Substring($akku.LastIndexOfAny($trenn) + 1)
                if ([string]::Equals($n, $blatt, $oi) -or [string]::Equals(($n + '.exe'), $blatt, $oi)) { $anfang = $grenzen[$g]; break }
            }
        }
    }
    $sb = [System.Text.StringBuilder]::new()
    $inZitat = $false; $hat = $false
    for ($i = $anfang; $i -lt $b.Length; $i++) {
        $c = $b[$i]
        if ([int]$c -eq 34) { $inZitat = -not $inZitat; $hat = $true; continue }
        if (-not $inZitat -and ([int]$c -eq 32 -or [int]$c -eq 9)) {
            if ($hat) { $liste.Add($sb.ToString()); [void]$sb.Clear(); $hat = $false }
            continue
        }
        [void]$sb.Append($c); $hat = $true
    }
    if ($hat) { $liste.Add($sb.ToString()) }
    return , $liste.ToArray()
}

function Get-SystemLadeArgumente {
    param([AllowNull()][string]$Programm, [AllowNull()][string[]]$Argumente)
    $liste = [System.Collections.Generic.List[string]]::new()
    if ([string]::IsNullOrEmpty($Programm) -or $null -eq $Argumente -or $Argumente.Count -eq 0) { return , $liste.ToArray() }
    $k = Get-SystemKonstanten
    $oi = [System.StringComparison]::OrdinalIgnoreCase
    $n = $Programm.Substring($Programm.LastIndexOfAny([char[]]@([char]'\', [char]'/')) + 1)
    $pp = $n.LastIndexOf([char]'.'); if ($pp -gt 0) { $n = $n.Substring(0, $pp) }
    $a = $Argumente
    if ($k.LadeFile.Contains($n)) {
        $striche = [char[]]@([char]'-', [char]0x2013, [char]0x2014, [char]0x2015)
        for ($i = 0; $i -lt $a.Count - 1; $i++) {
            $t = [string]$a[$i]
            if ($t.Length -lt 2) { continue }
            $s = $t.TrimStart($striche)
            if ($s.Length -eq $t.Length) { if ($t[0] -ne [char]'/') { continue }; $s = $t.Substring(1) }
            if ($s.Length -gt 0 -and 'file'.StartsWith($s, $oi)) { $liste.Add([string]$a[$i + 1]); break }
        }
        return , $liste.ToArray()
    }
    if ([string]::Equals($n, 'msiexec', $oi)) {
        for ($i = 0; $i -lt $a.Count - 1; $i++) { if ($k.LadePaket.Contains([string]$a[$i])) { $liste.Add([string]$a[$i + 1]) } }
        return , $liste.ToArray()
    }
    if ($k.LadeJar.Contains($n)) {
        for ($i = 0; $i -lt $a.Count - 1; $i++) { if ([string]::Equals([string]$a[$i], '-jar', $oi)) { $liste.Add([string]$a[$i + 1]); break } }
        return , $liste.ToArray()
    }
    if (-not $k.LadeErstes.Contains($n)) { return , $liste.ToArray() }
    $istDll = $k.DllLader.Contains($n)
    $istRegsvr = [string]::Equals($n, 'regsvr32', $oi)
    $istWsh = ([string]::Equals($n, 'wscript', $oi) -or [string]::Equals($n, 'cscript', $oi))
    $istNode = [string]::Equals($n, 'node', $oi)
    $mitStrich = -not ($istWsh -or [string]::Equals($n, 'mshta', $oi))
    $kenntEnde = ($istNode -or $k.LadePython.Contains($n))
    for ($i = 0; $i -lt $a.Count; $i++) {
        $t = [string]$a[$i]
        if ($t.Length -eq 0) { continue }
        $schalter = (($mitStrich -and $t[0] -eq [char]'-') -or ($istRegsvr -and $t[0] -eq [char]'/') -or ($istWsh -and $t.StartsWith('//', [System.StringComparison]::Ordinal)))
        if (-not $schalter) {
            if ($istDll) { $kp = $t.IndexOf([char]','); if ($kp -ge 0) { $t = $t.Substring(0, $kp) } }
            $liste.Add($t)
            break
        }
        if ($istRegsvr -and $t.Length -gt 3 -and $t.Substring(1, 2).Equals('i:', $oi)) { $liste.Add($t.Substring(3)); continue }
        if ($kenntEnde -and [string]::Equals($t, '--', [System.StringComparison]::Ordinal)) {
            if ($i + 1 -lt $a.Count) { $liste.Add([string]$a[$i + 1]) }
            break
        }
        if ($istNode -and $k.LadeNodeEnde.Contains($t)) { break }
        if ($istNode -and $k.LadeNodeWert.Contains($t)) { if ($i + 1 -lt $a.Count) { $liste.Add([string]$a[$i + 1]) }; $i++; continue }
        if ($k.LadeMitWert.Contains($t)) { $i++ }
    }
    return , $liste.ToArray()
}

function Test-SystemStartEndung {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrEmpty($Pfad)) { return $false }
    $k = Get-SystemKonstanten
    $rand = [char[]]@([char]32, [char]9, [char]34, [char]39, [char]0x2018, [char]0x2019, [char]0x201A, [char]0x201B)
    $p0 = $Pfad.Trim($rand)
    foreach ($p in @($p0, $p0.TrimEnd([char[]]@([char]0x2E, [char]0x20, [char]0x85, [char]0xA0)))) {
        $name = $p.Substring($p.LastIndexOfAny([char[]]@([char]'\', [char]'/')) + 1)
        $punkt = $name.LastIndexOf([char]'.')
        if ($punkt -lt 0 -or $punkt -ge $name.Length - 1) { continue }
        if ($k.StartEndungen.Contains($name.Substring($punkt))) { return $true }
    }
    return $false
}

function Test-SystemNochErsetzbar {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text) -or $Text.IndexOf([char]'%') -lt 0) { return $false }
    if ((Expand-WaechterUmgebung -Text $Text -Systemkonto).Geaendert) { return $true }
    return [bool](Expand-WaechterUmgebung -Text $Text).Geaendert
}

function Get-SystemVerschachteltOrt {
    param([AllowNull()][string]$Text, [AllowNull()][string]$Ziel)
    if (-not [string]::IsNullOrEmpty($Ziel) -and (Test-SystemNochErsetzbar $Ziel)) { return [pscustomobject]@{ Ort = 'Ziel'; Pfad = $Ziel; Unsicher = $false } }
    if ([string]::IsNullOrEmpty($Text)) { return [pscustomobject]@{ Ort = 'Argument'; Pfad = $null; Unsicher = $false } }
    if ([string]::IsNullOrEmpty($Ziel)) { return [pscustomobject]@{ Ort = 'Ziel'; Pfad = $null; Unsicher = $true } }
    $zeile = $Text.Trim([char[]]@([char]32, [char]9))
    if ($zeile.Length -gt 0 -and [int]$zeile[0] -ne 34 -and -not (Get-SystemDateiDa $Ziel)) { return [pscustomobject]@{ Ort = 'Ziel'; Pfad = $Ziel; Unsicher = $true } }
    $k = Get-SystemKonstanten
    $basis = $Ziel.Substring($Ziel.LastIndexOfAny([char[]]@([char]'\', [char]'/')) + 1)
    $pp = $basis.LastIndexOf([char]'.'); if ($pp -gt 0) { $basis = $basis.Substring(0, $pp) }
    $argumente = Get-SystemBefehlArgumente -Text $Text -Ziel $Ziel
    if ($k.LadeErstes.Contains($basis) -or $k.LadeFile.Contains($basis) -or $k.LadeJar.Contains($basis) -or
        [string]::Equals($basis, 'msiexec', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($basis, 'cmd', [System.StringComparison]::OrdinalIgnoreCase)) {
        if (Test-WaechterCmdBefehl -Befehl $Text -Programm $Ziel) { return [pscustomobject]@{ Ort = 'Cmd'; Pfad = $null; Unsicher = $false } }
        foreach ($x in (Get-SystemLadeArgumente -Programm $Ziel -Argumente $argumente)) {
            if ($x -and (Test-SystemNochErsetzbar $x)) { return [pscustomobject]@{ Ort = 'Lade'; Pfad = $x; Unsicher = $false } }
        }
    }
    $teiler = [char[]]@([char]',', [char]';', [char]'&', [char]'|', [char]'<', [char]'>')
    foreach ($t in $argumente) {
        if (-not (Test-SystemNochErsetzbar $t)) { continue }
        foreach ($teil in $t.Split($teiler)) {
            if ($teil -and (Test-SystemNochErsetzbar $teil) -and (Test-SystemStartEndung $teil)) { return [pscustomobject]@{ Ort = 'Lade'; Pfad = $teil; Unsicher = $false } }
        }
    }
    return [pscustomobject]@{ Ort = 'Argument'; Pfad = $null; Unsicher = $false }
}

function Get-SystemUnsichtbar {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return , [string[]]@() }
    $k = Get-SystemKonstanten
    if ($Text.IndexOfAny($k.UnsichtbarZeichen) -lt 0) { return , [string[]]@() }
    $codes = [System.Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt $Text.Length; $i++) {
        $c = $Text[$i]
        if (-not $k.UnsichtbarMenge.Contains($c)) { continue }
        $code = [int]$c
        if ($code -eq 0x200C -or $code -eq 0x200D -or $code -eq 0x034F -or ($code -ge 0xFE00 -and $code -le 0xFE0F)) {
            $vor = 0; $nach = 0
            if ($i -gt 0) { $vor = [int]$Text[$i - 1] }
            if ($i + 1 -lt $Text.Length) { $nach = [int]$Text[$i + 1] }
            if (-not ($vor -ge 0x20 -and $vor -le 0x7E -and $nach -ge 0x20 -and $nach -le 0x7E)) { continue }
        }
        $t = 'U+' + $code.ToString('X4')
        if (-not $codes.Contains($t)) { $codes.Add($t) }
    }
    return , [string[]]$codes.ToArray()
}

function Get-SystemOhneUnsichtbar {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return $Text }
    $k = Get-SystemKonstanten
    if ($Text.IndexOfAny($k.UnsichtbarZeichen) -lt 0) { return $Text }
    return $k.Unsichtbar.Replace($Text, '')
}

function Write-SystemElementFehler {
    param([AllowNull()][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Pruefung, [AllowNull()][object]$Fehler)
    Write-WaechterElementFehler -Kontext $Kontext -Pruefung $Pruefung -Fehler $Fehler
}

function Write-SystemElementFehlerSumme {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    Write-WaechterElementFehlerSumme -Kontext $Kontext
}

function Get-SystemZahl {
    param([AllowNull()][object]$Wert)
    if ($null -eq $Wert) { return $null }
    if ($Wert -is [bool]) { return [int]$Wert }
    if ($Wert -is [ValueType]) {
        try {
            $l = [long]$Wert
            if ($l -ge [int]::MinValue -and $l -le [int]::MaxValue) { return [int]$l }
        } catch { }
        return $null
    }
    $z = 0
    if ([int]::TryParse(([string]$Wert).Trim(), [ref]$z)) { return $z }
    return $null
}

function Get-SystemRegZahl {
    param([Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][string]$Name)
    return (Get-SystemZahl (Get-WaechterRegistryWert -Pfad $Pfad -Name $Name))
}

function Get-SystemIstOeffentlicheIp {
    param([AllowNull()][string]$Adresse)
    if ([string]::IsNullOrWhiteSpace($Adresse)) { return $false }
    $ip = $null
    if (-not [System.Net.IPAddress]::TryParse($Adresse.Trim().Trim('[', ']'), [ref]$ip)) { return $false }
    if ($ip.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetworkV6) {
        if ($ip.IsIPv4MappedToIPv6) { $ip = $ip.MapToIPv4() }
        else {
            if ([System.Net.IPAddress]::IsLoopback($ip) -or $ip.IsIPv6LinkLocal -or $ip.IsIPv6SiteLocal -or $ip.IsIPv6Multicast) { return $false }
            if ($ip.Equals([System.Net.IPAddress]::IPv6Any) -or $ip.Equals([System.Net.IPAddress]::IPv6None)) { return $false }
            $b6 = $ip.GetAddressBytes()
            if (($b6[0] -band 0xFE) -eq 0xFC) { return $false }
            return $true
        }
    }
    $o = $ip.GetAddressBytes()
    if (Test-WaechterPrivateIp -Oktette @([int]$o[0], [int]$o[1], [int]$o[2], [int]$o[3])) { return $false }
    if ($o[0] -ge 224 -or ($o[0] -eq 100 -and $o[1] -ge 64 -and $o[1] -le 127) -or ($o[0] -eq 255)) { return $false }
    return $true
}

function Get-SystemDistanz {
    param([string]$A, [string]$B)
    $a1 = $A.ToLowerInvariant(); $b1 = $B.ToLowerInvariant()
    $n = $a1.Length; $m = $b1.Length
    if ([Math]::Abs($n - $m) -gt 2) { return 3 }
    $d = New-Object 'int[,]' ($n + 1), ($m + 1)
    for ($i = 0; $i -le $n; $i++) { $d[$i, 0] = $i }
    for ($j = 0; $j -le $m; $j++) { $d[0, $j] = $j }
    for ($i = 1; $i -le $n; $i++) {
        for ($j = 1; $j -le $m; $j++) {
            $kosten = 1; if ($a1[$i - 1] -ceq $b1[$j - 1]) { $kosten = 0 }
            $ip = $i - 1; $jp = $j - 1
            $v = $d[$ip, $j] + 1
            $x = $d[$i, $jp] + 1; if ($x -lt $v) { $v = $x }
            $x = $d[$ip, $jp] + $kosten; if ($x -lt $v) { $v = $x }
            if ($i -gt 1 -and $j -gt 1 -and $a1[$i - 1] -ceq $b1[$j - 2] -and $a1[$i - 2] -ceq $b1[$j - 1]) {
                $ipp = $i - 2; $jpp = $j - 2
                $x = $d[$ipp, $jpp] + 1; if ($x -lt $v) { $v = $x }
            }
            $d[$i, $j] = $v
        }
    }
    return $d[$n, $m]
}

function Get-SystemVorfahren {
    param([Parameter(Mandatory = $true)][hashtable]$Index, [Parameter(Mandatory = $true)][int]$ProzessId)
    $namen = [System.Collections.Generic.List[string]]::new()
    $aktuell = $Index[$ProzessId]
    $schritte = 0
    while ($null -ne $aktuell -and $schritte -lt 8) {
        $eltern = $Index[[int]$aktuell.ParentProcessId]
        if ($null -eq $eltern -or [int]$eltern.ProcessId -eq [int]$aktuell.ProcessId) { break }
        if ($null -ne $eltern.CreationDate -and $null -ne $aktuell.CreationDate -and $eltern.CreationDate -gt $aktuell.CreationDate) { break }
        $namen.Add([string]$eltern.Name)
        $aktuell = $eltern; $schritte++
    }
    return ($namen -join ' > ')
}

function Get-SystemSignaturKurz {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $np = Get-SystemZugriff $Pfad
    $status = $null
    if (-not $np.Ok) { $status = 'NichtPruefbar'; if ($np.IstNetzwerk) { $status = 'Netzwerkpfad' } }
    elseif (-not $np.Existiert) { $status = 'NichtGefunden' }
    elseif ($np.NurOnline) { $status = 'NurOnline' }
    if ($null -ne $status) {
        $grund = [string]$np.Grund
        if ([string]::Equals($status, 'NurOnline', [System.StringComparison]::Ordinal)) { $grund = [string]$script:WaechterNurOnlineGrund }
        return [pscustomobject]@{ Status = $status; Signierer = ''; IstGueltig = $false; IstMicrosoft = $false; IstBekannt = $false; Grund = $grund }
    }
    $p = $Pfad; if ($np.Normiert) { $p = [string]$np.Normiert }
    $s = Get-WaechterSignatur -Pfad $p
    $name = Get-WaechterSigniererName $s.Signierer
    if ($null -eq $name) { $name = '' }
    return [pscustomobject]@{ Status = [string]$s.Status; Signierer = (ConvertTo-WaechterReinText $name); IstGueltig = [bool]$s.IstGueltig
        IstMicrosoft = [bool]$s.IstMicrosoft; IstBekannt = [bool]$s.IstBekannt; Grund = $null }
}

function Get-SystemNichtGeprueft {
    param([AllowNull()][object]$Signatur)
    if ($null -eq $Signatur) { return $false }
    $s = [string]$Signatur.Status
    return ([string]::Equals($s, 'Netzwerkpfad', [System.StringComparison]::Ordinal) -or [string]::Equals($s, 'NichtPruefbar', [System.StringComparison]::Ordinal) -or
        [string]::Equals($s, 'NurOnline', [System.StringComparison]::Ordinal) -or [string]::Equals($s, 'NichtGeprueft', [System.StringComparison]::Ordinal))
}

function Get-SystemHatEingebetteteSignatur {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    if (-not (Get-SystemDarfLesen $Pfad)) { return $false }
    try {
        $fs = [System.IO.File]::Open($Pfad, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
        try {
            $kopf = New-Object byte[] 64
            if ($fs.Read($kopf, 0, 64) -lt 64 -or $kopf[0] -ne 0x4D -or $kopf[1] -ne 0x5A) { return $false }
            $lfanew = [BitConverter]::ToInt32($kopf, 0x3C)
            if ($lfanew -lt 64 -or $lfanew -gt 65536) { return $false }
            [void]$fs.Seek($lfanew, [System.IO.SeekOrigin]::Begin)
            $pe = New-Object byte[] 264
            if ($fs.Read($pe, 0, 264) -lt 160) { return $false }
            if ($pe[0] -ne 0x50 -or $pe[1] -ne 0x45) { return $false }
            $magie = [BitConverter]::ToUInt16($pe, 24)
            $basis = 24 + 96; if ($magie -eq 0x20B) { $basis = 24 + 112 }
            $groesse = [BitConverter]::ToUInt32($pe, $basis + 32 + 4)
            return ($groesse -gt 0)
        } finally { $fs.Dispose() }
    } catch { return $false }
}

function Get-SystemDateiAktion {
    param([Parameter(Mandatory = $true)][string]$Pfad, [AllowNull()][object]$Signatur)
    $erg = @{ Aktion = (New-WaechterAktion -Typ Keine); DateiHash = $null; Geschuetzt = $false }
    if (-not (Get-SystemDarfLesen $Pfad)) { return $erg }
    if ($null -eq $Signatur) { $Signatur = Get-SystemSignaturKurz -Pfad $Pfad }
    if ($Signatur.IstGueltig -and $Signatur.IstMicrosoft) { $erg.Geschuetzt = $true; return $erg }
    $erg.DateiHash = Get-WaechterDateiHash -Pfad $Pfad
    $erg.Aktion = New-WaechterAktion -Typ Datei -Pfad $Pfad
    return $erg
}

function Get-SystemStufeHoch {
    param([Parameter(Mandatory = $true)][string]$Schwere, [string]$Bis = 'Kritisch')
    if ((Get-WaechterSchwereRang $Schwere) -ge (Get-WaechterSchwereRang $Bis)) { return $Schwere }
    return (Step-WaechterSchwere -Schwere $Schwere -Stufen 1 -Maximum $Bis)
}

function Get-SystemKurzOrt {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrEmpty($Pfad)) { return '' }
    $profil = Get-SystemBekannterOrdner -Art Profil
    if ($profil -and $Pfad.StartsWith($profil + '\', [System.StringComparison]::OrdinalIgnoreCase)) { return $Pfad.Substring($profil.Length + 1) }
    return $Pfad
}

function Get-SystemSignaturText {
    param([AllowNull()][object]$Signatur)
    if ($null -eq $Signatur) { return 'Signatur unbekannt' }
    if (Get-SystemNichtGeprueft $Signatur) {
        $g = [string]$Signatur.PSObject.Properties['Grund'].Value
        if ([string]::IsNullOrEmpty($g)) { $g = (Get-SystemKonstanten).NetzGrund }
        return $g
    }
    if ([string]::Equals([string]$Signatur.Status, 'NichtGefunden', [System.StringComparison]::Ordinal)) { return 'Datei nicht gefunden' }
    if ($Signatur.IstGueltig) {
        if ($Signatur.Signierer) { return ('gueltig signiert von "' + $Signatur.Signierer + '"') }
        return 'gueltig signiert'
    }
    if ([string]::Equals([string]$Signatur.Status, 'Unsigniert', [System.StringComparison]::Ordinal)) { return 'nicht signiert' }
    return ('Signatur ungueltig (' + $Signatur.Status + ')')
}

function Get-SystemZeitText {
    param([AllowNull()][object]$Zeit)
    if ($null -eq $Zeit) { return $null }
    try { $t = [datetime]$Zeit } catch { return $null }
    if ($t.Year -lt 1990) { return $null }
    return (Get-WaechterZeitText $t)
}

function Get-SystemTagText {
    param([AllowNull()][object]$Zeit)
    if ($null -eq $Zeit) { return 'unbekannt' }
    try { return ([datetime]$Zeit).ToString('dd.MM.yyyy HH:mm', [System.Globalization.CultureInfo]::InvariantCulture) } catch { return 'unbekannt' }
}

function Get-SystemDefenderLeer {
    return @{
        Quelle = $null; Echtzeit = $null; Verhalten = $null; Manipulationsschutz = $null; Cloud = $null; Pua = $null; Proben = $null
        MapsWert = $null; ProbenWert = $null; PuaWert = $null; SignaturVersion = $null; SignaturAlterTage = $null
        Schnellscan = $null; Vollscan = $null; AktiveBedrohungen = $null; Modus = $null; AvAktiv = $null
        Bedrohungen = ([System.Collections.Generic.List[object]]::new())
        Erkennungen = ([System.Collections.Generic.List[object]]::new()); ErkennungenLesbar = $false
        Ausschluesse = $null; AusschluesseLesbar = $null
        AndereAV = [string[]]@(); VollGeladen = $false; Fehler = ([System.Collections.Generic.List[string]]::new())
    }
}

function Get-SystemDefenderAusCmdlets {
    param([Parameter(Mandatory = $true)][hashtable]$Daten)
    try {
        $st = Get-MpComputerStatus -ErrorAction Stop
        if ($null -ne $st) {
            $Daten.Quelle = 'Cmdlet'
            if ($null -ne $st.RealTimeProtectionEnabled) { $Daten.Echtzeit = [bool]$st.RealTimeProtectionEnabled }
            if ($null -ne $st.BehaviorMonitorEnabled) { $Daten.Verhalten = [bool]$st.BehaviorMonitorEnabled }
            if ($null -ne $st.IsTamperProtected) { $Daten.Manipulationsschutz = [bool]$st.IsTamperProtected }
            if ($st.AntivirusSignatureVersion) { $Daten.SignaturVersion = [string]$st.AntivirusSignatureVersion }
            $alter = Get-SystemZahl $st.AntivirusSignatureAge
            if ($null -ne $alter -and $alter -ge 0 -and $alter -lt 36500) { $Daten.SignaturAlterTage = $alter }
            $Daten.Schnellscan = Get-SystemZeitText $st.QuickScanEndTime
            $Daten.Vollscan = Get-SystemZeitText $st.FullScanEndTime
            if ($st.AMRunningMode) { $Daten.Modus = [string]$st.AMRunningMode }
            if ($null -ne $st.AntivirusEnabled) { $Daten.AvAktiv = [bool]$st.AntivirusEnabled }
        }
    } catch { $Daten.Fehler.Add('Get-MpComputerStatus: ' + $_.Exception.Message) }
    try {
        $pr = Get-MpPreference -ErrorAction Stop
        if ($null -ne $pr) {
            $Daten.MapsWert = Get-SystemZahl $pr.MAPSReporting
            $Daten.ProbenWert = Get-SystemZahl $pr.SubmitSamplesConsent
            $Daten.PuaWert = Get-SystemZahl $pr.PUAProtection
            if ($null -ne $Daten.MapsWert) { $Daten.Cloud = ($Daten.MapsWert -ne 0) }
            if ($null -ne $Daten.ProbenWert) { $Daten.Proben = (@(1, 3) -contains $Daten.ProbenWert) }
            if ($null -ne $Daten.PuaWert) { $Daten.Pua = ($Daten.PuaWert -eq 1) }
            $roh = @{ Pfad = @($pr.ExclusionPath); Endung = @($pr.ExclusionExtension); Prozess = @($pr.ExclusionProcess); IP = @($pr.ExclusionIpAddress) }
            $lesbar = $true
            $liste = @{}
            foreach ($art in @('Pfad', 'Endung', 'Prozess', 'IP')) {
                $werte = [System.Collections.Generic.List[string]]::new()
                foreach ($w in $roh[$art]) {
                    if ($null -eq $w) { continue }
                    $t = ([string]$w).Trim($script:WaechterAsciiLeerraum)
                    if ($t -match '^N/A') { $lesbar = $false; continue }
                    if ($t.Length -gt 0) { $werte.Add((ConvertTo-WaechterReinText $t)) }
                }
                $liste[$art] = [string[]]$werte.ToArray()
            }
            $Daten.AusschluesseLesbar = $lesbar
            if ($lesbar) { $Daten.Ausschluesse = $liste }
        }
    } catch { $Daten.Fehler.Add('Get-MpPreference: ' + $_.Exception.Message) }
    try {
        $aktiv = 0
        foreach ($t in @(Get-MpThreat -ErrorAction Stop)) {
            if ($null -eq $t) { continue }
            if ($t.IsActive) { $aktiv++ }
            $Daten.Bedrohungen.Add([pscustomobject]@{ ThreatID = [string]$t.ThreatID; Name = [string]$t.ThreatName; Aktiv = [bool]$t.IsActive; Ausgefuehrt = [bool]$t.DidThreatExecute })
        }
        $Daten.AktiveBedrohungen = $aktiv
    } catch {
        if ($_.Exception.Message -match 'No MSFT_MpThreat') { $Daten.AktiveBedrohungen = 0 } else { $Daten.Fehler.Add('Get-MpThreat: ' + $_.Exception.Message) }
    }
}

function Get-SystemDefenderAusRegistry {
    param([Parameter(Mandatory = $true)][hashtable]$Daten, [string]$Basis = 'HKLM:\SOFTWARE\Microsoft\Windows Defender',
        [string]$Richtlinie = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender')
    if (-not (Test-WaechterRegistrySchluessel -Pfad $Basis)) { return }
    $vorher = @($Daten.Echtzeit, $Daten.Verhalten, $Daten.Manipulationsschutz, $Daten.Cloud, $Daten.Proben, $Daten.Pua)
    $ganzAus = ((Get-SystemRegZahl -Pfad $Richtlinie -Name 'DisableAntiSpyware') -eq 1) -or ((Get-SystemRegZahl -Pfad $Basis -Name 'DisableAntiSpyware') -eq 1)
    foreach ($paar in @(@('Echtzeit', 'DisableRealtimeMonitoring'), @('Verhalten', 'DisableBehaviorMonitoring'))) {
        if ($null -ne $Daten[$paar[0]]) { continue }
        $v = Get-SystemRegZahl -Pfad ($Richtlinie + '\Real-Time Protection') -Name $paar[1]
        if ($null -eq $v) { $v = Get-SystemRegZahl -Pfad ($Basis + '\Real-Time Protection') -Name $paar[1] }
        if ($ganzAus -or $v -eq 1) { $Daten[$paar[0]] = $false } elseif ($null -ne $v -and $v -eq 0) { $Daten[$paar[0]] = $true }
    }
    if ($null -eq $Daten.Manipulationsschutz) {
        $v = Get-SystemRegZahl -Pfad ($Basis + '\Features') -Name 'TamperProtection'
        if ($null -ne $v) { $Daten.Manipulationsschutz = (($v -band 1) -eq 1) }
    }
    if ($null -eq $Daten.Cloud) {
        $v = Get-SystemRegZahl -Pfad ($Richtlinie + '\Spynet') -Name 'SpynetReporting'
        if ($null -eq $v) { $v = Get-SystemRegZahl -Pfad ($Basis + '\Spynet') -Name 'SpyNetReporting' }
        if ($null -ne $v) { $Daten.MapsWert = $v; $Daten.Cloud = ($v -ne 0) }
    }
    if ($null -eq $Daten.Proben) {
        $v = Get-SystemRegZahl -Pfad ($Richtlinie + '\Spynet') -Name 'SubmitSamplesConsent'
        if ($null -eq $v) { $v = Get-SystemRegZahl -Pfad ($Basis + '\Spynet') -Name 'SubmitSamplesConsent' }
        if ($null -ne $v) { $Daten.ProbenWert = $v; $Daten.Proben = (@(1, 3) -contains $v) }
    }
    if ($null -eq $Daten.Pua) {
        $v = Get-SystemRegZahl -Pfad $Richtlinie -Name 'PUAProtection'
        if ($null -eq $v) { $v = Get-SystemRegZahl -Pfad $Basis -Name 'PUAProtection' }
        if ($null -eq $v) { $v = Get-SystemRegZahl -Pfad ($Basis + '\MpEngine') -Name 'MpEnablePus' }
        if ($null -ne $v) { $Daten.PuaWert = $v; $Daten.Pua = ($v -eq 1) }
    }
    if ($null -eq $Daten.SignaturVersion) {
        $t = Get-WaechterRegistryWert -Pfad ($Basis + '\Signature Updates') -Name 'AVSignatureVersion'
        if ($t) { $Daten.SignaturVersion = (ConvertTo-WaechterReinText $t) }
    }
    if ($null -eq $Daten.SignaturAlterTage) {
        try {
            $hex = [string](Get-WaechterRegistryWert -Pfad ($Basis + '\Signature Updates') -Name 'SignaturesLastUpdated')
            if ($hex.Length -ge 16 -and $hex -match '^[0-9a-fA-F]+$') {
                $bytes = New-Object byte[] 8
                for ($i = 0; $i -lt 8; $i++) { $bytes[$i] = [Convert]::ToByte($hex.Substring($i * 2, 2), 16) }
                $ft = [BitConverter]::ToInt64($bytes, 0)
                if ($ft -gt 0) { $Daten.SignaturAlterTage = [int][Math]::Max(0, [Math]::Floor(([DateTime]::UtcNow - [DateTime]::FromFileTimeUtc($ft)).TotalDays)) }
            }
        } catch { $Daten.Fehler.Add('Registry (Alter der Signaturen): ' + $_.Exception.Message) }
    }
    $nachher = @($Daten.Echtzeit, $Daten.Verhalten, $Daten.Manipulationsschutz, $Daten.Cloud, $Daten.Proben, $Daten.Pua)
    if ($null -eq $Daten.Quelle) { for ($i = 0; $i -lt 6; $i++) { if ($null -eq $vorher[$i] -and $null -ne $nachher[$i]) { $Daten.Quelle = 'Registry'; break } } }
}

function Get-SystemPfadAusRessource {
    param([AllowNull()][string]$Ressource)
    if ([string]::IsNullOrWhiteSpace($Ressource)) { return $null }
    $m = [regex]::Match($Ressource.Trim($script:WaechterAsciiLeerraum), '^(?i)(?:file|containerfile):_(.+)\z', [System.Text.RegularExpressions.RegexOptions]::None, $script:WaechterRegexZeitlimit)
    if (-not $m.Success) { return $null }
    $p = $m.Groups[1].Value
    $pfeil = $p.IndexOf('->', [System.StringComparison]::Ordinal); if ($pfeil -gt 0) { $p = $p.Substring(0, $pfeil) }
    if (-not ($script:WaechterLaufwerkPfadRegex.IsMatch($p) -or $p.StartsWith('\\', [System.StringComparison]::Ordinal))) { return $null }
    return (ConvertTo-WaechterNormPfad $p -OhneUmgebung)
}

function Get-SystemDefenderVerlaufDaten {
    param([Parameter(Mandatory = $true)][hashtable]$Daten)
    try {
        foreach ($e in @(Get-MpThreatDetection -ErrorAction Stop)) {
            if ($null -eq $e) { continue }
            $dateien = [System.Collections.Generic.List[string]]::new()
            foreach ($r in @($e.Resources)) {
                $p = Get-SystemPfadAusRessource ([string]$r)
                if ($p -and -not $dateien.Contains($p)) { $dateien.Add($p) }
            }
            $erfolg = $null; if ($null -ne $e.ActionSuccess) { $erfolg = [bool]$e.ActionSuccess }
            $Daten.Erkennungen.Add([pscustomobject]@{ ThreatID = [string]$e.ThreatID; Zeit = $e.InitialDetectionTime; Letzte = $e.LastThreatStatusChangeTime
                    Dateien = [string[]]$dateien.ToArray(); StatusId = (Get-SystemZahl $e.ThreatStatusID); Erfolg = $erfolg; Prozess = [string]$e.ProcessName })
        }
        $Daten.ErkennungenLesbar = $true
    } catch {
        if ($_.Exception.Message -match 'No MSFT_MpThreatDetection') { $Daten.ErkennungenLesbar = $true }
        else { $Daten.Fehler.Add('Get-MpThreatDetection: ' + $_.Exception.Message) }
    }
    try {
        $andere = [System.Collections.Generic.List[string]]::new()
        foreach ($av in @(Get-CimInstance -Namespace 'root\SecurityCenter2' -ClassName AntiVirusProduct -ErrorAction Stop)) {
            $name = [string]$av.displayName
            if ($name -match '(?i)windows defender|microsoft defender') { continue }
            $zustand = Get-SystemZahl $av.productState
            if ($null -ne $zustand -and ($zustand -band 0x1000) -ne 0) { $andere.Add((ConvertTo-WaechterReinText $name)) }
        }
        $Daten.AndereAV = [string[]]$andere.ToArray()
    } catch { $Daten.Fehler.Add('SecurityCenter2 (andere Virenschutzprogramme): ' + $_.Exception.Message) }
}

function Get-SystemDefenderDaten {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [switch]$Voll)
    $d = $null
    if ($Kontext.Cache.ContainsKey('System.Defender')) { $d = $Kontext.Cache['System.Defender'] }
    if ($null -eq $d) {
        $d = Get-SystemDefenderLeer
        Get-SystemDefenderAusCmdlets -Daten $d
        try { Get-SystemDefenderAusRegistry -Daten $d } catch { $d.Fehler.Add('Registry: ' + $_.Exception.Message) }
        $Kontext.Cache['System.Defender'] = $d
    }
    if ($Voll -and -not $d.VollGeladen) {
        $d.VollGeladen = $true
        Get-SystemDefenderVerlaufDaten -Daten $d
    }
    return $d
}

function Get-WaechterDefenderStatus {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][psobject]$Kontext
    )
    $erg = [ordered]@{
        echtzeit            = $null
        verhalten           = $null
        manipulationsschutz = $null
        cloud               = $null
        pua                 = $null
        probenUebermittlung = $null
        signaturVersion     = $null
        signaturAlterTage   = $null
        letzterSchnellscan  = $null
        letzterVollscan     = $null
        aktiveBedrohungen   = $null
    }
    try {
        $d = Get-SystemDefenderDaten -Kontext $Kontext
        if ($null -ne $d.Echtzeit) { $erg.echtzeit = [bool]$d.Echtzeit }
        if ($null -ne $d.Verhalten) { $erg.verhalten = [bool]$d.Verhalten }
        if ($null -ne $d.Manipulationsschutz) { $erg.manipulationsschutz = [bool]$d.Manipulationsschutz }
        if ($null -ne $d.Cloud) { $erg.cloud = [bool]$d.Cloud }
        if ($null -ne $d.Pua) { $erg.pua = [bool]$d.Pua }
        if ($null -ne $d.Proben) { $erg.probenUebermittlung = [bool]$d.Proben }
        if ($null -ne $d.SignaturVersion) { $erg.signaturVersion = [string]$d.SignaturVersion }
        if ($null -ne $d.SignaturAlterTage) { $erg.signaturAlterTage = [int]$d.SignaturAlterTage }
        if ($null -ne $d.Schnellscan) { $erg.letzterSchnellscan = [string]$d.Schnellscan }
        if ($null -ne $d.Vollscan) { $erg.letzterVollscan = [string]$d.Vollscan }
        if ($null -ne $d.AktiveBedrohungen) { $erg.aktiveBedrohungen = [int]$d.AktiveBedrohungen }
    } catch { }
    return $erg
}

function Get-SystemAusschlussSchwere {
    param([Parameter(Mandatory = $true)][string]$Art, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Wert)
    $k = Get-SystemKonstanten
    $codes = Get-SystemUnsichtbar $Wert
    if ($codes.Count -gt 0) {
        $bew = Get-SystemAusschlussSchwere -Art $Art -Wert (Get-SystemOhneUnsichtbar $Wert)
        return @{ Schwere = (Get-WaechterMaxSchwere @($bew.Schwere, 'Hoch')); Unsichtbar = $true; Lesart = $bew.Lesart; LesartAndere = $bew.LesartAndere
            Grund = ($bew.Grund + ' - getarnt mit unsichtbaren Zeichen (' + ($codes -join ', ') + '), damit der Eintrag harmlos aussieht') }
    }
    $roh = $Wert.Trim($script:WaechterAsciiLeerraum).Trim([char]34)
    $sichtbar = $roh.Trim()
    if ($sichtbar.Length -gt 0 -and $sichtbar.Length -ne $roh.Length) {
        $vorn = $roh.IndexOf($sichtbar, [System.StringComparison]::Ordinal)
        $randCodes = [System.Collections.Generic.List[string]]::new()
        foreach ($c in ($roh.Substring(0, $vorn) + $roh.Substring($vorn + $sichtbar.Length)).ToCharArray()) {
            if ([int]$c -lt 0x80) { continue }
            $code = 'U+' + ([int]$c).ToString('X4'); if (-not $randCodes.Contains($code)) { $randCodes.Add($code) }
        }
        if ($randCodes.Count -gt 0) {
            $bew = Get-SystemAusschlussSchwere -Art $Art -Wert $sichtbar
            return @{ Schwere = (Get-WaechterMaxSchwere @($bew.Schwere, 'Hoch')); Unsichtbar = $true; Lesart = $bew.Lesart; LesartAndere = $bew.LesartAndere
                Grund = ($bew.Grund + ' - getarnt mit einem Leerzeichen-Ersatz am Rand (' + ($randCodes.ToArray() -join ', ') + '): Der Eintrag sieht aus wie ' +
                    (ConvertTo-WaechterAnzeigeText $sichtbar) + ', meint aber einen anderen Namen') }
        }
    }
    $wahl = $null; $wahlL = $null
    $lesarten = Get-WaechterUmgebungLesarten -Text ($Wert.Trim($script:WaechterAsciiLeerraum).Trim([char]34))
    foreach ($l in $lesarten) {
        $bew = Get-SystemAusschlussBewertung -Art $Art -Wert ([string]$l.Text) -Konstanten $k
        if ($null -eq $wahl -or (Get-WaechterSchwereRang $bew.Schwere) -gt (Get-WaechterSchwereRang $wahl.Schwere)) { $wahl = $bew; $wahlL = $l }
    }
    if ($lesarten.Count -gt 1) {
        $andere = [System.Collections.Generic.List[string]]::new()
        foreach ($l in $lesarten) { if (-not [object]::ReferenceEquals($l, $wahlL)) { $andere.Add([string]$l.Text) } }
        $wahl.Lesart = [string]$wahlL.Lesart; $wahl.LesartAndere = ($andere -join ' | ')
    }
    return $wahl
}

function Get-SystemAusschlussBewertung {
    param([Parameter(Mandatory = $true)][string]$Art, [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Wert,
        [Parameter(Mandatory = $true)][hashtable]$Konstanten)
    $k = $Konstanten
    $w = $Wert
    switch ($Art) {
        'Prozess' {
            $t = $w.TrimEnd('\')
            $name = $t.Substring($t.LastIndexOfAny([char[]]@([char]'\', [char]'/')) + 1)
            if ($k.AusschlussProzesse.Contains($name)) { return @{ Schwere = 'Kritisch'; Grund = 'Systemprogramm/Skript-Interpreter ist vom Virenscan ausgenommen - damit gestartete Skripte werden nicht geprueft' } }
            if (Test-WaechterBenutzerPfad $w) {
                return @{ Schwere = 'Hoch'; Grund = 'ein Programm in einem Ordner, in den jedes Programm schreiben darf, ist vom Virenscan ausgenommen. Was es oeffnet, prueft Defender nicht, und jedes andere Programm kann die Datei dort austauschen' }
            }
            return @{ Schwere = 'Mittel'; Grund = 'Programm ist vom Virenscan ausgenommen' }
        }
        'Endung' {
            $e = $w.TrimStart('*').TrimStart('.').ToLowerInvariant()
            if ($k.AusschlussEndungKritisch.Contains($e)) { return @{ Schwere = 'Kritisch'; Grund = ('alle Dateien mit Endung .' + $e + ' (Programme/Skripte) werden nicht mehr geprueft') } }
            if ($k.AusschlussEndungHoch.Contains($e)) { return @{ Schwere = 'Hoch'; Grund = ('alle Dateien mit Endung .' + $e + ' werden nicht mehr geprueft') } }
            return @{ Schwere = 'Mittel'; Grund = ('Dateien mit Endung .' + $e + ' werden nicht geprueft') }
        }
        'Pfad' {
            $p = $w.TrimEnd('\').TrimEnd('*').TrimEnd('\')
            if ($p -match '^(?i)(?:[a-z]:)?$' -or $w -match '^\*') { return @{ Schwere = 'Kritisch'; Grund = 'ein ganzes Laufwerk ist vom Virenscan ausgenommen' } }
            if ($p -match '^(?i)[a-z]:\\(?:Users(?:\\[^\\]+)?|Windows(?:\\System32|\\SysWOW64)?|ProgramData|Program Files(?: \(x86\))?)$') { return @{ Schwere = 'Kritisch'; Grund = 'ein zentraler System- oder Benutzerordner ist vom Virenscan ausgenommen' } }
            if ($p -match '^(?i)[a-z]:\\Users\\[^\\]+\\') {
                return @{ Schwere = 'Hoch'; Grund = 'ein Ordner im Benutzerbereich (typischer Ablageort von Schadsoftware) ist vom Virenscan ausgenommen. Jedes Programm kann dort Dateien ablegen, die Defender dann nicht prueft' }
            }
            if (Test-WaechterBenutzerPfad ($p + '\x')) {
                return @{ Schwere = 'Hoch'; Grund = 'ein Ordner ausserhalb der Windows- und Programmordner ist vom Virenscan ausgenommen. Jedes Programm kann dort Dateien ablegen, die Defender dann nicht prueft' }
            }
            return @{ Schwere = 'Mittel'; Grund = 'ein Ordner ist vom Virenscan ausgenommen' }
        }
        default { return @{ Schwere = 'Mittel'; Grund = 'Netzwerkadresse ist von der Pruefung ausgenommen' } }
    }
}

function Get-SystemAusschlussFund {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Art, [Parameter(Mandatory = $true)][string]$Wert,
        [string]$Herkunft = '', [AllowNull()][object]$Zeit = $null, [string]$Mindestens = 'Info')
    $bew = Get-SystemAusschlussSchwere -Art $Art -Wert $Wert
    $schwere = Get-WaechterMaxSchwere @($bew.Schwere, $Mindestens)
    $param = @{ 'Pfad' = 'Path'; 'Endung' = 'Extension'; 'Prozess' = 'Process'; 'IP' = 'IpAddress' }[$Art]
    $beschr = 'Microsoft Defender prueft hier nichts mehr: ' + $bew.Grund + '. Angreifer legen solche Ausnahmen an, damit ihre Dateien nicht erkannt werden.'
    if ([string]::Equals([string]$bew.Lesart, 'Prozess', [System.StringComparison]::Ordinal)) { $beschr += ' Diese Bewertung nutzt die Umgebungsvariablen deines Benutzerkontos. Windows selbst setzt bei Defender-Ausnahmen die Werte des Systemkontos ein.' }
    if ($Herkunft) { $beschr += ' ' + $Herkunft }
    $ind = [System.Collections.Generic.List[string]]::new()
    $ind.Add('defender-ausschluss'); $ind.Add(('ausschluss-' + $Art.ToLowerInvariant()))
    if ($null -ne $Zeit) { $ind.Add('kuerzlich-hinzugefuegt') }
    if ($bew.Unsichtbar) { $ind.Add('unsichtbare-zeichen') }
    $klickWeg = 'Windows-Sicherheit > Viren- & Bedrohungsschutz > Einstellungen verwalten > Ausschluesse hinzufuegen oder entfernen'
    $lit = $null
    if (-not $bew.Unsichtbar) { try { $lit = ConvertTo-WaechterPsLiteral -Text $Wert } catch { $lit = $null } }
    if ($null -ne $lit) {
        $empf = 'Wenn Sie diese Ausnahme nicht selbst angelegt haben: als Administrator in PowerShell ausfuehren: ' + ('Remove-Mp' + 'Preference -Exclusion') + $param + ' ' + $lit +
            ' (oder ' + $klickWeg + '). Danach einen vollstaendigen Scan starten.'
    } else {
        $empf = 'Wenn Sie diese Ausnahme nicht selbst angelegt haben: ' + $klickWeg + ' und die Ausnahme dort entfernen. Danach einen vollstaendigen Scan starten.'
    }
    $daten = @{ Quelle = 'Defender'; Hinweis = ('Art: ' + $Art) }
    if ($null -ne $Zeit) { $daten.Aenderungszeit = Get-SystemZeitText $Zeit }
    if ($bew.Lesart) { $daten.Lesart = [string]$bew.Lesart; $daten.LesartAndere = [string]$bew.LesartAndere }
    return (New-WaechterFund -Modul System -Kategorie 'Defender-Ausschluss' -Schwere $schwere -Titel ('Defender-Ausnahme: ' + (ConvertTo-WaechterAnzeigeText $Wert)) `
            -Beschreibung $beschr -Ort ('Defender:Ausschluss:' + $Art) -Name $Wert -Wert $Wert -Empfehlung $empf -Indikatoren $ind.ToArray() -Daten $daten)
}

function Find-SystemDefenderBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][hashtable]$Daten,
        [AllowEmptyCollection()][object[]]$Aenderungen = @())
    $klick = 'Windows-Sicherheit > Viren- & Bedrohungsschutz > Einstellungen verwalten > '
    $andere = @($Daten.AndereAV | Where-Object { $_ })
    $verhaltenBefehl = 'Set-Mp' + 'Preference -Disable' + 'BehaviorMonitoring $false'
    $regeln = @(
        @{ Feld = 'Echtzeit'; Ort = 'Defender:Echtzeitschutz'; Name = 'RealTimeProtectionEnabled'; Schwere = 'Hoch'; Roh = $null
            Titel = 'Echtzeitschutz von Microsoft Defender ist ausgeschaltet'
            Text = 'Der Echtzeitschutz prueft jede Datei beim Oeffnen und Starten. Ist er aus, kann Schadsoftware unbemerkt laufen.'
            Empfehlung = ($klick + '"Echtzeitschutz" einschalten. Danach einen vollstaendigen Scan starten.') }
        @{ Feld = 'Verhalten'; Ort = 'Defender:Verhaltensueberwachung'; Name = 'BehaviorMonitorEnabled'; Schwere = 'Hoch'; Roh = $null
            Titel = 'Verhaltensueberwachung von Microsoft Defender ist ausgeschaltet'
            Text = 'Die Verhaltensueberwachung erkennt Schadsoftware an ihrem Verhalten (z.B. Verschluesseln, Einnisten), auch wenn die Datei noch unbekannt ist.'
            Empfehlung = ('Dafuer gibt es keinen Schalter in Windows-Sicherheit. Als Administrator in PowerShell ausfuehren: ' + $verhaltenBefehl + ' - und pruefen, ob eine Gruppenrichtlinie sie abschaltet.') }
        @{ Feld = 'Manipulationsschutz'; Ort = 'Defender:Manipulationsschutz'; Name = 'IsTamperProtected'; Schwere = 'Hoch'; Roh = $null
            Titel = 'Manipulationsschutz von Microsoft Defender ist ausgeschaltet'
            Text = 'Der Manipulationsschutz verhindert, dass Programme Defender heimlich abschalten oder Ausnahmen eintragen. Genau das passiert bei vielen Angriffen zuerst.'
            Empfehlung = ($klick + '"Manipulationsschutz" einschalten.') }
        @{ Feld = 'Cloud'; Ort = 'Defender:Cloudschutz'; Name = 'MAPSReporting'; Schwere = 'Mittel'; Roh = $Daten.MapsWert
            Titel = 'Cloudbasierter Schutz von Microsoft Defender ist ausgeschaltet'
            Text = 'Ohne Cloudschutz erkennt Defender neue Schadsoftware deutlich spaeter (oft erst nach Tagen per Update).'
            Empfehlung = ($klick + '"Cloudbasierter Schutz" einschalten.') }
        @{ Feld = 'Proben'; Ort = 'Defender:Probenuebermittlung'; Name = 'SubmitSamplesConsent'; Schwere = 'Niedrig'; Roh = $Daten.ProbenWert
            Titel = 'Automatische Uebermittlung von Beispielen ist ausgeschaltet'
            Text = 'Verdaechtige Dateien werden nicht zur Analyse an Microsoft geschickt; unbekannte Schadsoftware wird dadurch spaeter erkannt.'
            Empfehlung = ($klick + '"Automatische Uebermittlung von Beispielen" einschalten.') }
        @{ Feld = 'Pua'; Ort = 'Defender:PUA-Schutz'; Name = 'PUAProtection'; Schwere = 'Niedrig'; Roh = $Daten.PuaWert
            Titel = 'Schutz vor unerwuenschten Apps (PUA) ist ausgeschaltet'
            Text = 'Adware, Krypto-Miner-Beigaben und Installer mit Zusatzsoftware werden nicht blockiert.'
            Empfehlung = 'Windows-Sicherheit > App- & Browsersteuerung > Zuverlaessigkeitsbasierter Schutz > Einstellungen > "Potenziell unerwuenschte Apps blockieren" einschalten (Apps und Downloads blockieren).' }
    )
    foreach ($r in $regeln) {
        $wert = $Daten[$r.Feld]
        if ($null -eq $wert -or [bool]$wert) { continue }
        $schwere = $r.Schwere
        $ind = [System.Collections.Generic.List[string]]::new()
        $ind.Add(('defender-' + $r.Feld.ToLowerInvariant() + '-aus'))
        $beschr = $r.Text
        $letzte = $null
        foreach ($a in $Aenderungen) {
            if ($null -eq $a -or $a.Einstellung -ne $r.Feld -or -not $a.Abgeschwaecht) { continue }
            if ($null -eq $letzte -or $a.Zeit -gt $letzte.Zeit) { $letzte = $a }
        }
        if ($null -ne $letzte) {
            $beschr += (' Laut Ereignisprotokoll wurde die Einstellung am ' + (Get-SystemTagText $letzte.Zeit) + ' ausgeschaltet (vorher: ' + $letzte.Alt + ', danach: ' + $letzte.Neu + ').')
            $ind.Add('kuerzlich-abgeschaltet')
            $schwere = Step-WaechterSchwere -Schwere $schwere -Stufen 1 -Maximum 'Hoch'
        }
        if ($andere.Count -gt 0 -and @('Echtzeit', 'Verhalten', 'Manipulationsschutz') -contains $r.Feld) {
            $schwere = 'Info'
            $beschr += (' Ein anderes Virenschutzprogramm ist aktiv (' + ($andere -join ', ') + '); Defender ist dann normalerweise abgeschaltet.')
        } else {
            $beschr += ' Wenn Sie das nicht selbst abgeschaltet haben, war es vermutlich Schadsoftware.'
        }
        $wertText = [string]$wert; if ($null -ne $r.Roh) { $wertText = [string]$r.Roh }
        New-WaechterFund -Modul System -Kategorie 'Defender' -Schwere $schwere -Titel $r.Titel -Beschreibung $beschr -Ort $r.Ort -Name $r.Name `
            -Wert $wertText -Empfehlung $r.Empfehlung -Indikatoren $ind.ToArray() -Daten @{ Quelle = ([string]$Daten.Quelle); Hinweis = 'Aktion: Einstellung manuell wieder einschalten' }
    }
    if ($null -ne $Daten.SignaturAlterTage -and [int]$Daten.SignaturAlterTage -gt 7) {
        New-WaechterFund -Modul System -Kategorie 'Defender' -Schwere 'Mittel' -Titel ('Virendefinitionen sind ' + $Daten.SignaturAlterTage + ' Tage alt') `
            -Beschreibung 'Defender erkennt nur, was in seinen Definitionen steht. Veraltete Definitionen uebersehen neue Schadsoftware; Updates koennen auch absichtlich blockiert sein.' `
            -Ort 'Defender:Signaturen' -Name 'AntivirusSignatureVersion' -Wert ([string]$Daten.SignaturVersion) `
            -Empfehlung 'Windows-Sicherheit > Viren- & Bedrohungsschutz > Updates fuer Viren- & Bedrohungsschutz > "Nach Updates suchen". Klappt das nicht, Windows Update und die hosts-Datei pruefen.' `
            -Indikatoren @('signaturen-veraltet') -Daten @{ Quelle = ([string]$Daten.Quelle); Hinweis = ('Alter: ' + $Daten.SignaturAlterTage + ' Tage') }
    }
    if ($Daten.AusschluesseLesbar -eq $false) {
        Write-WaechterStatus -Typ Info 'Defender-Ausschluesse sind nur mit Adminrechten lesbar; neu hinzugefuegte Ausschluesse werden ueber das Ereignisprotokoll geprueft.'
    } elseif ($Daten.Ausschluesse -is [hashtable]) {
        $gemeldet = Get-SystemAusschlussMenge -Kontext $Kontext
        foreach ($art in @('Pfad', 'Endung', 'Prozess', 'IP')) {
            foreach ($w in @($Daten.Ausschluesse[$art])) {
                if ($null -eq $w -or ([string]$w).Trim($script:WaechterAsciiLeerraum).Length -eq 0) { continue }
                try {
                    $zeit = $null
                    foreach ($a in $Aenderungen) { if ($a.Einstellung -eq 'Ausschluss' -and $a.Hinzugefuegt -and $a.AusschlussArt -eq $art -and (Get-SystemGleich $a.Ausschluss $w)) { $zeit = $a.Zeit } }
                    $herkunft = ''; $mind = 'Info'
                    if ($null -ne $zeit) { $herkunft = 'Laut Ereignisprotokoll am ' + (Get-SystemTagText $zeit) + ' hinzugefuegt.'; $mind = 'Hoch' }
                    if ($gemeldet.Add(($art + '|' + $w.ToLowerInvariant()))) {
                        Get-SystemAusschlussFund -Kontext $Kontext -Art $art -Wert $w -Herkunft $herkunft -Zeit $zeit -Mindestens $mind
                    }
                } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B2 Defender-Ausschluesse' -Fehler $_ }
            }
        }
    }
}

function Get-SystemAusschlussMenge {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    if (-not $Kontext.Cache.ContainsKey('System.Ausschluesse')) {
        $Kontext.Cache['System.Ausschluesse'] = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    }
    return , $Kontext.Cache['System.Ausschluesse']
}

function Find-SystemDefenderRichtlinien {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string]$Basis = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender')
    $k = Get-SystemKonstanten
    $pruefen = [System.Collections.Generic.List[object]]::new()
    foreach ($w in @(Get-WaechterRegistryWerte -Pfad $Basis)) {
        if ($k.DefenderAusNamen.Contains([string]$w.Name) -and (Get-SystemZahl $w.Wert) -eq 1) { $pruefen.Add(@($w, 'schaltet Defender bzw. seine automatischen Massnahmen ab')) }
    }
    foreach ($w in @(Get-WaechterRegistryWerte -Pfad ($Basis + '\Real-Time Protection'))) {
        if (([string]$w.Name).StartsWith('Disable', [System.StringComparison]::OrdinalIgnoreCase) -and (Get-SystemZahl $w.Wert) -eq 1) { $pruefen.Add(@($w, ('schaltet einen Teil des Echtzeitschutzes ab (' + $w.Name + ')'))) }
    }
    foreach ($w in @(Get-WaechterRegistryWerte -Pfad ($Basis + '\Spynet'))) {
        $z = Get-SystemZahl $w.Wert
        if ((Get-SystemGleich $w.Name 'SpynetReporting') -and $z -eq 0) { $pruefen.Add(@($w, 'schaltet den Cloudschutz per Richtlinie ab')) }
        if ((Get-SystemGleich $w.Name 'SubmitSamplesConsent') -and $z -eq 2) { $pruefen.Add(@($w, 'verbietet das Senden verdaechtiger Dateien zur Analyse')) }
    }
    foreach ($paar in $pruefen) {
        $w = $paar[0]
        try {
            $aktion = New-WaechterAktion -Typ RegistryWert -Schluessel $w.Schluessel -Name $w.Name
            New-WaechterFund -Modul System -Kategorie 'Defender' -Schwere 'Hoch' -Titel ('Gruppenrichtlinie schwaecht Microsoft Defender: ' + $w.Name) `
                -Beschreibung ('Eine Richtlinie ' + $paar[1] + '. Auf Privat-PCs setzt so etwas fast nur Schadsoftware oder ein "Tuning"-Programm.') `
                -Ort $w.Schluessel -Name $w.Name -Wert $w.Wert -Aktion $aktion -Indikatoren @('defender-richtlinie') `
                -Empfehlung 'Richtlinienwert entfernen (Quarantaene-Aktion, braucht Adminrechte), danach neu starten und Windows-Sicherheit pruefen.' `
                -Daten @{ WertHash = (Get-WaechterHash $w.Wert); Quelle = 'HKLM' }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B2 Defender-Richtlinien' -Fehler $_ }
    }
    $gemeldet = Get-SystemAusschlussMenge -Kontext $Kontext
    foreach ($paar in @(@('Paths', 'Pfad'), @('Extensions', 'Endung'), @('Processes', 'Prozess'), @('IpAddresses', 'IP'), @('TemporaryPaths', 'Pfad'))) {
        foreach ($w in @(Get-WaechterRegistryWerte -Pfad ($Basis + '\Exclusions\' + $paar[0]))) {
            if ([string]::IsNullOrWhiteSpace($w.Name)) { continue }
            try {
                $bew = Get-SystemAusschlussSchwere -Art $paar[1] -Wert $w.Name
                [void]$gemeldet.Add(($paar[1] + '|' + $w.Name.ToLowerInvariant()))
                $aktion = New-WaechterAktion -Typ RegistryWert -Schluessel $w.Schluessel -Name $w.Name
                $ind = @('defender-ausschluss', 'defender-richtlinie'); if ($bew.Unsichtbar) { $ind += 'unsichtbare-zeichen' }
                New-WaechterFund -Modul System -Kategorie 'Defender-Ausschluss' -Schwere (Get-WaechterMaxSchwere @($bew.Schwere, 'Hoch')) `
                    -Titel ('Defender-Ausnahme per Gruppenrichtlinie: ' + (ConvertTo-WaechterAnzeigeText $w.Name)) `
                    -Beschreibung ('Eine Richtlinie nimmt etwas vom Virenscan aus: ' + $bew.Grund + '. Solche Ausnahmen nutzen Angreifer, damit ihre Dateien nicht erkannt werden.') `
                    -Ort $w.Schluessel -Name $w.Name -Wert $w.Wert -Aktion $aktion -Indikatoren $ind `
                    -Empfehlung 'Richtlinienwert entfernen (Quarantaene-Aktion, braucht Adminrechte) und danach einen vollstaendigen Scan starten.' `
                    -Daten @{ WertHash = (Get-WaechterHash $w.Wert); Quelle = 'HKLM' }
            } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B2 Defender-Richtlinien' -Fehler $_ }
        }
    }
}

function Find-SystemDefenderVerlauf {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][hashtable]$Daten, [int]$Max = 30)
    if (-not $Daten.ErkennungenLesbar) { return }
    $namen = Get-SystemTabelle; $ausgefuehrt = Get-SystemTabelle
    foreach ($b in $Daten.Bedrohungen) { $namen[[string]$b.ThreatID] = [string]$b.Name; $ausgefuehrt[[string]$b.ThreatID] = [bool]$b.Ausgefuehrt }
    $gruppen = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($e in $Daten.Erkennungen) {
        $zeit = $e.Letzte; if ($null -eq $zeit) { $zeit = $e.Zeit }
        if ($null -ne $zeit -and $zeit -lt $Kontext.Stichtag) { continue }
        $id = [string]$e.ThreatID
        if (-not $gruppen.Contains($id)) { $gruppen[$id] = [System.Collections.Generic.List[object]]::new() }
        $gruppen[$id].Add($e)
    }
    $anzahl = 0
    foreach ($id in $gruppen.Keys) {
        if ($anzahl -ge $Max) { break }
        try {
            $liste = $gruppen[$id]
            $name = $namen[$id]; if ([string]::IsNullOrEmpty($name)) { $name = 'Bedrohung ' + $id }
            $dateien = [System.Collections.Generic.List[string]]::new()
            $vorhanden = [System.Collections.Generic.List[string]]::new()
            $fehlgeschlagen = $false; $erste = $null
            foreach ($e in $liste) {
                if ($null -ne $e.Zeit -and ($null -eq $erste -or $e.Zeit -lt $erste)) { $erste = $e.Zeit }
                if ($e.Erfolg -eq $false -or ($null -ne $e.StatusId -and $e.StatusId -ge 100)) { $fehlgeschlagen = $true }
                foreach ($p in $e.Dateien) {
                    if (-not $dateien.Contains($p)) { $dateien.Add($p) }
                    if (-not $vorhanden.Contains($p) -and -not (Test-WaechterAusgeschlossen -Pfad $p) -and (Get-SystemDateiDa $p)) { $vorhanden.Add($p) }
                }
            }
            $dateiText = (@($dateien | Select-Object -First 5) -join ', '); if ($dateien.Count -gt 5) { $dateiText += (' (+' + ($dateien.Count - 5) + ' weitere)') }
            if ([string]::IsNullOrEmpty($dateiText)) { $dateiText = 'keine Datei angegeben' }
            $beschr = 'Microsoft Defender hat am ' + (Get-SystemTagText $erste) + ' "' + $name + '" erkannt (' + $liste.Count + ' Erkennung(en)). Betroffen: ' + $dateiText + '.'
            if ($ausgefuehrt[$id]) { $beschr += ' Laut Defender wurde die Bedrohung ausgefuehrt - pruefen Sie die uebrigen Funde dieses Berichts besonders genau.' }
            $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('defender-erkennung')
            if ($ausgefuehrt[$id]) { $ind.Add('wurde-ausgefuehrt') }
            $fundDaten = @{ Quelle = 'Defender'; Hinweis = ('ThreatID ' + $id); Erstellzeit = (Get-SystemZeitText $erste) }
            if ($vorhanden.Count -gt 0) {
                $ziel = $vorhanden[0]
                if (-not (Register-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $ziel -Schwere 'Hoch')) { $anzahl++; continue }
                $ind.Add('datei-noch-vorhanden'); if ($fehlgeschlagen) { $ind.Add('aktion-fehlgeschlagen') }
                $sig = Get-SystemSignaturKurz -Pfad $ziel
                $da = Get-SystemDateiAktion -Pfad $ziel -Signatur $sig
                $fundDaten.Signierer = $sig.Signierer; $fundDaten.SignaturStatus = $sig.Status; $fundDaten.Ziel = $ziel; $fundDaten.ZielExistiert = $true
                if ($da.DateiHash) { $fundDaten.DateiHash = $da.DateiHash }
                $beschr += ' Die Datei ist noch vorhanden: ' + $ziel + '.'
                if ($fehlgeschlagen) { $beschr += ' Die Gegenmassnahme von Defender ist fehlgeschlagen.' }
                New-WaechterFund -Modul System -Kategorie 'Defender-Verlauf' -Schwere 'Hoch' -Titel ('Von Defender erkannte Schadsoftware ist noch vorhanden: ' + $name) `
                    -Beschreibung $beschr -Ort $ziel -Name ([System.IO.Path]::GetFileName($ziel)) -Wert $name -Aktion $da.Aktion -Indikatoren $ind.ToArray() -Daten $fundDaten `
                    -Empfehlung 'Datei in Quarantaene verschieben, danach in Windows-Sicherheit einen vollstaendigen Scan starten.'
            } else {
                $beschr += ' Die betroffenen Dateien sind nicht mehr vorhanden.'
                if ($fehlgeschlagen) { $beschr += ' Defender meldete dabei eine fehlgeschlagene Gegenmassnahme.' }
                New-WaechterFund -Modul System -Kategorie 'Defender-Verlauf' -Schwere 'Info' -Titel ('Defender-Verlauf: ' + $name) `
                    -Beschreibung $beschr -Ort 'Defender:Verlauf' -Name $name -Wert ('ThreatID ' + $id) -Indikatoren $ind.ToArray() -Daten $fundDaten `
                    -Empfehlung 'Keine Aktion noetig, nur zur Information (Defender hat die Bedrohung behandelt).'
            }
            $anzahl++
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B2 Defender-Verlauf' -Fehler $_ }
    }
}

function Get-SystemEreignisse {
    param([Parameter(Mandatory = $true)][string]$Protokoll, [Parameter(Mandatory = $true)][int[]]$Ids,
        [Parameter(Mandatory = $true)][datetime]$Seit, [int]$Max = 500, [int]$Stufe = 0)
    $liste = [System.Collections.Generic.List[object]]::new()
    $teile = [System.Collections.Generic.List[string]]::new()
    foreach ($i in $Ids) { $teile.Add(('EventID=' + $i)) }
    $zeit = $Seit.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.000Z', [System.Globalization.CultureInfo]::InvariantCulture)
    $xpath = "*[System[(" + ($teile -join ' or ') + ") and TimeCreated[@SystemTime>='" + $zeit + "']"
    if ($Stufe -gt 0) { $xpath += (' and Level=' + $Stufe) }
    $xpath += ']]'
    $fehler = $null; $leser = $null; $uebersprungen = 0; $elementFehler = $null
    try {
        $abfrage = New-Object System.Diagnostics.Eventing.Reader.EventLogQuery($Protokoll, [System.Diagnostics.Eventing.Reader.PathType]::LogName, $xpath)
        $abfrage.ReverseDirection = $true
        $leser = New-Object System.Diagnostics.Eventing.Reader.EventLogReader($abfrage)
        while ($liste.Count -lt $Max) {
            $rec = $leser.ReadEvent()
            if ($null -eq $rec) { break }
            try {
                $werte = [System.Collections.Generic.List[string]]::new()
                foreach ($p in $rec.Properties) { $werte.Add([string]$p.Value) }
                $liste.Add([pscustomobject]@{ Protokoll = $Protokoll; Id = [int]$rec.Id; Zeit = $rec.TimeCreated; Stufe = [int]$rec.Level; Eigenschaften = [string[]]$werte.ToArray() })
            } catch {
                $uebersprungen++
                if ($null -eq $elementFehler) { $elementFehler = $_.Exception.Message }
            } finally { $rec.Dispose() }
        }
    } catch { $fehler = $_.Exception.Message }
    finally { if ($null -ne $leser) { $leser.Dispose() } }
    return [pscustomobject]@{ Ereignisse = $liste.ToArray(); Fehler = $fehler; Uebersprungen = $uebersprungen; ElementFehler = $elementFehler }
}

function Get-SystemEreignisDaten {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    if ($Kontext.Cache.ContainsKey('System.Ereignisse')) { return $Kontext.Cache['System.Ereignisse'] }
    $seit = [datetime]$Kontext.Stichtag
    $psMax = 500; if ($Kontext.Schnell) { $psMax = 200 }
    $d = @{ Defender = @(); System = @(); PowerShell = @(); Security = @(); Fehler = @{} }
    $abfragen = @(
        @('Defender', 'Microsoft-Windows-Windows Defender/Operational', @(1116, 1117, 5001, 5007, 5010, 5012), 1000, 0),
        @('System', 'System', @(7045, 104), 300, 0),
        @('PowerShell', 'Microsoft-Windows-PowerShell/Operational', @(4104), $psMax, 3)
    )
    if ($Kontext.IstAdmin) { $abfragen += , @('Security', 'Security', @(1102), 100, 0) }
    foreach ($a in $abfragen) {
        $r = Get-SystemEreignisse -Protokoll $a[1] -Ids $a[2] -Seit $seit -Max $a[3] -Stufe $a[4]
        $d[$a[0]] = $r.Ereignisse
        if ($r.Fehler) { $d.Fehler[$a[0]] = $r.Fehler }
        if ($r.Uebersprungen -gt 0) { $d.Fehler[$a[0] + ' (einzelne Ereignisse)'] = ([string]$r.Uebersprungen + ' Ereignis(se) nicht lesbar: ' + $r.ElementFehler) }
    }
    $Kontext.Cache['System.Ereignisse'] = $d
    return $d
}

function Get-System5007Zahl {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return $null }
    $t = $Text.Trim()
    if ($t -match '^(?i)0x[0-9a-f]{1,8}$') { try { return [int][Convert]::ToInt64($t.Substring(2), 16) } catch { return $null } }
    return (Get-SystemZahl $t)
}

function Get-SystemDefenderAenderungen {
    param([AllowEmptyCollection()][object[]]$Ereignisse = @())
    $liste = [System.Collections.Generic.List[object]]::new()
    $k = Get-SystemKonstanten
    $rxAus = $k.Defender5007Aus
    $rxWert = $k.Defender5007Wert
    $arten = @{ 'paths' = 'Pfad'; 'extensions' = 'Endung'; 'processes' = 'Prozess'; 'ipaddresses' = 'IP'; 'temporarypaths' = 'Pfad' }
    foreach ($e in $Ereignisse) {
        if ($null -eq $e -or [int]$e.Id -ne 5007 -or @($e.Eigenschaften).Count -lt 4) { continue }
        $alt = [string]$e.Eigenschaften[2]; $neu = [string]$e.Eigenschaften[3]
        $mNeu = $rxAus.Match($neu); $mAlt = $rxAus.Match($alt)
        if ($mNeu.Success -or $mAlt.Success) {
            $m = $mNeu; if (-not $m.Success) { $m = $mAlt }
            $liste.Add([pscustomobject]@{ Einstellung = 'Ausschluss'; Zeit = $e.Zeit; Alt = $alt; Neu = $neu; Abgeschwaecht = $mNeu.Success
                    Ausschluss = $m.Groups[2].Value; AusschlussArt = $arten[$m.Groups[1].Value.ToLowerInvariant()]; Hinzugefuegt = ($mNeu.Success -and -not $mAlt.Success) })
            continue
        }
        $m = $rxWert.Match($neu)
        if (-not $m.Success) { continue }
        $name = $m.Groups[1].Value.Trim()
        $wNeu = Get-System5007Zahl $m.Groups[2].Value
        $wAlt = $null; $ma = $rxWert.Match($alt); if ($ma.Success) { $wAlt = Get-System5007Zahl $ma.Groups[2].Value }
        $einst = $null; $istAus = $false; $warAn = $true
        switch -Regex ($name) {
            '^(DisableRealtimeMonitoring|DisableAntiSpyware|DisableAntiVirus|DisableIOAVProtection|DisableOnAccessProtection)$' { $einst = 'Echtzeit'; $istAus = ($wNeu -eq 1); $warAn = ($wAlt -ne 1) }
            '^DisableBehaviorMonitoring$' { $einst = 'Verhalten'; $istAus = ($wNeu -eq 1); $warAn = ($wAlt -ne 1) }
            '^TamperProtection$' { $einst = 'Manipulationsschutz'; $istAus = ($null -ne $wNeu -and ($wNeu -band 1) -eq 0); $warAn = ($null -eq $wAlt -or ($wAlt -band 1) -eq 1) }
            '^SpynetReporting$' { $einst = 'Cloud'; $istAus = ($null -ne $wNeu -and $wNeu -eq 0); $warAn = ($null -eq $wAlt -or $wAlt -ne 0) }
            '^SubmitSamplesConsent$' { $einst = 'Proben'; $istAus = ($null -ne $wNeu -and @(0, 2) -contains $wNeu); $warAn = ($null -eq $wAlt -or -not (@(0, 2) -contains $wAlt)) }
            '^(PUAProtection|MpEnablePus)$' { $einst = 'Pua'; $istAus = ($null -ne $wNeu -and $wNeu -eq 0); $warAn = ($null -eq $wAlt -or $wAlt -ne 0) }
        }
        if ($null -eq $einst) { continue }
        $liste.Add([pscustomobject]@{ Einstellung = $einst; Zeit = $e.Zeit; Alt = $alt; Neu = $neu; Abgeschwaecht = ($istAus -and $warAn)
                Ausschluss = $null; AusschlussArt = $null; Hinzugefuegt = $false })
    }
    return , $liste.ToArray()
}

function Get-SystemEigenerSkriptblock {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Pfad,
        [AllowEmptyString()][string]$Text, [Parameter(Mandatory = $true)][hashtable]$Cache)
    $einr = [char[]]@([char]32, [char]9)
    $basis = ([string]$Kontext.Basisordner).TrimEnd('\')
    if (-not $basis -or [string]::IsNullOrEmpty($Text) -or $Text.Length -lt 80) { return '' }
    $name = $Pfad.Substring($Pfad.LastIndexOfAny([char[]]@([char]'\', [char]'/')) + 1)
    if (-not $name -or $name -notmatch '(?i)\.psm?1\z') { return '' }
    if (-not $Cache.ContainsKey($name)) {
        $eintrag = @{ Texte = ([System.Collections.Generic.List[string]]::new()); Zeilen = ([System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::Ordinal)) }
        foreach ($o in @('', 'lib', 'modules', 'tests', 'tools')) {
            $d = $basis; if ($o) { $d = $basis + '\' + $o }
            $f = $d + '\' + $name
            try {
                if (-not (Get-SystemDarfLesen $f)) { continue }
                $inhalt = ([System.IO.File]::ReadAllText($f)).Replace("`r", '')
                $eintrag.Texte.Add($inhalt)
                foreach ($z in $inhalt.Split("`n")) { if ($z.Trim($einr).Length -ge 12) { [void]$eintrag.Zeilen.Add($z) } }
            } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B9 Ereignis 4104 (Vergleich mit Engine-Dateien)' -Fehler $_ }
        }
        $Cache[$name] = $eintrag
    }
    $c = $Cache[$name]
    if ($c.Texte.Count -eq 0) { return '' }
    $nadel = $Text.Replace("`r", '')
    foreach ($t in $c.Texte) { if ($t.IndexOf($nadel, [System.StringComparison]::Ordinal) -ge 0) { return 'Gleich' } }
    $gesamt = 0; $treffer = 0
    foreach ($z in $nadel.Split("`n")) {
        if ($z.Trim($einr).Length -lt 12) { continue }
        $gesamt++
        if ($c.Zeilen.Contains($z)) { $treffer++ }
    }
    if ($gesamt -ge 10 -and $treffer -ge [Math]::Ceiling($gesamt * 0.9)) { return 'Aehnlich' }
    return ''
}

function Get-SystemIstTreiberEreignis {
    param([AllowNull()][object]$Ereignis)
    if ($null -eq $Ereignis) { return $false }
    $e = @($Ereignis.Eigenschaften)
    $k = Get-SystemKonstanten
    $typ = ''; if ($e.Count -gt 2) { $typ = [string]$e[2] }
    if ($k.TreiberTyp.IsMatch($typ)) { return $true }
    if ($k.DienstTyp.IsMatch($typ)) { return $false }
    if ($e.Count -lt 2) { return $false }
    $bild = ([string]$e[1]).Trim($script:WaechterAsciiLeerraum).Trim([char]34).Trim($script:WaechterAsciiLeerraum)
    return $bild.EndsWith('.sys', [System.StringComparison]::OrdinalIgnoreCase)
}

function Get-SystemDienstUrteil {
    param([Parameter(Mandatory = $true)][psobject]$Lesart, [AllowNull()][string]$Roh, [Parameter(Mandatory = $true)][psobject]$Befehl,
        [AllowNull()][string[]]$Unsichtbar)
    $oi = [System.StringComparison]::OrdinalIgnoreCase
    $text = [string]$Lesart.Text
    $ziel = Get-SystemPfadAusBefehl $text
    $netzZiel = [bool]($ziel -and (Test-WaechterNetzwerkPfad $ziel))
    $benutzer = [bool]($ziel -and -not $netzZiel -and (Test-WaechterBenutzerPfad $ziel))
    $nUnsichtbar = 0; if ($null -ne $Unsichtbar) { $nUnsichtbar = @($Unsichtbar).Count }
    $verschachtelt = [bool]$Lesart.Verschachtelt
    $arg = $null; $argNetz = $null
    if ($Lesart.Geaendert -and -not [string]::IsNullOrEmpty($Roh)) {
        $kand = [System.Collections.Generic.List[string]]::new()
        $zielNorm = $null; if ($ziel) { $zielNorm = ConvertTo-WaechterNormPfad $ziel -OhneUmgebung }
        foreach ($p in (Get-SystemPfadeAusBefehl $text)) {
            if ($zielNorm -and [string]::Equals($p, $zielNorm, $oi)) { continue }
            if (Test-SystemStartEndung $p) { $kand.Add($p) }
        }
        if ($ziel) { foreach ($x in (Get-SystemLadeArgumente -Programm $ziel -Argumente (Get-SystemBefehlArgumente -Text $text -Ziel $ziel))) { if ($x) { $kand.Add([string]$x) } } }
        foreach ($p in $kand) {
            if ($Roh.IndexOf($p, $oi) -ge 0) { continue }
            if (Test-WaechterNetzwerkPfad $p) { if ($null -eq $argNetz) { $argNetz = $p } }
            elseif ($null -eq $arg -and (Test-WaechterBenutzerPfad $p)) { $arg = $p }
        }
    }
    $sonst = ($benutzer -or [bool]$Befehl.IstVerdaechtig -or $verschachtelt)
    if (-not ($sonst -or $netzZiel -or $nUnsichtbar -gt 0 -or $null -ne $arg -or $null -ne $argNetz)) { return $null }
    $existiert = ((-not $netzZiel) -and (Get-SystemDateiDa $ziel))
    $argDa = ($null -ne $arg -and (Get-SystemDateiDa $arg))
    $schwere = 'Mittel'
    if (($existiert -and $sonst) -or $netzZiel -or $nUnsichtbar -gt 0 -or $argDa -or $null -ne $argNetz) { $schwere = 'Hoch' }
    $schwere = Get-WaechterMaxSchwere @($schwere, [string]$Befehl.Schwere)
    $nurVariable = (-not $benutzer -and -not $netzZiel -and $nUnsichtbar -eq 0 -and -not $Befehl.IstVerdaechtig -and $null -eq $arg -and $null -eq $argNetz)
    $verOrt = $null
    if ($verschachtelt) { $verOrt = Get-SystemVerschachteltOrt -Text $text -Ziel $ziel }
    if ($nurVariable -and $null -ne $verOrt -and [string]::Equals([string]$verOrt.Ort, 'Argument', [System.StringComparison]::Ordinal)) { $schwere = 'Niedrig' }
    return [pscustomobject]@{ Schwere = $schwere; Ziel = $ziel; Existiert = [bool]$existiert; Netz = $netzZiel; Benutzer = $benutzer
        Arg = $arg; ArgNetz = $argNetz; ArgDa = [bool]$argDa; NurVariable = $nurVariable; VerOrt = $verOrt; Lesart = $Lesart }
}

function Find-SystemEreignisBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][hashtable]$Ereignisse,
        [hashtable]$Defender = $null, [int]$Max4104 = 20)
    if ($null -eq $Defender) { $Defender = Get-SystemDefenderLeer }
    $ortDef = 'Ereignis:Microsoft-Windows-Windows Defender/Operational:'
    $def = @($Ereignisse['Defender'])
    $nachId = @{}
    foreach ($e in $def) {
        if ($null -eq $e) { continue }
        try { $i = [int]$e.Id; if (-not $nachId.ContainsKey($i)) { $nachId[$i] = [System.Collections.Generic.List[object]]::new() }; $nachId[$i].Add($e) }
        catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B9 Defender-Ereignisse' -Fehler $_ }
    }
    $grenze7 = ([datetime]$Kontext.Startzeit).AddDays(-7)
    $texte = @{ 5001 = @('Echtzeitschutz', 'Der Echtzeitschutz von Microsoft Defender wurde abgeschaltet', 'Echtzeit')
        5010 = @('Spyware-Suche', 'Die Suche nach Spyware und unerwuenschter Software wurde abgeschaltet', 'Echtzeit')
        5012 = @('Virensuche', 'Die Virensuche von Microsoft Defender wurde abgeschaltet', 'Echtzeit') }
    foreach ($id in @(5001, 5010, 5012)) {
        if (-not $nachId.ContainsKey($id)) { continue }
        try {
            $liste = $nachId[$id]
            $zeiten = [System.Collections.Generic.List[string]]::new(); $neueste = $null
            foreach ($e in $liste) { if ($zeiten.Count -lt 10) { $zeiten.Add((Get-SystemTagText $e.Zeit)) }; if ($null -eq $neueste -or $e.Zeit -gt $neueste) { $neueste = $e.Zeit } }
            $schwere = 'Mittel'; if ($null -ne $neueste -and $neueste -ge $grenze7) { $schwere = 'Hoch' }
            $beschr = $texte[$id][1] + ' (' + $liste.Count + ' Mal im Zeitraum, zuletzt am ' + (Get-SystemTagText $neueste) + '). Schadsoftware schaltet den Schutz ab, bevor sie Dateien nachlaedt.'
            if ($Defender[$texte[$id][2]] -eq $true) { $beschr += ' Inzwischen ist der Schutz wieder eingeschaltet.' }
            New-WaechterFund -Modul System -Kategorie 'Ereignisprotokoll' -Schwere $schwere -Titel ($texte[$id][0] + ' von Microsoft Defender wurde abgeschaltet') `
                -Beschreibung ($beschr + ' Wenn Sie das nicht selbst waren, ist der PC wahrscheinlich kompromittiert.') -Ort ($ortDef + $id) -Name 'Microsoft Defender Antivirus' `
                -Wert $texte[$id][1] -Indikatoren @('defender-abgeschaltet', 'ereignisprotokoll') `
                -Empfehlung 'Windows-Sicherheit oeffnen, Echtzeit- und Manipulationsschutz einschalten, vollstaendigen Scan starten und die uebrigen Funde abarbeiten.' `
                -Daten @{ Quelle = 'Ereignisprotokoll'; Aenderungszeit = (Get-SystemZeitText $neueste); Hinweis = ('Zeitpunkte: ' + ($zeiten -join ', ')) }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B9 Ereignisse 5001/5010/5012' -Fehler $_ }
    }
    $aenderungen = Get-SystemDefenderAenderungen -Ereignisse $def
    $gemeldet = Get-SystemAusschlussMenge -Kontext $Kontext
    $ausLetzte = Get-SystemTabelle
    foreach ($a in $aenderungen) {
        try {
            if (-not [string]::Equals([string]$a.Einstellung, 'Ausschluss', [System.StringComparison]::Ordinal) -or [string]::IsNullOrEmpty($a.Ausschluss)) { continue }
            $schl = $a.AusschlussArt + '|' + $a.Ausschluss.ToLowerInvariant()
            if (-not $ausLetzte.ContainsKey($schl) -or $a.Zeit -gt $ausLetzte[$schl].Zeit) { $ausLetzte[$schl] = $a }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B9 Ereignis 5007' -Fehler $_ }
    }
    foreach ($schl in @($ausLetzte.Keys)) {
        $a = $ausLetzte[$schl]
        if (-not $a.Abgeschwaecht) { continue }
        if ($gemeldet.Contains($schl)) { continue }
        try {
            $vorhanden = $true
            if ($Defender.Ausschluesse -is [hashtable]) { $vorhanden = Get-SystemEnthalten @($Defender.Ausschluesse[$a.AusschlussArt]) $a.Ausschluss }
            [void]$gemeldet.Add($schl)
            if ($vorhanden) {
                Get-SystemAusschlussFund -Kontext $Kontext -Art $a.AusschlussArt -Wert $a.Ausschluss -Zeit $a.Zeit -Mindestens 'Hoch' `
                    -Herkunft ('Laut Ereignisprotokoll am ' + (Get-SystemTagText $a.Zeit) + ' hinzugefuegt. Ob die Ausnahme noch besteht, ist ohne Adminrechte nicht sicher pruefbar.')
            }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B9 Ereignis 5007' -Fehler $_ }
    }
    $anzeige = @{ Echtzeit = 'Echtzeitschutz'; Verhalten = 'Verhaltensueberwachung'; Manipulationsschutz = 'Manipulationsschutz'; Cloud = 'Cloudschutz'; Proben = 'Probenuebermittlung'; Pua = 'PUA-Schutz' }
    foreach ($einst in @('Echtzeit', 'Verhalten', 'Manipulationsschutz', 'Cloud', 'Proben', 'Pua')) {
        if ($Defender[$einst] -eq $false) { continue }
        $letzte = $null
        foreach ($a in $aenderungen) { if ($a.Einstellung -eq $einst -and $a.Abgeschwaecht -and ($null -eq $letzte -or $a.Zeit -gt $letzte.Zeit)) { $letzte = $a } }
        if ($null -eq $letzte) { continue }
        try {
            $jetzt = 'Der aktuelle Zustand ist unbekannt.'; if ($Defender[$einst] -eq $true) { $jetzt = 'Inzwischen ist die Einstellung wieder eingeschaltet.' }
            New-WaechterFund -Modul System -Kategorie 'Ereignisprotokoll' -Schwere 'Mittel' -Titel ($anzeige[$einst] + ' von Microsoft Defender war zeitweise ausgeschaltet') `
                -Beschreibung ('Laut Ereignisprotokoll wurde am ' + (Get-SystemTagText $letzte.Zeit) + ' die Einstellung geaendert (vorher: ' + $letzte.Alt + ', danach: ' + $letzte.Neu + '). ' + $jetzt + ' Wenn Sie das nicht selbst waren, wurde der Schutz gezielt geschwaecht.') `
                -Ort ($ortDef + '5007') -Name $anzeige[$einst] -Wert 'zeitweise ausgeschaltet' -Indikatoren @('defender-abgeschaltet', 'ereignisprotokoll') `
                -Empfehlung 'Pruefen, ob die Einstellung in Windows-Sicherheit eingeschaltet ist, und einen vollstaendigen Scan starten.' `
                -Daten @{ Quelle = 'Ereignisprotokoll'; Aenderungszeit = (Get-SystemZeitText $letzte.Zeit) }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B9 Ereignis 5007' -Fehler $_ }
    }
    $erk = Get-SystemTabelle
    foreach ($id in @(1116, 1117)) {
        if (-not $nachId.ContainsKey($id)) { continue }
        foreach ($e in $nachId[$id]) {
            try {
                if (@($e.Eigenschaften).Count -lt 22) { continue }
                $tid = [string]$e.Eigenschaften[6]
                if (-not $erk.ContainsKey($tid)) { $erk[$tid] = @{ Name = [string]$e.Eigenschaften[7]; Zeit = $e.Zeit; Pfade = ([System.Collections.Generic.List[string]]::new()) } }
                foreach ($teil in ([string]$e.Eigenschaften[21]).Split(';')) {
                    $p = Get-SystemPfadAusRessource $teil
                    if ($p -and -not $erk[$tid].Pfade.Contains($p)) { $erk[$tid].Pfade.Add($p) }
                }
            } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B9 Ereignis 1116/1117' -Fehler $_ }
        }
    }
    foreach ($tid in @($erk.Keys)) {
        try {
            $x = $erk[$tid]
            $vorhanden = $null
            foreach ($p in $x.Pfade) { if (-not (Test-WaechterAusgeschlossen -Pfad $p) -and (Get-SystemDateiDa $p)) { $vorhanden = $p; break } }
            if ($null -ne $vorhanden) {
                if (-not (Register-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $vorhanden -Schwere 'Hoch')) { continue }
                $sig = Get-SystemSignaturKurz -Pfad $vorhanden
                $da = Get-SystemDateiAktion -Pfad $vorhanden -Signatur $sig
                $daten = @{ Quelle = 'Ereignisprotokoll'; Signierer = $sig.Signierer; SignaturStatus = $sig.Status; Ziel = $vorhanden; ZielExistiert = $true; Hinweis = ('ThreatID ' + $tid) }
                if ($da.DateiHash) { $daten.DateiHash = $da.DateiHash }
                New-WaechterFund -Modul System -Kategorie 'Defender-Verlauf' -Schwere 'Hoch' -Titel ('Von Defender erkannte Schadsoftware ist noch vorhanden: ' + $x.Name) `
                    -Beschreibung ('Microsoft Defender hat am ' + (Get-SystemTagText $x.Zeit) + ' "' + $x.Name + '" erkannt; die Datei ist aber noch da: ' + $vorhanden + '.') `
                    -Ort $vorhanden -Name ([System.IO.Path]::GetFileName($vorhanden)) -Wert $x.Name -Aktion $da.Aktion -Indikatoren @('defender-erkennung', 'datei-noch-vorhanden') -Daten $daten `
                    -Empfehlung 'Datei in Quarantaene verschieben, danach in Windows-Sicherheit einen vollstaendigen Scan starten.'
            } elseif (-not $Defender.ErkennungenLesbar) {
                $name = $x.Name; if ([string]::IsNullOrEmpty($name)) { $name = 'Bedrohung ' + $tid }
                New-WaechterFund -Modul System -Kategorie 'Defender-Verlauf' -Schwere 'Info' -Titel ('Defender-Verlauf: ' + $name) `
                    -Beschreibung ('Microsoft Defender hat am ' + (Get-SystemTagText $x.Zeit) + ' "' + $name + '" erkannt. Betroffen: ' + (@($x.Pfade) -join ', ') + '. Die Dateien sind nicht mehr vorhanden.') `
                    -Ort 'Defender:Verlauf' -Name $name -Wert ('ThreatID ' + $tid) -Indikatoren @('defender-erkennung') -Daten @{ Quelle = 'Ereignisprotokoll' } `
                    -Empfehlung 'Keine Aktion noetig, nur zur Information (Defender hat die Bedrohung behandelt).'
            }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B9 Ereignis 1116/1117' -Fehler $_ }
    }
    $k = Get-SystemKonstanten
    foreach ($e in @($Ereignisse['System'])) {
        if ($null -eq $e) { continue }
        try {
            if ([int]$e.Id -ne 7045 -or @($e.Eigenschaften).Count -lt 2) { continue }
            if (Get-SystemIstTreiberEreignis $e) { continue }
            $dienst = [string]$e.Eigenschaften[0]; $bild = [string]$e.Eigenschaften[1]
            $b = Test-WaechterBefehl -Text $bild
            $unsichtbar = Get-SystemUnsichtbar ($dienst + '|' + $bild)
            $lesarten = Get-WaechterUmgebungLesarten -Text $bild
            $u = $null
            foreach ($l in $lesarten) {
                $x = Get-SystemDienstUrteil -Lesart $l -Roh $bild -Befehl $b -Unsichtbar $unsichtbar
                if ($null -ne $x -and ($null -eq $u -or (Get-WaechterSchwereRang $x.Schwere) -gt (Get-WaechterSchwereRang $u.Schwere))) { $u = $x }
            }
            if ($null -eq $u) { continue }
            $schwere = [string]$u.Schwere; $ziel = $u.Ziel; $verOrt = $u.VerOrt; $nurVariable = [bool]$u.NurVariable
            if (Test-WaechterGemeldet -Kontext $Kontext -Art Dienst -Schluessel $dienst -Schwere $schwere) { continue }
            $ind = [System.Collections.Generic.List[string]]::new()
            foreach ($i in @($b.Indikatoren)) { if ($i) { $ind.Add([string]$i) } }
            $ind.Add('dienst-installiert')
            if ($u.Benutzer -or $null -ne $u.Arg) { $ind.Add('benutzerpfad') }
            $zusatz = ''
            if ($u.Benutzer) { $zusatz += ' Dienste aus Benutzer- oder Temp-Ordnern sind typisch fuer Schadsoftware.' }
            if ($u.Netz) { $ind.Add('netzwerkpfad'); $zusatz += ' Das Programm liegt auf einem Netzwerkpfad (' + $k.NetzGrund + ').' }
            if ($null -ne $u.Arg) {
                $zusatz += ' Der Befehl startet oder laedt eine Datei aus einem Benutzer- oder Temp-Ordner: ' + (ConvertTo-WaechterAnzeigeText ([string]$u.Arg)) + '. Diesen Pfad ergibt erst die Umgebungsvariable im Befehl. Dienste, die Dateien aus solchen Ordnern starten, sind typisch fuer Schadsoftware.'
                if ($u.ArgDa) { $zusatz += ' Die Datei ist noch vorhanden.' }
            }
            if ($null -ne $u.ArgNetz) {
                if (-not $ind.Contains('netzwerkpfad')) { $ind.Add('netzwerkpfad') }
                $zusatz += ' Der Befehl startet oder laedt eine Datei von einem Netzwerkpfad: ' + (ConvertTo-WaechterAnzeigeText ([string]$u.ArgNetz)) + ' (' + $k.NetzGrund + ').'
            }
            if ($unsichtbar.Count -gt 0) { $ind.Add('unsichtbare-zeichen-pfad'); $zusatz += ' Dienstname oder Programmpfad enthalten unsichtbare Zeichen (' + ($unsichtbar -join ', ') + '), damit sie harmlos aussehen.' }
            $titel = 'Dienst aus ungewoehnlichem Ort installiert: '
            if ($null -ne $verOrt) {
                $ind.Add('verschachtelte-variable')
                if ($nurVariable) { $titel = 'Dienst mit verschachtelter Umgebungsvariable installiert: ' }
                $vo = [string]$verOrt.Ort
                if ([string]::Equals($vo, 'Ziel', [System.StringComparison]::Ordinal) -and $verOrt.Unsicher -eq $true) {
                    $zusatz += ' Der Befehl enthaelt eine Umgebungsvariable, deren Wert wieder eine Variable enthaelt; Windows ersetzt nur einmal. Der Programmpfad steht ohne Anfuehrungszeichen, und die Programmdatei gibt es nicht. Windows probiert dann jedes Stueck bis zu einem Leerzeichen als Programm aus. So kann auch ein Pfad mit der Variable darin als Programm starten.'
                } elseif ([string]::Equals($vo, 'Ziel', [System.StringComparison]::Ordinal)) {
                    $zusatz += ' Der Programmpfad enthaelt eine Umgebungsvariable, deren Wert wieder eine Variable enthaelt. Windows ersetzt nur einmal; der Pfad kann so anders aussehen, als die Datei wirklich liegt (gemeint ist ' + (ConvertTo-WaechterAnzeigeText ([string]$ziel)) + ').'
                } elseif ([string]::Equals($vo, 'Lade', [System.StringComparison]::Ordinal)) {
                    $zusatz += ' Die Datei, die das Programm laden oder ausfuehren soll, steht in einem Pfad mit einer Umgebungsvariable, deren Wert wieder eine Variable enthaelt. Windows ersetzt nur einmal; der Pfad kann so anders aussehen, als die Datei wirklich liegt (gemeint ist ' + (ConvertTo-WaechterAnzeigeText ([string]$verOrt.Pfad)) + ').'
                } elseif ([string]::Equals($vo, 'Cmd', [System.StringComparison]::Ordinal)) {
                    $zusatz += ' Der Befehl laeuft ueber cmd.exe und enthaelt eine Umgebungsvariable, deren Wert wieder eine Variable enthaelt. Windows ersetzt beim Start einmal, cmd beim Ausfuehren noch einmal; der Befehl kann so etwas anderes starten, als er zeigt.'
                } else {
                    $zusatz += ' Ein Argument des Befehls enthaelt eine Umgebungsvariable, deren Wert wieder eine Variable enthaelt. Windows ersetzt nur einmal, die innere Variable bleibt als Text stehen. Das gestartete Programm aendert sich dadurch nicht, ungewoehnlich ist es trotzdem.'
                }
            }
            $daten = @{ Quelle = 'Ereignisprotokoll'; Ziel = [string]$ziel; ZielExistiert = [bool]$u.Existiert; Aenderungszeit = (Get-SystemZeitText $e.Zeit) }
            if ($lesarten.Count -gt 1) {
                $andere = [System.Collections.Generic.List[string]]::new()
                foreach ($l in $lesarten) { if (-not [object]::ReferenceEquals($l, $u.Lesart)) { $andere.Add([string]$l.Text) } }
                $daten.Lesart = [string]$u.Lesart.Lesart; $daten.LesartAndere = ($andere -join ' | ')
                if ([string]::Equals([string]$u.Lesart.Lesart, 'Prozess', [System.StringComparison]::Ordinal)) {
                    $zusatz += ' Diese Bewertung nutzt die Umgebungsvariablen deines Benutzerkontos. Windows selbst setzt bei Diensten die Werte des Systemkontos ein.'
                }
            }
            $art = ''; if (@($e.Eigenschaften).Count -gt 2) { $art = [string]$e.Eigenschaften[2] }
            $dienstAnz = ConvertTo-WaechterAnzeigeText $dienst
            New-WaechterFund -Modul System -Kategorie 'Ereignisprotokoll' -Schwere $schwere -Titel ($titel + $dienstAnz) `
                -Beschreibung ('Am ' + (Get-SystemTagText $e.Zeit) + ' wurde der Dienst "' + $dienstAnz + '" (' + $art + ') installiert. Programm: ' + (ConvertTo-WaechterAnzeigeText $bild) + '.' + $zusatz + ' ' + $b.Beschreibung) `
                -Ort 'Ereignis:System:7045' -Name $dienst -Wert $bild -Indikatoren $ind.ToArray() -Punkte $b.Punkte `
                -Empfehlung 'Pruefen, ob Sie das Programm kennen. Den Dienst entfernt die Persistenz-Pruefung (Dienste); die Datei bei Bedarf in Quarantaene verschieben.' `
                -Daten $daten
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B9 Ereignis 7045' -Fehler $_ }
    }
    $geloescht = [System.Collections.Generic.List[object]]::new()
    foreach ($e in @($Ereignisse['System'])) {
        if ($null -eq $e) { continue }
        try { if ([int]$e.Id -eq 104) { $geloescht.Add($e) } } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B9 Ereignis 104' -Fehler $_ }
    }
    if ($geloescht.Count -gt 0) {
        try {
            $namen = [System.Collections.Generic.List[string]]::new(); $neueste = $null
            foreach ($e in $geloescht) {
                if ($null -eq $neueste -or $e.Zeit -gt $neueste) { $neueste = $e.Zeit }
                $kanal = ''; if (@($e.Eigenschaften).Count -gt 2) { $kanal = [string]$e.Eigenschaften[2] }
                $t = (Get-SystemTagText $e.Zeit) + ' ' + $kanal
                if ($namen.Count -lt 10) { $namen.Add($t.Trim()) }
            }
            New-WaechterFund -Modul System -Kategorie 'Ereignisprotokoll' -Schwere 'Mittel' -Titel 'Windows-Ereignisprotokolle wurden geloescht' `
                -Beschreibung ('Im Zeitraum wurden ' + $geloescht.Count + ' Mal Ereignisprotokolle geleert (' + ($namen -join '; ') + '). Angreifer verwischen so ihre Spuren; manche Aufraeum-Programme tun das ebenfalls.') `
                -Ort 'Ereignis:System:104' -Name 'Eventlog' -Wert 'Ereignisprotokoll geloescht' -Indikatoren @('protokoll-geloescht') `
                -Empfehlung 'Wenn Sie keine Aufraeum-Software benutzt haben, die Protokolle leert: die uebrigen Funde besonders ernst nehmen.' `
                -Daten @{ Quelle = 'Ereignisprotokoll'; Aenderungszeit = (Get-SystemZeitText $neueste) }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B9 Ereignis 104' -Fehler $_ }
    }
    $beste = Get-SystemTabelle
    $gesehen = [System.Collections.Generic.HashSet[string]]::new()
    $eigenCache = Get-SystemTabelle
    $basis = ([string]$Kontext.Basisordner).TrimEnd('\')
    foreach ($e in @($Ereignisse['PowerShell'])) {
        if ($null -eq $e) { continue }
        try {
            if ([int]$e.Id -ne 4104 -or @($e.Eigenschaften).Count -lt 3) { continue }
            $text = [string]$e.Eigenschaften[2]
            $pfad = ''; if (@($e.Eigenschaften).Count -gt 4) { $pfad = [string]$e.Eigenschaften[4] }
            if ($pfad -and (Test-WaechterAusgeschlossen -Pfad $pfad)) { continue }
            if ($basis -and $pfad -and $pfad.StartsWith($basis + '\', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
            $eigen = ''
            if ($pfad) { $eigen = Get-SystemEigenerSkriptblock -Kontext $Kontext -Pfad $pfad -Text $text -Cache $eigenCache }
            if ($eigen -eq 'Gleich') { continue }
            if (-not $gesehen.Add((Get-WaechterHash $text))) { continue }
            $b = Test-WaechterBefehl -Text $text -MaxLaenge 300000
            if ($b.Punkte -lt 50) { continue }
            if ($basis -and $text.IndexOf($basis, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
                $rest = [regex]::Replace($text, [regex]::Escape($basis), '', ([System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [System.Text.RegularExpressions.RegexOptions]::CultureInvariant), $script:WaechterRegexZeitlimit)
                if ((Test-WaechterBefehl -Text $rest -MaxLaenge 300000).Punkte -lt 50) { continue }
            }
            $schl = $pfad; if (-not $schl) { $schl = 'Skriptblock:' + [string]$e.Eigenschaften[3] }
            $fremd = ($eigen -ne 'Aehnlich')
            if ($beste.ContainsKey($schl) -and $beste[$schl].Fremd) { $fremd = $true }
            if (-not $beste.ContainsKey($schl) -or $b.Punkte -gt $beste[$schl].B.Punkte) {
                $beste[$schl] = @{ B = $b; Text = $text; Pfad = $pfad; Zeit = $e.Zeit; Block = [string]$e.Eigenschaften[3]; Fremd = $fremd }
            } elseif ($fremd) { $beste[$schl].Fremd = $true }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B9 Ereignis 4104' -Fehler $_ }
    }
    $anzahl = 0
    foreach ($eintrag in @($beste.Values | Sort-Object { $_.B.Punkte } -Descending)) {
        if ($anzahl -ge $Max4104) { break }
        try {
            $quelle = 'ohne Datei (direkt eingegeben oder aus dem Speicher geladen)'; $name = 'Skriptblock'
            if ($eintrag.Pfad) { $quelle = $eintrag.Pfad; $name = $eintrag.Pfad }
            $daten = @{ Quelle = 'Ereignisprotokoll'; Aenderungszeit = (Get-SystemZeitText $eintrag.Zeit); Hinweis = ('ScriptBlockId ' + $eintrag.Block) }
            if ($eintrag.Pfad) {
                $daten.Ziel = $eintrag.Pfad; $daten.ZielExistiert = (Get-SystemDateiDa $eintrag.Pfad)
                $np = Get-SystemZugriff $eintrag.Pfad
                if (-not $np.Ok) { $daten.Hinweis = $daten.Hinweis + '; ' + [string]$np.Grund }
            }
            $schwere = 'Mittel'; $titel = 'PowerShell hat einen verdaechtigen Skriptblock protokolliert'
            $text = 'Am ' + (Get-SystemTagText $eintrag.Zeit) + ' hat Windows einen Skriptblock als verdaechtig markiert. Quelle: ' + $quelle + '. Merkmale: ' + $eintrag.B.Beschreibung + '. Das zeigt eine vergangene Ausfuehrung, keine laufende.'
            $empf = 'Pruefen, ob Sie dieses Skript kennen. Unbekannte Skriptdateien loeschen bzw. in Quarantaene verschieben und die uebrigen Funde pruefen.'
            $ind = @(@($eintrag.B.Indikatoren) + @('skriptblock-warnung'))
            if (-not $eintrag.Fremd) {
                $schwere = 'Info'; $titel = 'PowerShell hat Code einer anderen Version dieser Scan-Engine protokolliert'
                $text += ' Der Code stimmt fast vollstaendig mit der gleichnamigen Datei dieser Scan-Engine ueberein (z.B. eine aeltere Kopie im Programm- oder Build-Ordner). Windows markiert ihn, weil die Engine Erkennungsmuster fuer Schadsoftware enthaelt.'
                $empf = 'Nur zur Kenntnis nehmen, wenn Sie diese Kopie der Scan-Engine kennen.'
                $ind += 'engine-kopie'
            }
            New-WaechterFund -Modul System -Kategorie 'Ereignisprotokoll' -Schwere $schwere -Titel $titel -Beschreibung $text `
                -Ort 'Ereignis:Microsoft-Windows-PowerShell/Operational:4104' -Name $name -Wert $eintrag.Text -Indikatoren $ind -Punkte $eintrag.B.Punkte `
                -Empfehlung $empf -Daten $daten
            $anzahl++
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B9 Ereignis 4104' -Fehler $_ }
    }
    $sec = [System.Collections.Generic.List[object]]::new()
    foreach ($e in @($Ereignisse['Security'])) {
        if ($null -eq $e) { continue }
        try { if ([int]$e.Id -eq 1102) { $sec.Add($e) } } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B9 Ereignis 1102' -Fehler $_ }
    }
    if ($sec.Count -gt 0) {
        try {
            $neueste = $null; foreach ($e in $sec) { if ($null -eq $neueste -or $e.Zeit -gt $neueste) { $neueste = $e.Zeit } }
            New-WaechterFund -Modul System -Kategorie 'Ereignisprotokoll' -Schwere 'Hoch' -Titel 'Das Windows-Sicherheitsprotokoll wurde geloescht' `
                -Beschreibung ('Das Sicherheitsprotokoll wurde ' + $sec.Count + ' Mal geleert, zuletzt am ' + (Get-SystemTagText $neueste) + '. Das ist ein typischer Schritt, um Anmeldungen und Angriffsspuren zu verbergen.') `
                -Ort 'Ereignis:Security:1102' -Name 'Security' -Wert 'Sicherheitsprotokoll geloescht' -Indikatoren @('protokoll-geloescht') `
                -Empfehlung 'Wenn Sie das nicht selbst getan haben: Kennwoerter aendern und die uebrigen Funde abarbeiten.' `
                -Daten @{ Quelle = 'Ereignisprotokoll'; Aenderungszeit = (Get-SystemZeitText $neueste) }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B9 Ereignis 1102' -Fehler $_ }
    }
}

function Get-SystemNetzVerbindungen {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    return , (Get-WaechterCache -Kontext $Kontext -Schluessel 'System.Tcp' -Erzeuger {
            foreach ($c in @(Get-NetTCPConnection -ErrorAction Stop)) {
                [pscustomobject]@{ Pid = [int]$c.OwningProcess; LokalAdresse = [string]$c.LocalAddress; LokalPort = [int]$c.LocalPort
                    ZielAdresse = [string]$c.RemoteAddress; ZielPort = [int]$c.RemotePort; Zustand = [string]$c.State }
            }
        })
}

function Get-SystemReferenzPfade {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [object[]]$Prozesse, [string[]]$AutostartSchluessel)
    $test = ($null -ne $Prozesse -or $null -ne $AutostartSchluessel)
    if (-not $test -and $Kontext.Cache.ContainsKey('System.Referenzen')) { return $Kontext.Cache['System.Referenzen'] }
    $vgl = [System.StringComparer]::OrdinalIgnoreCase
    $erg = @{ Dateien = ([System.Collections.Generic.HashSet[string]]::new($vgl)); Laufend = ([System.Collections.Generic.HashSet[string]]::new($vgl))
        Ordner = ([System.Collections.Generic.HashSet[string]]::new($vgl)) }
    $prozListe = $Prozesse
    if ($null -eq $prozListe) {
        $prozListe = @()
        try { $prozListe = Get-WaechterProzessListe -Kontext $Kontext; if ($null -eq $prozListe) { $prozListe = @() } } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'Referenzpfade (laufende Programme)' -Fehler $_ }
    }
    foreach ($p in $prozListe) {
        if ($null -eq $p) { continue }
        try {
            $exe = ConvertTo-WaechterNormPfad ([string]$p.ExecutablePath) -OhneUmgebung
            if ($exe) {
                [void]$erg.Dateien.Add($exe); [void]$erg.Laufend.Add($exe)
                $o = Get-SystemOrdnerVon $exe; if ($o) { [void]$erg.Ordner.Add($o) }
            }
            $cmd = [string]$p.CommandLine
            if ($cmd) { foreach ($x in (Get-SystemBefehlPfade -Befehl $cmd -Programm $exe)) { [void]$erg.Dateien.Add($x); [void]$erg.Laufend.Add($x) } }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'Referenzpfade (laufende Programme)' -Fehler $_ }
    }
    $schlListe = $AutostartSchluessel
    if ($null -eq $schlListe) {
        $schlListe = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce',
            'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce',
            'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer\Run',
            'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon', 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon')
    }
    foreach ($s in $schlListe) {
        $winlogon = $s.EndsWith('\Winlogon', [System.StringComparison]::OrdinalIgnoreCase)
        foreach ($w in @(Get-WaechterRegistryWerte -Pfad $s)) {
            try {
                if ($winlogon -and -not (Get-SystemKonstanten).WinlogonNamen.Contains([string]$w.Name)) { continue }
                foreach ($l in (Get-SystemAutostartPfade -Wert $w)) {
                    $haupt = [string]$l.Haupt
                    if ($haupt -and (Get-SystemPfadIstAbsolut $haupt)) {
                        [void]$erg.Dateien.Add($haupt)
                        $o = Get-SystemOrdnerVon $haupt; if ($o) { [void]$erg.Ordner.Add($o) }
                    }
                    foreach ($x in $l.Pfade) { [void]$erg.Dateien.Add($x) }
                }
            } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'Referenzpfade (Autostart-Eintraege)' -Fehler $_ }
        }
    }
    if (-not $test) { $Kontext.Cache['System.Referenzen'] = $erg }
    return $erg
}

function Get-SystemOrdnerVon {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrEmpty($Pfad)) { return $null }
    $i = $Pfad.LastIndexOf([char]'\')
    if ($i -lt 0) { return $null }
    if ($i -eq 2 -and $script:WaechterLaufwerkPfadRegex.IsMatch($Pfad)) { return $Pfad.Substring(0, 3) }
    if ($i -eq 0) { return $null }
    return $Pfad.Substring(0, $i)
}

function Get-SystemPfadIstAbsolut {
    param([AllowNull()][string]$Pfad)
    if ([string]::IsNullOrEmpty($Pfad)) { return $false }
    return ($script:WaechterLaufwerkPfadRegex.IsMatch($Pfad) -or $Pfad.StartsWith('\\', [System.StringComparison]::Ordinal))
}

function Get-SystemProzessSignatur {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Pfad)
    if (-not (Get-SystemDarfLesen $Pfad)) { return (Get-SystemSignaturKurz -Pfad $Pfad) }
    if ($Kontext.Schnell) {
        try {
            $fi = New-Object System.IO.FileInfo($Pfad)
            if ($fi.Exists -and $fi.Length -gt 50MB -and (Get-SystemHatEingebetteteSignatur -Pfad $Pfad)) {
                return [pscustomobject]@{ Status = 'NichtGeprueft'; Signierer = ''; IstGueltig = $true; IstMicrosoft = $false; IstBekannt = $false }
            }
        } catch { }
    }
    return (Get-SystemSignaturKurz -Pfad $Pfad)
}

function Get-SystemTippfehler {
    param([Parameter(Mandatory = $true)][string]$BasisName)
    $k = Get-SystemKonstanten
    if ($k.TarnNamen.Contains($BasisName)) { return $false }
    if ($k.TippfehlerNamen.Contains($BasisName)) { return $true }
    if ($BasisName.Length -lt 5) { return $false }
    foreach ($t in $k.TarnNamen) {
        if ($t.Length -lt 5 -or [Math]::Abs($t.Length - $BasisName.Length) -gt 1 -or $t[0] -ne $BasisName[0]) { continue }
        if ((Get-SystemDistanz -A $t -B $BasisName) -le 1) { return $true }
    }
    return $false
}

function Get-SystemClaudeHerkunft {
    param([Parameter(Mandatory = $true)][hashtable]$Index, [Parameter(Mandatory = $true)][int]$ProzessId)
    $k = Get-SystemKonstanten
    $aktuell = $Index[$ProzessId]
    $zwischen = 0
    while ($null -ne $aktuell) {
        $eltern = $Index[[int]$aktuell.ParentProcessId]
        if ($null -eq $eltern -or [int]$eltern.ProcessId -eq [int]$aktuell.ProcessId) { return '' }
        if ($null -ne $eltern.CreationDate -and $null -ne $aktuell.CreationDate -and $eltern.CreationDate -gt $aktuell.CreationDate) { return '' }
        $ePfad = [string](ConvertTo-WaechterNormPfad ([string]$eltern.ExecutablePath) -OhneUmgebung)
        if (Get-SystemGleich ([string]$eltern.Name) 'claude.exe') {
            if (-not (Get-SystemDarfLesen $ePfad) -or -not (Test-WaechterClaudeApp -Pfad $ePfad)) { return '' }
            if ($zwischen -eq 0) { return 'Direkt' }
            return 'Sitzung'
        }
        if (-not $ePfad -or -not $k.ClaudeZwischen.IsMatch($ePfad)) { return '' }
        $zwischen++
        if ($zwischen -gt 4) { return '' }
        $aktuell = $eltern
    }
    return ''
}

function Get-SystemIstClaudeHilfsskript {
    param([AllowNull()][string]$Pfad, [AllowNull()][string]$Befehl)
    if ([string]::IsNullOrEmpty($Pfad) -or [string]::IsNullOrEmpty($Befehl)) { return $false }
    $k = Get-SystemKonstanten
    if (-not $k.ClaudeZwischen.IsMatch($Pfad) -or $Pfad -notmatch '(?i)\\powershell\.exe\z') { return $false }
    $m = $k.ClaudeHilfBefehl.Match($Befehl)
    if (-not $m.Success) { return $false }
    if (-not (Get-SystemGleich $m.Groups[1].Value $Pfad)) { return $false }
    $b64 = $m.Groups[2].Value
    if ($b64.Length % 4 -ne 0) { return $false }
    $text = $null
    try { $text = [System.Text.Encoding]::Unicode.GetString([Convert]::FromBase64String($b64)) } catch { return $false }
    if (-not $text.StartsWith($k.ClaudeHilfVorspann, [System.StringComparison]::Ordinal)) { return $false }
    foreach ($teil in $k.ClaudeHilfMerkmale) { if ($text.IndexOf($teil, [System.StringComparison]::Ordinal) -lt 0) { return $false } }
    return $true
}

function Find-SystemProzessBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]]$Prozesse,
        [AllowEmptyCollection()][object[]]$Verbindungen = @(), [AllowEmptyCollection()][string[]]$DefenderNamen = @())
    $k = Get-SystemKonstanten
    $index = @{}
    foreach ($p in $Prozesse) { if ($null -ne $p) { $index[[int]$p.ProcessId] = $p } }
    $netz = @{}
    foreach ($c in $Verbindungen) {
        if ($null -eq $c) { continue }
        $cid = [int]$c.Pid
        if (-not $netz.ContainsKey($cid)) { $netz[$cid] = [System.Collections.Generic.List[object]]::new() }
        $netz[$cid].Add($c)
    }
    $defNamen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($n in $DefenderNamen) { if ($n) { [void]$defNamen.Add($n) } }
    $tippCache = [System.Collections.Generic.Dictionary[string,bool]]::new([System.StringComparer]::Ordinal)
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $profil = Get-SystemBekannterOrdner -Art Profil
    foreach ($p in $Prozesse) {
        if ($null -eq $p) { continue }
        try {
            $prozId = [int]$p.ProcessId
            if ($prozId -le 4) { continue }
            $name = [string]$p.Name
            $basisName = $name
            $punkt = $name.LastIndexOf([char]'.'); if ($punkt -gt 0) { $basisName = $name.Substring(0, $punkt) }
            $basisName = $basisName.ToLowerInvariant()
            $unsichtbar = Get-SystemUnsichtbar ($name + '|' + [string]$p.ExecutablePath)
            $basisSauber = Get-SystemOhneUnsichtbar $basisName
            $nameAnz = $name; if ($unsichtbar.Count -gt 0) { $nameAnz = ConvertTo-WaechterAnzeigeText $name }
            $pfad = ConvertTo-WaechterNormPfad ([string]$p.ExecutablePath) -OhneUmgebung
            $cmd = [string]$p.CommandLine
            $conns = $netz[$prozId]
            if (-not $pfad -and -not $cmd -and $null -eq $conns) { continue }
            if ($pfad -and (Test-WaechterAusgeschlossen -Pfad $pfad)) { continue }
            if (-not $gesehen.Add(([string]$pfad + '|' + $cmd + '|' + $name))) { continue }
            $zugriff = $null; $gesperrt = $false; $netzPfad = $false
            if ($pfad) { $zugriff = Get-SystemZugriff $pfad; $gesperrt = (-not $zugriff.Ok); $netzPfad = [bool]$zugriff.IstNetzwerk }
            $pfadAnz = [string]$pfad; if ($unsichtbar.Count -gt 0 -and $pfad) { $pfadAnz = ConvertTo-WaechterAnzeigeText $pfad }
            $gruende = [System.Collections.Generic.List[object]]::new()
            $extraInd = [System.Collections.Generic.List[string]]::new()
            $sig = $null
            $istBenutzer = ($pfad -and -not $netzPfad -and (Test-WaechterBenutzerPfad $pfad))
            $imProfil = ($pfad -and $profil -and $pfad.StartsWith($profil + '\', [System.StringComparison]::OrdinalIgnoreCase))
            $b = $null; $punkte = 0; $tarnStart = $false
            $merkmale = [System.Collections.Generic.List[string]]::new()
            if ($cmd) {
                $b = Test-WaechterBefehl -Text $cmd
                $punkte = $b.Punkte
                if (-not [string]::IsNullOrEmpty([string]$b.Beschreibung)) { $merkmale.Add([string]$b.Beschreibung) }
                if ($k.SkriptHosts.Contains($basisSauber)) {
                    $eltern = $index[[int]$p.ParentProcessId]
                    if ($null -ne $eltern -and $k.ElternVerdacht.Contains([string]$eltern.Name)) {
                        $elternText = 'Office, einem PDF-Leser oder Browser'
                        foreach ($elternEintrag in $k.ElternVerdacht) { if ([string]::Equals($elternEintrag, [string]$eltern.Name, [System.StringComparison]::OrdinalIgnoreCase)) { $elternText = $elternEintrag; break } }
                        $punkte += 20; $extraInd.Add('eltern-office-browser'); $merkmale.Add('gestartet von ' + $elternText)
                    }
                    foreach ($x in (Get-SystemBefehlPfade -Befehl $cmd -Programm $pfad)) {
                        if ($pfad -and (Get-SystemGleich $x $pfad)) { continue }
                        $ext = ''; $pp = $x.LastIndexOf([char]'.'); if ($pp -ge 0 -and $pp -gt $x.LastIndexOf([char]'\')) { $ext = $x.Substring($pp) }
                        if ($k.TarnBild.Contains($ext) -or $k.TarnDaten.Contains($ext)) {
                            if (-not $tarnStart) { $punkte += 30; $extraInd.Add('getarnte-endung'); $merkmale.Add('startet eine Datei mit getarnter Endung'); $tarnStart = $true }
                        } elseif (Test-WaechterBenutzerPfad $x) {
                            if ($k.DllEndungen.Contains($ext) -and $k.DllLader.Contains($basisSauber)) {
                                if (-not $extraInd.Contains('dll-im-benutzerpfad')) { $punkte += 25; $extraInd.Add('dll-im-benutzerpfad'); $merkmale.Add('laedt eine DLL aus einem Benutzerordner') }
                            } elseif ($k.Skript.Contains($ext) -and -not $extraInd.Contains('skript-im-benutzerpfad')) { $punkte += 10; $extraInd.Add('skript-im-benutzerpfad'); $merkmale.Add('startet ein Skript aus einem Benutzerordner') }
                        }
                    }
                }
                if ($punkte -ge 25) {
                    $s = Get-WaechterSchwereAusPunkten $punkte
                    if ($s -eq 'Kritisch' -and $punkte -lt 80 -and -not $tarnStart) { $s = 'Hoch' }
                    if ($tarnStart) { $s = 'Kritisch' }
                    $txt = 'Die Befehlszeile hat verdaechtige Merkmale: ' + ($merkmale -join ', ')
                    $titel = 'Verdaechtige Befehlszeile laeuft: ' + $nameAnz
                    if ($tarnStart) { $titel = 'Prozess startet eine getarnte Datei: ' + $nameAnz }
                    $gruende.Add(@{ Schwere = $s; Titel = $titel; Text = ($txt + '.'); Tarnung = $tarnStart; Befehl = $true })
                }
            }
            if ($pfad -and $k.TarnNamen.Contains($basisSauber)) {
                $erlaubt = $k.OrtSystem.IsMatch($pfad)
                if ([string]::Equals($basisSauber, 'explorer', [System.StringComparison]::Ordinal)) { $erlaubt = $k.OrtExplorer.IsMatch($pfad) }
                if (-not $erlaubt) {
                    $gruende.Add(@{ Schwere = 'Kritisch'; Titel = ('Prozess tarnt sich als Windows-Systemprozess: ' + $nameAnz); Tarnung = $true
                            Text = ('Der Name gehoert zu einem Windows-Systemprozess, das Programm laeuft aber aus ' + $pfadAnz + '. Echte Systemprozesse liegen nur in C:\Windows\System32 bzw. SysWOW64 (explorer.exe in C:\Windows).') })
                    $extraInd.Add('namensimitation')
                }
            }
            if ($basisSauber -and -not $tippCache.ContainsKey($basisSauber)) { $tippCache[$basisSauber] = (Get-SystemTippfehler -BasisName $basisSauber) }
            if ($basisSauber -and $tippCache[$basisSauber]) {
                $ausnahme = $false
                if ($pfad -and (Test-WaechterSystemPfad $pfad)) { $sig = Get-SystemProzessSignatur -Kontext $Kontext -Pfad $pfad; $ausnahme = ($sig.IstGueltig -and $sig.IstMicrosoft) }
                if (-not $ausnahme) {
                    $gruende.Add(@{ Schwere = 'Hoch'; Titel = ('Prozessname aehnelt einem Windows-Prozess: ' + $nameAnz); Tarnung = $true
                            Text = ('Der Name "' + $nameAnz + '" ist einem Windows-Systemprozess zum Verwechseln aehnlich (Tippfehler-Tarnung).') })
                    $extraInd.Add('tippfehler-name')
                }
            }
            if ($unsichtbar.Count -gt 0) {
                $s = 'Hoch'; $imitiert = ($k.TarnNamen.Contains($basisSauber) -or $k.TippfehlerNamen.Contains($basisSauber))
                if ($imitiert -or ($basisSauber -and $tippCache.ContainsKey($basisSauber) -and $tippCache[$basisSauber])) { $s = 'Kritisch' }
                $gruende.Add(@{ Schwere = $s; Titel = ('Programmname mit unsichtbaren Zeichen laeuft: ' + $nameAnz); Tarnung = $true
                        Text = ('Name oder Pfad des Programms enthalten unsichtbare Steuerzeichen (' + ($unsichtbar -join ', ') + '). So sieht der Name aus wie ein harmloser oder bekannter Name (bereinigt: "' + $basisSauber + '"). Normale Programme tun das nicht.') })
                $extraInd.Add('unsichtbare-zeichen-pfad')
                if ($imitiert -and -not $extraInd.Contains('tippfehler-name')) { $extraInd.Add('tippfehler-name') }
            }
            if ($netzPfad) {
                $gruende.Add(@{ Schwere = 'Mittel'; Titel = ('Programm laeuft von einem Netzwerkpfad: ' + $nameAnz); Tarnung = $false; Eigen = $true
                        Text = ('Das Programm laeuft von ' + $pfadAnz + ' (' + [string]$zugriff.Grund + '). Auf einem Heim-PC ist das ungewoehnlich. Die Datei wurde nicht geoeffnet, damit keine Verbindung zu einem fremden Rechner entsteht.') })
                $extraInd.Add('netzwerkpfad')
            }
            $minerHinweis = ($null -ne $b -and (Get-SystemEnthalten @($b.Indikatoren) 'miner'))
            if ($basisSauber -and $k.MinerName.IsMatch($basisSauber)) {
                $minerHinweis = $true
                $gruende.Add(@{ Schwere = 'Kritisch'; Titel = ('Krypto-Miner laeuft: ' + $nameAnz); Tarnung = $true; Text = 'Der Programmname gehoert zu einem bekannten Krypto-Miner. Miner verbrauchen Strom und Rechenleistung fuer fremde Gewinne.' })
                $extraInd.Add('miner-name')
            }
            $minerPort = [System.Collections.Generic.List[string]]::new(); $torPort = [System.Collections.Generic.List[string]]::new()
            $oeffentlich = [System.Collections.Generic.List[string]]::new(); $lauscht = [System.Collections.Generic.List[string]]::new()
            if ($null -ne $conns) {
                foreach ($c in $conns) {
                    if ($c.Zustand -eq 'Listen') {
                        if ((Get-SystemEnthalten @('0.0.0.0', '::') ([string]$c.LokalAdresse)) -and -not $lauscht.Contains([string]$c.LokalPort)) { $lauscht.Add([string]$c.LokalPort) }
                        continue
                    }
                    if ($c.Zustand -ne 'Established' -or -not (Get-SystemIstOeffentlicheIp $c.ZielAdresse)) { continue }
                    $ziel = $c.ZielAdresse + ':' + $c.ZielPort
                    if ($k.MinerPorts.Contains([int]$c.ZielPort)) { if (-not $minerPort.Contains($ziel)) { $minerPort.Add($ziel) } }
                    elseif ($k.TorPorts.Contains([int]$c.ZielPort)) { if (-not $torPort.Contains($ziel)) { $torPort.Add($ziel) } }
                    elseif ($oeffentlich.Count -lt 5 -and -not $oeffentlich.Contains($ziel)) { $oeffentlich.Add($ziel) }
                }
            }
            $existiert = $true
            if ($pfad) { $existiert = ((-not $gesperrt) -and (Get-SystemDateiDa $pfad)) }
            if ($pfad -and -not $gesperrt -and -not $existiert -and ($istBenutzer -or $imProfil)) {
                $gruende.Add(@{ Schwere = 'Hoch'; Titel = ('Laufendes Programm wurde von der Festplatte geloescht: ' + $nameAnz); Tarnung = $false
                        Text = ('Das Programm laeuft noch, seine Datei (' + $pfadAnz + ') existiert aber nicht mehr. Schadsoftware loescht sich so nach dem Start, um Spuren zu verwischen.') })
                $extraInd.Add('datei-fehlt')
            }
            $pruefeSig = ($pfad -and $existiert -and ($istBenutzer -or $minerPort.Count -gt 0 -or $torPort.Count -gt 0 -or ($lauscht.Count -gt 0 -and -not (Test-WaechterSystemPfad $pfad))))
            if ($pruefeSig -and $null -eq $sig) { $sig = Get-SystemProzessSignatur -Kontext $Kontext -Pfad $pfad }
            $unsigniert = ($null -ne $sig -and -not $sig.IstGueltig -and -not (Get-SystemNichtGeprueft $sig))
            if ($istBenutzer -and $existiert -and $unsigniert) {
                $s = 'Mittel'; if ([string]::Equals([string]$sig.Status, 'Manipuliert', [System.StringComparison]::Ordinal)) { $s = 'Hoch' }
                $t = 'Das Programm laeuft aus einem Benutzerordner (' + $pfadAnz + ') und ist nicht gueltig signiert (' + $sig.Status + '). Dort legt Schadsoftware ihre Dateien bevorzugt ab.'
                if ($oeffentlich.Count -gt 0) { $t += ' Es hat Internetverbindungen zu ' + ($oeffentlich -join ', ') + '.' }
                $gruende.Add(@{ Schwere = $s; Titel = ('Unsigniertes Programm aus dem Benutzerordner laeuft: ' + $nameAnz); Tarnung = $false; Text = $t })
                $extraInd.Add('unsigniert-benutzerpfad')
            }
            if ($lauscht.Count -gt 0 -and $unsigniert) {
                $gruende.Add(@{ Schwere = 'Mittel'; Titel = ('Unsigniertes Programm wartet auf Verbindungen aus dem Netz: ' + $nameAnz); Tarnung = $false; Eigen = $true
                        Text = ('Das Programm oeffnet Port(s) ' + ($lauscht -join ', ') + ' auf allen Netzwerkschnittstellen. So kann ein Angreifer von aussen auf den PC zugreifen (Hintertuer).') })
                $extraInd.Add('lauscht-alle-schnittstellen')
            }
            if ($minerPort.Count -gt 0) {
                $s = 'Hoch'; if ($unsigniert -or $minerHinweis) { $s = 'Kritisch' }
                $gruende.Add(@{ Schwere = $s; Titel = ('Prozess verbindet sich mit einem Mining-Pool: ' + $nameAnz); Tarnung = ($s -eq 'Kritisch'); Eigen = $true
                        Text = ('Verbindungen zu typischen Mining-Pool-Ports: ' + ($minerPort -join ', ') + '.') })
                $extraInd.Add('miner-port')
            }
            if ($torPort.Count -gt 0) {
                $s = 'Mittel'; if ($unsigniert) { $s = 'Hoch' }
                $gruende.Add(@{ Schwere = $s; Titel = ('Prozess nutzt das Tor-Netzwerk: ' + $nameAnz); Tarnung = $false; Eigen = $true
                        Text = ('Verbindungen zu Tor-Ports: ' + ($torPort -join ', ') + '. Schadsoftware versteckt ihre Steuerserver gern im Tor-Netz.') })
                $extraInd.Add('tor-port')
            }
            if ($minerHinweis -and $istBenutzer -and $unsigniert) {
                foreach ($g in $gruende) { if ($g.Schwere -ne 'Kritisch') { $g.Schwere = 'Kritisch'; $g.Tarnung = $true } }
            }
            if ($gruende.Count -eq 0) { continue }
            $schwere = 'Info'; $haupt = $gruende[0]
            foreach ($g in $gruende) { if ((Get-WaechterSchwereRang $g.Schwere) -gt (Get-WaechterSchwereRang $schwere)) { $schwere = $g.Schwere; $haupt = $g } }
            if ($pfad -and $existiert -and $null -eq $sig) { $sig = Get-SystemProzessSignatur -Kontext $Kontext -Pfad $pfad }
            $korrelation = ($pfad -and $defNamen.Contains($pfad.Substring($pfad.LastIndexOf([char]'\') + 1)))
            if ($korrelation) { $schwere = Step-WaechterSchwere -Schwere $schwere -Stufen 1 -Maximum 'Kritisch'; $extraInd.Add('defender-name') }
            $vorfahren = Get-SystemVorfahren -Index $index -ProzessId $prozId
            $texte = [System.Collections.Generic.List[string]]::new()
            foreach ($g in $gruende) { $texte.Add($g.Text) }
            if ($korrelation) { $texte.Add('Microsoft Defender hat bereits eine Datei mit demselben Namen als Schadsoftware erkannt.') }
            if ($vorfahren) { $texte.Add(('Gestartet von: ' + $vorfahren + '.')) }
            $empfClaude = $null
            $warn = [bool]$korrelation
            foreach ($i in $extraInd) { if ($k.ClaudeWarnsignale.Contains($i)) { $warn = $true } }
            if (-not $warn -and -not $gesperrt -and $schwere -ne 'Info') {
                $herkunft = Get-SystemClaudeHerkunft -Index $index -ProzessId $prozId
                if ($herkunft -eq 'Direkt' -and (Get-SystemIstClaudeHilfsskript -Pfad $pfad -Befehl $cmd)) {
                    $schwere = 'Info'
                    $texte.Add('Erkannt als Hilfsskript der Claude-App (Anthropic): Es prueft PowerShell-Befehle vor dem Ausfuehren nur auf ihre Schreibweise und beendet sich sofort wieder. Die verschluesselte Befehlszeile ist dabei normal.')
                    $empfClaude = 'Kein Handlungsbedarf.'
                    $extraInd.Add('claude-hilfsskript')
                } elseif ($herkunft -and $punkte -lt 50 -and (Get-WaechterSchwereRang $schwere) -gt (Get-WaechterSchwereRang 'Niedrig') -and
                    $null -eq (Test-WaechterWhitelist -Modul System -Kategorie 'Prozess' -Ort ([string]$pfad) -Name $name -Wert $cmd -Daten @{ Pid = $prozId } -Indikatoren $extraInd.ToArray())) {
                    $schwere = 'Niedrig'
                    $texte.Add('Der Prozess wurde aus einer Sitzung der Claude-App (KI-Assistent von Anthropic) gestartet. Wenn Sie Claude gerade Aufgaben am PC erledigen lassen, ist das erwartbar.')
                    $empfClaude = 'Nur zur Kenntnis nehmen. Wenn Sie gerade nicht mit Claude arbeiten oder den Befehl nicht kennen: genauer ansehen.'
                    $extraInd.Add('claude-sitzung')
                }
            }
            $eigene = $false
            foreach ($g in $gruende) { if ($g.Tarnung -or $g.Befehl -or $g.Eigen) { $eigene = $true } }
            if ($pfad -and -not $eigene -and ((Test-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $pfad -Schwere $schwere) -or (Test-WaechterGemeldet -Kontext $Kontext -Art Prozess -Schluessel $pfad -Schwere $schwere))) { continue }
            $aktion = New-WaechterAktion -Typ Keine
            $daten = @{ Pid = $prozId; ElternPid = [int]$p.ParentProcessId; Vorfahren = $vorfahren; Startzeit = (Get-SystemZeitText $p.CreationDate)
                Signierer = ''; SignaturStatus = ''; Ziel = [string]$pfad; ZielExistiert = [bool]$existiert }
            if ($null -ne $sig) { $daten.Signierer = $sig.Signierer; $daten.SignaturStatus = $sig.Status }
            $hinweise = [System.Collections.Generic.List[string]]::new()
            if ($minerPort.Count + $torPort.Count + $oeffentlich.Count -gt 0) { $hinweise.Add(('Verbindungen: ' + ((@($minerPort) + @($torPort) + @($oeffentlich)) -join ', '))) }
            if ($gesperrt) {
                $hinweise.Add([string]$zugriff.Grund)
                $daten.SignaturStatus = 'Netzwerkpfad'; if (-not $netzPfad) { $daten.SignaturStatus = 'NichtPruefbar' }
            }
            if ($hinweise.Count -gt 0) { $daten.Hinweis = ($hinweise -join '; ') }
            $empf = 'Pruefen, ob Sie das Programm kennen. Den Ausloeser zeigen die Autostart-Funde (Persistenz); nach dem Entfernen den PC neu starten.'
            $dateiGrund = $unsigniert
            foreach ($g in $gruende) { if (-not $g.Befehl) { $dateiGrund = $true } }
            if ($istBenutzer -and $existiert -and $dateiGrund -and -not $empfClaude) {
                $da = Get-SystemDateiAktion -Pfad $pfad -Signatur $sig
                $aktion = $da.Aktion
                if ($da.DateiHash) { $daten.DateiHash = $da.DateiHash; [void](Register-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $pfad -Schwere $schwere) }
                if ($aktion.Typ -eq 'Datei') { $empf = 'Programmdatei in Quarantaene verschieben und den PC danach neu starten (der laufende Prozess endet dann). Danach erneut scannen.' }
            }
            $titel = $haupt.Titel
            if ($empfClaude) {
                $empf = $empfClaude
                if ($extraInd.Contains('claude-hilfsskript')) { $titel = 'Hilfsskript der Claude-App (Syntaxpruefung) laeuft: ' + $nameAnz }
            }
            $ort = $pfad; if (-not $ort) { $ort = 'Prozess:' + $name }
            [void](Register-WaechterGemeldet -Kontext $Kontext -Art Prozess -Schluessel $ort -Schwere $schwere)
            $ind = [System.Collections.Generic.List[string]]::new()
            if ($null -ne $b) { foreach ($i in $b.Indikatoren) { $ind.Add($i) } }
            foreach ($i in $extraInd) { if (-not $ind.Contains($i)) { $ind.Add($i) } }
            New-WaechterFund -Modul System -Kategorie 'Prozess' -Schwere $schwere -Titel $titel -Beschreibung ($texte -join ' ') -Ort $ort -Name $name `
                -Wert $cmd -Aktion $aktion -Empfehlung $empf -Indikatoren $ind.ToArray() -Punkte $punkte -Daten $daten
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B3 Prozesse' -Fehler $_ }
    }
}

function Find-SystemProzesse {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [AllowEmptyCollection()][string[]]$DefenderNamen = @())
    $prozesse = Get-WaechterProzessListe -Kontext $Kontext
    if ($null -eq $prozesse) { $prozesse = @() }
    $verb = @()
    try { $verb = Get-SystemNetzVerbindungen -Kontext $Kontext; if ($null -eq $verb) { $verb = @() } } catch { Write-WaechterStatus -Typ Warnung ('B3 Prozesse: Netzwerkverbindungen nicht lesbar, Verbindungen zu Mining-Pools, Tor und offene Ports wurden nicht geprueft: ' + $_.Exception.Message) }
    if (-not $Kontext.IstAdmin) {
        $ohne = 0; foreach ($p in $prozesse) { if (-not $p.ExecutablePath) { $ohne++ } }
        if ($ohne -gt 0) { Write-WaechterStatus -Typ Detail ('Prozesse: ' + $ohne + ' Prozesse ohne Adminrechte nicht vollstaendig lesbar (uebersprungen).') }
    }
    Find-SystemProzessBewertung -Kontext $Kontext -Prozesse $prozesse -Verbindungen $verb -DefenderNamen $DefenderNamen
}

function Get-SystemAuslassOrdner {
    return [string[]]@('node_modules', 'site-packages', '.git', '__pycache__', 'Code Cache', 'GPUCache', 'Service Worker', 'IndexedDB',
        'CacheStorage', 'ShaderCache', 'DawnCache', 'GrShaderCache', '.venv', 'Cache_Data')
}

function Get-SystemBekannterOrdner {
    param([Parameter(Mandatory = $true)][string]$Art)
    $o = [System.StringComparison]::OrdinalIgnoreCase
    $sf = $null; $hoch = $false; $anhang = ''; $benutzer = $null; $standard = $null; $gemeinsam = $null
    if ([string]::Equals($Art, 'System32', $o)) {
        $s = ''; try { $s = [string][Environment]::SystemDirectory } catch { $s = '' }
        return $s.TrimEnd([char]'\')
    }
    elseif ([string]::Equals($Art, 'Windows', $o)) { $sf = [Environment+SpecialFolder]::Windows }
    elseif ([string]::Equals($Art, 'AppData', $o)) { $benutzer = 'ApplicationData'; $standard = 'AppData\Roaming' }
    elseif ([string]::Equals($Art, 'LocalAppData', $o)) { $benutzer = 'LocalApplicationData'; $standard = 'AppData\Local' }
    elseif ([string]::Equals($Art, 'Temp', $o)) { $benutzer = 'LocalApplicationData'; $standard = 'AppData\Local'; $anhang = '\Temp' }
    elseif ([string]::Equals($Art, 'Profil', $o)) { $sf = [Environment+SpecialFolder]::UserProfile }
    elseif ([string]::Equals($Art, 'Benutzer', $o)) { $sf = [Environment+SpecialFolder]::UserProfile; $hoch = $true }
    elseif ([string]::Equals($Art, 'Oeffentlich', $o)) { $gemeinsam = 'Public' }
    elseif ([string]::Equals($Art, 'ProgramData', $o)) { $gemeinsam = 'ProgramData' }
    elseif ([string]::Equals($Art, 'Programme', $o)) { $sf = [Environment+SpecialFolder]::ProgramFiles }
    elseif ([string]::Equals($Art, 'Programme86', $o)) { $sf = [Environment+SpecialFolder]::ProgramFilesX86 }
    elseif ([string]::Equals($Art, 'Desktop', $o)) { $benutzer = 'Desktop'; $standard = 'Desktop' }
    elseif ([string]::Equals($Art, 'Dokumente', $o)) { $benutzer = 'MyDocuments'; $standard = 'Documents' }
    else { return '' }
    $p = ''
    if ($null -ne $gemeinsam) { $p = [string](Get-WaechterGemeinsamerOrdner -Art $gemeinsam) }
    elseif ($null -ne $benutzer) {
        $p = [string](Get-WaechterBenutzerOrdner -Art $benutzer)
        if ($p.Length -eq 0) { $pr = Get-SystemBekannterOrdner -Art Profil; if ($pr) { $p = $pr + '\' + $standard } }
    } else {
        try { $p = [string][Environment]::GetFolderPath($sf) } catch { $p = '' }
    }
    $p = $p.TrimEnd([char]'\')
    if ($p.Length -eq 0) { return '' }
    if ($hoch) {
        try { $p = [string][System.IO.Path]::GetDirectoryName($p) } catch { $p = '' }
        if ([string]::IsNullOrEmpty($p)) { return '' }
        $p = $p.TrimEnd([char]'\')
    }
    return ($p + $anhang)
}

function Get-SystemDownloadsOrdner {
    param([AllowNull()][string]$Profil)
    $d = [string](Get-WaechterBenutzerOrdner -Art Downloads)
    if ([string]::IsNullOrWhiteSpace($d)) {
        if ([string]::IsNullOrWhiteSpace($Profil)) { return $null }
        $d = $Profil.TrimEnd([char]'\') + '\Downloads'
    }
    return (ConvertTo-WaechterNormPfad $d -OhneUmgebung)
}

function Get-SystemDesktopOrdner {
    $d = Get-SystemBekannterOrdner -Art Desktop
    if (-not $d) { return $null }
    try { return (ConvertTo-WaechterNormPfad $d -OhneUmgebung) } catch { return $null }
}

function Get-SystemOrdnerBeide {
    param([Parameter(Mandatory = $true)][string]$Art)
    $o = [System.StringComparison]::OrdinalIgnoreCase
    $liste = [System.Collections.Generic.List[string]]::new()
    $h = $null
    if ($Art.StartsWith('Common', $o)) { $h = Get-WaechterGemeinsamerOrdner -Art $Art } else { $h = Get-WaechterBenutzerOrdner -Art $Art }
    $g = $null
    try { $g = [string][Environment]::GetFolderPath([Environment+SpecialFolder]$Art) } catch { $g = $null }
    foreach ($p in @($h, $g)) {
        if ([string]::IsNullOrEmpty([string]$p)) { continue }
        $t = ([string]$p).TrimEnd([char]'\')
        if ($t.Length -eq 0) { continue }
        $da = $false
        foreach ($x in $liste) { if ([string]::Equals($x, $t, $o)) { $da = $true } }
        if (-not $da) { $liste.Add($t) }
    }
    return , $liste.ToArray()
}

function Get-SystemTempOrdner {
    param([AllowNull()][string]$Temp, [AllowNull()][string]$Tmp, [switch]$MitWindows)
    $o = [System.StringComparison]::OrdinalIgnoreCase
    $vorgabe = ($PSBoundParameters.ContainsKey('Temp') -or $PSBoundParameters.ContainsKey('Tmp'))
    $werte = [System.Collections.Generic.List[object]]::new()
    if ($vorgabe) { $werte.Add(@('TEMP', $Temp)); $werte.Add(@('TMP', $Tmp)) }
    else { $werte.Add(@('TEMP', [string]$env:TEMP)); $werte.Add(@('TMP', [string]$env:TMP)) }
    $liste = [System.Collections.Generic.List[string]]::new()
    $ausgelassen = [System.Collections.Generic.List[object]]::new()
    $kand = [System.Collections.Generic.List[string]]::new()
    $kand.Add((Get-SystemBekannterOrdner -Art Temp))
    if ($MitWindows) { $win = Get-SystemBekannterOrdner -Art Windows; if ($win) { $kand.Add($win + '\Temp') } }
    $bekannt = $null
    foreach ($w in $werte) {
        $roh = [string]$w[1]
        if ([string]::IsNullOrWhiteSpace($roh)) { continue }
        $art = $null
        if (Test-WaechterNetzwerkPfad $roh) { $art = 'Netz' }
        else {
            $n = ConvertTo-WaechterNormPfad $roh -OhneUmgebung
            $eigen = ($n -and $n.Length -gt 3 -and $n -cmatch '^[A-Za-z]:\\')
            if ($eigen) {
                if ($null -eq $bekannt) {
                    $bekannt = [System.Collections.Generic.List[string]]::new()
                    $roheOrdner = [System.Collections.Generic.List[string]]::new()
                    foreach ($a in @('Windows', 'System32', 'Programme', 'Programme86', 'ProgramData', 'Benutzer', 'Profil', 'AppData', 'LocalAppData', 'Oeffentlich', 'Desktop', 'Dokumente')) {
                        $roheOrdner.Add((Get-SystemBekannterOrdner -Art $a))
                    }
                    $roheOrdner.Add([string](Get-SystemDownloadsOrdner -Profil (Get-SystemBekannterOrdner -Art Profil)))
                    foreach ($b in $roheOrdner) {
                        if ([string]::IsNullOrEmpty($b)) { continue }
                        $bn = ConvertTo-WaechterNormPfad $b -OhneUmgebung
                        if ($bn) { $bekannt.Add($bn) }
                    }
                }
                $darunter = $n.TrimEnd([char]'\') + '\'
                foreach ($bn in $bekannt) { if ([string]::Equals($bn, $n, $o) -or $bn.StartsWith($darunter, $o)) { $eigen = $false; break } }
            }
            if ($eigen) { $kand.Add($n) } else { $art = 'Allgemein' }
        }
        if ($null -eq $art) { continue }
        $schon = $null
        foreach ($x in $ausgelassen) { if ([string]::Equals([string]$x.Wert, $roh.Trim($script:WaechterAsciiLeerraum), $o)) { $schon = $x } }
        if ($null -ne $schon) { $schon.Variable = 'TEMP und TMP' }
        else { $ausgelassen.Add([pscustomobject]@{ Variable = [string]$w[0]; Wert = $roh.Trim($script:WaechterAsciiLeerraum); Art = $art }) }
    }
    foreach ($x in $kand) {
        if ([string]::IsNullOrEmpty($x)) { continue }
        $n = ConvertTo-WaechterNormPfad $x -OhneUmgebung
        if (-not $n) { continue }
        $doppelt = $false
        foreach ($y in $liste) { if ([string]::Equals($y, $n, $o)) { $doppelt = $true; break } }
        if ($doppelt) { continue }
        $pos = $liste.Count
        for ($i = 0; $i -lt $liste.Count; $i++) { if ($n.Length -gt $liste[$i].Length) { $pos = $i; break } }
        $liste.Insert($pos, $n)
    }
    return [pscustomobject]@{ Ordner = [string[]]$liste.ToArray(); Ausgelassen = [object[]]$ausgelassen.ToArray() }
}

function Write-SystemTempHinweis {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][psobject]$Temp, [switch]$OhneWindows)
    if ($null -ne $Kontext.Cache) {
        if ($Kontext.Cache.ContainsKey('System.TempHinweis')) { return }
        $Kontext.Cache['System.TempHinweis'] = $true
    }
    foreach ($a in @($Temp.Ausgelassen)) {
        if ($null -eq $a) { continue }
        $wer = 'Die Variable ' + [string]$a.Variable + ' zeigt'
        if ([string]::Equals([string]$a.Variable, 'TEMP und TMP', [System.StringComparison]::Ordinal)) { $wer = 'Die Variablen TEMP und TMP zeigen' }
        $anz = ConvertTo-WaechterAnzeigeText ([string]$a.Wert)
        if ([string]::Equals([string]$a.Art, 'Netz', [System.StringComparison]::Ordinal)) {
            Write-WaechterStatus -Typ Warnung ('Temp-Ordner ausgelassen: ' + $wer + ' ins Netz (' + $anz + '). ' + $script:WaechterNetzwerkPfadGrund + ', der Ordner wird nicht durchsucht. Deinen Standard-Temp-Ordner prueft der Scan trotzdem.')
        } else {
            Write-WaechterStatus -Typ Warnung ('Temp-Ordner ausgelassen: ' + $wer + ' auf ' + $anz + '. Das ist kein eigener Temp-Ordner, deshalb wird er nicht als Temp-Ordner durchsucht. Deinen Standard-Temp-Ordner prueft der Scan trotzdem.')
        }
    }
    if ($OhneWindows) {
        $win = Get-SystemBekannterOrdner -Art Windows
        if ($win) {
            Write-WaechterStatus -Typ Info ('Den Temp-Ordner von Windows (' + $win + '\Temp) prueft der Scan nur mit Administratorrechten. Dort legen Dienste und Systemprogramme Dateien ab; starte den Scan als Administrator, wenn er mitgeprueft werden soll.')
        }
    }
}

function Get-SystemWurzelordner {
    param([AllowNull()][psobject]$Kontext)
    $mitWindows = ($null -ne $Kontext -and [bool]$Kontext.IstAdmin)
    $liste = [System.Collections.Generic.List[string]]::new()
    $kand = [System.Collections.Generic.List[string]]::new()
    foreach ($t in (Get-SystemTempOrdner -MitWindows:$mitWindows).Ordner) { $kand.Add($t) }
    foreach ($art in @('AppData', 'LocalAppData', 'Oeffentlich', 'ProgramData', 'Windows')) { $x = Get-SystemBekannterOrdner -Art $art; if ($x) { $kand.Add($x) } }
    $ad = Get-SystemBekannterOrdner -Art AppData
    if ($ad) { $kand.Add([System.IO.Path]::Combine($ad, 'Microsoft')) }
    foreach ($x in $kand) { $n = ConvertTo-WaechterNormPfad $x -OhneUmgebung; if ($n -and -not $liste.Contains($n)) { $liste.Add($n) } }
    return [string[]]$liste.ToArray()
}

function Get-SystemDateiOrte {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    $minus = 0; if ($Kontext.Schnell) { $minus = 1 }
    $allg = Get-SystemAuslassOrdner
    $admin = [bool]$Kontext.IstAdmin
    $temp = Get-SystemTempOrdner -MitWindows:$admin
    Write-SystemTempHinweis -Kontext $Kontext -Temp $temp -OhneWindows:(-not $admin)
    $roh = [System.Collections.Generic.List[object]]::new()
    foreach ($t in $temp.Ordner) { $roh.Add(@{ Wurzel = $t; Tiefe = 2; Auslassen = @(); Paare = @(); NurNeu = $false; Art = 'Temp' }) }
    $roh.Add(@{ Wurzel = (Get-SystemBekannterOrdner -Art AppData); Tiefe = 3; Auslassen = @(); Paare = @(); NurNeu = $false; Art = 'AppData' })
    $roh.Add(@{ Wurzel = (Get-SystemBekannterOrdner -Art LocalAppData); Tiefe = 3; Auslassen = @('Packages', 'BraveSoftware', 'Mozilla', 'Temp')
            Paare = @('Chrome\User Data', 'Edge\User Data', 'Windows\INetCache', 'Windows\Explorer'); NurNeu = $false; Art = 'AppData' })
    $roh.Add(@{ Wurzel = (Get-SystemBekannterOrdner -Art Oeffentlich); Tiefe = 3; Auslassen = @(); Paare = @(); NurNeu = $false; Art = 'Allgemein' })
    $roh.Add(@{ Wurzel = (Get-SystemBekannterOrdner -Art ProgramData); Tiefe = 2; Auslassen = @('Package Cache'); Paare = @('Microsoft\Windows Defender'); NurNeu = $false; Art = 'Allgemein' })
    $roh.Add(@{ Wurzel = (Get-SystemBekannterOrdner -Art Windows); Tiefe = 0; Auslassen = @(); Paare = @(); NurNeu = $false; Art = 'Windows' })
    $roh.Add(@{ Wurzel = (Get-SystemDownloadsOrdner -Profil (Get-SystemBekannterOrdner -Art Profil)); Tiefe = 2; Auslassen = @(); Paare = @(); NurNeu = $true; Art = 'Benutzer' })
    $roh.Add(@{ Wurzel = (Get-SystemDesktopOrdner); Tiefe = 2; Auslassen = @(); Paare = @(); NurNeu = $true; Art = 'Benutzer' })
    $liste = [System.Collections.Generic.List[object]]::new()
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($e in $roh) {
        $w = ConvertTo-WaechterNormPfad ([string]$e.Wurzel) -OhneUmgebung
        if (-not $w -or -not $gesehen.Add($w)) { continue }
        $t = [int]$e.Tiefe - $minus; if ($t -lt 0) { $t = 0 }
        $ausl = [System.Collections.Generic.List[string]]::new()
        foreach ($x in $allg) { $ausl.Add($x) }
        foreach ($x in $e.Auslassen) { $ausl.Add([string]$x) }
        $liste.Add([pscustomobject]@{ Wurzel = $w; Tiefe = $t; Auslassen = [string[]]$ausl.ToArray(); Paare = [string[]]@($e.Paare); NurNeu = [bool]$e.NurNeu; Art = [string]$e.Art })
    }
    return , $liste.ToArray()
}

function Find-SystemMehrdeutigeEintraege {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [AllowNull()][object]$Ergebnis, [Parameter(Mandatory = $true)][string]$Pruefung)
    if ($null -eq $Ergebnis -or $null -eq $Ergebnis.Mehrdeutig) { return }
    foreach ($m in $Ergebnis.Mehrdeutig) {
        if ($null -eq $m) { continue }
        try {
            $pfad = [string]$m.Pfad
            if (-not $pfad -or (Test-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $pfad -Schwere 'Hoch')) { continue }
            $pos = $pfad.LastIndexOf([char]'\')
            $name = [string]$m.Name; if (-not $name) { $name = $pfad.Substring($pos + 1) }
            $ordner = ''; if ($pos -gt 0) { $ordner = $pfad.Substring(0, $pos) }
            $istOrdner = [bool]$m.IstOrdner
            $anzeige = ConvertTo-WaechterAnzeigeText $name
            $grund = [string]$m.Grund
            if (-not $grund) { $grund = Get-WaechterMehrdeutigText 'Windows wuerde den Pfad anders aufloesen' }
            $wo = 'Datei'; if ($istOrdner) { $wo = 'Ordner' }
            $text = 'Der Name "' + $anzeige + '" im Ordner ' + (ConvertTo-WaechterAnzeigeText $ordner) + ' ist nicht eindeutig (' + $grund + '). Windows und viele Programme lassen solche Zeichen am Ende beim Oeffnen weg und treffen dann ein anderes Objekt.'
            if ($istOrdner) { $text += ' Der Scan hat den Ordner deshalb weder geoeffnet noch durchsucht.' } else { $text += ' Der Scan hat die Datei deshalb nicht geoeffnet.' }
            $text += ' Normale Programme legen solche Namen nicht an. Schadsoftware versteckt sich so vor Virenscannern und laesst sich schwer loeschen.'
            if ($m.IstLink) { $text += ' Hinter dem Namen steckt ausserdem ein Link (Reparse-Punkt).' }
            if ($istOrdner) {
                $empf = 'Kennst du den Ordner nicht: Mach einen vollstaendigen Virenscan mit Microsoft Defender und lass den Ordner von einer fachkundigen Person entfernen. Oeffne oder loesch ihn nicht im Explorer, das kann einen anderen Ordner treffen.'
            } else {
                $empf = 'Kennst du die Datei nicht: Verschieb sie in Quarantaene (Aktion ausfuehren, der Waechter nimmt dafuer den exakten Pfad) und scanne danach erneut. Oeffne oder loesch sie nicht im Explorer, das kann eine andere Datei treffen.'
            }
            $daten = @{ Quelle = $Pruefung; IstOrdner = $istOrdner; Grund = $grund; ExaktPfad = [string]$m.ExaktPfad; NichtGeprueft = $true }
            if ($m.IstLink) { $daten.IstLink = $true }
            [void](Register-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $pfad -Schwere 'Hoch')
            New-WaechterFund -Modul System -Kategorie 'Getarnte Datei' -Schwere 'Hoch' -Titel ($wo + 'name nicht eindeutig (nicht geprueft): ' + $anzeige) `
                -Beschreibung $text -Ort $pfad -Name $name -Wert $anzeige -Aktion (New-WaechterAktion -Typ Keine) -Empfehlung $empf `
                -Indikatoren @('mehrdeutiger-name', 'nicht-geprueft', 'getarnte-datei') -Daten $daten
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung $Pruefung -Fehler $_ }
    }
}

function Find-SystemGetarnteDateien {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [object[]]$Orte, [string[]]$Wurzelordner,
        [AllowEmptyCollection()][string[]]$DefenderNamen = @(), [AllowNull()][hashtable]$Versionen, [Nullable[bool]]$SperrlisteAus = $null,
        [AllowNull()][regex]$BenutzerMuster)
    $k = Get-SystemKonstanten
    $sperreAus = $false
    if ($null -ne $SperrlisteAus) { $sperreAus = [bool]$SperrlisteAus } else { $sperreAus = Get-SystemTreiberSperrlisteAus -Kontext $Kontext }
    if (-not $Kontext.Cache.ContainsKey('System.TreiberListeGemeldet')) { $Kontext.Cache['System.TreiberListeGemeldet'] = Get-SystemMenge @() }
    $listeGemeldet = $Kontext.Cache['System.TreiberListeGemeldet']
    $vgl = [System.StringComparer]::OrdinalIgnoreCase
    if ($null -eq $Orte) { $Orte = Get-SystemDateiOrte -Kontext $Kontext }
    if ($null -eq $Wurzelordner) { $Wurzelordner = Get-SystemWurzelordner -Kontext $Kontext }
    $wurzeln = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($w in $Wurzelordner) { $n = ConvertTo-WaechterNormPfad $w -OhneUmgebung; if ($n) { [void]$wurzeln.Add($n) } }
    $defNamen = [System.Collections.Generic.HashSet[string]]::new($vgl)
    foreach ($n in $DefenderNamen) { if ($n) { [void]$defNamen.Add($n) } }
    $ref = Get-SystemReferenzPfade -Kontext $Kontext
    $endungen = [System.Collections.Generic.List[string]]::new()
    foreach ($menge in @($k.TarnBild, $k.TarnDaten, $k.Programm, $k.Skript)) { foreach ($e in $menge) { $endungen.Add($e) } }
    $stichtag = [datetime]$Kontext.Stichtag
    $gesehen = [System.Collections.Generic.HashSet[string]]::new($vgl)
    $kandidaten = [System.Collections.Generic.List[object]]::new()
    $ohnePe = Get-SystemTabelle
    $tempProg = Get-SystemTabelle
    $nr = 0
    foreach ($o in $Orte) {
        $nr++
        Write-WaechterStatus -Typ Fortschritt ('Dateien pruefen: ' + $o.Wurzel)
        $par = @{ Wurzeln = @([string]$o.Wurzel); Erweiterungen = $endungen.ToArray(); MaxTiefe = [int]$o.Tiefe; MaxGroesse = 200MB }
        if (@($o.Auslassen).Count -gt 0) { $par.OrdnerAuslassen = [string[]]$o.Auslassen }
        if (@($o.Paare).Count -gt 0) { $par.UnterpfadeAuslassen = [string[]]$o.Paare }
        if ($o.NurNeu) { $par.GeaendertSeit = $stichtag }
        if ($Kontext.Schnell) { $par.MaxDateien = 20000 }
        $r = Get-WaechterDateien @par
        if ($r.Abgebrochen) { Write-WaechterStatus -Typ Detail ('Dateisuche in ' + $o.Wurzel + ' begrenzt (' + $r.Grund + ').') }
        $wurzelText = [string]$o.Wurzel
        foreach ($f in $r.Dateien) {
            try {
                $pfad = $f.FullName
                if (-not $gesehen.Add($pfad)) { continue }
                $name = $f.Name; $ext = $f.Extension; $groesse = $f.Length; $ordner = $f.DirectoryName
                $istProg = $k.Programm.Contains($ext); $istSkript = $k.Skript.Contains($ext)
                $istBild = $k.TarnBild.Contains($ext); $istDaten = $k.TarnDaten.Contains($ext)
                $gr = $null; $sig = $null
                $unsichtbar = Get-SystemUnsichtbar $name
                $nameSauber = $name; $nameAnz = $name
                if ($unsichtbar.Count -gt 0) { $nameSauber = Get-SystemOhneUnsichtbar $name; $nameAnz = ConvertTo-WaechterAnzeigeText $name }
                $rlo = ($name.IndexOf([char]0x202E) -ge 0)
                $doppelt = (($istProg -or $istSkript) -and $k.DoppelEndung.IsMatch($nameSauber))
                $tarn = ($rlo -or $doppelt -or (($istProg -or $istSkript) -and $unsichtbar.Count -gt 0))
                $vwListe = $null; $vw = $null
                if ($istProg -and (Get-SystemGleich $ext '.sys') -and $groesse -ge 1024) {
                    $vwListe = Get-SystemTreiberDateiListe -Kontext $Kontext -Pfad $pfad -Name $name -Vorgabe $Versionen -BenutzerMuster $BenutzerMuster -SperrlisteAus:$sperreAus
                    if ($null -ne $vwListe) { $vw = $vwListe.Grund }
                }
                if ($null -ne $vw -and ($vw.Tarnung -or -not $tarn)) {
                    $gr = $vw
                    if ($o.Art -eq 'Temp') {
                        $gr.Temp = $true
                        if (-not $tempProg.ContainsKey($ordner)) { $tempProg[$ordner] = @{ Exe = 0; Sys = 0; Vw = 0 } }
                        $tempProg[$ordner].Vw++
                    }
                } elseif ($tarn) {
                    if ($rlo) {
                        $gr = @{ Schwere = 'Hoch'; Kategorie = 'Getarnte Datei'; Ind = @('rlo-zeichen', 'getarnte-datei'); Tarnung = $true
                            Titel = ('Dateiname mit verstecktem Umkehrzeichen: ' + $nameAnz)
                            Text = ('Der Dateiname enthaelt ein unsichtbares Steuerzeichen (RLO), das die Schreibrichtung umdreht. So sieht z.B. "Rechnung<RLO>fdp.exe" wie "Rechnungexe.pdf" aus - die echte Endung ' + $ext + ' wird versteckt. Das ist ein bekannter Trick, um Programme als Dokumente auszugeben.') }
                    } elseif ($doppelt) {
                        $ind = @('doppelte-endung', 'getarnte-datei'); $zusatz = ''
                        if ($unsichtbar.Count -gt 0) { $ind += 'unsichtbare-zeichen-pfad'; $zusatz = ' Zusaetzlich stecken unsichtbare Zeichen im Namen (' + ($unsichtbar -join ', ') + ').' }
                        $gr = @{ Schwere = 'Hoch'; Kategorie = 'Getarnte Datei'; Ind = $ind; Tarnung = $true
                            Titel = ('Datei mit doppelter Endung: ' + $nameAnz)
                            Text = ('Der Name sieht nach einem Dokument oder Bild aus, die echte Endung ist aber ' + $ext + ' (Programm bzw. Skript). Windows blendet bekannte Endungen oft aus, dann sieht man nur den harmlosen Teil. Ein Doppelklick wuerde das Programm starten.' + $zusatz) }
                    } else {
                        $gr = @{ Schwere = 'Hoch'; Kategorie = 'Getarnte Datei'; Ind = @('unsichtbare-zeichen-pfad', 'getarnte-datei'); Tarnung = $true
                            Titel = ('Programmname mit unsichtbaren Zeichen: ' + $nameAnz)
                            Text = ('Der Name des Programms bzw. Skripts enthaelt unsichtbare Steuerzeichen (' + ($unsichtbar -join ', ') + '). So sieht er aus wie "' + $nameSauber + '". Normale Programme brauchen das nicht; es dient der Tarnung.') }
                    }
                } elseif ($istBild -or $istDaten) {
                    if ($groesse -lt 4096) { continue }
                    $pe = Get-WaechterPEInfo -Pfad $pfad
                    if (-not $pe.IstPE) { continue }
                    $art = 'Programm (EXE)'; if ($pe.IstDll) { $art = 'Programmbibliothek (DLL)' }
                    if ($istBild) {
                        $gr = @{ Schwere = 'Hoch'; Kategorie = 'Getarnte Datei'; Ind = @('pe-getarnt', 'getarnte-endung'); Tarnung = $true
                            Titel = ('Als ' + $ext + '-Datei getarntes Programm: ' + $nameAnz)
                            Text = ('Die Datei hat die Endung ' + $ext + ', ist aber in Wirklichkeit ein Windows-' + $art + ' (Programmkopf MZ/PE). Echte Bilder, Texte oder Einstellungsdateien sind nie Programme. So versteckt sich Schadsoftware oft in Ordnern wie AppData\Roaming\Microsoft.') }
                    } else {
                        $sig = Get-SystemProzessSignatur -Kontext $Kontext -Pfad $pfad
                        if ($sig.IstGueltig) { continue }
                        $gr = @{ Schwere = 'Hoch'; Kategorie = 'Getarnte Datei'; Ind = @('pe-getarnt', 'daten-endung'); Tarnung = $true
                            Titel = ('Unsigniertes Programm mit Daten-Endung: ' + $nameAnz)
                            Text = ('Die Datei hat die Endung ' + $ext + ' (sonst Daten), ist aber ein Windows-' + $art + ' (' + (Get-SystemSignaturText $sig) + '). Installationsprogramme legen solche Dateien manchmal kurz an; bleibt die Datei liegen oder laeuft gerade keine Installation, ist das verdaechtig.') }
                    }
                } elseif ($istProg) {
                    if ($o.Art -eq 'Windows' -and (Get-SystemGleich $ext '.dll')) { continue }
                    $imWurzel = $wurzeln.Contains($ordner)
                    $ohneEndung = $nameSauber; $pp = $nameSauber.LastIndexOf([char]'.'); if ($pp -gt 0) { $ohneEndung = $nameSauber.Substring(0, $pp) }
                    $miner = $k.MinerDatei.IsMatch($ohneEndung)
                    $att = [int]$f.Attributes
                    $versteckt = ((($att -band 0x2) -ne 0) -and (($att -band 0x4) -ne 0))
                    $tempNeu = $false
                    if ($o.Art -eq 'Temp' -and -not $imWurzel -and $ordner.Length -gt $wurzelText.Length) {
                        $rel = $ordner.Substring($wurzelText.Length).Trim('\')
                        if ($rel.IndexOf([char]'\') -lt 0 -and ($f.LastWriteTime -ge $stichtag -or $f.CreationTime -ge $stichtag)) { $tempNeu = $true }
                    }
                    if (-not ($imWurzel -or $tempNeu -or $miner -or $versteckt)) { continue }
                    if ($groesse -lt 4096 -and -not $miner) { continue }
                    $pe = Get-WaechterPEInfo -Pfad $pfad
                    if (-not $pe.IstPE) {
                        if ($tempNeu -and $groesse -ge 4096) { if (-not $ohnePe.ContainsKey($ordner)) { $ohnePe[$ordner] = 0 }; $ohnePe[$ordner]++ }
                        continue
                    }
                    $sig = Get-SystemProzessSignatur -Kontext $Kontext -Pfad $pfad
                    if ($miner) {
                        $gr = @{ Schwere = 'Hoch'; Kategorie = 'Verdaechtige Datei'; Ind = @('miner-name'); Tarnung = $false; Miner = $true
                            Titel = ('Krypto-Miner-Datei gefunden: ' + $nameAnz)
                            Text = ('Der Dateiname gehoert zu einem bekannten Krypto-Miner (' + (Get-SystemSignaturText $sig) + '). Miner verbrauchen heimlich Strom und Rechenleistung fuer fremde Gewinne.') }
                    } elseif ($versteckt -and -not ($sig.IstGueltig -and $sig.IstBekannt)) {
                        $gr = @{ Schwere = 'Hoch'; Kategorie = 'Getarnte Datei'; Ind = @('versteckt-system'); Tarnung = $true
                            Titel = ('Verstecktes Programm mit Systemattribut: ' + $nameAnz)
                            Text = ('Das Programm ist als "versteckt" und "Systemdatei" markiert und deshalb im Explorer unsichtbar (' + (Get-SystemSignaturText $sig) + '). Echte Systemdateien liegen in C:\Windows\System32; an diesem Ort ist das ein Tarnmerkmal.') }
                    } elseif ($imWurzel) {
                        if ($sig.IstGueltig -and ($sig.IstMicrosoft -or $sig.IstBekannt)) { continue }
                        $s = 'Hoch'; $titel = ('Unsigniertes Programm direkt in ' + (Get-SystemKurzOrt $ordner) + ': ' + $nameAnz); $ind = 'unsigniert-benutzerpfad'
                        if ($sig.IstGueltig) { $s = 'Mittel'; $titel = ('Programm eines unbekannten Herstellers direkt in ' + (Get-SystemKurzOrt $ordner) + ': ' + $nameAnz); $ind = 'unbekannter-hersteller' }
                        $gr = @{ Schwere = $s; Kategorie = 'Verdaechtige Datei'; Ind = @('programm-in-wurzelordner', $ind); Tarnung = $false; Titel = $titel
                            Text = ('Normale Programme werden in eigene Unterordner installiert (z.B. "C:\Program Files" oder AppData\Local\<Hersteller>). Direkt im Ordner ' + $ordner + ' legt vor allem Schadsoftware ihre Dateien ab. Die Datei ist ' + (Get-SystemSignaturText $sig) + '.') }
                    } elseif ($tempNeu) {
                        if ($sig.IstGueltig) { continue }
                        $s = 'Mittel'; $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('neues-programm-temp')
                        $ordnerName = $ordner.Substring($ordner.LastIndexOf([char]'\') + 1)
                        $titel = ('Neues unsigniertes Programm im Temp-Ordner: ' + $nameAnz)
                        $txt = ('Die Datei liegt im Temp-Ordner (' + $ordner + '), wurde am ' + (Get-SystemTagText $f.LastWriteTime) + ' geschrieben und ist ' + (Get-SystemSignaturText $sig) + '.')
                        if (Get-SystemGleich $ext '.sys') {
                            $s = 'Hoch'; $ind.Add('treiber-in-temp'); $titel = ('Unsignierter Treiber im Temp-Ordner: ' + $nameAnz)
                            $txt += ' Es ist ein Windows-Treiber (.sys). Treiber laufen mit hoechsten Rechten im Kern von Windows und gehoeren nie in den Temp-Ordner.'
                        }
                        if ($k.TempTarnOrdner.IsMatch($ordnerName)) { $s = 'Hoch'; $ind.Add('tarnordner'); $txt += (' Der Ordnername "' + $ordnerName + '" ahmt einen Windows- bzw. Update-Ordner nach.') }
                        if ($defNamen.Contains($name)) { $s = 'Hoch'; $ind.Add('defender-name'); $txt += ' Microsoft Defender hat bereits eine Datei mit diesem Namen als Schadsoftware erkannt.' }
                        $gr = @{ Schwere = $s; Kategorie = 'Verdaechtige Datei'; Ind = $ind.ToArray(); Tarnung = $false; Titel = $titel; Text = $txt; Temp = $true }
                        if (-not $tempProg.ContainsKey($ordner)) { $tempProg[$ordner] = @{ Exe = 0; Sys = 0; Vw = 0 } }
                        if (Get-SystemGleich $ext '.sys') { $tempProg[$ordner].Sys++ } elseif (Get-SystemGleich $ext '.exe') { $tempProg[$ordner].Exe++ }
                    } else { continue }
                } else { continue }
                if ($null -eq $gr) { continue }
                if ($null -ne $vwListe -and -not $gr.Verwundbar) {
                    $gr.Ind = [string[]](@($gr.Ind) + @('verwundbarer-treiber'))
                    $gr.Text = [string]$gr.Text + ' ' + [string]$vwListe.Satz
                    $gr.Verwundbar = $true; $gr.Treffer = $vwListe.Treffer
                }
                $kandidaten.Add(@{ Datei = $f; Grund = $gr; Sig = $sig })
            } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B4 Getarnte Dateien' -Fehler $_ }
        }
        Find-SystemMehrdeutigeEintraege -Kontext $Kontext -Ergebnis $r -Pruefung 'B4 Getarnte Dateien'
    }
    foreach ($c in $kandidaten) {
        try {
            $f = $c.Datei; $gr = $c.Grund; $pfad = $f.FullName; $ordner = $f.DirectoryName
            if (-not (Get-SystemDateiDa $pfad)) { continue }
            $sig = $c.Sig; if ($null -eq $sig) { $sig = Get-SystemProzessSignatur -Kontext $Kontext -Pfad $pfad }
            $schwere = $gr.Schwere
            $ind = [System.Collections.Generic.List[string]]::new()
            foreach ($i in $gr.Ind) { if (-not $ind.Contains($i)) { $ind.Add($i) } }
            $texte = [System.Collections.Generic.List[string]]::new()
            $texte.Add($gr.Text)
            if ($gr.SignaturSatz) { $texte.Add(('Die Datei ist ' + (Get-SystemSignaturText $sig) + '.')) }
            $laeuft = $ref.Laufend.Contains($pfad)
            if ($laeuft -or $ref.Dateien.Contains($pfad)) {
                $bis = 'Hoch'; if ($gr.Tarnung -or $gr.Miner) { $bis = 'Kritisch' }
                $schwere = Get-SystemStufeHoch -Schwere $schwere -Bis $bis
                if ($gr.Miner -and $laeuft) { $schwere = 'Kritisch' }
                $ind.Add('referenziert')
                if ($laeuft) { $texte.Add('Die Datei wird gerade von einem laufenden Prozess verwendet.') } else { $texte.Add('Ein Autostart-Eintrag verweist auf diese Datei.') }
            }
            if ($defNamen.Contains($f.Name) -and -not $ind.Contains('defender-name')) {
                $schwere = Get-SystemStufeHoch -Schwere $schwere; $ind.Add('defender-name')
                $texte.Add('Microsoft Defender hat bereits eine Datei mit diesem Namen als Schadsoftware erkannt.')
            }
            if ($gr.Temp) {
                $tp = $tempProg[$ordner]
                if ($null -ne $tp -and $tp.Exe -gt 0 -and ($tp.Sys -gt 0 -or $tp.Vw -gt 0)) {
                    $schwere = Get-WaechterMaxSchwere @($schwere, 'Hoch'); $ind.Add('treiber-lader-muster')
                    if ($tp.Sys -gt 0) {
                        $texte.Add('Im selben Ordner liegen ein unsigniertes Programm und ein unsignierter Treiber. Diese Kombination ist typisch fuer Werkzeuge, die Treiber an den Schutzfunktionen von Windows vorbei laden (z.B. um Virenschutz oder Anti-Cheat-Schutz auszuhebeln).')
                    } elseif ($gr.Verwundbar) {
                        $texte.Add('Im selben Ordner liegt ausserdem ein neues unsigniertes Programm. Diese Kombination ist typisch fuer Treiber-Lader: Sie laden den verwundbaren Treiber und bringen darueber eigenen Code in den Windows-Kern (z.B. um Virenschutz oder Anti-Cheat-Schutz auszuhebeln).')
                    } else {
                        $texte.Add('Im selben Ordner liegt ein bekannter verwundbarer Treiber. Diese Kombination ist typisch fuer Treiber-Lader: Sie laden den verwundbaren Treiber und bringen darueber eigenen Code in den Windows-Kern (z.B. um Virenschutz oder Anti-Cheat-Schutz auszuhebeln).')
                    }
                }
                if ($ohnePe.ContainsKey($ordner)) {
                    $texte.Add(('Im selben Ordner liegen ' + $ohnePe[$ordner] + ' weitere Datei(en) mit Programm-Endung ohne gueltigen Programmkopf (vermutlich verschluesselte Nutzlast). Am sichersten den ganzen Ordner loeschen.'))
                }
            }
            if (-not $gr.Tarnung -and (Test-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $pfad -Schwere $schwere)) { continue }
            $da = Get-SystemDateiAktion -Pfad $pfad -Signatur $sig
            $daten = @{ Signierer = [string]$sig.Signierer; SignaturStatus = [string]$sig.Status; Groesse = [long]$f.Length
                Aenderungszeit = (Get-SystemZeitText $f.LastWriteTime); Erstellzeit = (Get-SystemZeitText $f.CreationTime) }
            if ($da.DateiHash) { $daten.DateiHash = $da.DateiHash }
            $empf = 'In Quarantaene verschieben (Aktion ausfuehren) und danach erneut scannen.'
            if ($laeuft) { $empf = 'In Quarantaene verschieben und den PC danach neu starten (der laufende Prozess endet dann). Danach erneut scannen.' }
            if ($gr.Verwundbar) {
                $e = $gr.Treffer.Eintrag
                $daten.Hinweis = 'Liste verwundbarer Treiber: ' + [string]$e.Name + '. ' + [string]$e.Beleg
                if ($gr.Treffer.Version) { $daten.Versionsname = [string]$gr.Treffer.Version }
                $empf = 'Datei in Quarantaene verschieben (Aktion ausfuehren), den PC neu starten und mit Microsoft Defender einen Offline-Scan machen (Windows-Sicherheit > Viren- & Bedrohungsschutz > Scanoptionen > Microsoft Defender Offline-Scan). Die Treiberdatei nicht selbst oeffnen oder starten.'
                if (-not [string]::Equals($schwere, 'Kritisch', [System.StringComparison]::Ordinal)) { $empf = 'Kennst du den Treiber nicht: ' + $empf }
                if ($sperreAus) { $empf += ' Schalte ausserdem die Microsoft-Sperrliste fuer anfaellige Treiber wieder ein (Windows-Sicherheit > Geraetesicherheit > Kernisolierung) und starte den PC neu.' }
            }
            if ($da.Geschuetzt) {
                $texte.Add('Die Datei ist gueltig von Microsoft signiert und wird deshalb nicht automatisch in Quarantaene verschoben.')
                $empf = 'Pruefen, wie die Datei an diesen Ort gekommen ist; eine Microsoft-Datei am falschen Ort kann missbraucht werden.'
            }
            [void](Register-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $pfad -Schwere $schwere)
            if ($gr.Verwundbar) { [void]$listeGemeldet.Add($pfad) }
            New-WaechterFund -Modul System -Kategorie $gr.Kategorie -Schwere $schwere -Titel $gr.Titel -Beschreibung ($texte -join ' ') -Ort $pfad `
                -Name $f.Name -Wert '' -Aktion $da.Aktion -Empfehlung $empf -Indikatoren $ind.ToArray() -Daten $daten
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B4 Getarnte Dateien' -Fehler $_ }
    }
}

function Get-SystemSystem32Namen {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$System32)
    $schluessel = 'System.System32Dlls|' + $System32.ToLowerInvariant()
    if ($Kontext.Cache.ContainsKey($schluessel)) { return , $Kontext.Cache[$schluessel] }
    $menge = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    if (Get-SystemWurzelFrei -Kontext $Kontext -Pfad $System32) {
        try { foreach ($n in [System.IO.Directory]::EnumerateFiles($System32, '*.dll')) { [void]$menge.Add([System.IO.Path]::GetFileName($n)) } }
        catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B5 DLL-Sideloading (Namensliste System32)' -Fehler $_ }
    }
    $Kontext.Cache[$schluessel] = $menge
    return , $menge
}

function Find-SystemDllSideloading {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string[]]$Wurzeln, [string]$WindowsOrdner, [string]$System32)
    $k = Get-SystemKonstanten
    if (-not $System32) { $System32 = Get-SystemBekannterOrdner -Art System32 }
    if (-not $WindowsOrdner) { $WindowsOrdner = Get-SystemBekannterOrdner -Art Windows }
    if ($null -eq $Wurzeln) {
        $l = [System.Collections.Generic.List[string]]::new()
        foreach ($x in @((Get-SystemBekannterOrdner -Art LocalAppData), (Get-SystemBekannterOrdner -Art AppData), (Get-SystemDownloadsOrdner -Profil (Get-SystemBekannterOrdner -Art Profil)), (Get-SystemDesktopOrdner))) {
            $n = ConvertTo-WaechterNormPfad $x -OhneUmgebung; if ($n -and -not $l.Contains($n)) { $l.Add($n) }
        }
        $Wurzeln = $l.ToArray()
    }
    $sysNamen = Get-SystemSystem32Namen -Kontext $Kontext -System32 $System32
    $ref = Get-SystemReferenzPfade -Kontext $Kontext
    $ausl = [System.Collections.Generic.List[string]]::new()
    foreach ($x in (Get-SystemAuslassOrdner)) { $ausl.Add($x) }
    foreach ($x in @('Temp', 'Packages', 'BraveSoftware', 'Mozilla')) { $ausl.Add($x) }
    $kand = [System.Collections.Generic.List[object]]::new()
    if (@($Wurzeln).Count -gt 0) {
        $r = Get-WaechterDateien -Wurzeln $Wurzeln -Erweiterungen @('.dll') -MaxTiefe 2 -OrdnerAuslassen $ausl.ToArray() `
            -UnterpfadeAuslassen @('Chrome\User Data', 'Edge\User Data') -MaxGroesse 200MB
        foreach ($f in $r.Dateien) { if ($sysNamen.Contains($f.Name)) { $kand.Add(@{ Datei = $f; Windows = $false }) } }
        Find-SystemMehrdeutigeEintraege -Kontext $Kontext -Ergebnis $r -Pruefung 'B5 DLL-Sideloading'
    }
    try {
        $wo = ConvertTo-WaechterNormPfad $WindowsOrdner -OhneUmgebung
        if ($wo -and (Get-SystemWurzelFrei -Kontext $Kontext -Pfad $wo)) {
            foreach ($fi in (New-Object System.IO.DirectoryInfo($wo)).EnumerateFiles('*.dll')) { $kand.Add(@{ Datei = $fi; Windows = $true }) }
        }
    } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B5 DLL-Sideloading (Windows-Ordner)' -Fehler $_ }
    foreach ($c in $kand) {
        try {
            $f = $c.Datei; $pfad = $f.FullName; $name = $f.Name; $ordner = $f.DirectoryName
            if (Test-WaechterAusgeschlossen -Pfad $pfad) { continue }
            $hochName = $k.SideloadHoch.Contains($name)
            $sig = $null
            if (-not $c.Windows -and -not $hochName -and $k.LaufzeitDll.IsMatch($name)) {
                if (Get-SystemHatEingebetteteSignatur -Pfad $pfad) { continue }
            }
            $sig = Get-SystemProzessSignatur -Kontext $Kontext -Pfad $pfad
            if ($sig.IstGueltig -and $sig.IstMicrosoft) { continue }
            $ind = [System.Collections.Generic.List[string]]::new()
            $texte = [System.Collections.Generic.List[string]]::new()
            if ($c.Windows) {
                $schwere = 'Hoch'; $ind.Add('dll-im-windows-ordner')
                $titel = ('Fremde DLL im Windows-Ordner: ' + $name)
                $texte.Add(('Die Datei ' + $name + ' liegt direkt in ' + $ordner + ' und ist nicht von Microsoft signiert (' + (Get-SystemSignaturText $sig) + '). Dort liegen normalerweise nur Windows-Dateien. Programme wie explorer.exe laden DLLs zuerst aus ihrem eigenen Ordner - eine untergeschobene DLL laeuft dann unbemerkt mit (zum Beispiel omadmapi.dll).'))
                if ($hochName -and -not $sig.IstGueltig) { $schwere = 'Kritisch'; $ind.Add('sideload-name'); $texte.Add('Der Name gehoert zu einer Windows-Bibliothek, die oft fuer solche Angriffe missbraucht wird.') }
            } else {
                if ($hochName) {
                    $schwere = 'Hoch'; $ind.Add('sideload-name')
                    if ($sig.IstGueltig -and $sig.IstBekannt) { $schwere = 'Mittel' }
                } else {
                    if ($sig.IstGueltig) { continue }
                    $schwere = 'Mittel'
                }
                $ind.Add('system-dll-name')
                $titel = ('Untergeschobene System-DLL im Programmordner: ' + $name)
                $texte.Add(('Die Datei ' + $name + ' traegt den Namen einer Windows-Systembibliothek, liegt aber im Programmordner ' + $ordner + ' und ist ' + (Get-SystemSignaturText $sig) + '. Programme laden DLLs zuerst aus ihrem eigenen Ordner - so kann Schadcode unbemerkt in ein vertrauenswuerdiges Programm geladen werden (DLL-Sideloading).'))
                if ($ref.Ordner.Contains($ordner)) {
                    $schwere = Get-SystemStufeHoch -Schwere $schwere; $ind.Add('programmordner-aktiv')
                    $texte.Add('Aus diesem Ordner laeuft gerade ein Programm oder startet automatisch - die DLL wird also tatsaechlich geladen.')
                }
            }
            if (-not $sig.IstGueltig) { $ind.Add('unsigniert') }
            $da = Get-SystemDateiAktion -Pfad $pfad -Signatur $sig
            $daten = @{ Signierer = [string]$sig.Signierer; SignaturStatus = [string]$sig.Status; Groesse = [long]$f.Length
                Aenderungszeit = (Get-SystemZeitText $f.LastWriteTime); Erstellzeit = (Get-SystemZeitText $f.CreationTime) }
            if ($da.DateiHash) { $daten.DateiHash = $da.DateiHash }
            $empf = 'In Quarantaene verschieben. Startet das zugehoerige Programm danach nicht mehr, das Programm neu installieren.'
            [void](Register-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $pfad -Schwere $schwere)
            New-WaechterFund -Modul System -Kategorie 'DLL-Sideloading' -Schwere $schwere -Titel $titel -Beschreibung ($texte -join ' ') -Ort $pfad `
                -Name $name -Wert '' -Aktion $da.Aktion -Empfehlung $empf -Indikatoren $ind.ToArray() -Daten $daten
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B5 DLL-Sideloading' -Fehler $_ }
    }
}

function Get-SystemIstSperrIp {
    param([AllowNull()][string]$Ip)
    if ([string]::IsNullOrWhiteSpace($Ip)) { return $false }
    $t = $Ip.Trim()
    if ((Get-SystemKonstanten).SperrIp.Contains($t)) { return $true }
    return $t.StartsWith('127.', [System.StringComparison]::Ordinal)
}

function Get-SystemPfadKombiniert {
    param([AllowNull()][string]$Basis, [AllowNull()][string]$Teil)
    if ([string]::IsNullOrEmpty($Basis) -or [string]::IsNullOrEmpty($Teil)) { return $null }
    if ($Basis.IndexOfAny([System.IO.Path]::GetInvalidPathChars()) -ge 0 -or $Teil.IndexOfAny([System.IO.Path]::GetInvalidPathChars()) -ge 0) { return $null }
    try { return [System.IO.Path]::Combine($Basis, $Teil) } catch { return $null }
}

function Get-SystemHostsPfad {
    param([string]$Schluessel = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters')
    $k = Get-SystemKonstanten
    $o = [System.StringComparison]::OrdinalIgnoreCase
    $win = Get-SystemBekannterOrdner -Art Windows
    $roh = Get-WaechterRegistryWert -Pfad $Schluessel -Name 'DataBasePath'
    $unsichtbar = Get-SystemUnsichtbar $roh
    $erg = @{ Pfad = $null; Roh = $roh; Umgeleitet = $false; Netzwerk = $false; Unsichtbar = $unsichtbar; Grund = '' }
    if (-not $win) { $erg.Grund = 'Windows-Ordner nicht ermittelbar'; return $erg }
    $standard = $win + '\System32\drivers\etc'
    $erg.Pfad = $standard + '\hosts'
    if ($null -eq $roh) { return $erg }
    $text = [string]$roh
    $sb = [System.Text.StringBuilder]::new(); $pos = 0
    foreach ($m in $k.HostsVariable.Matches($text)) {
        [void]$sb.Append($text, $pos, $m.Index - $pos)
        $name = $m.Groups[1].Value
        if ([string]::Equals($name, 'SystemRoot', $o) -or [string]::Equals($name, 'windir', $o)) { [void]$sb.Append($win) } else { [void]$sb.Append($m.Value) }
        $pos = $m.Index + $m.Length
    }
    [void]$sb.Append($text, $pos, $text.Length - $pos)
    $ordner = $sb.ToString()
    if ($unsichtbar.Count -eq 0 -and ([string]::Equals($ordner, $standard, $o) -or [string]::Equals($ordner, $standard + '\', $o))) { return $erg }
    $erg.Umgeleitet = $true; $erg.Pfad = $null
    if ([string]::IsNullOrWhiteSpace($ordner)) { $erg.Grund = 'der Wert ist leer'; return $erg }
    if ($k.HostsRestVariable.IsMatch($ordner)) { $erg.Grund = 'der Wert enthaelt Umgebungsvariablen, die erst der Windows-Dienst einsetzt'; return $erg }
    $erg.Netzwerk = [bool](Test-WaechterNetzwerkPfad -Pfad $ordner)
    $erg.Pfad = Get-SystemPfadKombiniert $ordner 'hosts'
    if ($null -eq $erg.Pfad) { $erg.Grund = 'der Pfad enthaelt Zeichen, die Windows in Namen nicht erlaubt' }
    return $erg
}

function Find-SystemHostsBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Pfad, [int]$Max = 30)
    $k = Get-SystemKonstanten
    if (-not (Get-SystemDarfLesen $Pfad) -or (Test-WaechterAusgeschlossen -Pfad $Pfad)) { return }
    $maxBytes = [long]$Kontext.MaxTextDateiBytes; if ($maxBytes -lt 4MB) { $maxBytes = 4MB }
    $t = Read-WaechterTextDatei -Pfad $Pfad -MaxBytes $maxBytes
    $groesse = [long]$t.Groesse
    if ($groesse -gt 1MB) {
        $zusatzGross = ''; if ($t.ZuGross) { $zusatzGross = ' Ihr Inhalt war zu gross fuer die Pruefung und wurde nicht ausgewertet.' }
        New-WaechterFund -Modul System -Kategorie 'hosts' -Schwere 'Mittel' -Titel 'Ungewoehnlich grosse hosts-Datei' `
            -Beschreibung ('Die hosts-Datei ist ' + [Math]::Round($groesse / 1MB, 1) + ' MB gross; normal sind wenige KB. Sehr grosse Dateien bremsen jede Namensaufloesung und koennen einzelne Umleitungen verstecken.' + $zusatzGross) `
            -Ort $Pfad -Name 'Dateigroesse' -Wert '' -Indikatoren @('hosts-gross') -Daten @{ Groesse = [long]$groesse } `
            -Empfehlung 'Pruefen, welches Programm die Eintraege angelegt hat (z.B. ein Werbeblocker). Unbekannte Eintraege entfernen.'
    }
    if ($null -eq $t.Text) {
        if ($t.ZuGross) { Write-WaechterStatus -Typ Detail 'hosts-Datei ist zu gross fuer die inhaltliche Pruefung.'; return }
        if ([string]::Equals([string]$t.Fehler, 'Datei nicht gefunden', [System.StringComparison]::Ordinal)) { return }
        $warum = 'nicht lesbar'
        if ($t.IstBinaer) { $warum = 'sie enthaelt Nullbytes wie eine Programmdatei' }
        elseif ($t.Grund) { $warum = [string]$t.Grund } elseif ($t.Fehler) { $warum = 'nicht lesbar: ' + [string]$t.Fehler }
        New-WaechterFund -Modul System -Kategorie 'hosts' -Schwere 'Mittel' -Titel 'hosts-Datei nicht auswertbar' `
            -Beschreibung ('Die hosts-Datei ' + (ConvertTo-WaechterAnzeigeText $Pfad) + ' liess sich nicht pruefen (' + (ConvertTo-WaechterAnzeigeText $warum) + '). Umleitungen darin wuerden so nicht erkannt.') `
            -Ort $Pfad -Name 'Inhalt' -Wert '' -Indikatoren @('nicht-geprueft') -Daten @{ Hinweis = $warum } `
            -Empfehlung 'Oeffne die Datei als Administrator im Editor und pruefe, ob dort Eintraege stehen, die du nicht kennst. Normal stehen dort nur Kommentarzeilen (#).'
        return
    }
    $dateiHash = $null
    $nr = 0; $sonstige = 0; $adobe = 0; $funde = 0; $weitere = 0
    $fremd = [System.Collections.Generic.List[string]]::new()
    $trenner = [char[]]@([char]' ', [char]"`t")
    foreach ($roh in $t.Text.Split([char]"`n")) {
        $nr++
        try {
            $z = $roh.TrimEnd([char]"`r")
            $tz = $z.Trim()
            if ($tz.Length -eq 0 -or $tz[0] -eq [char]'#') { continue }
            $m = $k.HostsZeile.Match($tz)
            if (-not $m.Success) { continue }
            $ip = $m.Groups[1].Value
            $sperre = Get-SystemIstSperrIp $ip
            $treffer = $null; $art = $null; $anzahl = 0; $istAdobe = $false; $ersterHost = $null
            foreach ($h in $m.Groups[2].Value.Split($trenner, [System.StringSplitOptions]::RemoveEmptyEntries)) {
                $hl = $h.Trim().TrimEnd('.').ToLowerInvariant()
                if ($k.HostsLokal.Contains($hl)) { continue }
                $anzahl++
                if ($null -eq $ersterHost) { $ersterHost = $hl }
                if ($hl.IndexOf('adobe', [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { $istAdobe = $true }
                if ($null -ne $treffer) { continue }
                if ($sperre) { if ($k.HostsSperre.IsMatch($hl)) { $treffer = $hl; $art = 'Sperre' } }
                elseif ($k.HostsSicherheit.IsMatch($hl) -or $k.HostsSperre.IsMatch($hl)) { $treffer = $hl; $art = 'Sicherheit' }
                elseif ($k.HostsBekannt.IsMatch($hl)) { $treffer = $hl; $art = 'Bekannt' }
            }
            if ($anzahl -eq 0) { continue }
            if ($null -eq $treffer) {
                $sonstige++
                if ($istAdobe) { $adobe++ }
                if (-not $sperre -and $fremd.Count -lt 5) { $fremd.Add(($ip + ' ' + $ersterHost)) }
                continue
            }
            if ($funde -ge $Max) { $weitere++; continue }
            if ($null -eq $dateiHash) { $dateiHash = Get-WaechterDateiHash -Pfad $Pfad }
            $aktion = New-WaechterAktion -Typ Keine
            if ($dateiHash) {
                $aktion = New-WaechterAktion -Typ DateiBereinigen -Pfad $Pfad -Methode Zeilen `
                    -Details @{ DateiHash = $dateiHash; Zeile = $nr; Ausschnitt = $z; Zeilen = [int[]]@($nr); Modus = 'ZeilenEntfernen' }
            }
            if ([string]::Equals($art, 'Sperre', [System.StringComparison]::Ordinal)) {
                $titel = 'hosts-Datei sperrt Sicherheits- oder Update-Seite: ' + $treffer
                $text = 'Zeile ' + $nr + ' der hosts-Datei schickt Anfragen an ' + $treffer + ' ins Leere (' + $ip + '). Damit erreichen Windows bzw. der Virenschutz diese Seite nicht mehr, z.B. fuer Updates oder Virendefinitionen. Schadsoftware traegt solche Sperren ein, um den Schutz auszuhebeln.'
                $ind = @('hosts-sperre-sicherheit')
            } elseif ([string]::Equals($art, 'Sicherheit', [System.StringComparison]::Ordinal)) {
                $titel = 'hosts-Datei leitet Sicherheits- oder Update-Seite um: ' + $treffer
                $text = 'Zeile ' + $nr + ' leitet ' + $treffer + ' auf die Adresse ' + $ip + ' um. Statt der echten Seite antwortet dann ein fremder Server - so werden Updates verhindert oder gefaelschte Downloads untergeschoben.'
                $ind = @('hosts-umleitung', 'sicherheitsseite')
            } else {
                $titel = 'hosts-Datei leitet bekannte Webseite um: ' + $treffer
                $text = 'Zeile ' + $nr + ' leitet ' + $treffer + ' auf die Adresse ' + $ip + ' um. Beim Aufruf landen Sie auf einem fremden Server - ein typischer Weg fuer gefaelschte Anmeldeseiten (Phishing), um Passwoerter abzugreifen.'
                $ind = @('hosts-umleitung')
            }
            $funde++
            New-WaechterFund -Modul System -Kategorie 'hosts' -Schwere 'Hoch' -Titel $titel -Beschreibung $text -Ort $Pfad -Name $treffer -Wert $z -Zeile $nr `
                -Aktion $aktion -Indikatoren $ind -Daten @{ DateiHash = $dateiHash; Hinweis = ('Adresse ' + $ip) } `
                -Empfehlung 'Zeile aus der hosts-Datei entfernen (Aktion ausfuehren, braucht Adminrechte) und danach den Browser neu starten.'
        } catch {
            Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B6 hosts' -Fehler $_
            if (Test-WaechterZeitlimitFehler $_) { break }
        }
    }
    if ($sonstige -gt 0 -or $weitere -gt 0) {
        $beschr = 'Die hosts-Datei enthaelt ' + $sonstige + ' weitere Eintraege ohne Bezug zu Sicherheits- oder bekannten Seiten (meist Sperren von Werbung, Telemetrie oder Lizenzpruefungen).'
        if ($adobe -gt 0 -and ($adobe * 2) -ge $sonstige) {
            $beschr += (' ' + $adobe + ' davon sperren Adobe-Server. Solche Sperren werden typischerweise bei Lizenz-Umgehungen (Cracks) eingetragen. Die Sperren selbst sind harmlos, geknackte Software ist aber eine haeufige Quelle fuer Schadsoftware.')
        }
        if ($fremd.Count -gt 0) { $beschr += (' Umleitungen auf andere Adressen (Beispiele): ' + ($fremd -join '; ') + '.') }
        $s = 'Info'
        if ($weitere -gt 0) { $s = 'Hoch'; $beschr += (' Zusaetzlich ' + $weitere + ' weitere verdaechtige Zeilen (nicht einzeln gemeldet).') }
        New-WaechterFund -Modul System -Kategorie 'hosts' -Schwere $s -Titel ('hosts-Datei: ' + $sonstige + ' sonstige Eintraege') -Beschreibung $beschr `
            -Ort $Pfad -Name 'Uebersicht' -Wert '' -Indikatoren @('hosts-eintraege') -Daten @{ Hinweis = ('Adobe-Eintraege: ' + $adobe) } `
            -Empfehlung 'Keine Aktion noetig. Wenn Sie die Eintraege nicht kennen, pruefen Sie, welches Programm sie angelegt hat.'
    }
}

function Find-SystemHosts {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string]$Schluessel = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters')
    $k = Get-SystemKonstanten
    $h = Get-SystemHostsPfad -Schluessel $Schluessel
    $ziel = [string]$h.Pfad; $grund = [string]$h.Grund; $lesePfad = $null; $fehlt = $false
    if ($ziel -and -not $grund) {
        $np = Get-SystemZugriff $ziel
        if (-not $np.Ok) { $grund = [string]$np.Grund; if (-not $grund) { $grund = 'Weg nicht pruefbar' } }
        elseif ($np.NurOnline) { $grund = 'die Datei liegt nur online' }
        elseif (-not $np.Existiert) {
            $grund = 'die Datei gibt es dort nicht'; $fehlt = $true
            $nm = [string]$np.Normiert
            if ($nm.Length -ge 3 -and $nm[1] -eq [char]':' -and $nm[2] -eq [char]'\') {
                $typ = $null; try { $typ = [System.IO.DriveInfo]::new($nm.Substring(0, 1)).DriveType } catch { $typ = $null }
                if ($typ -eq [System.IO.DriveType]::NoRootDirectory) { $grund = 'das Laufwerk ' + $nm.Substring(0, 2) + ' gibt es auf diesem PC nicht' }
            }
        }
        else { $lesePfad = $ziel; if ($np.Normiert) { $lesePfad = [string]$np.Normiert } }
    }
    if ($h.Umgeleitet) {
        $ps = ConvertTo-WaechterPsRegPfad $Schluessel
        $quelle = 'HKLM'; if ($ps -match '^(?i)HKCU:') { $quelle = 'HKCU' }
        $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('hosts-pfad-umgeleitet')
        $beschr = 'Der Registry-Wert DataBasePath legt fest, aus welchem Ordner Windows die hosts-Datei liest. Er weicht vom Standard (%SystemRoot%\System32\drivers\etc) ab: "' + (ConvertTo-WaechterAnzeigeText ([string]$h.Roh)) + '". So kann Schadsoftware eine eigene hosts-Datei mit Umleitungen unterschieben, waehrend die normale Datei harmlos aussieht.'
        if ($h.Unsichtbar.Count -gt 0) {
            $ind.Add('unsichtbare-zeichen-pfad')
            $beschr += (' Der Pfad enthaelt unsichtbare Zeichen (' + ($h.Unsichtbar -join ', ') + '), damit er wie der Standardordner aussieht.')
        }
        if ($h.Netzwerk) {
            $ind.Add('netzwerkpfad'); $ind.Add('nicht-geprueft')
            $beschr += (' Der neue Ort liegt im Netzwerk (' + $k.NetzGrund + '): Die Datei wurde nicht geoeffnet, damit keine Verbindung zu einem fremden Rechner entsteht.')
        } elseif ($lesePfad) {
            $beschr += (' Die hosts-Datei am neuen Ort (' + (ConvertTo-WaechterAnzeigeText $lesePfad) + ') wurde mitgeprueft.')
        } else {
            $ind.Add('nicht-geprueft')
            $beschr += (' Die hosts-Datei am neuen Ort wurde nicht ausgewertet (' + (ConvertTo-WaechterAnzeigeText $grund) + ').')
        }
        New-WaechterFund -Modul System -Kategorie 'hosts' -Schwere 'Hoch' -Titel 'Speicherort der hosts-Datei wurde umgeleitet' `
            -Beschreibung $beschr -Ort $ps -Name 'DataBasePath' -Wert ([string]$h.Roh) -Indikatoren $ind.ToArray() `
            -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $ps -Name 'DataBasePath' -Sollwert '%SystemRoot%\System32\drivers\etc' -SollwertArt ExpandString) `
            -Daten @{ WertHash = (Get-WaechterHash ([string]$h.Roh)); Quelle = $quelle; Ziel = $ziel; Hinweis = $grund } `
            -Empfehlung 'Wert auf den Standard zuruecksetzen (Aktion ausfuehren, braucht Adminrechte) und den PC neu starten.'
    } elseif ($grund -and -not $fehlt) {
        Write-WaechterStatus -Typ Warnung ('hosts-Datei nicht ausgewertet: ' + (ConvertTo-WaechterAnzeigeText $ziel) + ' (' + (ConvertTo-WaechterAnzeigeText $grund) + ').')
    }
    if ($lesePfad) { Find-SystemHostsBewertung -Kontext $Kontext -Pfad $lesePfad }
}

function Get-SystemProxyLokal {
    param([AllowNull()][string]$Server)
    $k = Get-SystemKonstanten
    $leer = $script:WaechterAsciiLeerraum
    if ($null -eq $Server -or $Server.Trim($leer).Length -eq 0) { return $true }
    foreach ($teil in $Server.Split(';')) {
        $t = $teil.Trim($leer); if (-not $t) { continue }
        $i = $t.IndexOf([char]'='); if ($i -ge 0) { $t = $t.Substring($i + 1).Trim($leer) }
        $t = ($t -replace '^(?i)[a-z0-9+.-]+://', '').TrimEnd('/')
        if (-not $k.Lokal.IsMatch($t)) { return $false }
    }
    return $true
}

function Get-SystemWinHttpProxy {
    param([string]$Schluessel = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Internet Settings\Connections', [AllowNull()][psobject]$Kontext)
    $hex = Get-WaechterRegistryWert -Pfad $Schluessel -Name 'WinHttpSettings'
    if ([string]::IsNullOrEmpty($hex) -or $hex.Length -lt 40 -or ($hex.Length % 2) -ne 0) { return $null }
    try {
        $b = New-Object byte[] ([int]($hex.Length / 2))
        for ($i = 0; $i -lt $b.Length; $i++) { $b[$i] = [Convert]::ToByte($hex.Substring($i * 2, 2), 16) }
        if (([BitConverter]::ToInt32($b, 8) -band 2) -eq 0) { return $null }
        $laenge = [BitConverter]::ToInt32($b, 12)
        if ($laenge -le 0 -or (16 + $laenge) -gt $b.Length) { return $null }
        return [System.Text.Encoding]::ASCII.GetString($b, 16, $laenge)
    } catch {
        Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B7 Proxy (WinHTTP-Einstellungen)' -Fehler $_
        return $null
    }
}

function Find-SystemProxy {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string]$Schluessel = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings',
        [string]$WinHttpSchluessel = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Internet Settings\Connections')
    $k = Get-SystemKonstanten
    $ps = ConvertTo-WaechterPsRegPfad $Schluessel
    $quelle = 'HKCU'; if ($ps -match '^(?i)HKLM:') { $quelle = 'HKLM' }
    $werte = Get-SystemTabelle
    $proxyNamen = Get-SystemMenge @('ProxyEnable', 'ProxyServer', 'AutoConfigURL', 'ProxyOverride', 'AutoDetect')
    $tarn = [System.Collections.Generic.List[object]]::new()
    foreach ($w in @(Get-WaechterRegistryWerte -Pfad $Schluessel)) {
        $n = [string]$w.Name
        $werte[$n] = [string]$w.Wert
        $u = Get-SystemUnsichtbar $n
        if ($u.Count -gt 0 -and $proxyNamen.Contains((Get-SystemOhneUnsichtbar $n))) { $tarn.Add(@($n, [string]$w.Wert, ($u -join ', '))) }
    }
    foreach ($t in $tarn) {
        $anz = ConvertTo-WaechterAnzeigeText $t[0]
        New-WaechterFund -Modul System -Kategorie 'Proxy' -Schwere 'Hoch' -Titel ('Getarnter Proxy-Eintrag: ' + $anz) `
            -Beschreibung ('In den Proxy-Einstellungen steht ein Wert "' + $anz + '" (Inhalt: "' + (ConvertTo-WaechterAnzeigeText $t[1]) + '"). Sein Name enthaelt unsichtbare Zeichen (' + $t[2] + ') und sieht dadurch aus wie die echte Einstellung. Windows beachtet ihn nicht - er dient nur dazu, Pruefprogramme zu taeuschen und die echte Einstellung zu verdecken. Normale Programme legen so etwas nicht an.') `
            -Ort $ps -Name $t[0] -Wert $t[1] -Indikatoren @('proxy-tarnung', 'unsichtbare-zeichen') -Daten @{ WertHash = (Get-WaechterHash $t[1]); Quelle = $quelle } `
            -Empfehlung 'Die echten Proxy-Einstellungen pruefen (Einstellungen > Netzwerk und Internet > Proxy) und einen vollstaendigen Virenscan starten. Den getarnten Wert entfernt am besten ein Fachkundiger mit dem Registrierungs-Editor.'
    }
    $klick = 'Einstellungen > Netzwerk und Internet > Proxy > '
    $server = $werte['ProxyServer']
    if ((Get-SystemZahl $werte['ProxyEnable']) -eq 1 -and -not [string]::IsNullOrWhiteSpace($server) -and -not (Get-SystemProxyLokal $server)) {
        New-WaechterFund -Modul System -Kategorie 'Proxy' -Schwere 'Mittel' -Titel ('Proxyserver ist eingetragen: ' + $server) `
            -Beschreibung ('Der Internetverkehr von Browsern und vielen Programmen laeuft ueber den Proxyserver ' + $server + '. Wer den Proxy betreibt, kann mitlesen und Seiten veraendern. Das ist nur in Ordnung, wenn Sie ihn selbst eingerichtet haben (z.B. Firmen-Proxy).') `
            -Ort $ps -Name 'ProxyServer' -Wert $server -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $ps -Name 'ProxyServer') `
            -Indikatoren @('proxy-gesetzt') -Daten @{ WertHash = (Get-WaechterHash $server); Quelle = $quelle; Hinweis = 'ProxyEnable=1' } `
            -Empfehlung ('Wenn Sie den Proxy nicht kennen: Eintrag entfernen (Aktion ausfuehren) oder ' + $klick + '"Proxyserver verwenden" ausschalten.')
    }
    $pac = $werte['AutoConfigURL']
    if (-not [string]::IsNullOrWhiteSpace($pac)) {
        $s = 'Mittel'; $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('pac-skript'); $grund = ''
        $mIp = [regex]::Match($pac, '^(?i)[a-z]+://(\d{1,3}(?:\.\d{1,3}){3})(?::\d+)?(?:/|$)', [System.Text.RegularExpressions.RegexOptions]::None, $script:WaechterRegexZeitlimit)
        if ($pac -match '^(?i)file:') { $s = 'Hoch'; $ind.Add('pac-datei'); $grund = ' Das Skript liegt als Datei auf dem PC - ein typisches Vorgehen von Schadsoftware.' }
        elseif ($k.Paste.IsMatch($pac)) { $s = 'Hoch'; $ind.Add('pac-paste-dienst'); $grund = ' Das Skript liegt bei einem anonymen Text-/Dateidienst - ein typisches Vorgehen von Schadsoftware.' }
        elseif ($mIp.Success -and -not $mIp.Groups[1].Value.StartsWith('127.', [System.StringComparison]::Ordinal)) { $s = 'Hoch'; $ind.Add('pac-ip-adresse'); $grund = ' Das Skript kommt direkt von einer IP-Adresse statt von einem bekannten Server.' }
        elseif ($pac -match '^(?i)[a-z]+://\[(?!::1\])') { $s = 'Hoch'; $ind.Add('pac-ip-adresse'); $grund = ' Das Skript kommt direkt von einer IP-Adresse statt von einem bekannten Server.' }
        New-WaechterFund -Modul System -Kategorie 'Proxy' -Schwere $s -Titel 'Automatisches Proxy-Skript (PAC) ist eingetragen' `
            -Beschreibung ('Windows holt sich die Proxy-Regeln aus dem Skript ' + $pac + '. Damit kann jemand gezielt einzelne Seiten (z.B. Banken) ueber einen fremden Server umleiten.' + $grund) `
            -Ort $ps -Name 'AutoConfigURL' -Wert $pac -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $ps -Name 'AutoConfigURL') `
            -Indikatoren $ind.ToArray() -Daten @{ WertHash = (Get-WaechterHash $pac); Quelle = $quelle } `
            -Empfehlung ('Wenn Sie das Skript nicht kennen: Eintrag entfernen (Aktion ausfuehren) oder ' + $klick + '"Setupskript verwenden" ausschalten.')
    }
    $wh = Get-SystemWinHttpProxy -Schluessel $WinHttpSchluessel -Kontext $Kontext
    if ($wh -and -not (Get-SystemProxyLokal $wh)) {
        New-WaechterFund -Modul System -Kategorie 'Proxy' -Schwere 'Mittel' -Titel ('Systemweiter WinHTTP-Proxy ist eingetragen: ' + $wh) `
            -Beschreibung ('Windows-Dienste (z.B. Windows Update, Defender-Updates) gehen ueber den Proxy ' + $wh + '. Wer ihn betreibt, kann Updates blockieren oder mitlesen.') `
            -Ort (ConvertTo-WaechterPsRegPfad $WinHttpSchluessel) -Name 'WinHttpSettings' -Wert $wh -Indikatoren @('winhttp-proxy') -Daten @{ Quelle = 'HKLM' } `
            -Empfehlung 'Wenn Sie den Proxy nicht selbst eingerichtet haben: Eingabeaufforderung als Administrator oeffnen und "netsh winhttp reset proxy" ausfuehren.'
    }
}

function Get-SystemAndereFirewall {
    param([AllowNull()][psobject]$Kontext)
    $liste = [System.Collections.Generic.List[string]]::new()
    try {
        foreach ($fw in @(Get-CimInstance -Namespace 'root\SecurityCenter2' -ClassName FirewallProduct -ErrorAction Stop)) {
            $z = Get-SystemZahl $fw.productState
            if ($null -ne $z -and ($z -band 0x1000) -ne 0) { $liste.Add((ConvertTo-WaechterReinText ([string]$fw.displayName))) }
        }
    } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B7 Firewall (andere Firewall-Produkte, SecurityCenter2)' -Fehler $_ }
    return [string[]]$liste.ToArray()
}

function Get-SystemRegelFeld {
    param([AllowNull()][string]$Regel, [Parameter(Mandatory = $true)][string]$Feld)
    if ([string]::IsNullOrEmpty($Regel)) { return $null }
    $such = '|' + $Feld + '='
    $i = $Regel.IndexOf($such, [System.StringComparison]::OrdinalIgnoreCase)
    if ($i -lt 0) { return $null }
    $start = $i + $such.Length
    $ende = $Regel.IndexOf('|', $start); if ($ende -lt 0) { $ende = $Regel.Length }
    return $Regel.Substring($start, $ende - $start)
}

function Get-SystemFirewallUrteil {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$App)
    $app = $App
    $appAnz = ConvertTo-WaechterAnzeigeText $app
    $dateiName = ConvertTo-WaechterAnzeigeText ($app.Substring($app.LastIndexOf([char]'\') + 1))
    $zug = Get-SystemZugriff $app
    $existiert = $false; if ($zug.Ok) { $existiert = Get-SystemDateiDa $app }
    $daten = @{ Ziel = $app; ZielExistiert = [bool]$existiert; Quelle = 'HKLM' }
    $grund = ''
    if (-not $zug.Ok) {
        $s = 'Mittel'; $titel = ('Firewall laesst Verbindungen zu nicht pruefbarem Programm zu: ' + $dateiName)
        $text = ('Eine Firewall-Regel erlaubt eingehende Verbindungen aus dem Netz fuer ' + $appAnz + '. Der Weg dorthin fuehrt ueber einen Link oder ins Netzwerk (' + [string]$zug.Grund + '); die Datei wurde deshalb nicht geoeffnet.')
        $ind = @('firewall-regel', 'netzwerkpfad')
        $grund = [string]$zug.Grund
    } elseif ($existiert -and $zug.NurOnline) {
        $s = 'Niedrig'; $titel = ('Firewall-Regel fuer Programm, das nur online liegt: ' + $dateiName)
        $text = ('Eine Firewall-Regel erlaubt eingehende Verbindungen fuer ' + $appAnz + '. Die Datei liegt nur in der Cloud und wurde nicht geprueft (' + [string]$zug.Grund + ').')
        $ind = @('firewall-regel', 'nur-online')
    } elseif ($existiert) {
        if (-not (Get-SystemDarfLesen $app) -or -not (Get-WaechterPEInfo -Pfad $app).IstPE) { return $null }
        $sig = Get-SystemProzessSignatur -Kontext $Kontext -Pfad $app
        if ($sig.IstGueltig) { return $null }
        $daten.Signierer = $sig.Signierer; $daten.SignaturStatus = $sig.Status
        $s = 'Mittel'; $titel = ('Firewall laesst Verbindungen zu unsigniertem Programm zu: ' + $dateiName)
        $text = ('Eine Firewall-Regel erlaubt eingehende Verbindungen aus dem Netz fuer ' + $appAnz + ' (' + (Get-SystemSignaturText $sig) + '). Ein von aussen erreichbares Programm ohne gueltige Signatur im Benutzerordner kann eine Hintertuer sein.')
        $ind = @('firewall-regel', 'unsigniert-benutzerpfad')
    } else {
        $s = 'Niedrig'; $titel = ('Verwaiste Firewall-Regel fuer geloeschtes Programm: ' + $dateiName)
        $text = ('Eine Firewall-Regel erlaubt eingehende Verbindungen fuer ' + $appAnz + ', die Datei existiert aber nicht mehr. Die Regel ist ueberfluessig; legt spaeter jemand dort ein Programm ab, waere es ohne Rueckfrage aus dem Netz erreichbar.')
        $ind = @('firewall-regel', 'verwaist')
    }
    return [pscustomobject]@{ Schwere = $s; Titel = $titel; Text = $text; Indikatoren = [string[]]$ind; Daten = $daten; Grund = $grund }
}

function Find-SystemFirewall {
    param([Parameter(Mandatory = $true)][psobject]$Kontext,
        [string]$Basis = 'HKLM:\SYSTEM\CurrentControlSet\Services\SharedAccess\Parameters\FirewallPolicy',
        [string]$Richtlinie = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsFirewall', [int]$Max = 20)
    $andere = $null
    $klick = 'Windows-Sicherheit > Firewall- & Netzwerkschutz > '
    foreach ($p in @(@('DomainProfile', 'DomainProfile', 'Domaenennetzwerk'), @('StandardProfile', 'PrivateProfile', 'Privates Netzwerk'), @('PublicProfile', 'PublicProfile', 'Oeffentliches Netzwerk'))) {
        try {
            $pfad = $Basis + '\' + $p[0]
            $v = Get-SystemRegZahl -Pfad $pfad -Name 'EnableFirewall'
            $quelle = 'Einstellung'
            $rPfad = $Richtlinie + '\' + $p[1]
            if ((Get-SystemRegZahl -Pfad $rPfad -Name 'EnableFirewall') -eq 0) { $pfad = $rPfad; $v = 0; $quelle = 'Gruppenrichtlinie' }
            if ($v -ne 0) { continue }
            if ($null -eq $andere) { $andere = @(Get-SystemAndereFirewall -Kontext $Kontext) }
            $s = 'Hoch'; $zusatz = ' Wenn Sie das nicht selbst getan haben, wurde der Schutz gezielt abgeschaltet.'
            if ($andere.Count -gt 0) { $s = 'Info'; $zusatz = (' Eine andere Firewall ist aktiv (' + ($andere -join ', ') + '); dann ist das normal.') }
            New-WaechterFund -Modul System -Kategorie 'Firewall' -Schwere $s -Titel ('Windows-Firewall ist ausgeschaltet (' + $p[2] + ')') `
                -Beschreibung ('Die Windows-Firewall ist fuer das Profil "' + $p[2] + '" ausgeschaltet (' + $quelle + '). Dann kann jedes Programm ungehindert Verbindungen aus dem Netz annehmen.' + $zusatz) `
                -Ort (ConvertTo-WaechterPsRegPfad $pfad) -Name 'EnableFirewall' -Wert '0' -Indikatoren @('firewall-aus') -Daten @{ Quelle = $quelle } `
                -Empfehlung ($klick + $p[2] + ' > "Microsoft Defender Firewall" einschalten.')
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B7 Firewall (Profile)' -Fehler $_ }
    }
    $regelSchluessel = $Basis + '\FirewallRules'
    $ps = ConvertTo-WaechterPsRegPfad $regelSchluessel
    $profil = Get-SystemBekannterOrdner -Art Profil
    $apps = Get-SystemTabelle; $reihe = [System.Collections.Generic.List[string]]::new()
    $urteile = Get-SystemTabelle
    foreach ($w in @(Get-WaechterRegistryWerte -Pfad $regelSchluessel)) {
        try {
            $t = [string]$w.Wert
            if (-not (Get-SystemGleich (Get-SystemRegelFeld $t 'Action') 'Allow') -or -not (Get-SystemGleich (Get-SystemRegelFeld $t 'Dir') 'In') -or
                -not (Get-SystemGleich (Get-SystemRegelFeld $t 'Active') 'TRUE')) { continue }
            $roh = Get-SystemRegelFeld $t 'App'
            if ([string]::IsNullOrWhiteSpace($roh)) { continue }
            $kand = [System.Collections.Generic.List[object]]::new()
            $lesarten = Get-WaechterUmgebungLesarten -Text $roh
            foreach ($les in $lesarten) {
                $app = ConvertTo-WaechterNormPfad ([string]$les.Text) -OhneUmgebung
                if (-not $app -or -not $script:WaechterLaufwerkPfadRegex.IsMatch($app)) { continue }
                $imBenutzer = ((Test-WaechterBenutzerPfad $app) -or ($profil -and $app.StartsWith($profil + '\', [System.StringComparison]::OrdinalIgnoreCase)))
                if (-not $imBenutzer -or (Test-WaechterAusgeschlossen -Pfad $app)) { continue }
                $kand.Add(@{ App = $app; Schl = $app.ToLowerInvariant(); Verschachtelt = [bool]$les.Verschachtelt; Lesart = [string]$les.Lesart })
            }
            if ($kand.Count -eq 0) { continue }
            $wahl = $kand[0]
            if ($kand.Count -gt 1) {
                $wahlRang = -2
                foreach ($c in $kand) {
                    if (-not $urteile.ContainsKey($c.Schl)) { $urteile[$c.Schl] = Get-SystemFirewallUrteil -Kontext $Kontext -App $c.App }
                    $u = $urteile[$c.Schl]
                    $rang = -1
                    if ($null -ne $u) { $rang = Get-WaechterSchwereRang $u.Schwere; if ($c.Verschachtelt -and $rang -lt 2) { $rang = 2 } }
                    if ($rang -gt $wahlRang) { $wahl = $c; $wahlRang = $rang }
                }
            }
            $schl = $wahl.Schl
            if (-not $apps.ContainsKey($schl)) {
                $apps[$schl] = @{ Pfad = $wahl.App; Regeln = ([System.Collections.Generic.List[object]]::new()); Verschachtelt = $false; Scanner = $false; Lesart = $null; LesartAndere = $null }
                if ($lesarten.Count -gt 1) {
                    $andere = [System.Collections.Generic.List[string]]::new()
                    foreach ($les in $lesarten) { if (-not [string]::Equals([string]$les.Lesart, [string]$wahl.Lesart, [System.StringComparison]::Ordinal)) { $andere.Add([string]$les.Text) } }
                    $apps[$schl].Lesart = [string]$wahl.Lesart; $apps[$schl].LesartAndere = ($andere -join ' | ')
                }
                $reihe.Add($schl)
            }
            $apps[$schl].Regeln.Add($w)
            if ($wahl.Verschachtelt) { $apps[$schl].Verschachtelt = $true }
            if ([string]::Equals([string]$wahl.Lesart, 'Prozess', [System.StringComparison]::Ordinal)) { $apps[$schl].Scanner = $true }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B7 Firewall (Regeln)' -Fehler $_ }
    }
    $anzahl = 0
    foreach ($schl in $reihe) {
        if ($anzahl -ge $Max) { Write-WaechterStatus -Typ Detail ('Firewall: weitere Regeln nicht einzeln gemeldet (max. ' + $Max + ').'); break }
        try {
            $e = $apps[$schl]; $erste = $e.Regeln[0]
            if (-not $urteile.ContainsKey($schl)) { $urteile[$schl] = Get-SystemFirewallUrteil -Kontext $Kontext -App $e.Pfad }
            $u = $urteile[$schl]
            if ($null -eq $u) { continue }
            $regelName = Get-SystemRegelFeld ([string]$erste.Wert) 'Name'; if (-not $regelName) { $regelName = [string]$erste.Name }
            $s = [string]$u.Schwere; $titel = [string]$u.Titel; $text = [string]$u.Text; $ind = [string[]]@($u.Indikatoren)
            $daten = @{}; foreach ($dk in @($u.Daten.Keys)) { $daten[$dk] = $u.Daten[$dk] }
            $daten.Hinweis = [string]$e.Regeln.Count + ' Regel(n), z.B. "' + $regelName + '"'
            if ($u.Grund) { $daten.Hinweis = [string]$daten.Hinweis + '; ' + [string]$u.Grund }
            if ($null -ne $e.Lesart) { $daten.Lesart = [string]$e.Lesart; $daten.LesartAndere = [string]$e.LesartAndere }
            if ($e.Verschachtelt) {
                $ind = @($ind) + @('verschachtelte-variable'); $s = Get-WaechterMaxSchwere @($s, 'Mittel')
                $text += ' Der Programmpfad der Regel enthaelt eine Umgebungsvariable, deren Wert wieder eine Variable enthaelt. Windows ersetzt nur einmal; der Pfad kann so anders aussehen, als die Datei wirklich liegt.'
            }
            if ($e.Scanner) { $text += ' Diese Bewertung nutzt die Umgebungsvariablen deines Benutzerkontos. Windows selbst setzt bei Firewall-Regeln die Werte des Systemkontos ein.' }
            if ($e.Regeln.Count -gt 1) { $text += (' Betroffen: ' + $e.Regeln.Count + ' Regeln.') }
            New-WaechterFund -Modul System -Kategorie 'Firewall' -Schwere $s -Titel $titel -Beschreibung $text -Ort $ps -Name ([string]$erste.Name) -Wert ([string]$erste.Wert) `
                -Indikatoren $ind -Daten $daten -Empfehlung ('Regel loeschen, wenn Sie das Programm nicht (mehr) nutzen: ' + $klick + 'Erweiterte Einstellungen > Eingehende Regeln > "' + $regelName + '" > Loeschen.')
            $anzahl++
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B7 Firewall (Regeln)' -Fehler $_ }
    }
}

function Get-SystemJsonDatei {
    param([Parameter(Mandatory = $true)][string]$Pfad, [long]$MaxBytes = 8MB)
    $erg = @{ Daten = $null; Da = $false; Fehler = $false; Grund = ''; Gesperrt = $false; Netz = $false }
    if ([string]::IsNullOrWhiteSpace($Pfad) -or (Test-WaechterAusgeschlossen -Pfad $Pfad)) { return $erg }
    $zug = Get-SystemZugriff $Pfad
    if (-not $zug.Ok) { $erg.Gesperrt = $true; $erg.Grund = [string]$zug.Grund; $erg.Netz = [bool]$zug.IstNetzwerk; return $erg }
    $p = $Pfad; if ($zug.Normiert) { $p = [string]$zug.Normiert }
    if (-not $zug.Existiert -or -not [System.IO.File]::Exists($p)) { return $erg }
    if ($zug.NurOnline) { $erg.Gesperrt = $true; $erg.Grund = [string]$script:WaechterNurOnlineGrund; return $erg }
    $t = Read-WaechterTextDatei -Pfad $p -MaxBytes $MaxBytes
    $erg.Da = $true
    if ($null -eq $t.Text) {
        $erg.Fehler = $true
        if ($t.ZuGross) { $erg.Grund = 'Datei zu gross (' + [Math]::Round([double]$t.Groesse / 1MB, 1) + ' MB)' }
        elseif ($t.Grund) { $erg.Grund = [string]$t.Grund }
        elseif ($t.Fehler) { $erg.Grund = 'nicht lesbar: ' + [string]$t.Fehler }
        else { $erg.Grund = 'nicht lesbar' }
        return $erg
    }
    if ([string]::IsNullOrWhiteSpace($t.Text)) { $erg.Fehler = $true; $erg.Grund = 'Datei ist leer'; return $erg }
    try { $erg.Daten = Get-SystemJsonObjekt -Text $t.Text }
    catch {
        $erg.Fehler = $true
        if (Test-WaechterZeitlimitFehler $_) { $erg.Grund = 'die Auswertung dauerte zu lange (Zeitlimit abgelaufen)' }
        else {
            $m = [string]$_.Exception.Message; if ($m.Length -gt 160) { $m = $m.Substring(0, 160) }
            $erg.Grund = 'kein gueltiges JSON (' + $m + ')'
        }
    }
    return $erg
}

function Get-SystemJsonParser {
    if ($script:SystemJsonParserGeprueft) { return $script:SystemJsonParser }
    $script:SystemJsonParserGeprueft = $true
    try {
        Add-Type -AssemblyName System.Web.Extensions -ErrorAction Stop
        $p = New-Object System.Web.Script.Serialization.JavaScriptSerializer
        $p.MaxJsonLength = [int]::MaxValue
        $p.RecursionLimit = 256
        $script:SystemJsonParser = $p
    } catch { $script:SystemJsonParser = $null }
    return $script:SystemJsonParser
}

function Get-SystemJsonObjekt {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text)
    $p = Get-SystemJsonParser
    if ($null -eq $p) { throw 'JSON-Leser (System.Web.Extensions) nicht verfuegbar' }
    try { return , $p.DeserializeObject($Text) }
    catch {
        $fehler = $_
        $re = (Get-SystemKonstanten).JsonLocker
        $ersatz = $re.Replace($re.Replace($Text, '$1'), '$1')
        if ([string]::Equals($ersatz, $Text, [System.StringComparison]::Ordinal)) { throw $fehler }
        return , $p.DeserializeObject($ersatz)
    }
}

function Get-SystemJsonWert {
    param([AllowNull()][object]$Objekt, [Parameter(Mandatory = $true)][string[]]$Schluessel)
    $o = $Objekt
    foreach ($s in $Schluessel) {
        if ($null -eq $o -or -not ($o -is [System.Collections.Generic.IDictionary[string, object]])) { return $null }
        $v = $null
        if (-not $o.TryGetValue($s, [ref]$v)) { return $null }
        $o = $v
    }
    return , $o
}

function Get-SystemJsonListe {
    param([AllowNull()][object]$Wert)
    if ($null -eq $Wert) { return , ([object[]]@()) }
    if ($Wert -is [object[]]) { return , $Wert }
    if ($Wert -is [System.Collections.IList] -and -not ($Wert -is [string])) {
        $l = [System.Collections.Generic.List[object]]::new()
        foreach ($x in $Wert) { $l.Add($x) }
        return , $l.ToArray()
    }
    return , ([object[]]@($Wert))
}

function Get-SystemJsonText {
    param([AllowNull()][object]$Wert)
    if ($Wert -is [string]) { return $Wert }
    return ''
}

function Find-SystemJsonFehler {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][string]$Was,
        [AllowNull()][string]$Grund, [string]$Quelle = 'Browser', [switch]$NichtGeoeffnet, [switch]$Netz)
    if (Test-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $Pfad -Schwere 'Mittel') { return }
    [void](Register-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $Pfad -Schwere 'Mittel')
    $name = $Pfad.Substring($Pfad.LastIndexOf([char]'\') + 1)
    $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('nicht-auswertbar')
    if ($NichtGeoeffnet) {
        $ind.Add('nicht-geprueft'); if ($Netz) { $ind.Add('netzwerkpfad') }
        $titel = $Was + ' nicht geprueft: ' + (ConvertTo-WaechterAnzeigeText $name)
        $text = 'Die Datei ' + (ConvertTo-WaechterAnzeigeText $Pfad) + ' (' + $Was + ') wurde nicht geoeffnet: ' + [string]$Grund + '. Damit konnte der Waechter die Einstellungen darin nicht pruefen. '
        if ($Netz) { $text += 'Normal liegt diese Datei direkt im Profilordner. Zeigt sie auf einen fremden Rechner, kann dieser die Einstellungen jederzeit austauschen; schon das Oeffnen koennte Ihre Windows-Anmeldung an ihn senden.' }
        else { $text += 'Normal liegt diese Datei direkt und vollstaendig auf dem PC. Ein Verweis an einen anderen Ort oder eine nur online gespeicherte Datei ist ungewoehnlich.' }
        $empf = 'Im Explorer pruefen, warum die Datei auf einen anderen Ort verweist bzw. nur online liegt (z.B. Profil in einem synchronisierten Ordner). Den Browser schliessen und den Scan wiederholen; bleibt der Fund, die Erweiterungen und Richtlinien im Browser selbst pruefen.'
    } else {
        $titel = $Was + ' nicht auswertbar: ' + (ConvertTo-WaechterAnzeigeText $name)
        $text = 'Die Datei ' + (ConvertTo-WaechterAnzeigeText $Pfad) + ' (' + $Was + ') liess sich nicht auswerten: ' + [string]$Grund + '. Damit konnte der Waechter die Einstellungen darin nicht pruefen. Meist ist das harmlos (z.B. Datei gerade in Bearbeitung), eine absichtlich unlesbar gemachte Datei kann aber Manipulationen verbergen.'
        $empf = 'Den Browser schliessen und den Scan wiederholen. Bleibt der Fund, die Erweiterungen im Browser selbst pruefen (Erweiterungsseite) und unbekannte entfernen.'
    }
    New-WaechterFund -Modul System -Kategorie 'Browser-Manipulation' -Schwere 'Mittel' -Titel $titel -Beschreibung $text `
        -Ort $Pfad -Name $name -Wert '' -Indikatoren $ind.ToArray() -Daten @{ Quelle = $Quelle; Hinweis = [string]$Grund } -Empfehlung $empf
}

function Find-SystemBrowserRichtlinien {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string[]]$Schluessel)
    $k = Get-SystemKonstanten
    if ($null -eq $Schluessel) {
        $l = [System.Collections.Generic.List[string]]::new()
        foreach ($h in @('HKCU:\Software\Policies\', 'HKLM:\SOFTWARE\Policies\')) { foreach ($b in @('Google\Chrome', 'Microsoft\Edge', 'BraveSoftware\Brave')) { $l.Add($h + $b) } }
        $Schluessel = $l.ToArray()
    }
    foreach ($s in $Schluessel) {
        try {
            if (-not (Test-WaechterRegistrySchluessel -Pfad $s)) { continue }
            $browser = 'Browser'
            if ($s -match '(?i)\\Chrome$') { $browser = 'Google Chrome' } elseif ($s -match '(?i)\\Edge$') { $browser = 'Microsoft Edge' } elseif ($s -match '(?i)\\Brave$') { $browser = 'Brave' }
            $psBasis = ConvertTo-WaechterPsRegPfad $s
            $quelle = 'HKCU'; if ($psBasis -match '^(?i)HKLM:') { $quelle = 'HKLM' }
            $liste = [System.Collections.Generic.List[object]]::new()
            $forceSchl = ConvertTo-WaechterPsRegPfad ($s + '\ExtensionInstallForcelist')
            foreach ($w in @(Get-WaechterRegistryWerte -Pfad ($s + '\ExtensionInstallForcelist'))) {
                $wert = [string]$w.Wert; if ([string]::IsNullOrWhiteSpace($wert)) { continue }
                $teile = $wert.Split(';'); $id = $teile[0].Trim($script:WaechterAsciiLeerraum)
                $txt = 'Eine Richtlinie zwingt ' + $browser + ', die Erweiterung ' + $id + ' zu installieren. Sie laesst sich dann weder entfernen noch abschalten. Schadsoftware nutzt das fuer Erweiterungen, die Passwoerter, Cookies und Krypto-Wallets auslesen.'
                if ($teile.Count -gt 1) {
                    $quelleUrl = $teile[1].Trim($script:WaechterAsciiLeerraum)
                    if (-not $k.StoreUpdate.IsMatch($quelleUrl)) { $txt += (' Die Erweiterung kommt nicht aus dem offiziellen Web Store (' + (ConvertTo-WaechterAnzeigeText $quelleUrl) + ').') }
                }
                $liste.Add(@{ Schluessel = $forceSchl; W = $w; Schwere = 'Hoch'; Titel = ($browser + ': Erweiterung wird per Richtlinie erzwungen (' + $id + ')'); Text = $txt; Ind = 'erweiterung-erzwungen' })
            }
            $startSchl = ConvertTo-WaechterPsRegPfad ($s + '\RestoreOnStartupURLs')
            foreach ($w in @(Get-WaechterRegistryWerte -Pfad ($s + '\RestoreOnStartupURLs'))) {
                if ([string]::IsNullOrWhiteSpace([string]$w.Wert)) { continue }
                $liste.Add(@{ Schluessel = $startSchl; W = $w; Schwere = 'Mittel'; Titel = ($browser + ': Startseite wird per Richtlinie erzwungen'); Ind = 'browser-richtlinie'
                        Text = ('Beim Start oeffnet ' + $browser + ' immer ' + (ConvertTo-WaechterAnzeigeText ([string]$w.Wert)) + '. Das laesst sich in den Einstellungen nicht aendern - typisch fuer Adware und Browser-Hijacker.') })
            }
            foreach ($w in @(Get-WaechterRegistryWerte -Pfad $s)) {
                $n = [string]$w.Name; $wert = [string]$w.Wert
                if ($k.BrowserRichtlinie.IsMatch($n) -and -not [string]::IsNullOrWhiteSpace($wert)) {
                    $was = 'die Startseite'
                    if ($n -match '^Proxy') { $was = 'den Proxy' } elseif ($n -match '^DefaultSearch') { $was = 'die Suchmaschine' }
                    $liste.Add(@{ Schluessel = $psBasis; W = $w; Schwere = 'Mittel'; Titel = ($browser + ': Richtlinie legt ' + $was + ' fest (' + $n + ')'); Ind = 'browser-richtlinie'
                            Text = ('Eine Richtlinie legt ' + $was + ' fest: ' + $n + ' = ' + (ConvertTo-WaechterAnzeigeText $wert) + '. Browser-Hijacker leiten so Suchanfragen und Seitenaufrufe ueber eigene Server (Werbung, Datensammlung, Mitlesen).') })
                } elseif ((Get-SystemGleich $n 'ProxyMode') -and -not $k.ProxyModusHarmlos.Contains($wert.Trim($script:WaechterAsciiLeerraum))) {
                    $liste.Add(@{ Schluessel = $psBasis; W = $w; Schwere = 'Mittel'; Titel = ($browser + ': Proxy per Richtlinie erzwungen'); Ind = 'browser-richtlinie'
                            Text = ('Eine Richtlinie zwingt den Browser in den Proxy-Modus "' + (ConvertTo-WaechterAnzeigeText $wert) + '". Damit kann der Verkehr ueber einen fremden Server laufen und mitgelesen werden.') })
                } elseif ((Get-SystemGleich $n 'ExtensionSettings') -and $wert -match '(?i)"installation_mode"\s*:\s*"(?:force|normal)_installed"') {
                    $liste.Add(@{ Schluessel = $psBasis; W = $w; Schwere = 'Hoch'; Titel = ($browser + ': Erweiterungen werden per Richtlinie erzwungen (ExtensionSettings)'); Ind = 'erweiterung-erzwungen'
                            Text = 'Die Richtlinie ExtensionSettings installiert Erweiterungen zwangsweise. Sie lassen sich dann weder entfernen noch abschalten - ein Weg, auf dem Schadsoftware Erweiterungen zum Auslesen von Passwoertern und Cookies einschleust.' })
                } elseif ((Get-SystemGleich $n 'CommandLineFlagSecurityWarningsEnabled') -and (Get-SystemZahl $wert) -eq 0) {
                    $liste.Add(@{ Schluessel = $psBasis; W = $w; Schwere = 'Mittel'; Titel = ($browser + ': Warnungen bei gefaehrlichen Startparametern abgeschaltet'); Ind = 'browser-warnung-aus'
                            Text = 'Der Browser warnt nicht mehr, wenn er mit gefaehrlichen Startparametern (z.B. --load-extension) gestartet wird. Schadsoftware schaltet die Warnung ab, um heimlich Erweiterungen zu laden.' })
                } elseif ((Get-SystemGleich $n 'DeveloperToolsAvailability') -and (Get-SystemZahl $wert) -eq 2) {
                    $liste.Add(@{ Schluessel = $psBasis; W = $w; Schwere = 'Mittel'; Titel = ($browser + ': Entwicklertools per Richtlinie gesperrt'); Ind = 'browser-richtlinie'
                            Text = 'Die Entwicklertools sind per Richtlinie gesperrt. Schaedliche Erweiterungen sperren sie, damit niemand ihr Treiben untersuchen kann (Jugendschutz-Software tut das manchmal auch).' })
                }
            }
            foreach ($e in $liste) {
                try {
                    $w = $e.W
                    New-WaechterFund -Modul System -Kategorie 'Browser-Manipulation' -Schwere $e.Schwere -Titel $e.Titel -Beschreibung $e.Text -Ort $e.Schluessel `
                        -Name ([string]$w.Name) -Wert ([string]$w.Wert) -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $e.Schluessel -Name ([string]$w.Name)) `
                        -Indikatoren @($e.Ind) -Daten @{ WertHash = (Get-WaechterHash ([string]$w.Wert)); Quelle = $quelle } `
                        -Empfehlung 'Richtlinienwert entfernen (Aktion ausfuehren; bei HKLM braucht das Adminrechte) und den Browser neu starten. Unter chrome://policy (bzw. edge://policy, brave://policy) sehen Sie alle aktiven Richtlinien.'
                } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B8 Browser-Richtlinien' -Fehler $_ }
            }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B8 Browser-Richtlinien' -Fehler $_ }
    }
}

function Find-SystemFirefoxRichtlinien {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string[]]$Dateien, [string[]]$Schluessel)
    if ($null -eq $Dateien) {
        $l = [System.Collections.Generic.List[string]]::new()
        foreach ($art in @('Programme', 'Programme86')) {
            $pf = Get-SystemBekannterOrdner -Art $art
            if ($pf) { $d = [System.IO.Path]::Combine($pf, 'Mozilla Firefox\distribution\policies.json'); if (-not $l.Contains($d)) { $l.Add($d) } }
        }
        $Dateien = $l.ToArray()
    }
    if ($null -eq $Schluessel) { $Schluessel = @('HKCU:\Software\Policies\Mozilla\Firefox', 'HKLM:\SOFTWARE\Policies\Mozilla\Firefox') }
    foreach ($d in $Dateien) {
        try {
            $jd = Get-SystemJsonDatei -Pfad $d -MaxBytes 8MB
            if ($jd.Fehler) { Find-SystemJsonFehler -Kontext $Kontext -Pfad $d -Was 'Firefox-Richtlinien (policies.json)' -Grund $jd.Grund -Quelle 'Firefox'; continue }
            if ($jd.Gesperrt) { Find-SystemJsonFehler -Kontext $Kontext -Pfad $d -Was 'Firefox-Richtlinien (policies.json)' -Grund $jd.Grund -Quelle 'Firefox' -NichtGeoeffnet -Netz:$jd.Netz; continue }
            $pol = Get-SystemJsonWert $jd.Daten @('policies')
            if ($null -eq $pol) { continue }
            $erzwungen = [System.Collections.Generic.List[string]]::new()
            foreach ($x in (Get-SystemJsonListe (Get-SystemJsonWert $pol @('Extensions', 'Install')))) { $xt = Get-SystemJsonText $x; if ($xt) { $erzwungen.Add($xt) } }
            $es = Get-SystemJsonWert $pol @('ExtensionSettings')
            if ($es -is [System.Collections.Generic.IDictionary[string, object]]) {
                foreach ($p in $es.GetEnumerator()) {
                    $modus = Get-SystemJsonText (Get-SystemJsonWert $p.Value @('installation_mode'))
                    if ($modus -cmatch '^(?:force|normal)_installed\z') { $erzwungen.Add(($p.Key + ' ' + (Get-SystemJsonText (Get-SystemJsonWert $p.Value @('install_url')))).Trim()) }
                }
            }
            if ($erzwungen.Count -eq 0) { continue }
            $da = Get-SystemDateiAktion -Pfad $d -Signatur $null
            $daten = @{ Quelle = 'Firefox' }; if ($da.DateiHash) { $daten.DateiHash = $da.DateiHash }
            [void](Register-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $d -Schwere 'Hoch')
            New-WaechterFund -Modul System -Kategorie 'Browser-Manipulation' -Schwere 'Hoch' -Titel 'Firefox: Erweiterungen werden per Richtlinie erzwungen (policies.json)' `
                -Beschreibung ('Die Datei ' + $d + ' zwingt Firefox, Erweiterungen zu installieren: ' + (ConvertTo-WaechterAnzeigeText ($erzwungen -join ', ')) + '. Sie lassen sich dann nicht entfernen - ein Weg, auf dem Schadsoftware Erweiterungen zum Auslesen von Passwoertern und Cookies einschleust.') `
                -Ort $d -Name 'policies.json' -Wert ($erzwungen -join ' | ') -Aktion $da.Aktion -Indikatoren @('erweiterung-erzwungen') -Daten $daten `
                -Empfehlung 'Datei in Quarantaene verschieben (braucht Adminrechte) und Firefox neu starten. Unter about:policies sehen Sie alle aktiven Richtlinien.'
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B8 Firefox-Richtlinien' -Fehler $_ }
    }
    foreach ($s in $Schluessel) {
        $ks = $s + '\Extensions\Install'
        $ps = ConvertTo-WaechterPsRegPfad $ks
        $quelle = 'HKCU'; if ($ps -match '^(?i)HKLM:') { $quelle = 'HKLM' }
        foreach ($w in @(Get-WaechterRegistryWerte -Pfad $ks)) {
            try {
                if ([string]::IsNullOrWhiteSpace([string]$w.Wert)) { continue }
                New-WaechterFund -Modul System -Kategorie 'Browser-Manipulation' -Schwere 'Hoch' -Titel 'Firefox: Erweiterung wird per Richtlinie erzwungen' `
                    -Beschreibung ('Eine Richtlinie zwingt Firefox, die Erweiterung ' + $w.Wert + ' zu installieren. Sie laesst sich dann nicht entfernen - ein Weg, auf dem Schadsoftware Erweiterungen zum Auslesen von Passwoertern und Cookies einschleust.') `
                    -Ort $ps -Name ([string]$w.Name) -Wert ([string]$w.Wert) -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $ps -Name ([string]$w.Name)) `
                    -Indikatoren @('erweiterung-erzwungen') -Daten @{ WertHash = (Get-WaechterHash ([string]$w.Wert)); Quelle = $quelle } `
                    -Empfehlung 'Richtlinienwert entfernen (Aktion ausfuehren; bei HKLM braucht das Adminrechte) und Firefox neu starten.'
            } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B8 Firefox-Richtlinien' -Fehler $_ }
        }
    }
}

function Get-SystemVerknuepfungsOrdner {
    $liste = [System.Collections.Generic.List[object]]::new()
    $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $kand = [System.Collections.Generic.List[object]]::new()
    foreach ($n in @(@('Desktop', 1), @('CommonDesktopDirectory', 1), @('Programs', 2), @('CommonPrograms', 2))) {
        foreach ($p in (Get-SystemOrdnerBeide -Art ([string]$n[0]))) { $kand.Add(@{ Pfad = $p; Tiefe = [int]$n[1] }) }
    }
    foreach ($ad in (Get-SystemOrdnerBeide -Art ApplicationData)) { $kand.Add(@{ Pfad = [System.IO.Path]::Combine($ad, 'Microsoft\Internet Explorer\Quick Launch'); Tiefe = 3 }) }
    foreach ($e in $kand) {
        $p = ConvertTo-WaechterNormPfad ([string]$e.Pfad) -OhneUmgebung
        if (-not $p) { continue }
        $np = Get-SystemZugriff $p
        if (-not $np.Ok) { Write-WaechterStatus -Typ Warnung ('Ordner ausgelassen: ' + (ConvertTo-WaechterAnzeigeText $p) + ' (' + [string]$np.Grund + ')'); continue }
        if ($np.Existiert -and [System.IO.Directory]::Exists($p) -and $gesehen.Add($p)) { $liste.Add([pscustomobject]@{ Pfad = $p; Tiefe = $e.Tiefe }) }
    }
    return , $liste.ToArray()
}

function Find-SystemBrowserVerknuepfungen {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [object[]]$Ordner)
    $k = Get-SystemKonstanten
    if ($null -eq $Ordner) { $Ordner = Get-SystemVerknuepfungsOrdner }
    $dateien = [System.Collections.Generic.List[System.IO.FileInfo]]::new()
    foreach ($o in $Ordner) {
        $r = Get-WaechterDateien -Wurzeln @([string]$o.Pfad) -Erweiterungen @('.lnk') -MaxTiefe ([int]$o.Tiefe) -MaxDateien 2000
        foreach ($f in $r.Dateien) { $dateien.Add($f) }
        Find-SystemMehrdeutigeEintraege -Kontext $Kontext -Ergebnis $r -Pruefung 'B8 Browser-Verknuepfungen'
    }
    if ($dateien.Count -eq 0) { return }
    $shell = $null
    try { $shell = New-Object -ComObject WScript.Shell } catch { Write-WaechterStatus -Typ Warnung ('B8 Browser-Verknuepfungen: nicht geprueft, WScript.Shell nicht verfuegbar: ' + $_.Exception.Message); return }
    try {
        $gesehen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($f in $dateien) {
            try {
                if (-not $gesehen.Add($f.FullName)) { continue }
                if (-not (Get-SystemDarfLesen $f.FullName)) { continue }
                $l = $shell.CreateShortcut($f.FullName)
                $ziel = [string]$l.TargetPath; $arg = [string]$l.Arguments
                if ([string]::IsNullOrEmpty($ziel)) { continue }
                $istBrowser = ($k.BrowserName.IsMatch([System.IO.Path]::GetFileName($ziel)) -or $k.BrowserName.IsMatch([System.IO.Path]::GetFileNameWithoutExtension($f.Name)))
                if (-not $istBrowser) { continue }
                $grund = $null; $ind = [System.Collections.Generic.List[string]]::new()
                if ($arg -and $k.BrowserSchalter.IsMatch($arg)) {
                    $grund = 'Die Verknuepfung startet den Browser mit dem Zusatz "' + (Get-WaechterKurztext $arg 200) + '". '
                    if ($arg -match '(?i)--load-extension|--disable-extensions-except') { $grund += 'Damit wird eine Erweiterung aus einem Ordner auf dem PC geladen - ungeprueft und ohne Sicherheitswarnung.'; $ind.Add('browser-erweiterung-geladen') }
                    elseif ($arg -match '(?i)--remote-debugging') { $grund += 'Damit kann ein anderes Programm den Browser fernsteuern und z.B. Cookies und Passwoerter auslesen.'; $ind.Add('browser-fernsteuerung') }
                    else { $grund += 'Damit oeffnet sich bei jedem Start eine vorgegebene Seite - typisch fuer Adware und Browser-Hijacker.'; $ind.Add('browser-start-url') }
                }
                $zielN = ConvertTo-WaechterNormPfad $ziel -OhneUmgebung
                $zielNetz = ($zielN -and (Test-WaechterNetzwerkPfad -Pfad $zielN))
                if ($null -eq $grund -and $zielNetz) {
                    $grund = 'Die Verknuepfung sieht aus wie ein Browser, startet aber ein Programm von einem Netzwerkpfad: ' + (ConvertTo-WaechterAnzeigeText $zielN) + ' (' + $k.NetzGrund + '). Echte Browser sind auf dem PC installiert.'
                    $ind.Add('netzwerkpfad')
                }
                if ($null -eq $grund -and $zielN -and (Test-WaechterBenutzerPfad $zielN) -and (Get-SystemDateiDa $zielN)) {
                    $sig = Get-SystemProzessSignatur -Kontext $Kontext -Pfad $zielN
                    if (-not $sig.IstGueltig) {
                        $grund = 'Die Verknuepfung sieht aus wie ein Browser, startet aber ' + (ConvertTo-WaechterAnzeigeText $zielN) + ' (' + (Get-SystemSignaturText $sig) + '). Echte Browser sind gueltig signiert.'
                        $ind.Add('browser-ziel-unsigniert')
                    }
                }
                if ($null -eq $grund) { continue }
                $da = Get-SystemDateiAktion -Pfad $f.FullName -Signatur $null
                $daten = @{ Ziel = [string]$zielN; ZielExistiert = [bool]($zielN -and -not $zielNetz -and (Get-SystemDateiDa $zielN)); Aenderungszeit = (Get-SystemZeitText $f.LastWriteTime) }
                if ($da.DateiHash) { $daten.DateiHash = $da.DateiHash }
                [void](Register-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $f.FullName -Schwere 'Hoch')
                New-WaechterFund -Modul System -Kategorie 'Browser-Manipulation' -Schwere 'Hoch' -Titel ('Manipulierte Browser-Verknuepfung: ' + $f.Name) `
                    -Beschreibung ($grund + ' Ort: ' + $f.FullName + '.') -Ort $f.FullName -Name $f.Name -Wert (('"' + $ziel + '" ' + $arg).Trim()) `
                    -Aktion $da.Aktion -Indikatoren $ind.ToArray() -Daten $daten `
                    -Empfehlung 'Verknuepfung in Quarantaene verschieben und den Browser neu anheften (Startmenue > Browser > Rechtsklick > An Taskleiste anheften).'
            } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B8 Browser-Verknuepfungen' -Fehler $_ }
        }
    } finally { try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($shell) } catch { } }
}

function Get-SystemErweiterungsRechte {
    param([AllowNull()][object]$Manifest, [AllowNull()][object]$Erteilt)
    $k = Get-SystemKonstanten
    $alle = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $hosts = [System.Collections.Generic.List[string]]::new()
    if ($null -ne $Manifest) {
        foreach ($p in (Get-SystemJsonListe (Get-SystemJsonWert $Manifest @('permissions')))) { if ($p -is [string]) { [void]$alle.Add($p) } }
        foreach ($p in (Get-SystemJsonListe (Get-SystemJsonWert $Manifest @('host_permissions')))) { if ($p -is [string]) { $hosts.Add($p) } }
        foreach ($cs in (Get-SystemJsonListe (Get-SystemJsonWert $Manifest @('content_scripts')))) {
            foreach ($m in (Get-SystemJsonListe (Get-SystemJsonWert $cs @('matches')))) { if ($m -is [string]) { $hosts.Add($m) } }
        }
    }
    if ($null -ne $Erteilt) {
        foreach ($p in (Get-SystemJsonListe (Get-SystemJsonWert $Erteilt @('api')))) { if ($p -is [string]) { [void]$alle.Add($p) } }
        foreach ($p in (Get-SystemJsonListe (Get-SystemJsonWert $Erteilt @('explicit_host')))) { if ($p -is [string]) { $hosts.Add($p) } }
        foreach ($p in (Get-SystemJsonListe (Get-SystemJsonWert $Erteilt @('scriptable_host')))) { if ($p -is [string]) { $hosts.Add($p) } }
    }
    foreach ($p in $alle) { if ($p.IndexOf('://', [System.StringComparison]::Ordinal) -ge 0 -or [string]::Equals($p, '<all_urls>', [System.StringComparison]::Ordinal)) { $hosts.Add($p) } }
    $breit = $false
    foreach ($h in $hosts) { if ($k.BreitHost.IsMatch($h)) { $breit = $true; break } }
    $stark = [System.Collections.Generic.List[string]]::new()
    foreach ($p in $alle) {
        if (($k.RechteStark.Contains($p) -or ($breit -and $k.RechteMitBreit.Contains($p))) -and -not $stark.Contains($p)) { $stark.Add($p) }
    }
    return @{ Breit = $breit; Stark = [string[]]$stark.ToArray() }
}

function Get-SystemErweiterungsName {
    param([AllowNull()][object]$Manifest, [AllowNull()][string]$Ordner)
    $name = Get-SystemJsonText (Get-SystemJsonWert $Manifest @('name'))
    $m = [regex]::Match($name, '^__MSG_(.+)__$', [System.Text.RegularExpressions.RegexOptions]::None, $script:WaechterRegexZeitlimit)
    if ($m.Success -and $Ordner) {
        $schluessel = $m.Groups[1].Value
        $sprachen = [System.Collections.Generic.List[string]]::new()
        $standard = Get-SystemJsonText (Get-SystemJsonWert $Manifest @('default_locale'))
        if ($standard -and $standard -match '^[A-Za-z]{2,3}(?:_[A-Za-z0-9]{2,8})?\z') { $sprachen.Add($standard) }
        foreach ($s in @('de', 'en', 'en_US')) { if (-not $sprachen.Contains($s)) { $sprachen.Add($s) } }
        foreach ($s in $sprachen) {
            $msgPfad = Get-SystemPfadKombiniert $Ordner ('_locales\' + $s + '\messages.json')
            if ($null -eq $msgPfad) { continue }
            $jd = Get-SystemJsonDatei -Pfad $msgPfad -MaxBytes 2MB
            if (-not ($jd.Daten -is [System.Collections.Generic.IDictionary[string, object]])) { continue }
            foreach ($p in $jd.Daten.GetEnumerator()) {
                if (-not (Get-SystemGleich ([string]$p.Key) $schluessel)) { continue }
                $text = Get-SystemJsonText (Get-SystemJsonWert $p.Value @('message'))
                if ($text) { return $text }
            }
        }
    }
    if ([string]::IsNullOrWhiteSpace($name)) { return $null }
    return $name
}

function Find-SystemErweiterungBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$ProfilPfad,
        [string]$Browser = 'Browser', [string]$Url = 'chrome://extensions')
    $k = Get-SystemKonstanten
    $einst = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::Ordinal)
    $reihe = [System.Collections.Generic.List[string]]::new()
    $quelleDatei = [System.Collections.Generic.Dictionary[string, string]]::new([System.StringComparer]::Ordinal)
    foreach ($datei in @('Secure Preferences', 'Preferences')) {
        $dPfad = [System.IO.Path]::Combine($ProfilPfad, $datei)
        $jd = Get-SystemJsonDatei -Pfad $dPfad
        if ($jd.Fehler) { Find-SystemJsonFehler -Kontext $Kontext -Pfad $dPfad -Was ($Browser + '-Einstellungen (' + $datei + ')') -Grund $jd.Grund -Quelle $Browser; continue }
        if ($jd.Gesperrt) { Find-SystemJsonFehler -Kontext $Kontext -Pfad $dPfad -Was ($Browser + '-Einstellungen (' + $datei + ')') -Grund $jd.Grund -Quelle $Browser -NichtGeoeffnet -Netz:$jd.Netz; continue }
        $settings = Get-SystemJsonWert $jd.Daten @('extensions', 'settings')
        if (-not ($settings -is [System.Collections.Generic.IDictionary[string, object]])) { continue }
        foreach ($p in $settings.GetEnumerator()) {
            $schl = [string]$p.Key
            if (-not $einst.ContainsKey($schl)) { $einst[$schl] = $p.Value; $reihe.Add($schl); $quelleDatei[$schl] = $datei }
        }
    }
    $profilName = [System.IO.Path]::GetFileName($ProfilPfad)
    $extOrdner = [System.IO.Path]::Combine($ProfilPfad, 'Extensions')
    foreach ($id in $reihe) {
        try {
            $v = $null
            if (-not $einst.TryGetValue($id, [ref]$v)) { continue }
            $idAnz = ConvertTo-WaechterAnzeigeText $id
            if (-not $k.ErweiterungsId.IsMatch($id)) {
                $u = Get-SystemUnsichtbar $id
                $ind0 = [System.Collections.Generic.List[string]]::new(); $ind0.Add('erweiterung-ungueltige-id')
                $zusatz = ''
                if ($u.Count -gt 0) { $ind0.Add('unsichtbare-zeichen'); $zusatz = ' Die Id enthaelt unsichtbare Zeichen (' + ($u -join ', ') + ') und sieht dadurch aus wie die Id "' + (Get-SystemOhneUnsichtbar $id) + '".' }
                New-WaechterFund -Modul System -Kategorie 'Browser-Manipulation' -Schwere 'Mittel' -Titel ($Browser + ': Erweiterungs-Eintrag mit ungueltiger Id: ' + $idAnz) `
                    -Beschreibung ('In den Einstellungen von ' + $Browser + ' (Profil ' + $profilName + ', Datei ' + $quelleDatei[$id] + ') steht ein Erweiterungs-Eintrag mit der Id "' + $idAnz + '". Echte Erweiterungs-Ids bestehen aus genau 32 Buchstaben von a bis p. So ein Eintrag entsteht nicht durch den Browser, sondern durch Manipulation der Einstellungsdatei, z.B. um eine echte Erweiterung vor Pruefprogrammen zu verstecken.' + $zusatz) `
                    -Ort ([System.IO.Path]::Combine($ProfilPfad, $quelleDatei[$id])) -Name $id -Wert '' -Indikatoren $ind0.ToArray() -Daten @{ Quelle = $Browser; Hinweis = ('Profil ' + $profilName) } `
                    -Empfehlung ('Unter ' + $Url + ' alle Erweiterungen pruefen und unbekannte entfernen. Danach einen vollstaendigen Virenscan starten.')
                continue
            }
            if (-not ($v -is [System.Collections.Generic.IDictionary[string, object]])) { continue }
            $locRoh = Get-SystemJsonWert $v @('location')
            $loc = $null
            if ($locRoh -is [int] -or $locRoh -is [long] -or $locRoh -is [decimal] -or $locRoh -is [double]) { $loc = Get-SystemZahl $locRoh }
            if ($loc -eq 5 -or $loc -eq 10) { continue }
            $relPfad = Get-SystemJsonText (Get-SystemJsonWert $v @('path'))
            $ordner = $null; $basisOrdner = [System.IO.Path]::Combine($extOrdner, $id); $netzOrdner = $false; $pfadGrund = ''
            if ($relPfad) {
                if (Test-WaechterNetzwerkPfad -Pfad $relPfad) { $ordner = $relPfad; $basisOrdner = $relPfad; $netzOrdner = $true }
                elseif ($relPfad.IndexOfAny([System.IO.Path]::GetInvalidPathChars()) -ge 0) { $pfadGrund = 'Pfad mit Zeichen, die Windows in Namen nicht erlaubt' }
                elseif ([System.IO.Path]::IsPathRooted($relPfad)) { $ordner = ConvertTo-WaechterNormPfad $relPfad -OhneUmgebung; $basisOrdner = $ordner }
                else { $ordner = Get-SystemPfadKombiniert $extOrdner $relPfad }
            }
            $manifest = Get-SystemJsonWert $v @('manifest')
            $manifestGrund = $pfadGrund; $manifestNetz = $false; $mPfad = $null
            if (-not ($manifest -is [System.Collections.Generic.IDictionary[string, object]])) {
                $manifest = $null
                if ($ordner -and -not $netzOrdner) {
                    $mPfad = [System.IO.Path]::Combine($ordner, 'manifest.json')
                    $md = Get-SystemJsonDatei -Pfad $mPfad -MaxBytes 2MB
                    if ($md.Fehler) { Find-SystemJsonFehler -Kontext $Kontext -Pfad $mPfad -Was ('Erweiterung ' + $idAnz + ' (manifest.json)') -Grund $md.Grund -Quelle $Browser }
                    elseif ($md.Gesperrt) { $manifestGrund = $md.Grund; $manifestNetz = [bool]$md.Netz }
                    elseif ($md.Daten -is [System.Collections.Generic.IDictionary[string, object]]) { $manifest = $md.Daten }
                }
            }
            $rechte = Get-SystemErweiterungsRechte -Manifest $manifest -Erteilt (Get-SystemJsonWert $v @('active_permissions'))
            $update = Get-SystemJsonText (Get-SystemJsonWert $manifest @('update_url'))
            $fw = Get-SystemJsonWert $v @('from_webstore')
            $store = ((($fw -is [bool]) -and $fw) -or ($update -and $k.StoreUpdate.IsMatch($update)))
            $storeEingetragen = [bool]$store
            if ($loc -eq 4 -or $loc -eq 8 -or $netzOrdner -or $manifestNetz) { $store = $false }
            $stark = [string[]]$rechte.Stark
            if ($store -and $stark.Count -eq 0) {
                if ($manifestGrund -and $mPfad) { Find-SystemJsonFehler -Kontext $Kontext -Pfad $mPfad -Was ('Erweiterung ' + $idAnz + ' (manifest.json)') -Grund $manifestGrund -Quelle $Browser -NichtGeoeffnet -Netz:$manifestNetz }
                continue
            }
            if (-not $store -and $stark.Count -eq 0 -and -not $rechte.Breit -and -not $netzOrdner -and -not $manifestGrund) { continue }
            $name = Get-SystemErweiterungsName -Manifest $manifest -Ordner $(if ($netzOrdner) { $null } else { $ordner })
            if (-not $name) { $name = $id }
            $name = ConvertTo-WaechterAnzeigeText $name
            $rechteText = [System.Collections.Generic.List[string]]::new()
            if ($rechte.Breit) { $rechteText.Add('alle Webseiten') }
            foreach ($r in $stark) { $rechteText.Add($r) }
            if ($rechteText.Count -eq 0) { $rechteText.Add('unbekannt (Manifest nicht geprueft)') }
            $deaktiviert = ((Get-SystemZahl (Get-SystemJsonWert $v @('state'))) -eq 0)
            $dr = Get-SystemJsonWert $v @('disable_reasons')
            if ($null -ne $dr) {
                if ($dr -is [object[]] -or ($dr -is [System.Collections.IList] -and -not ($dr -is [string]))) { if ((Get-SystemJsonListe $dr).Count -gt 0) { $deaktiviert = $true } }
                elseif ((Get-SystemZahl $dr) -gt 0) { $deaktiviert = $true }
            }
            $ind = [System.Collections.Generic.List[string]]::new()
            if ($store) {
                $schwere = 'Info'; $ind.Add('erweiterung-starke-rechte')
                $titel = $Browser + ': Erweiterung mit weitreichenden Rechten: ' + $name
                $text = 'Die Erweiterung "' + $name + '" (Profil ' + $profilName + ') stammt aus dem offiziellen Web Store, hat aber weitreichende Rechte: ' + ($rechteText -join ', ') + '. Bei Werbeblockern, VPNs oder Passwort-Managern ist das normal. Pruefen Sie nur, ob Sie die Erweiterung kennen und noch brauchen.'
                $empf = 'Keine Aktion noetig, wenn Sie die Erweiterung kennen. Sonst unter ' + $Url + ' entfernen.'
            } else {
                $herkunft = 'nicht aus dem offiziellen Web Store installiert'
                if ($storeEingetragen) { $herkunft = 'als Web-Store-Erweiterung eingetragen, wird aber nicht aus dem Store geladen' }
                if ($loc -eq 4) { $herkunft = 'entpackt aus einem Ordner geladen (Entwicklermodus)' }
                elseif ($loc -eq 8) { $herkunft = 'per Startparameter (--load-extension) geladen' }
                elseif ($loc -eq 7 -or $loc -eq 9) { $herkunft = 'per Richtlinie aus einer fremden Quelle installiert' }
                elseif ($loc -eq 2 -or $loc -eq 3 -or $loc -eq 6) { $herkunft = 'von einem Programm auf dem PC eingetragen' }
                $schwere = 'Mittel'; if ($loc -eq 8) { $schwere = 'Hoch' }
                $ind.Add('erweiterung-fremde-quelle')
                $titel = $Browser + ': Erweiterung nicht aus dem Web Store: ' + $name
                $text = 'Die Erweiterung "' + $name + '" (Profil ' + $profilName + ') wurde ' + $herkunft + ' und hat Zugriff auf: ' + ($rechteText -join ', ') + '. Solche Erweiterungen prueft niemand; Schadsoftware installiert auf diesem Weg Erweiterungen, die Passwoerter, Cookies und Krypto-Wallets auslesen.'
                if ($update) { $text += (' Updates kommen von ' + (ConvertTo-WaechterAnzeigeText $update) + '.') }
                if ($netzOrdner) {
                    $schwere = 'Hoch'; $ind.Add('netzwerkpfad')
                    $text += (' Der Browser laedt sie von einem Netzwerkpfad (' + (ConvertTo-WaechterAnzeigeText $relPfad) + '; ' + $k.NetzGrund + '). Wer diesen Ort kontrolliert, kann den Code der Erweiterung jederzeit austauschen.')
                } elseif ($manifestNetz) {
                    $schwere = 'Hoch'; $ind.Add('netzwerkpfad'); $ind.Add('nicht-geprueft')
                    $text += (' Ihre Datei manifest.json zeigt auf einen Netzwerkpfad (' + $manifestGrund + '); der Browser laedt die Erweiterung damit aus dem Netz. Wer diesen Ort kontrolliert, kann den Code der Erweiterung jederzeit austauschen.')
                } elseif ($manifestGrund) { $ind.Add('nicht-geprueft'); $text += (' Die Erweiterungsdateien wurden nicht geprueft (' + $manifestGrund + ').') }
                $empf = 'Unter ' + $Url + ' pruefen, ob Sie die Erweiterung kennen. Wenn nicht: entfernen und danach die Passwoerter wichtiger Konten aendern.'
            }
            if ($deaktiviert) { $schwere = Step-WaechterSchwere -Schwere $schwere -Stufen -1 -Minimum 'Info'; $ind.Add('deaktiviert'); $text += ' Die Erweiterung ist derzeit deaktiviert.' }
            $hinweis = 'Profil ' + $profilName + ', Herkunft (location) ' + [string]$loc
            $version = Get-SystemJsonText (Get-SystemJsonWert $manifest @('version'))
            if ($version) { $hinweis += (', Version ' + (ConvertTo-WaechterAnzeigeText $version)) }
            New-WaechterFund -Modul System -Kategorie 'Browser-Manipulation' -Schwere $schwere -Titel $titel -Beschreibung $text -Ort $basisOrdner -Name $id -Wert $name `
                -Indikatoren $ind.ToArray() -Daten @{ Quelle = $Browser; Deaktiviert = [bool]$deaktiviert; Hinweis = $hinweis } -Empfehlung $empf
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B8 Browser-Erweiterungen' -Fehler $_ }
    }
}

function Get-SystemBrowserProfile {
    param([string]$Basis, [AllowNull()][psobject]$Kontext)
    $k = Get-SystemKonstanten
    $liste = [System.Collections.Generic.List[object]]::new()
    if (-not $Basis) { $Basis = Get-SystemBekannterOrdner -Art LocalAppData }
    if (-not $Basis) { return , $liste.ToArray() }
    foreach ($b in @(@('Google Chrome', 'Google\Chrome\User Data', 'chrome://extensions'), @('Microsoft Edge', 'Microsoft\Edge\User Data', 'edge://extensions'),
            @('Brave', 'BraveSoftware\Brave-Browser\User Data', 'brave://extensions'))) {
        $ud = [System.IO.Path]::Combine($Basis, $b[1])
        $np = Get-SystemZugriff $ud
        if (-not $np.Ok) { Write-WaechterStatus -Typ Warnung ('Browser-Profile ausgelassen: ' + (ConvertTo-WaechterAnzeigeText $ud) + ' (' + [string]$np.Grund + ')'); continue }
        if (-not $np.Existiert -or -not [System.IO.Directory]::Exists($ud)) { continue }
        try {
            foreach ($d in [System.IO.Directory]::EnumerateDirectories($ud)) {
                $n = [System.IO.Path]::GetFileName($d)
                if ($k.ProfilAuslassen.Contains($n)) { continue }
                $dp = Get-SystemZugriff $d
                if (-not $dp.Ok) { Write-WaechterStatus -Typ Warnung ('Browser-Profil ausgelassen: ' + (ConvertTo-WaechterAnzeigeText $d) + ' (' + [string]$dp.Grund + ')'); continue }
                if ((Get-SystemDateiDa ([System.IO.Path]::Combine($d, 'Secure Preferences'))) -or (Get-SystemDateiDa ([System.IO.Path]::Combine($d, 'Preferences')))) {
                    $liste.Add([pscustomobject]@{ Browser = $b[0]; Url = $b[2]; Pfad = $d })
                }
            }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung ('B8 Browser-Erweiterungen (Profile ' + $b[0] + ')') -Fehler $_ }
    }
    return , $liste.ToArray()
}

function Find-SystemErweiterungen {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    $profilListe = Get-SystemBrowserProfile -Kontext $Kontext
    foreach ($p in $profilListe) {
        try { Find-SystemErweiterungBewertung -Kontext $Kontext -ProfilPfad $p.Pfad -Browser $p.Browser -Url $p.Url }
        catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B8 Browser-Erweiterungen' -Fehler $_ }
    }
}

function Get-SystemDiscordOrdner {
    param([string]$Basis)
    $liste = [System.Collections.Generic.List[string]]::new()
    if (-not $Basis) { $Basis = Get-SystemBekannterOrdner -Art LocalAppData }
    if (-not $Basis) { return [string[]]$liste.ToArray() }
    foreach ($n in @('Discord', 'DiscordPTB', 'DiscordCanary', 'DiscordDevelopment', 'DiscordPhoenix')) {
        $p = [System.IO.Path]::Combine($Basis, $n)
        if (Get-SystemOrdnerDa $p) { $liste.Add($p) }
    }
    return [string[]]$liste.ToArray()
}

function Find-SystemDiscordIndex {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Pfad, [string]$Variante = 'Discord')
    $k = Get-SystemKonstanten
    if (-not (Get-SystemDarfLesen $Pfad) -or (Test-WaechterAusgeschlossen -Pfad $Pfad)) { return }
    $t = Read-WaechterTextDatei -Pfad $Pfad -MaxBytes 4MB
    if ($null -eq $t.Text) {
        $grund = 'nicht lesbar'
        if ($t.ZuGross) { $grund = 'Datei zu gross (' + [Math]::Round([double]$t.Groesse / 1MB, 1) + ' MB), normal ist eine einzige Zeile' }
        elseif ($t.Grund) { $grund = [string]$t.Grund } elseif ($t.Fehler) { $grund = 'nicht lesbar: ' + [string]$t.Fehler }
        Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B8 Discord-Injektion' -Fehler ((ConvertTo-WaechterAnzeigeText $Pfad) + ': ' + $grund)
        return
    }
    $zeilen = $t.Text.Split([char]"`n")
    $fremd = [System.Collections.Generic.List[int]]::new()
    $standardDa = $false; $erste = $null; $ausschnitt = ''
    for ($i = 0; $i -lt $zeilen.Length; $i++) {
        $z = $zeilen[$i].TrimEnd([char]"`r")
        if ($z.Trim($script:WaechterAsciiLeerraum).Length -eq 0) { continue }
        if ($k.DiscordStandard.IsMatch($z)) { $standardDa = $true; continue }
        $fremd.Add($i + 1)
        if ($null -eq $erste) { $erste = $i + 1; $ausschnitt = $z }
    }
    if ($fremd.Count -eq 0) { return }
    $gefahr = $k.DiscordGefahr.IsMatch($t.Text)
    $mod = $k.DiscordMod.IsMatch($t.Text)
    $b = Test-WaechterBefehl -Text $t.Text
    $ind = [System.Collections.Generic.List[string]]::new()
    $ind.Add('discord-injektion')
    foreach ($x in $b.Indikatoren) { if (-not $ind.Contains($x)) { $ind.Add($x) } }
    $schwere = 'Hoch'
    $text = 'Die Startdatei von ' + $Variante + ' (' + $Pfad + ') enthaelt fremden Programmcode (' + $fremd.Count + ' zusaetzliche Zeile(n)). Normal steht dort nur eine einzige Zeile. So schleusen Datendiebe Code in Discord ein, der bei jedem Start Ihren Anmelde-Token, Ihr Passwort und Zahlungsdaten mitliest.'
    if ($gefahr) {
        $schwere = 'Kritisch'; $ind.Add('discord-token-diebstahl')
        $text += ' Der Code enthaelt typische Merkmale von Token-Diebstahl (z.B. Webhooks, Abfangen von Anmeldungen).'
    } elseif ($mod -and $b.Punkte -lt 25) {
        $schwere = 'Mittel'; $ind.Add('client-mod')
        $text = 'Die Startdatei von ' + $Variante + ' (' + $Pfad + ') wurde von einem Client-Mod (z.B. BetterDiscord/Vencord) veraendert. Wenn Sie den Mod selbst installiert haben, ist das gewollt; Mods laufen aber mit vollem Zugriff auf Ihr Konto.'
    }
    if ($b.Punkte -ge 25) { $text += (' Auffaellig: ' + $b.Beschreibung + '.') }
    $aktion = New-WaechterAktion -Typ Keine
    $dateiHash = Get-WaechterDateiHash -Pfad $Pfad
    $empf = 'Discord komplett deinstallieren, den Ordner ' + [System.IO.Path]::GetDirectoryName($Pfad) + ' loeschen lassen und Discord neu installieren. Danach unbedingt das Discord-Passwort aendern (meldet alle Sitzungen ab) und die Zwei-Faktor-Anmeldung pruefen.'
    if ($standardDa -and $dateiHash) {
        $aktion = New-WaechterAktion -Typ DateiBereinigen -Pfad $Pfad -Methode Zeilen `
            -Details @{ DateiHash = $dateiHash; Zeile = [int]$erste; Ausschnitt = (Get-SystemAusschnitt $ausschnitt); Zeilen = [int[]]$fremd.ToArray(); Modus = 'ZeilenEntfernen' }
        $empf = 'Fremde Zeilen entfernen (Aktion ausfuehren) oder Discord neu installieren. Danach unbedingt das Discord-Passwort aendern (meldet alle Sitzungen ab) und die Zwei-Faktor-Anmeldung pruefen.'
    }
    $daten = @{ Hinweis = ($Variante + ', Zeilen ' + (($fremd | Select-Object -First 10) -join ', ')) }
    if ($dateiHash) { $daten.DateiHash = $dateiHash }
    [void](Register-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $Pfad -Schwere $schwere)
    New-WaechterFund -Modul System -Kategorie 'Verdaechtige Datei' -Schwere $schwere -Titel ($Variante + ': fremder Code in der Startdatei (Discord-Injektion)') `
        -Beschreibung $text -Ort $Pfad -Name 'index.js' -Wert $ausschnitt -Zeile $erste -Aktion $aktion -Indikatoren $ind.ToArray() -Punkte $b.Punkte -Daten $daten -Empfehlung $empf
}

function Get-SystemAusschnitt {
    param([AllowNull()][string]$Text)
    if ($null -eq $Text) { return '' }
    if ($Text.Length -gt 1000) { return $Text.Substring(0, 1000) }
    return $Text
}

function Find-SystemDiscordBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [string[]]$Ordner)
    $k = Get-SystemKonstanten
    if ($null -eq $Ordner) { $Ordner = Get-SystemDiscordOrdner }
    foreach ($basis in $Ordner) {
        if (-not $basis -or -not (Get-SystemWurzelFrei -Kontext $Kontext -Pfad $basis) -or (Test-WaechterAusgeschlossen -Pfad $basis)) { continue }
        $variante = [System.IO.Path]::GetFileName($basis.TrimEnd('\'))
        $apps = @(); try { $apps = @([System.IO.Directory]::GetDirectories($basis, 'app-*')) } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B8 Discord-Injektion' -Fehler $_ }
        foreach ($app in $apps) {
            if (-not (Get-SystemWurzelFrei -Kontext $Kontext -Pfad $app)) { continue }
            $modOrdner = [System.IO.Path]::Combine($app, 'modules')
            $mods = @()
            if (Get-SystemWurzelFrei -Kontext $Kontext -Pfad $modOrdner) {
                try { $mods = @([System.IO.Directory]::GetDirectories($modOrdner, 'discord_desktop_core-*')) } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B8 Discord-Injektion' -Fehler $_ }
            }
            foreach ($m in $mods) {
                try { Find-SystemDiscordIndex -Kontext $Kontext -Pfad ([System.IO.Path]::Combine($m, 'discord_desktop_core\index.js')) -Variante $variante }
                catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B8 Discord-Injektion' -Fehler $_ }
            }
            try {
                $res = [System.IO.Path]::Combine($app, 'resources')
                $appOrdner = [System.IO.Path]::Combine($res, 'app')
                $ersatz = [System.IO.Path]::Combine($res, '_app.asar')
                $ziel = $null
                if (Get-SystemOrdnerDa $appOrdner) { $ziel = $appOrdner } elseif (Get-SystemDateiDa $ersatz) { $ziel = $ersatz }
                if ($null -eq $ziel) { continue }
                $modText = ''
                foreach ($kand in @([System.IO.Path]::Combine($appOrdner, 'index.js'), [System.IO.Path]::Combine($res, 'app.asar\index.js'), [System.IO.Path]::Combine($res, 'app.asar\package.json'))) {
                    if (Get-SystemDarfLesen $kand) { $tt = Read-WaechterTextDatei -Pfad $kand -MaxBytes 1MB; if ($tt.Text) { $modText += $tt.Text } }
                }
                $schwere = 'Hoch'; $ind = @('discord-injektion', 'discord-resources')
                $text = $variante + ' laedt zusaetzlichen Programmcode aus ' + $ziel + '. Normal startet Discord nur seine eigene app.asar. So schleusen Datendiebe Code ein, der Anmelde-Token und Passwoerter mitliest.'
                if ($k.DiscordMod.IsMatch($modText) -and -not $k.DiscordGefahr.IsMatch($modText)) {
                    $schwere = 'Mittel'; $ind = @('discord-injektion', 'client-mod')
                    $text = $variante + ' wurde von einem Client-Mod (z.B. Vencord/OpenAsar) veraendert (' + $ziel + '). Wenn Sie den Mod selbst installiert haben, ist das gewollt; Mods laufen aber mit vollem Zugriff auf Ihr Konto.'
                }
                New-WaechterFund -Modul System -Kategorie 'Verdaechtige Datei' -Schwere $schwere -Titel ($variante + ': fremder Code im Programmordner (resources)') `
                    -Beschreibung $text -Ort $ziel -Name ([System.IO.Path]::GetFileName($ziel)) -Wert '' -Indikatoren $ind -Daten @{ Hinweis = $variante } `
                    -Empfehlung 'Discord deinstallieren, Reste des Ordners loeschen und neu installieren. Danach das Discord-Passwort aendern (meldet alle Sitzungen ab).'
            } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B8 Discord-Injektion' -Fehler $_ }
        }
    }
}

function Find-SystemSkriptSchutz {
    param([Parameter(Mandatory = $true)][psobject]$Kontext,
        [string[]]$Schluessel = @('HKCU:\Software\Microsoft\Windows Script Host\Settings', 'HKLM:\SOFTWARE\Microsoft\Windows Script Host\Settings'))
    foreach ($s in $Schluessel) {
        try {
            $roh = Get-WaechterRegistryWert -Pfad $s -Name 'AmsiEnable'
            if ($null -eq $roh -or (Get-SystemZahl $roh) -ne 0) { continue }
            $ps = ConvertTo-WaechterPsRegPfad $s
            $quelle = 'HKCU'; if ($ps -match '^(?i)HKLM:') { $quelle = 'HKLM' }
            $empf = 'Wert entfernen (Aktion ausfuehren'
            if ([string]::Equals($quelle, 'HKLM', [System.StringComparison]::Ordinal)) { $empf += ', braucht Adminrechte' }
            $empf += '). Danach prueft der Virenschutz VBScript- und JScript-Dateien wieder beim Start.'
            New-WaechterFund -Modul System -Kategorie 'Skript-Schutz' -Schwere 'Hoch' -Titel 'Virenschutz-Pruefung fuer Skripte (AMSI) ist abgeschaltet' `
                -Beschreibung ('Der Wert AmsiEnable=0 (' + $quelle + ') verhindert, dass Microsoft Defender VBScript- und JScript-Dateien beim Ausfuehren prueft. Schadsoftware schaltet das ab, damit ihre Skripte nicht erkannt werden. Normal ist dieser Wert gar nicht vorhanden.') `
                -Ort $ps -Name 'AmsiEnable' -Wert $roh -Aktion (New-WaechterAktion -Typ RegistryWert -Schluessel $ps -Name 'AmsiEnable') `
                -Indikatoren @('amsi-aus') -Daten @{ WertHash = (Get-WaechterHash $roh); Quelle = $quelle } -Empfehlung $empf
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B10 Skript-Schutz' -Fehler $_ }
    }
}

function Get-SystemAdminMitglieder {
    param([AllowNull()][psobject]$Kontext)
    $liste = [System.Collections.Generic.List[object]]::new()
    try {
        $voll = (New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-544')).Translate([System.Security.Principal.NTAccount]).Value
        $gruppe = $voll.Substring($voll.IndexOf([char]'\') + 1)
        $g = [ADSI]('WinNT://./' + $gruppe + ',group')
        foreach ($m in @($g.psbase.Invoke('Members'))) {
            try {
                $typ = $m.GetType()
                $name = [string]$typ.InvokeMember('Name', 'GetProperty', $null, $m, $null)
                $pfad = [string]$typ.InvokeMember('ADsPath', 'GetProperty', $null, $m, $null)
                $sid = $null
                try {
                    $b = $typ.InvokeMember('objectSid', 'GetProperty', $null, $m, $null)
                    if ($b -is [byte[]]) { $sid = (New-Object System.Security.Principal.SecurityIdentifier($b, 0)).Value }
                } catch { }
                $liste.Add([pscustomobject]@{ Name = (ConvertTo-WaechterReinText $name); Sid = $sid; Pfad = (ConvertTo-WaechterReinText $pfad) })
            } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B10 Konten (Mitglieder der Administratoren-Gruppe)' -Fehler $_ }
        }
    } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B10 Konten (Administratoren-Gruppe nicht lesbar)' -Fehler $_; return $null }
    return , $liste.ToArray()
}

function Get-SystemLokaleKonten {
    param([AllowNull()][psobject]$Kontext)
    $liste = [System.Collections.Generic.List[string]]::new()
    try {
        $c = [ADSI]'WinNT://.'
        $kinder = $c.psbase.Children
        [void]$kinder.SchemaFilter.Add('user')
        foreach ($u in $kinder) { try { $liste.Add([string]$u.Name) } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B10 Konten (lokale Konten)' -Fehler $_ } }
    } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B10 Konten (lokale Konten nicht lesbar)' -Fehler $_; return $null }
    return [string[]]$liste.ToArray()
}

function Find-SystemKonten {
    param([Parameter(Mandatory = $true)][psobject]$Kontext,
        [string]$Richtlinie = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System',
        [string]$UserList = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon\SpecialAccounts\UserList',
        [object[]]$Mitglieder, [string[]]$Konten, [string]$EigeneSid)
    $psRichtlinie = ConvertTo-WaechterPsRegPfad $Richtlinie
    $uac = 'Systemsteuerung > Benutzerkonten > Benutzerkonten > "Einstellungen der Benutzerkontensteuerung aendern"'
    if ((Get-SystemRegZahl -Pfad $Richtlinie -Name 'EnableLUA') -eq 0) {
        New-WaechterFund -Modul System -Kategorie 'Benutzerkonto' -Schwere 'Hoch' -Titel 'Benutzerkontensteuerung (UAC) ist komplett abgeschaltet' `
            -Beschreibung 'EnableLUA=0: Jedes Programm, das Sie starten, laeuft ohne Rueckfrage mit vollen Administratorrechten. Schadsoftware kann sich so ungehindert im System einnisten. Ausserdem funktionieren manche Windows-Apps nicht mehr.' `
            -Ort $psRichtlinie -Name 'EnableLUA' -Wert '0' -Indikatoren @('uac-aus') -Daten @{ Quelle = 'HKLM' } `
            -Empfehlung ('Als Administrator den Registry-Wert EnableLUA unter ' + $psRichtlinie + ' auf 1 setzen (oder ' + $uac + ' auf Standard stellen) und den PC neu starten. Pruefen, ob eine Gruppenrichtlinie den Wert setzt.')
    } elseif ((Get-SystemRegZahl -Pfad $Richtlinie -Name 'ConsentPromptBehaviorAdmin') -eq 0) {
        New-WaechterFund -Modul System -Kategorie 'Benutzerkonto' -Schwere 'Mittel' -Titel 'Benutzerkontensteuerung fragt Administratoren nicht mehr nach' `
            -Beschreibung 'ConsentPromptBehaviorAdmin=0: Programme erhalten Administratorrechte ohne Rueckfrage. Schadsoftware nutzt das, um sich unbemerkt tief im System einzunisten.' `
            -Ort $psRichtlinie -Name 'ConsentPromptBehaviorAdmin' -Wert '0' -Indikatoren @('uac-ohne-rueckfrage') -Daten @{ Quelle = 'HKLM' } `
            -Empfehlung ($uac + ' > Regler auf die Standardstufe ("Nur benachrichtigen, wenn Apps Aenderungen vornehmen") stellen.')
    }
    $psUser = ConvertTo-WaechterPsRegPfad $UserList
    $versteckt = [System.Collections.Generic.List[object]]::new()
    foreach ($w in @(Get-WaechterRegistryWerte -Pfad $UserList)) {
        if ([string]::IsNullOrWhiteSpace([string]$w.Name)) { continue }
        if ((Get-SystemZahl $w.Wert) -eq 0) { $versteckt.Add($w) }
    }
    $adminNamen = $null
    if ($null -eq $Mitglieder) { $Mitglieder = Get-SystemAdminMitglieder -Kontext $Kontext }
    if ($null -ne $Mitglieder) {
        $adminNamen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($m in $Mitglieder) { if ($null -ne $m -and $m.Name) { [void]$adminNamen.Add([string]$m.Name) } }
    }
    if ($versteckt.Count -gt 0) {
        if ($null -eq $Konten) { $Konten = Get-SystemLokaleKonten -Kontext $Kontext }
        $kontoMenge = $null
        if ($null -ne $Konten) {
            $kontoMenge = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
            foreach ($n in $Konten) { if ($n) { [void]$kontoMenge.Add($n) } }
        }
        foreach ($w in $versteckt) {
            try {
                $roh = [string]$w.Name
                $istAdmin = ($null -ne $adminNamen -and $adminNamen.Contains($roh))
                $name = ConvertTo-WaechterAnzeigeText $roh
                if ($null -ne $kontoMenge -and -not $kontoMenge.Contains($roh)) {
                    New-WaechterFund -Modul System -Kategorie 'Benutzerkonto' -Schwere 'Niedrig' -Titel ('Eintrag fuer verstecktes Konto ohne Konto: ' + $name) `
                        -Beschreibung ('Unter UserList ist das Konto "' + $name + '" als versteckt eingetragen, ein solches lokales Konto gibt es aber nicht (mehr). Der Eintrag ist ueberfluessig; wird spaeter ein Konto mit diesem Namen angelegt, waere es auf dem Anmeldebildschirm unsichtbar.') `
                        -Ort $psUser -Name $roh -Wert ([string]$w.Wert) -Indikatoren @('verstecktes-konto', 'verwaist') -Daten @{ Quelle = 'HKLM' } `
                        -Empfehlung 'Nur zur Kenntnis nehmen; bei Bedarf den Wert als Administrator in der Registry loeschen.'
                    continue
                }
                $text = 'Das Benutzerkonto "' + $name + '" ist auf dem Anmeldebildschirm versteckt (Winlogon\SpecialAccounts\UserList). Angreifer legen so heimliche Konten an, um sich spaeter jederzeit wieder anmelden zu koennen.'
                $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('verstecktes-konto')
                if ($istAdmin) { $text += ' Das Konto hat Administratorrechte.'; $ind.Add('administrator') }
                New-WaechterFund -Modul System -Kategorie 'Benutzerkonto' -Schwere 'Hoch' -Titel ('Verstecktes Benutzerkonto: ' + $name) `
                    -Beschreibung $text -Ort $psUser -Name $roh -Wert ([string]$w.Wert) -Indikatoren $ind.ToArray() -Daten @{ Quelle = 'HKLM' } `
                    -Empfehlung 'Wenn Sie das Konto nicht kennen: Einstellungen > Konten > Familie & andere Benutzer > Konto entfernen (oder als Administrator "lusrmgr.msc" > Benutzer). Danach die eigenen Kennwoerter aendern.'
            } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B10 Konten (versteckte Konten)' -Fehler $_ }
        }
    }
    if ($null -eq $Mitglieder) { Write-WaechterStatus -Typ Detail 'Administratoren-Gruppe nicht lesbar.'; return }
    if (-not $EigeneSid) { try { $EigeneSid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value } catch { } }
    foreach ($m in $Mitglieder) {
        if ($null -eq $m) { continue }
        try {
            $sid = [string]$m.Sid; $name = [string]$m.Name
            if ($sid) {
                if ($EigeneSid -and [string]::Equals($sid, $EigeneSid, [System.StringComparison]::OrdinalIgnoreCase)) { continue }
                if ($sid -match '^S-1-5-21-[\d-]+-(?:500|512|519)$' -or $sid.StartsWith('S-1-12-1-', [System.StringComparison]::Ordinal)) { continue }
            } elseif (Get-SystemGleich $name ([string]$Kontext.Benutzername)) { continue }
            $anzeige = ConvertTo-WaechterAnzeigeText $name; if (-not $anzeige) { $anzeige = $sid }
            $verwaist = ($sid -and $m.Pfad -match '^(?i)WinNT://S-1-')
            $text = 'Das Konto "' + $anzeige + '" ist Mitglied der lokalen Administratoren-Gruppe und hat damit volle Rechte auf diesem PC.'
            if ($verwaist) { $text += ' Das Konto laesst sich nicht mehr aufloesen (geloeschtes Konto).' }
            $text += ' Pruefen Sie, ob Sie dieses Konto kennen.'
            New-WaechterFund -Modul System -Kategorie 'Benutzerkonto' -Schwere 'Info' -Titel ('Weiteres Administratorkonto: ' + $anzeige) -Beschreibung $text `
                -Ort 'Konto:Administratoren' -Name $anzeige -Wert ([string]$sid) -Indikatoren @('administrator') -Daten @{ Hinweis = [string]$m.Pfad } `
                -Empfehlung 'Unbekannte Administratorkonten entfernen: Einstellungen > Konten > Familie & andere Benutzer (bzw. "lusrmgr.msc" > Gruppen > Administratoren).'
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B10 Konten (Administratoren-Gruppe)' -Fehler $_ }
    }
}

function Get-SystemRegSchluesselZeit {
    param([Parameter(Mandatory = $true)][Microsoft.Win32.RegistryKey]$Schluessel)
    $zeit = Get-WaechterRegSchreibzeit -Schluessel $Schluessel
    if ($null -eq $zeit) { return $null }
    return [datetime]$zeit
}

function Get-SystemDerKinder {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Daten, [int]$Start = 0, [int]$Ende = -1)
    if ($Ende -lt 0) { $Ende = $Daten.Length }
    if ($Start -lt 0 -or $Ende -gt $Daten.Length -or $Start -gt $Ende) { return $null }
    $liste = [System.Collections.Generic.List[object]]::new()
    $p = $Start
    while ($p -lt $Ende) {
        if ($p + 2 -gt $Ende) { return $null }
        $tag = [int]$Daten[$p]
        if (($tag -band 0x1F) -eq 0x1F) { return $null }
        $l = [int]$Daten[$p + 1]
        $q = $p + 2
        if ($l -ge 0x80) {
            $n = $l -band 0x7F
            if ($n -lt 1 -or $n -gt 3 -or $q + $n -gt $Ende) { return $null }
            $l = 0
            for ($i = 0; $i -lt $n; $i++) { $l = ($l * 256) + [int]$Daten[$q + $i] }
            $q = $q + $n
        }
        if ($q + $l -gt $Ende) { return $null }
        $liste.Add(@{ Tag = $tag; Start = $q; Laenge = $l; Ende = ($q + $l) })
        $p = $q + $l
    }
    return , $liste
}

function Get-SystemZertRohdaten {
    param([AllowNull()][object]$Erweiterung)
    if ($null -eq $Erweiterung) { return $null }
    $roh = $null
    try { $roh = $Erweiterung.RawData } catch { return $null }
    if ($null -eq $roh) { return $null }
    if ($roh -is [byte[]]) { return , $roh }
    try { return , ([byte[]]@($roh)) } catch { return $null }
}

function Get-SystemBasisCa {
    param([AllowNull()][byte[]]$Roh)
    if ($null -eq $Roh -or $Roh.Length -lt 2) { return $null }
    $aussen = Get-SystemDerKinder -Daten $Roh
    if ($null -eq $aussen -or $aussen.Count -ne 1 -or $aussen[0].Tag -ne 0x30) { return $null }
    $innen = Get-SystemDerKinder -Daten $Roh -Start $aussen[0].Start -Ende $aussen[0].Ende
    if ($null -eq $innen -or $innen.Count -gt 2) { return $null }
    if ($innen.Count -eq 0) { return $false }
    $e = $innen[0]
    if ($e.Tag -eq 0x01) {
        if ($e.Laenge -ne 1) { return $null }
        if ($innen.Count -eq 2 -and $innen[1].Tag -ne 0x02) { return $null }
        return ([int]$Roh[$e.Start] -ne 0)
    }
    if ($e.Tag -eq 0x02 -and $innen.Count -eq 1) { return $false }
    return $null
}

function Get-SystemZertBasisWert {
    param([Parameter(Mandatory = $true)][object]$Erweiterung)
    try {
        $pr = $Erweiterung.PSObject.Properties['CertificateAuthority']
        if ($null -ne $pr) { $v = $pr.Value; if ($v -is [bool]) { return [bool]$v } }
    } catch {
    }
    return (Get-SystemBasisCa (Get-SystemZertRohdaten $Erweiterung))
}

function Get-SystemSanEintraege {
    param([AllowNull()][byte[]]$Roh)
    $erg = @{ Ok = $false; Eintraege = [System.Collections.Generic.List[object]]::new() }
    if ($null -eq $Roh -or $Roh.Length -lt 2) { return $erg }
    $aussen = Get-SystemDerKinder -Daten $Roh
    if ($null -eq $aussen -or $aussen.Count -ne 1 -or $aussen[0].Tag -ne 0x30 -or $aussen[0].Laenge -eq 0) { return $erg }
    $namen = Get-SystemDerKinder -Daten $Roh -Start $aussen[0].Start -Ende $aussen[0].Ende
    if ($null -eq $namen) { return $erg }
    $arten = @{ 0xA0 = 'otherName'; 0x81 = 'E-Mail'; 0x82 = 'DNS'; 0xA3 = 'x400'; 0xA4 = 'Verzeichnisname'; 0xA5 = 'EDI'; 0x86 = 'URL'; 0x87 = 'IP'; 0x88 = 'OID' }
    $ord = [System.StringComparison]::Ordinal
    foreach ($n in $namen) {
        $art = 'unbekannt'
        if ($arten.ContainsKey([int]$n.Tag)) { $art = [string]$arten[[int]$n.Tag] }
        $bytes = [byte[]]::new($n.Laenge)
        if ($n.Laenge -gt 0) { [Array]::Copy($Roh, $n.Start, $bytes, 0, $n.Laenge) }
        $wert = ''; $gueltig = $false
        $istDns = [string]::Equals($art, 'DNS', $ord)
        if ($istDns -or [string]::Equals($art, 'E-Mail', $ord) -or [string]::Equals($art, 'URL', $ord)) {
            $sb = [System.Text.StringBuilder]::new()
            $gueltig = ($bytes.Length -gt 0)
            foreach ($c in $bytes) {
                if ($c -lt 0x20 -or $c -gt 0x7E -or ($c -eq 0x20 -and $istDns)) { $gueltig = $false; [void]$sb.Append('?') }
                else { [void]$sb.Append([char]$c) }
            }
            $wert = $sb.ToString()
        } elseif ([string]::Equals($art, 'IP', $ord)) {
            $gueltig = ($bytes.Length -eq 4 -or $bytes.Length -eq 16)
            if ($gueltig) { $wert = ([System.Net.IPAddress]::new($bytes)).ToString() } else { $wert = [BitConverter]::ToString($bytes) }
        }
        $erg.Eintraege.Add(@{ Art = $art; Wert = $wert; Bytes = $bytes; Gueltig = $gueltig })
    }
    $erg.Ok = $true
    return $erg
}

function Test-SystemSanLokal {
    param([Parameter(Mandatory = $true)][hashtable]$Eintrag, [switch]$MitDevOid)
    $ord = [System.StringComparison]::Ordinal
    $o = [System.StringComparison]::OrdinalIgnoreCase
    if ([string]::Equals([string]$Eintrag.Art, 'IP', $ord)) {
        $b = [byte[]]$Eintrag.Bytes
        if ($b.Length -eq 4) { return ([int]$b[0] -eq 127 -and [int]$b[1] -eq 0 -and [int]$b[2] -eq 0 -and [int]$b[3] -eq 1) }
        if ($b.Length -eq 16) {
            for ($i = 0; $i -lt 15; $i++) { if ([int]$b[$i] -ne 0) { return $false } }
            return ([int]$b[15] -eq 1)
        }
        return $false
    }
    if (-not [string]::Equals([string]$Eintrag.Art, 'DNS', $ord) -or -not $Eintrag.Gueltig) { return $false }
    $k = Get-SystemKonstanten
    $n = [string]$Eintrag.Wert
    if ([string]::Equals($n, 'localhost', $o)) { return $true }
    if ($MitDevOid) { foreach ($x in $k.ZertDevNamen) { if ([string]::Equals($n, $x, $o)) { return $true } } }
    if ($n.Length -le 10 -or -not $n.EndsWith('.localhost', $o)) { return $false }
    $ebenen = $n.Substring(0, $n.Length - 10).Split([char]'.')
    for ($i = 0; $i -lt $ebenen.Length; $i++) {
        if ([string]::Equals($ebenen[$i], '*', $ord)) { if ($i -ne 0) { return $false }; continue }
        if (-not $k.ZertEbene.IsMatch($ebenen[$i])) { return $false }
    }
    return $true
}

function Get-SystemSanAnzeige {
    param([Parameter(Mandatory = $true)][hashtable]$Eintrag)
    $w = ConvertTo-WaechterAnzeigeText ([string]$Eintrag.Wert)
    $art = [string]$Eintrag.Art
    $ord = [System.StringComparison]::Ordinal
    if ([string]::Equals($art, 'DNS', $ord)) { return ('Name ' + $w) }
    if ([string]::Equals($art, 'IP', $ord)) { return ('IP-Adresse ' + $w) }
    if ([string]::Equals($art, 'URL', $ord)) { return ('Webadresse ' + $w) }
    if ([string]::Equals($art, 'E-Mail', $ord)) { return ('E-Mail-Adresse ' + $w) }
    if ([string]::Equals($art, 'otherName', $ord)) { return 'Anmeldename oder anderer Sondername' }
    if ([string]::Equals($art, 'Verzeichnisname', $ord)) { return 'Verzeichnisname' }
    return ('Eintrag der Art ' + $art)
}

function Get-SystemCtlFingerabdruecke {
    param([Parameter(Mandatory = $true)][byte[]]$Roh)
    $fehler = 'Microsoft-Stammzertifikatliste hat einen unerwarteten Aufbau'
    $e = Get-SystemDerKinder -Daten $Roh
    if ($null -eq $e -or $e.Count -ne 1 -or $e[0].Tag -ne 0x30) { throw $fehler }
    $ci = Get-SystemDerKinder -Daten $Roh -Start $e[0].Start -Ende $e[0].Ende
    if ($null -eq $ci -or $ci.Count -lt 2 -or $ci[1].Tag -ne 0xA0) { throw $fehler }
    $sd = Get-SystemDerKinder -Daten $Roh -Start $ci[1].Start -Ende $ci[1].Ende
    if ($null -eq $sd -or $sd.Count -ne 1 -or $sd[0].Tag -ne 0x30) { throw $fehler }
    $sdk = Get-SystemDerKinder -Daten $Roh -Start $sd[0].Start -Ende $sd[0].Ende
    if ($null -eq $sdk -or $sdk.Count -lt 3 -or $sdk[2].Tag -ne 0x30) { throw $fehler }
    $eci = Get-SystemDerKinder -Daten $Roh -Start $sdk[2].Start -Ende $sdk[2].Ende
    if ($null -eq $eci -or $eci.Count -lt 2 -or $eci[1].Tag -ne 0xA0) { throw $fehler }
    $inhalt = Get-SystemDerKinder -Daten $Roh -Start $eci[1].Start -Ende $eci[1].Ende
    if ($null -eq $inhalt -or $inhalt.Count -ne 1) { throw $fehler }
    $ctl = $inhalt[0]
    if ($ctl.Tag -eq 0x04) {
        $x = Get-SystemDerKinder -Daten $Roh -Start $ctl.Start -Ende $ctl.Ende
        if ($null -eq $x -or $x.Count -ne 1) { throw $fehler }
        $ctl = $x[0]
    }
    if ($ctl.Tag -ne 0x30) { throw $fehler }
    $felder = Get-SystemDerKinder -Daten $Roh -Start $ctl.Start -Ende $ctl.Ende
    if ($null -eq $felder) { throw $fehler }
    $menge = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($f in $felder) {
        if ($f.Tag -ne 0x30 -or $f.Laenge -lt 24 -or [int]$Roh[$f.Start] -ne 0x30) { continue }
        $subjekte = Get-SystemDerKinder -Daten $Roh -Start $f.Start -Ende $f.Ende
        if ($null -eq $subjekte) { throw $fehler }
        foreach ($s in $subjekte) {
            if ($s.Tag -ne 0x30 -or $s.Laenge -lt 22 -or [int]$Roh[$s.Start] -ne 0x04 -or [int]$Roh[$s.Start + 1] -ne 20) { continue }
            [void]$menge.Add(([BitConverter]::ToString($Roh, $s.Start + 2, 20)).Replace('-', ''))
        }
    }
    if ($menge.Count -eq 0) { throw $fehler }
    return , $menge
}

function Test-SystemBytesGleich {
    param([AllowNull()][byte[]]$Erste, [AllowNull()][byte[]]$Zweite)
    if ($null -eq $Erste -or $null -eq $Zweite -or $Erste.Length -ne $Zweite.Length) { return $false }
    return [System.Linq.Enumerable]::SequenceEqual([byte[]]$Erste, [byte[]]$Zweite)
}

function Get-SystemDerNamenWerte {
    param([AllowNull()][byte[]]$Roh, [Parameter(Mandatory = $true)][byte[]]$Oid)
    if ($null -eq $Roh -or $Roh.Length -lt 2) { return $null }
    $aussen = Get-SystemDerKinder -Daten $Roh
    if ($null -eq $aussen -or $aussen.Count -ne 1 -or $aussen[0].Tag -ne 0x30) { return $null }
    $mengen = Get-SystemDerKinder -Daten $Roh -Start $aussen[0].Start -Ende $aussen[0].Ende
    if ($null -eq $mengen) { return $null }
    $werte = [System.Collections.Generic.List[string]]::new()
    foreach ($m in $mengen) {
        if ($m.Tag -ne 0x31) { return $null }
        $attribute = Get-SystemDerKinder -Daten $Roh -Start $m.Start -Ende $m.Ende
        if ($null -eq $attribute) { return $null }
        foreach ($at in $attribute) {
            if ($at.Tag -ne 0x30) { return $null }
            $tw = Get-SystemDerKinder -Daten $Roh -Start $at.Start -Ende $at.Ende
            if ($null -eq $tw -or $tw.Count -ne 2 -or $tw[0].Tag -ne 0x06) { return $null }
            if ($tw[0].Laenge -ne $Oid.Length) { continue }
            $gleich = $true
            for ($i = 0; $i -lt $Oid.Length; $i++) { if ($Roh[$tw[0].Start + $i] -ne $Oid[$i]) { $gleich = $false; break } }
            if (-not $gleich) { continue }
            $v = $tw[1]
            $kod = $null
            if ($v.Tag -eq 0x0C) { $kod = [System.Text.UTF8Encoding]::new($false, $true) }
            elseif ($v.Tag -eq 0x13 -or $v.Tag -eq 0x16) { $kod = [System.Text.Encoding]::GetEncoding('us-ascii', [System.Text.EncoderFallback]::ExceptionFallback, [System.Text.DecoderFallback]::ExceptionFallback) }
            elseif ($v.Tag -eq 0x1E) { $kod = [System.Text.UnicodeEncoding]::new($true, $false, $true) }
            if ($null -eq $kod) { return $null }
            $text = $null
            try { $text = $kod.GetString($Roh, $v.Start, $v.Laenge) } catch { return $null }
            $werte.Add($text)
        }
    }
    return , $werte
}

function Test-SystemZertMicrosoft {
    param([Parameter(Mandatory = $true)][object]$Zert)
    $w = Get-SystemDerNamenWerte -Roh ([byte[]]$Zert.SubjectName.RawData) -Oid ([byte[]]@(0x55, 0x04, 0x0A))
    return ($null -ne $w -and $w.Count -eq 1 -and [string]::Equals($w[0], 'Microsoft Corporation', [System.StringComparison]::Ordinal))
}

function Test-SystemNameNenntMicrosoft {
    param([AllowNull()][byte[]]$Roh)
    $k = Get-SystemKonstanten
    foreach ($oid in @(([byte[]]@(0x55, 0x04, 0x03)), ([byte[]]@(0x55, 0x04, 0x0A)))) {
        $werte = Get-SystemDerNamenWerte -Roh $Roh -Oid $oid
        if ($null -eq $werte) { continue }
        foreach ($w in $werte) { if ($k.MicrosoftWort.IsMatch([string]$w)) { return $true } }
    }
    return $false
}

function Test-SystemZertZweck {
    param([Parameter(Mandatory = $true)][object]$Zert, [Parameter(Mandatory = $true)][string]$Oid)
    $ord = [System.StringComparison]::Ordinal
    $treffer = $null; $anzahl = 0
    foreach ($e in @($Zert.Extensions)) {
        if ($null -eq $e -or $null -eq $e.Oid -or -not [string]::Equals([string]$e.Oid.Value, '2.5.29.37', $ord)) { continue }
        $anzahl++; $treffer = $e
    }
    if ($anzahl -ne 1 -or -not ($treffer -is [System.Security.Cryptography.X509Certificates.X509EnhancedKeyUsageExtension])) { return $false }
    foreach ($o in $treffer.EnhancedKeyUsages) { if ([string]::Equals([string]$o.Value, $Oid, $ord)) { return $true } }
    return $false
}

function Get-SystemSha256Hex {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Daten)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try { $h = $sha.ComputeHash($Daten) } finally { $sha.Dispose() }
    return ([BitConverter]::ToString($h)).Replace('-', '')
}

function Get-SystemZertTeile {
    param([Parameter(Mandatory = $true)][object]$Zert)
    $roh = [byte[]]$Zert.RawData
    $fehler = 'Zertifikat der Signaturkette hat einen unerwarteten Aufbau'
    if ($null -eq $roh) { throw $fehler }
    $top = Get-SystemDerKinder -Daten $roh
    if ($null -eq $top -or $top.Count -ne 1 -or $top[0].Tag -ne 0x30) { throw $fehler }
    $teile = Get-SystemDerKinder -Daten $roh -Start $top[0].Start -Ende $top[0].Ende
    if ($null -eq $teile -or $teile.Count -ne 3 -or $teile[0].Tag -ne 0x30 -or $teile[1].Tag -ne 0x30 -or $teile[2].Tag -ne 0x03) { throw $fehler }
    $tbs = Get-SystemDerKinder -Daten $roh -Start $teile[0].Start -Ende $teile[0].Ende
    if ($null -eq $tbs -or $tbs.Count -lt 1) { throw $fehler }
    $i = 0; if ($tbs[0].Tag -eq 0xA0) { $i = 1 }
    if ($tbs.Count -le $i + 5 -or $tbs[$i].Tag -ne 0x02) { throw $fehler }
    for ($j = $i + 1; $j -le $i + 5; $j++) { if ($tbs[$j].Tag -ne 0x30) { throw $fehler } }
    $alg = Get-SystemDerKinder -Daten $roh -Start $teile[1].Start -Ende $teile[1].Ende
    if ($null -eq $alg -or $alg.Count -lt 1 -or $alg[0].Tag -ne 0x06) { throw $fehler }
    $oid = [BitConverter]::ToString($roh, $alg[0].Start, $alg[0].Laenge)
    $ord = [System.StringComparison]::Ordinal
    $hash = $null
    if ([string]::Equals($oid, '2A-86-48-86-F7-0D-01-01-0B', $ord)) { $hash = [System.Security.Cryptography.HashAlgorithmName]::SHA256 }
    elseif ([string]::Equals($oid, '2A-86-48-86-F7-0D-01-01-0C', $ord)) { $hash = [System.Security.Cryptography.HashAlgorithmName]::SHA384 }
    elseif ([string]::Equals($oid, '2A-86-48-86-F7-0D-01-01-0D', $ord)) { $hash = [System.Security.Cryptography.HashAlgorithmName]::SHA512 }
    $sig = $null
    if ($teile[2].Laenge -ge 2 -and [int]$roh[$teile[2].Start] -eq 0) {
        $sig = [byte[]]::new($teile[2].Laenge - 1)
        [Array]::Copy($roh, $teile[2].Start + 1, $sig, 0, $sig.Length)
    }
    $tbsRoh = [byte[]]::new($teile[0].Ende - $top[0].Start)
    [Array]::Copy($roh, $top[0].Start, $tbsRoh, 0, $tbsRoh.Length)
    $anfang = $tbs[$i + 4].Ende
    $spki = [byte[]]::new($tbs[$i + 5].Ende - $anfang)
    [Array]::Copy($roh, $anfang, $spki, 0, $spki.Length)
    return @{ Tbs = $tbsRoh; Sig = $sig; Hash = $hash; Spki = $spki }
}

function Get-SystemZertSpkiHash {
    param([Parameter(Mandatory = $true)][object]$Zert)
    return (Get-SystemSha256Hex -Daten ([byte[]](Get-SystemZertTeile -Zert $Zert).Spki))
}

function Get-SystemSpkiRsa {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Spki)
    $aussen = Get-SystemDerKinder -Daten $Spki
    if ($null -eq $aussen -or $aussen.Count -ne 1 -or $aussen[0].Tag -ne 0x30) { return $null }
    $teile = Get-SystemDerKinder -Daten $Spki -Start $aussen[0].Start -Ende $aussen[0].Ende
    if ($null -eq $teile -or $teile.Count -ne 2 -or $teile[0].Tag -ne 0x30 -or $teile[1].Tag -ne 0x03) { return $null }
    $alg = Get-SystemDerKinder -Daten $Spki -Start $teile[0].Start -Ende $teile[0].Ende
    if ($null -eq $alg -or $alg.Count -lt 1 -or $alg[0].Tag -ne 0x06) { return $null }
    if (-not [string]::Equals([BitConverter]::ToString($Spki, $alg[0].Start, $alg[0].Laenge), '2A-86-48-86-F7-0D-01-01-01', [System.StringComparison]::Ordinal)) { return $null }
    if ($teile[1].Laenge -lt 2 -or [int]$Spki[$teile[1].Start] -ne 0) { return $null }
    $schl = Get-SystemDerKinder -Daten $Spki -Start ($teile[1].Start + 1) -Ende $teile[1].Ende
    if ($null -eq $schl -or $schl.Count -ne 1 -or $schl[0].Tag -ne 0x30) { return $null }
    $zahlen = Get-SystemDerKinder -Daten $Spki -Start $schl[0].Start -Ende $schl[0].Ende
    if ($null -eq $zahlen -or $zahlen.Count -ne 2 -or $zahlen[0].Tag -ne 0x02 -or $zahlen[1].Tag -ne 0x02) { return $null }
    $werte = [System.Collections.Generic.List[byte[]]]::new()
    foreach ($z in $zahlen) {
        if ($z.Laenge -lt 1 -or [int]$Spki[$z.Start] -ge 0x80) { return $null }
        $s = $z.Start
        while ($s -lt ($z.Ende - 1) -and [int]$Spki[$s] -eq 0) { $s++ }
        $b = [byte[]]::new($z.Ende - $s)
        [Array]::Copy($Spki, $s, $b, 0, $b.Length)
        $werte.Add($b)
    }
    $p = New-Object System.Security.Cryptography.RSAParameters
    $p.Modulus = $werte[0]; $p.Exponent = $werte[1]
    return $p
}

function Test-SystemZertSignatur {
    param([Parameter(Mandatory = $true)][hashtable]$Teile, [Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Spki)
    if ($null -eq $Teile.Hash) { return $null }
    $p = Get-SystemSpkiRsa -Spki $Spki
    if ($null -eq $p) { return $null }
    if ($null -eq $Teile.Sig -or ([byte[]]$Teile.Sig).Length -ne ([byte[]]$p.Modulus).Length) { return $false }
    $rsa = [System.Security.Cryptography.RSACng]::new()
    try {
        try { $rsa.ImportParameters($p) } catch { return $null }
        return [bool]$rsa.VerifyData([byte[]]$Teile.Tbs, [byte[]]$Teile.Sig, $Teile.Hash, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
    } finally { $rsa.Dispose() }
}

function Test-SystemZertGlied {
    param([Parameter(Mandatory = $true)][object]$Zert, [Parameter(Mandatory = $true)][object]$Aussteller)
    return (Test-SystemZertSignatur -Teile (Get-SystemZertTeile -Zert $Zert) -Spki ([byte[]](Get-SystemZertTeile -Zert $Aussteller).Spki))
}

function Get-SystemZertWurzelnComputer {
    $store = New-Object System.Security.Cryptography.X509Certificates.X509Store('Root', 'LocalMachine')
    try {
        $store.Open(([System.Security.Cryptography.X509Certificates.OpenFlags]::ReadOnly -bor [System.Security.Cryptography.X509Certificates.OpenFlags]::OpenExistingOnly))
        $liste = [System.Collections.Generic.List[object]]::new()
        foreach ($c in $store.Certificates) { $liste.Add($c) }
        return , $liste.ToArray()
    } finally { $store.Close() }
}

function New-SystemCtlFremd {
    param([Parameter(Mandatory = $true)][string]$Art, [AllowEmptyString()][string]$Name, [AllowNull()][byte[]]$NameRoh, [AllowNull()][byte[]]$Spki)
    $liste = 'der festen Liste der Microsoft-Wurzeln'
    $gruende = @{
        Wurzel     = ('ihre Signaturkette endet an einer Wurzel, die nicht in ' + $liste + ' steht')
        Aussteller = ('in ihrer Signaturkette fehlt ein Aussteller (weder in der Liste noch im Speicher Root), die Kette fuehrt so zu keiner Wurzel aus ' + $liste)
        Verfahren  = ('ihre Signaturkette nutzt ein Verfahren, das der Waechter nicht prueft (er prueft nur RSA mit SHA-256, SHA-384 oder SHA-512), die Kette fuehrt so zu keiner Wurzel aus ' + $liste)
        Laenge     = ('ihre Signaturkette ist laenger als 8 Glieder (die echte hat zwei) und fuehrt zu keiner Wurzel aus ' + $liste) }
    if (-not $gruende.ContainsKey($Art)) { throw ('Unbekannte Art: ' + $Art) }
    $h = ''; if ($null -ne $Spki) { $h = Get-SystemSha256Hex -Daten $Spki }
    $nennt = $false
    if (-not [string]::Equals($Art, 'Laenge', [System.StringComparison]::Ordinal)) { $nennt = Test-SystemNameNenntMicrosoft -Roh $NameRoh }
    return @{ Gueltig = $false; FremdeWurzel = $true; Art = $Art; Wurzel = (ConvertTo-WaechterAnzeigeText $Name); Spki = $h; NenntMicrosoft = $nennt; Grund = [string]$gruende[$Art] }
}

function New-SystemCtlVeraendert {
    param([Parameter(Mandatory = $true)][string]$Art)
    $gruende = @{
        Falsch           = 'ein Zertifikat ihrer Signaturkette ist falsch signiert'
        OhneCa           = 'in ihrer Signaturkette stellt ein Zertifikat Zertifikate aus, das das nicht darf'
        Unerwartet       = 'ihr Signierer oder ihre Signaturkette ist unerwartet aufgebaut und laesst sich nicht pruefen'
        ZuViele          = 'ihre Signaturkette laesst sich nicht pruefen, weil in der Liste oder im Speicher Root zu viele Zertifikate mit dem Namen eines Ausstellers stehen (mehr als 8 fuer ein Glied oder mehr als 64 fuer die ganze Kette); das gibt es bei einem unveraenderten Windows nicht'
        OhneZertifikat   = 'zu einer ihrer Signaturen fehlt das Zertifikat, mit dem sie erstellt wurde; die echte Liste enthaelt es immer'
        ZuVieleSignierer = 'sie traegt zu viele Signaturen (mehr als 4, die echte Liste traegt eine); das gibt es bei einem unveraenderten Windows nicht' }
    if (-not $gruende.ContainsKey($Art)) { throw ('Unbekannte Art: ' + $Art) }
    return @{ Gueltig = $false; Grund = [string]$gruende[$Art] }
}

function Select-SystemCtlUrteil {
    param([Parameter(Mandatory = $true)][object]$Urteile)
    foreach ($u in $Urteile) { if ($u.FremdeWurzel -ne $true) { return $u } }
    foreach ($u in $Urteile) { if ($u.NenntMicrosoft -ne $true) { return $u } }
    return $Urteile[0]
}

function Get-SystemCtlPool {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]]$Zertifikate)
    $pool = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[object]]]::new([System.StringComparer]::Ordinal)
    foreach ($z in $Zertifikate) {
        if ($null -eq $z) { continue }
        $name = ''
        try { $name = [Convert]::ToBase64String([byte[]]$z.SubjectName.RawData) } catch { continue }
        if (-not $pool.ContainsKey($name)) { $pool[$name] = [System.Collections.Generic.List[object]]::new() }
        $pool[$name].Add($z)
    }
    return , $pool
}

function Test-SystemCtlGlied {
    param([Parameter(Mandatory = $true)][object]$Zert, [Parameter(Mandatory = $true)][hashtable]$Teile, [int]$Stufe,
        [Parameter(Mandatory = $true)][object]$Pool, [Parameter(Mandatory = $true)][hashtable]$Stand)
    $ord = [System.StringComparison]::Ordinal
    if ($Stufe -ge 8) { return (New-SystemCtlFremd -Art 'Laenge' -Name ([string]$Zert.Subject) -NameRoh $null -Spki ([byte[]]$Teile.Spki)) }
    $k = Get-SystemKonstanten
    foreach ($w in $k.MsWurzeln) { if ((Test-SystemZertSignatur -Teile $Teile -Spki ([byte[]]$w.Spki)) -eq $true) { return @{ Gueltig = $true } } }
    $ausstellerRoh = [byte[]]$Zert.IssuerName.RawData
    if (Test-SystemBytesGleich ([byte[]]$Zert.SubjectName.RawData) $ausstellerRoh) {
        $eigen = Test-SystemZertSignatur -Teile $Teile -Spki ([byte[]]$Teile.Spki)
        if ($eigen -eq $false) { return (New-SystemCtlVeraendert -Art 'Falsch') }
        $art = 'Wurzel'; if ($null -eq $eigen) { $art = 'Verfahren' }
        return (New-SystemCtlFremd -Art $art -Name ([string]$Zert.Subject) -NameRoh $ausstellerRoh -Spki ([byte[]]$Teile.Spki))
    }
    $kandidaten = $null
    if ($null -ne $ausstellerRoh) { [void]$Pool.TryGetValue([Convert]::ToBase64String($ausstellerRoh), [ref]$kandidaten) }
    if ($null -eq $kandidaten -or $kandidaten.Count -eq 0) { return (New-SystemCtlFremd -Art 'Aussteller' -Name ([string]$Zert.Issuer) -NameRoh $ausstellerRoh -Spki $null) }
    $tiefer = [System.Collections.Generic.List[hashtable]]::new()
    $ohneCa = $false; $offen = $false; $offenSpki = $null
    $anzahl = [Math]::Min($kandidaten.Count, 8)
    for ($i = 0; $i -lt $anzahl; $i++) {
        if ($Stand.Rest -le 0) { $Stand.Erschoepft = $true; break }
        $Stand.Rest = $Stand.Rest - 1
        $p = $kandidaten[$i]
        $pTeile = $null
        try { $pTeile = Get-SystemZertTeile -Zert $p } catch { $offen = $true; continue }
        $r = Test-SystemZertSignatur -Teile $Teile -Spki ([byte[]]$pTeile.Spki)
        if ($null -eq $r) {
            $offen = $true
            if ($null -eq $offenSpki) { $offenSpki = [byte[]]$pTeile.Spki }
            continue
        }
        if ($r -ne $true) { continue }
        $ca = $false
        try {
            $bc = [System.Collections.Generic.List[object]]::new()
            foreach ($e in @($p.Extensions)) { if ($null -ne $e -and $null -ne $e.Oid -and [string]::Equals([string]$e.Oid.Value, '2.5.29.19', $ord)) { $bc.Add($e) } }
            $ca = ($bc.Count -eq 1 -and (Get-SystemZertBasisWert -Erweiterung $bc[0]) -eq $true)
        } catch { $ca = $false }
        if (-not $ca) { $ohneCa = $true; continue }
        $u = $null
        try { $u = Test-SystemCtlGlied -Zert $p -Teile $pTeile -Stufe ($Stufe + 1) -Pool $Pool -Stand $Stand }
        catch {
            if (Test-WaechterZeitlimitFehler $_) { throw }
            $u = $null
        }
        if ($null -eq $u) { $u = New-SystemCtlVeraendert -Art 'Unerwartet' }
        if ($u.Gueltig -eq $true) { return $u }
        $tiefer.Add($u)
        if ($Stand.Erschoepft) { break }
    }
    $gedeckelt = ($Stand.Erschoepft -or $kandidaten.Count -gt 8)
    if ($tiefer.Count -gt 0) {
        $s = Select-SystemCtlUrteil -Urteile $tiefer
        if (-not $gedeckelt -or $s.FremdeWurzel -ne $true -or $s.NenntMicrosoft -ne $true) { return $s }
        return (New-SystemCtlVeraendert -Art 'ZuViele')
    }
    if ($gedeckelt) { return (New-SystemCtlVeraendert -Art 'ZuViele') }
    if ($ohneCa) { return (New-SystemCtlVeraendert -Art 'OhneCa') }
    if ($offen) { return (New-SystemCtlFremd -Art 'Verfahren' -Name ([string]$Zert.Issuer) -NameRoh $ausstellerRoh -Spki $offenSpki) }
    return (New-SystemCtlVeraendert -Art 'Falsch')
}

function Test-SystemCtlKette {
    param([Parameter(Mandatory = $true)][object]$Signer, [Parameter(Mandatory = $true)][object]$Pool)
    $stand = @{ Rest = 64; Erschoepft = $false }
    return (Test-SystemCtlGlied -Zert $Signer -Teile (Get-SystemZertTeile -Zert $Signer) -Stufe 0 -Pool $Pool -Stand $stand)
}

function Test-SystemCtlSignatur {
    param([Parameter(Mandatory = $true)][byte[]]$Roh, [AllowEmptyCollection()][object[]]$Wurzeln)
    $ord = [System.StringComparison]::Ordinal
    Add-Type -AssemblyName System.Security -ErrorAction Stop
    $cms = New-Object System.Security.Cryptography.Pkcs.SignedCms
    $cms.Decode($Roh)
    if (-not [string]::Equals([string]$cms.ContentInfo.ContentType.Value, '1.3.6.1.4.1.311.10.1', $ord)) { throw 'Microsoft-Stammzertifikatliste hat einen unerwarteten Inhaltstyp' }
    if ($cms.SignerInfos.Count -eq 0) { return @{ Gueltig = $false; Grund = 'sie traegt keine Signatur' } }
    if ($cms.SignerInfos.Count -gt 4) { return (New-SystemCtlVeraendert -Art 'ZuVieleSignierer') }
    if ($null -eq $Wurzeln) { $Wurzeln = Get-SystemZertWurzelnComputer }
    $alle = [System.Collections.Generic.List[object]]::new()
    foreach ($c in $cms.Certificates) { $alle.Add($c) }
    foreach ($w in $Wurzeln) { if ($null -ne $w) { $alle.Add($w) } }
    $pool = Get-SystemCtlPool -Zertifikate $alle.ToArray()
    $urteile = [System.Collections.Generic.List[hashtable]]::new()
    $fehler = $null
    foreach ($si in $cms.SignerInfos) {
        $u = $null; $geprueft = $false
        try {
            $signer = $si.Certificate
            if ($null -eq $signer) {
                $u = New-SystemCtlVeraendert -Art 'OhneZertifikat'
            } else {
                try { $si.CheckSignature($true); $geprueft = $true }
                catch {
                    $ex = $_.Exception
                    while ($null -ne $ex -and -not ($ex -is [System.Security.Cryptography.CryptographicException])) { $ex = $ex.InnerException }
                    if ($null -eq $ex -or @('80091007', 'C000A000', '80090006') -notcontains $ex.HResult.ToString('X8')) { throw }
                    $u = @{ Gueltig = $false; Grund = 'Inhalt und Signatur passen nicht zusammen' }
                }
                if ($geprueft) {
                    if (-not (Test-SystemZertMicrosoft -Zert $signer) -or -not (Test-SystemZertZweck -Zert $signer -Oid '1.3.6.1.4.1.311.10.3.9')) {
                        $u = @{ Gueltig = $false; Grund = 'sie ist nicht mit dem Zertifikat signiert, das Microsoft fuer diese Liste verwendet' }
                    } else { $u = Test-SystemCtlKette -Signer $signer -Pool $pool }
                }
            }
        } catch {
            if (Test-WaechterZeitlimitFehler $_) { throw }
            if (-not $geprueft) {
                if ($null -eq $fehler) { $fehler = $_ }
                continue
            }
            Write-WaechterStatus -Typ Detail ('B11: Stammliste, Signierer mit gueltiger Signatur nicht pruefbar: ' + (ConvertTo-WaechterAnzeigeText ([string]$_.Exception.Message)))
            $u = $null
        }
        if ($null -eq $u) { $u = New-SystemCtlVeraendert -Art 'Unerwartet' }
        if ($u.Gueltig -eq $true) { return $u }
        $urteile.Add($u)
    }
    if ($urteile.Count -eq 0) {
        if ($null -ne $fehler) { throw $fehler }
        throw 'Signierer der Microsoft-Stammzertifikatliste nicht lesbar'
    }
    return (Select-SystemCtlUrteil -Urteile $urteile)
}

function Test-SystemStammlisteRichtlinieAus {
    param([Microsoft.Win32.RegistryHive]$Hive = [Microsoft.Win32.RegistryHive]::LocalMachine,
        [string]$Pfad = 'SOFTWARE\Policies\Microsoft\SystemCertificates\AuthRoot')
    $basis = $null; $k = $null
    try {
        $basis = [Microsoft.Win32.RegistryKey]::OpenBaseKey($Hive, [Microsoft.Win32.RegistryView]::Registry64)
        $k = $basis.OpenSubKey($Pfad, $false)
        if ($null -eq $k) { return $false }
        $w = $k.GetValue('DisableRootAutoUpdate')
        return ($w -is [int] -and $w -eq 1)
    } catch {
        Write-WaechterStatus -Typ Detail ('B11: Richtlinie DisableRootAutoUpdate nicht lesbar, gilt als nicht gesetzt: ' + (ConvertTo-WaechterAnzeigeText ([string]$_.Exception.Message)))
        return $false
    } finally {
        if ($null -ne $k) { $k.Close() }
        if ($null -ne $basis) { $basis.Close() }
    }
}

function Get-SystemZertMsListe {
    param([AllowNull()][psobject]$Kontext, [byte[]]$Roh)
    $schl = 'System.ZertMsListe'
    if ($null -ne $Kontext -and $Kontext.Cache.ContainsKey($schl)) { return $Kontext.Cache[$schl] }
    $erg = @{ Menge = $null; Veraendert = $false; FremdeWurzel = $false; Fehlt = $false; Art = ''; Wurzel = ''; Spki = ''; NenntMicrosoft = $false; Grund = '' }
    $basis = $null; $k = $null
    try {
        $wert = $null
        if ($PSBoundParameters.ContainsKey('Roh')) { $wert = $Roh }
        else {
            $basis = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
            $k = $basis.OpenSubKey('SOFTWARE\Microsoft\SystemCertificates\AuthRoot\AutoUpdate', $false)
            if ($null -ne $k) { $wert = $k.GetValue('EncodedCtl') }
        }
        $leer = ($null -eq $wert -or (($wert -is [byte[]] -or $wert -is [string]) -and $wert.Length -eq 0))
        if ($leer) {
            $wie = 'fehlt'; if ($null -ne $wert) { $wie = 'ist leer' }
            if (Test-SystemStammlisteRichtlinieAus) {
                Write-WaechterStatus -Typ Detail ('B11: Microsoft-Stammzertifikatliste ' + $wie + ', automatische Updates der Stammzertifikate per Richtlinie aus; die Einbauzeit zaehlt nur in Speichern, die Windows nicht selbst pflegt.')
            } else {
                $erg.Fehlt = $true; $erg.Grund = ('der Wert EncodedCtl ' + $wie)
                Write-WaechterStatus -Typ Detail ('B11: Microsoft-Stammzertifikatliste ' + $wie + '; die Einbauzeit zaehlt nur in Speichern, die Windows nicht selbst pflegt.')
            }
        }
        elseif (-not ($wert -is [byte[]])) { throw 'Microsoft-Stammzertifikatliste hat ein unerwartetes Format' }
        else {
            $wurzeln = @()
            try { $wurzeln = Get-SystemZertWurzelnComputer }
            catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B11 Zertifikate (Speicher Root fuer die Stammliste)' -Fehler $_ }
            $pr = Test-SystemCtlSignatur -Roh $wert -Wurzeln $wurzeln
            if ($pr.Gueltig -eq $true) { $erg.Menge = Get-SystemCtlFingerabdruecke -Roh $wert }
            elseif ($pr.FremdeWurzel -eq $true) {
                $erg.FremdeWurzel = $true; $erg.Art = [string]$pr.Art; $erg.Wurzel = [string]$pr.Wurzel; $erg.Spki = [string]$pr.Spki
                $erg.NenntMicrosoft = ($pr.NenntMicrosoft -eq $true); $erg.Grund = [string]$pr.Grund
            }
            else { $erg.Veraendert = $true; $erg.Grund = [string]$pr.Grund }
        }
    } catch { $erg.Menge = $null; Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B11 Zertifikate (Microsoft-Stammzertifikatliste)' -Fehler $_ }
    finally {
        if ($null -ne $k) { $k.Close() }
        if ($null -ne $basis) { $basis.Close() }
    }
    if ($null -ne $Kontext) { $Kontext.Cache[$schl] = $erg }
    return $erg
}

function Get-SystemZertSpeicher {
    $hkcu = [Microsoft.Win32.RegistryHive]::CurrentUser; $hklm = [Microsoft.Win32.RegistryHive]::LocalMachine
    $basis = 'Microsoft\SystemCertificates\'
    return @(
        @{ Name = 'Benutzer'; Hive = $hkcu; Pfad = ('Software\' + $basis + 'Root\Certificates'); Windows = $false },
        @{ Name = 'Benutzer-Gruppenrichtlinie'; Hive = $hkcu; Pfad = ('Software\Policies\' + $basis + 'Root\Certificates'); Windows = $false },
        @{ Name = 'Computer'; Hive = $hklm; Pfad = ('SOFTWARE\' + $basis + 'Root\Certificates'); Windows = $true },
        @{ Name = 'Computer-Gruppenrichtlinie'; Hive = $hklm; Pfad = ('SOFTWARE\Policies\' + $basis + 'Root\Certificates'); Windows = $false },
        @{ Name = 'Unternehmen'; Hive = $hklm; Pfad = 'SOFTWARE\Microsoft\EnterpriseCertificates\Root\Certificates'; Windows = $false },
        @{ Name = 'Drittanbieter (AuthRoot)'; Hive = $hklm; Pfad = ('SOFTWARE\' + $basis + 'AuthRoot\Certificates'); Windows = $true })
}

function Get-SystemZertEinbau {
    param([AllowNull()][psobject]$Kontext, [Parameter(Mandatory = $true)][AllowEmptyCollection()][string[]]$Fingerabdruecke, [object[]]$Speicher)
    $erg = Get-SystemTabelle
    if ($Fingerabdruecke.Count -eq 0) { return , $erg }
    if ($null -eq $Speicher) { $Speicher = Get-SystemZertSpeicher }
    $gesucht = Get-SystemMenge $Fingerabdruecke
    foreach ($s in $Speicher) {
        $basis = $null; $schl = $null
        try {
            $basis = [Microsoft.Win32.RegistryKey]::OpenBaseKey($s.Hive, [Microsoft.Win32.RegistryView]::Registry64)
            $schl = $basis.OpenSubKey([string]$s.Pfad, $false)
            if ($null -eq $schl) { continue }
            foreach ($name in $schl.GetSubKeyNames()) {
                if (-not $gesucht.Contains($name)) { continue }
                $zeit = $null; $u = $null
                try {
                    $u = $schl.OpenSubKey($name, $false)
                    if ($null -ne $u) { $zeit = Get-SystemRegSchluesselZeit -Schluessel $u }
                } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B11 Zertifikate (Einbauzeit)' -Fehler $_ }
                finally { if ($null -ne $u) { $u.Close() } }
                $t = $name.ToUpperInvariant()
                if (-not $erg.ContainsKey($t)) { $erg[$t] = @{ Zeit = $null; ZeitOhneWindows = $null; Speicher = '' } }
                $e = $erg[$t]
                if ($e.Speicher) { $e.Speicher = $e.Speicher + ', ' + [string]$s.Name } else { $e.Speicher = [string]$s.Name }
                if ($null -eq $zeit) { continue }
                if ($null -eq $e.Zeit -or $zeit -gt $e.Zeit) { $e.Zeit = $zeit }
                if (-not $s.Windows -and ($null -eq $e.ZeitOhneWindows -or $zeit -gt $e.ZeitOhneWindows)) { $e.ZeitOhneWindows = $zeit }
            }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B11 Zertifikate (Einbauzeit)' -Fehler $_ }
        finally {
            if ($null -ne $schl) { $schl.Close() }
            if ($null -ne $basis) { $basis.Close() }
        }
    }
    return , $erg
}

function Get-SystemStammzertifikate {
    param([AllowNull()][psobject]$Kontext)
    $liste = [System.Collections.Generic.List[object]]::new()
    $store = $null
    try {
        $store = New-Object System.Security.Cryptography.X509Certificates.X509Store('Root', 'CurrentUser')
        $store.Open(([System.Security.Cryptography.X509Certificates.OpenFlags]::ReadOnly -bor [System.Security.Cryptography.X509Certificates.OpenFlags]::OpenExistingOnly))
        foreach ($c in $store.Certificates) { $liste.Add($c) }
    } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B11 Zertifikate (Zertifikatsspeicher nicht lesbar)' -Fehler $_ }
    finally { if ($null -ne $store) { try { $store.Close() } catch { } } }
    return , $liste.ToArray()
}

function Find-SystemZertifikate {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [object[]]$Zertifikate, [AllowNull()][hashtable]$Einbau, [AllowNull()][object]$MsListe)
    $k = Get-SystemKonstanten
    if ($null -eq $Zertifikate) { $Zertifikate = Get-SystemStammzertifikate -Kontext $Kontext }
    $stichtag = [datetime]$Kontext.Stichtag
    $jetzt = [datetime]$Kontext.Startzeit
    $ord = [System.StringComparison]::Ordinal
    $devOid = '1.3.6.1.4.1.311.84.1.1'; $basisOid = '2.5.29.19'; $sanOid = '2.5.29.17'
    if (-not $PSBoundParameters.ContainsKey('Einbau')) {
        $daumen = [System.Collections.Generic.List[string]]::new()
        foreach ($z in $Zertifikate) { if ($null -ne $z -and -not [string]::IsNullOrEmpty([string]$z.Thumbprint)) { $daumen.Add(([string]$z.Thumbprint).ToUpperInvariant()) } }
        $Einbau = Get-SystemZertEinbau -Kontext $Kontext -Fingerabdruecke $daumen.ToArray()
    }
    $msMenge = $null
    if ($PSBoundParameters.ContainsKey('MsListe')) {
        if ($null -ne $MsListe) { $msMenge = Get-SystemMenge ([string[]]@($MsListe)) }
    } else {
        $ms = Get-SystemZertMsListe -Kontext $Kontext
        $msMenge = $ms.Menge
        if ($ms.Veraendert -eq $true -and $ms.Gemeldet -ne $true) {
            $ms.Gemeldet = $true
            $grundMs = [string]$ms.Grund
            New-WaechterFund -Modul System -Kategorie 'Zertifikat' -Schwere 'Hoch' -Titel 'Liste der Stammzertifikate von Windows wurde veraendert' `
                -Beschreibung ('Die Liste der Stammzertifikate, die Windows Update ablegt, wurde veraendert: ' + $grundMs + '. Microsoft signiert diese Liste, eine echte Liste hat immer eine gueltige Signatur von Microsoft. Mit einer gefaelschten Liste laesst sich ein eingeschleustes Stammzertifikat als Teil von Windows tarnen. Aendern kann die Liste nur ein Programm mit Administratorrechten. Der Waechter verlaesst sich deshalb nicht auf sie.') `
                -Ort 'HKLM:\SOFTWARE\Microsoft\SystemCertificates\AuthRoot\AutoUpdate' -Name 'EncodedCtl' -Wert $grundMs `
                -Indikatoren @('stammliste-veraendert') -Daten @{ Grund = $grundMs } `
                -Empfehlung 'Fuehre einen vollstaendigen Scan mit Microsoft Defender durch und schau dir die anderen Zertifikat-Funde besonders genau an. Bleibt dieser Fund bestehen, lass den PC von einer Fachperson pruefen.'
        }
        if ($ms.FremdeWurzel -eq $true -and $ms.Gemeldet -ne $true) {
            $ms.Gemeldet = $true
            $wurzelMs = [string]$ms.Wurzel
            if ([string]$ms.Spki) { $wurzelMs = $wurzelMs + ' (SPKI-SHA-256 ' + [string]$ms.Spki + ')' } else { $wurzelMs = $wurzelMs + ' (Zertifikat fehlt, Schluessel unbekannt)' }
            $grundMs = [string]$ms.Grund
            $schwereMs = 'Hoch'; $titelMs = 'Liste der Stammzertifikate von Windows ist von einer fremden Wurzel signiert'
            $textMs = 'Die Liste der Stammzertifikate, die Windows Update ablegt, ist von einer fremden Wurzel signiert: ' + $grundMs + '. Ende der Kette: ' + $wurzelMs + '. Microsoft signiert diese Liste immer mit einer eigenen Wurzel. Mit einer neu signierten Liste laesst sich ein eingeschleustes Stammzertifikat als Teil von Windows tarnen. Aendern kann die Liste nur ein Programm mit Administratorrechten. Der Waechter verlaesst sich deshalb nicht auf sie.'
            $empfMs = 'Fuehre einen vollstaendigen Scan mit Microsoft Defender durch und schau dir die anderen Zertifikat-Funde besonders genau an. Bleibt dieser Fund bestehen, lass den PC von einer Fachperson pruefen.'
            if ($ms.NenntMicrosoft -eq $true) {
                $schwereMs = 'Mittel'; $titelMs = 'Liste der Stammzertifikate von Windows ist von einer unbekannten Wurzel signiert'
                $textMs = 'Die Liste der Stammzertifikate, die Windows Update ablegt, ist von einer unbekannten Wurzel signiert: ' + $grundMs + '. Ende der Kette: ' + $wurzelMs + '. Der Name nennt Microsoft, die Wurzel steht aber nicht in der festen Liste der Microsoft-Wurzeln dieses Waechters. Das kann eine neue echte Microsoft-Wurzel sein, dann hilft ein Engine-Update (neue Version des Waechters). Es kann aber auch eine neu signierte Liste sein, die ein eingeschleustes Stammzertifikat als Teil von Windows tarnt. Der Waechter verlaesst sich deshalb nicht auf sie.'
                $empfMs = 'Installiere die neueste Version des Waechters und scanne noch einmal. Bleibt der Fund bestehen, fuehre einen vollstaendigen Scan mit Microsoft Defender durch und schau dir die anderen Zertifikat-Funde besonders genau an.'
            }
            New-WaechterFund -Modul System -Kategorie 'Zertifikat' -Schwere $schwereMs -Titel $titelMs -Beschreibung $textMs `
                -Ort 'HKLM:\SOFTWARE\Microsoft\SystemCertificates\AuthRoot\AutoUpdate' -Name 'EncodedCtl' -Wert $wurzelMs `
                -Indikatoren @('stammliste-fremde-wurzel') -Daten @{ Art = [string]$ms.Art; Grund = $grundMs; Wurzel = [string]$ms.Wurzel; Spki = [string]$ms.Spki } `
                -Empfehlung $empfMs
        }
        if ($ms.Fehlt -eq $true -and $ms.Gemeldet -ne $true) {
            $ms.Gemeldet = $true
            $grundMs = [string]$ms.Grund
            New-WaechterFund -Modul System -Kategorie 'Zertifikat' -Schwere 'Niedrig' -Titel 'Liste der Stammzertifikate von Windows fehlt' `
                -Beschreibung 'Die Liste der Stammzertifikate, die Windows Update ablegt, fehlt oder ist leer. Mit ihr erkennt der Waechter, welche Stammzertifikate von Microsoft kommen. Ohne sie kann er nicht pruefen, ob ein Stammzertifikat neu in den Speicher des Computers eingebaut und dabei zurueckdatiert wurde. Das kann harmlos sein, zum Beispiel bei einem PC, der noch nie mit dem Internet verbunden war. Ein Programm mit Administratorrechten kann die Liste aber auch geloescht haben, damit ein eingeschleustes Stammzertifikat nicht auffaellt.' `
                -Ort 'HKLM:\SOFTWARE\Microsoft\SystemCertificates\AuthRoot\AutoUpdate' -Name 'EncodedCtl' -Wert $grundMs `
                -Indikatoren @('stammliste-fehlt') -Daten @{ Grund = $grundMs } `
                -Empfehlung 'Verbinde den PC mit dem Internet und starte Windows Update, danach legt Windows die Liste normalerweise wieder an. Scanne dann noch einmal. Bleibt der Fund bestehen, fuehre einen vollstaendigen Scan mit Microsoft Defender durch und schau dir die anderen Zertifikat-Funde genau an. Hast du die automatischen Updates der Stammzertifikate absichtlich abgeschaltet, ist dieser Fund damit erklaert.'
        }
    }
    foreach ($z in $Zertifikate) {
        if ($null -eq $z) { continue }
        try {
            $subject = [string]$z.Subject; $issuer = [string]$z.Issuer
            if ([string]::IsNullOrWhiteSpace($subject)) { continue }
            $selbst = Get-SystemGleich $subject $issuer
            $unsichtbar = Get-SystemUnsichtbar ($subject + $issuer)
            $getarnt = ($unsichtbar.Count -gt 0)
            if (-not $selbst -and -not ($getarnt -and (Get-SystemGleich (Get-SystemOhneUnsichtbar $subject) (Get-SystemOhneUnsichtbar $issuer)))) { continue }
            $cn = Get-WaechterZertifikatCN $subject
            if (-not $cn) { $cn = $subject }
            $istLocalhost = Get-SystemGleich $cn 'localhost'
            $istDev = $false; $bcAnzahl = 0; $bcWert = $null; $bcUnlesbar = $false
            $sanListe = [System.Collections.Generic.List[object]]::new()
            foreach ($ext in @($z.Extensions)) {
                if ($null -eq $ext -or $null -eq $ext.Oid) { continue }
                $oid = [string]$ext.Oid.Value
                if ([string]::Equals($oid, $devOid, $ord)) { $istDev = $true }
                elseif ([string]::Equals($oid, $basisOid, $ord)) {
                    $bcAnzahl++
                    $w = Get-SystemZertBasisWert -Erweiterung $ext
                    if ($null -eq $w) { $bcUnlesbar = $true } else { $bcWert = [bool]$w }
                }
                elseif ([string]::Equals($oid, $sanOid, $ord)) { $sanListe.Add($ext) }
            }
            $hatCa = ($bcAnzahl -gt 1 -or $bcUnlesbar -or $bcWert -eq $true)
            $ohneBc = ($bcAnzahl -eq 0)
            $fremd = [System.Collections.Generic.List[string]]::new()
            if ($istLocalhost) {
                foreach ($ext in $sanListe) {
                    $r = Get-SystemSanEintraege (Get-SystemZertRohdaten $ext)
                    if (-not $r.Ok) { $fremd.Add('Namensliste beschaedigt (nicht lesbar)'); continue }
                    foreach ($e in $r.Eintraege) { if (-not (Test-SystemSanLokal -Eintrag $e -MitDevOid:$istDev)) { $fremd.Add((Get-SystemSanAnzeige -Eintrag $e)) } }
                }
            }
            $fremdeNamen = ($fremd.Count -gt 0)
            if ($istLocalhost -and $istDev -and $bcAnzahl -eq 1 -and -not $hatCa -and -not $fremdeNamen -and -not $getarnt) { continue }
            $nb = $null; try { $nb = [datetime]$z.NotBefore } catch { $nb = $null }
            $na = $null; try { $na = [datetime]$z.NotAfter } catch { $na = $null }
            $text = $subject + ' ' + [string]$z.FriendlyName
            $werkzeug = $k.ZertWerkzeug.IsMatch($text)
            $verdacht = $k.ZertVerdacht.IsMatch($text)
            $thumb = ([string]$z.Thumbprint).ToUpperInvariant()
            $neuAb = ($null -ne $nb -and $nb -gt $stichtag)
            $eb = $null
            if ($null -ne $Einbau -and $thumb -and $Einbau.ContainsKey($thumb)) { $eb = $Einbau[$thumb] }
            $einbauZeit = $null
            if ($null -ne $eb) {
                $t = $null
                if ($null -ne $msMenge) { if (-not $msMenge.Contains($thumb)) { $t = $eb.Zeit } } else { $t = $eb.ZeitOhneWindows }
                $abgelaufen = ($null -ne $na -and $na -lt $jetzt)
                if (-not $abgelaufen -and $null -ne $t -and [datetime]$t -gt $stichtag) { $einbauZeit = [datetime]$t }
            }
            $neu = ($neuAb -or $null -ne $einbauZeit)
            $localhostCa = ($istLocalhost -and $hatCa)
            $localhostOhneBc = ($istLocalhost -and $ohneBc)
            if (-not ($werkzeug -or $verdacht -or $neu -or $localhostCa -or $localhostOhneBc -or $fremdeNamen -or $getarnt)) { continue }
            $cnAnz = ConvertTo-WaechterAnzeigeText $cn
            $hinweis = 'gueltig ab ' + (Get-SystemTagText $nb) + ' bis ' + (Get-SystemTagText $na)
            $neuSatz = ''
            if ($neuAb) { $neuSatz = 'es wurde erst am ' + (Get-SystemTagText $nb) + ' erstellt' }
            elseif ($null -ne $einbauZeit) { $neuSatz = 'es wurde erst am ' + (Get-SystemTagText $einbauZeit) + ' in Windows eingetragen (ausgestellt ist es auf den ' + (Get-SystemTagText $nb) + ')' }
            $empf = 'Wenn du das Programm nicht kennst: "certmgr.msc" oeffnen > Vertrauenswuerdige Stammzertifizierungsstellen > Zertifikate > "' + $cnAnz + '" > Loeschen (steht es dort nicht, als Administrator "certlm.msc" verwenden).'
            $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('stammzertifikat')
            if ($localhostCa -or $fremdeNamen -or $getarnt) {
                $schwere = 'Hoch'
                $grund = [System.Collections.Generic.List[string]]::new()
                if ($localhostCa -or $localhostOhneBc) { $ind.Add('localhost-ca') }
                if ($localhostCa) {
                    $grund.Add('Es heisst "localhost", darf aber selbst Zertifikate ausstellen (CA-Recht). Echte Entwicklerzertifikate fuer localhost duerfen das nicht. Mit so einem Zertifikat laesst sich jede beliebige Website faelschen, ohne dass der Browser warnt.')
                    if ($bcAnzahl -gt 1) { $grund.Add('Die Angabe, ob es Zertifikate ausstellen darf, steht mehrfach darin; so etwas kommt nur bei gebastelten Zertifikaten vor.') }
                    elseif ($bcUnlesbar) { $grund.Add('Die Angabe, ob es Zertifikate ausstellen darf, ist beschaedigt.') }
                    if ($istDev) { $grund.Add('Es traegt zwar das Merkmal des ASP.NET-Entwicklerzertifikats, das ist hier aber nur Tarnung.') }
                } elseif ($localhostOhneBc) {
                    $grund.Add('Es heisst "localhost" und enthaelt keine Einschraenkung, darf also selbst weitere Zertifikate ausstellen.')
                }
                if ($fremdeNamen) {
                    $ind.Add('localhost-fremde-namen')
                    $liste = $fremd.ToArray()
                    $zeige = ($liste | Select-Object -First 5) -join ', '
                    if ($liste.Count -gt 5) { $zeige += ' und ' + ($liste.Count - 5) + ' weitere' }
                    $grund.Add('Es heisst "localhost", gilt aber auch fuer andere Namen (' + $zeige + '). Ein Entwicklerzertifikat gilt nur fuer den eigenen PC; mit diesem Zertifikat lassen sich andere Websites faelschen, ohne dass der Browser warnt.')
                }
                if ($getarnt) {
                    $ind.Add('unsichtbare-zeichen')
                    $grund.Add('Name oder Aussteller enthalten unsichtbare Zeichen (' + ($unsichtbar -join ', ') + '), damit das Zertifikat wie ein bekanntes aussieht.')
                }
                if ($neu) { $ind.Add('zertifikat-neu'); $grund.Add(('E' + $neuSatz.Substring(1) + '.')) }
                $titel = 'Gefaehrliches Stammzertifikat: ' + $cnAnz
                $beschr = 'Windows vertraut dem selbst ausgestellten Zertifikat "' + $cnAnz + '". ' + ($grund -join ' ') + ' Wer dessen Schluessel besitzt, kann verschluesselte Verbindungen (Banking, Passwoerter) unbemerkt mitlesen.'
            } elseif ($localhostOhneBc) {
                $schwere = 'Mittel'; $ind.Add('localhost-ca')
                $titel = 'Stammzertifikat fuer localhost darf weitere Zertifikate ausstellen'
                $beschr = 'Ein Zertifikat fuer localhost ist als vertrauenswuerdige Stammzertifizierungsstelle eingetragen und darf weitere Zertifikate ausstellen. Entwicklerwerkzeuge wie IIS Express machen das. Ein Schadprogramm koennte darueber verschluesselte Verbindungen mitlesen. Wenn du es nicht brauchst, entferne es.'
                if ($neu) { $ind.Add('zertifikat-neu'); $beschr += ' E' + $neuSatz.Substring(1) + '.' }
                $empf = 'Nutzt du IIS Express oder ein anderes Entwicklerwerkzeug, das so ein Zertifikat anlegt, kannst du es behalten. ' + $empf
            } elseif ($werkzeug) {
                $schwere = 'Info'; $ind.Add('analysewerkzeug')
                $titel = 'Stammzertifikat eines Analyse-/Entwicklerwerkzeugs: ' + $cnAnz
                $beschr = 'Das Zertifikat "' + $cnAnz + '" gehoert zu einem Werkzeug, das verschluesselte Verbindungen mitlesen kann (z.B. Fiddler, Burp, mkcert). Fuer Entwickler normal; wenn du so ein Werkzeug nicht nutzt, sollte es entfernt werden.'
                $empf = 'Keine Aktion noetig, wenn du das Werkzeug nutzt. ' + $empf
            } else {
                $schwere = 'Mittel'
                $grund = [System.Collections.Generic.List[string]]::new()
                if ($neu) { $grund.Add($neuSatz); $ind.Add('zertifikat-neu') }
                if ($verdacht) { $grund.Add('der Name deutet auf das Mitlesen von Verbindungen hin'); $ind.Add('zertifikat-name') }
                $titel = 'Verdaechtiges Stammzertifikat: ' + $cnAnz
                $beschr = 'Windows vertraut dem selbst ausgestellten Zertifikat "' + $cnAnz + '" (' + ($grund -join ', ') + '). Wer dessen Schluessel besitzt, kann verschluesselte Verbindungen (Banking, Passwoerter) unbemerkt mitlesen oder Programme als vertrauenswuerdig ausgeben. Werbe- und Spionageprogramme installieren solche Zertifikate.'
            }
            $fundDaten = @{ Hinweis = $hinweis; Erstellzeit = (Get-SystemZeitText $nb) }
            if ($null -ne $eb) {
                if ($null -ne $eb.Zeit) { $fundDaten.Einbauzeit = Get-SystemZeitText $eb.Zeit }
                if ($eb.Speicher) { $fundDaten.Speicher = [string]$eb.Speicher }
            }
            New-WaechterFund -Modul System -Kategorie 'Zertifikat' -Schwere $schwere -Titel $titel -Beschreibung $beschr -Ort ('Cert:\CurrentUser\Root\' + $thumb) `
                -Name $cn -Wert $subject -Indikatoren $ind.ToArray() -Daten $fundDaten -Empfehlung $empf
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B11 Zertifikate' -Fehler $_ }
    }
}

function Get-SystemFernwartungName {
    param([AllowNull()][string]$Text, [AllowNull()][string]$Pfad, [switch]$MitProzess)
    $k = Get-SystemKonstanten
    if (-not [string]::IsNullOrWhiteSpace($Text)) {
        foreach ($t in $k.FernTools) {
            if ($t.NurProzess -and -not $MitProzess) { continue }
            if ($t.Rx.IsMatch($Text)) { return $t.Name }
        }
    }
    if ($Pfad -and (Get-SystemGleich ($Pfad.Substring($Pfad.LastIndexOf([char]'\') + 1)) 'client32.exe')) {
        try { if (Get-SystemDateiDa ($Pfad.Substring(0, [Math]::Max(0, $Pfad.LastIndexOf([char]'\'))) + '\PCICL32.DLL')) { return 'NetSupport Manager' } } catch { }
    }
    return $null
}

function Get-SystemInstallierteProgramme {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][string[]]$Schluessel, [AllowNull()][psobject]$Kontext)
    $liste = [System.Collections.Generic.List[object]]::new()
    foreach ($s in $Schluessel) {
        $k = Open-WaechterRegistrySchluessel -Pfad $s
        if ($null -eq $k) { continue }
        try {
            $ps = ConvertTo-WaechterPsRegPfad $s
            foreach ($n in $k.GetSubKeyNames()) {
                $u = $null
                try {
                    $u = $k.OpenSubKey($n, $false)
                    if ($null -eq $u) { continue }
                    $name = [string]$u.GetValue('DisplayName', $null)
                    if ([string]::IsNullOrWhiteSpace($name)) { continue }
                    $symbole = [System.Collections.Generic.List[string]]::new()
                    $symRoh = $u.GetValue('DisplayIcon', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                    if ($symRoh -is [string] -and $symRoh) {
                        foreach ($l in (Get-SystemLesarten -Text $symRoh -Art ([string]$u.GetValueKind('DisplayIcon')))) { $symbole.Add([string]$l.Text) }
                    }
                    $liste.Add([pscustomobject]@{ Name = (ConvertTo-WaechterReinText $name); Version = (ConvertTo-WaechterReinText ([string]$u.GetValue('DisplayVersion', $null)))
                            Hersteller = (ConvertTo-WaechterReinText ([string]$u.GetValue('Publisher', $null))); Ort = [string]$u.GetValue('InstallLocation', $null)
                            Symbole = [string[]]$symbole.ToArray(); Schluessel = ($ps + '\' + $n) })
                } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B12 Fernwartung (installierte Programme)' -Fehler $_ }
                finally { if ($null -ne $u) { $u.Close() } }
            }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B12 Fernwartung (installierte Programme)' -Fehler $_ }
        finally { $k.Close() }
    }
    return , $liste.ToArray()
}

function Get-SystemSymbolPfad {
    param([AllowNull()][string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return $null }
    $t = $Text.Trim($script:WaechterAsciiLeerraum)
    if ($t.StartsWith('"', [System.StringComparison]::Ordinal)) {
        $ende = $t.IndexOf([char]'"', 1)
        if ($ende -gt 1) { $t = $t.Substring(1, $ende - 1) } else { $t = $t.Trim([char]34) }
    } else { $t = $t -replace ',[\x20\t]*-?[0-9]+[\x20\t]*\z', '' }
    if (-not $t.EndsWith('.exe', [System.StringComparison]::OrdinalIgnoreCase)) { return $null }
    return (ConvertTo-WaechterNormPfad $t -OhneUmgebung)
}

function Find-SystemFernwartung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [object[]]$Prozesse, [object[]]$Dienste, [string[]]$UninstallSchluessel,
        [string[]]$AutostartSchluessel, [string[]]$AutostartOrdner, [string[]]$DateiOrdner)
    if ($null -eq $Prozesse) {
        $Prozesse = @()
        try { $x = Get-WaechterProzessListe -Kontext $Kontext; if ($null -ne $x) { $Prozesse = $x } } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B12 Fernwartung (laufende Programme nicht lesbar)' -Fehler $_ }
    }
    if ($null -eq $Dienste) {
        $Dienste = @()
        try { $x = Get-WaechterDienstListe -Kontext $Kontext; if ($null -ne $x) { $Dienste = $x } } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B12 Fernwartung (Dienste nicht lesbar)' -Fehler $_ }
    }
    if ($null -eq $UninstallSchluessel) {
        $UninstallSchluessel = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
            'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall')
    }
    if ($null -eq $AutostartSchluessel) {
        $AutostartSchluessel = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce',
            'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce',
            'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run')
    }
    if ($null -eq $AutostartOrdner) {
        $l = [System.Collections.Generic.List[string]]::new()
        foreach ($n in @('Startup', 'CommonStartup')) {
            foreach ($q in (Get-SystemOrdnerBeide -Art $n)) {
                $p = $null; try { $p = ConvertTo-WaechterNormPfad $q -OhneUmgebung } catch { $p = $null }
                if ($p -and -not (Get-SystemEnthalten -Liste $l.ToArray() -Wert $p)) { $l.Add($p) }
            }
        }
        $AutostartOrdner = $l.ToArray()
    }
    if ($null -eq $DateiOrdner) {
        $l = [System.Collections.Generic.List[string]]::new()
        foreach ($p in @((Get-SystemDownloadsOrdner -Profil (Get-SystemBekannterOrdner -Art Profil)), (Get-SystemDesktopOrdner))) { if ($p -and -not $l.Contains($p)) { $l.Add($p) } }
        $DateiOrdner = $l.ToArray()
    }
    $tools = [ordered]@{}
    $eintrag = {
        param([string]$Name)
        if (-not $tools.Contains($Name)) {
            $tools[$Name] = @{ Installiert = [System.Collections.Generic.List[string]]::new(); Dienste = [System.Collections.Generic.List[string]]::new()
                Autostart = [System.Collections.Generic.List[string]]::new(); Prozesse = [System.Collections.Generic.List[string]]::new()
                Dateien = [System.Collections.Generic.List[string]]::new(); Pfade = [System.Collections.Generic.List[string]]::new()
                AutoBenutzer = [System.Collections.Generic.List[string]]::new(); AutoNetz = [System.Collections.Generic.List[string]]::new()
                DienstAuto = $false; Schluessel = $null }
        }
        return $tools[$Name]
    }
    $pfadDazu = {
        param([hashtable]$E, [AllowNull()][string]$Pfad)
        $n = ConvertTo-WaechterNormPfad $Pfad -OhneUmgebung
        if ($n -and -not (Get-SystemEnthalten $E.Pfade.ToArray() $n)) { $E.Pfade.Add($n) }
        return $n
    }
    $autoBenutzer = {
        param([hashtable]$E, [AllowNull()][string]$Pfad)
        if (-not $Pfad) { return }
        if (Test-WaechterNetzwerkPfad -Pfad $Pfad) { if (-not (Get-SystemEnthalten $E.AutoNetz.ToArray() $Pfad)) { $E.AutoNetz.Add($Pfad) }; return }
        if ((Test-WaechterBenutzerPfad $Pfad) -and $Pfad -notmatch '^(?i)[a-z]:\\ProgramData\\' -and -not (Get-SystemEnthalten $E.AutoBenutzer.ToArray() $Pfad)) { $E.AutoBenutzer.Add($Pfad) }
    }
    foreach ($d in $Dienste) {
        if ($null -eq $d) { continue }
        try {
            $exe = $null; if ($d.PathName) { $exe = Get-SystemPfadAusBefehl ([string]$d.PathName) }
            $name = Get-SystemFernwartungName -Text ([string]$d.Name)
            if (-not $name) { $name = Get-SystemFernwartungName -Text ([string]$d.DisplayName) }
            if (-not $name -and $exe) { $name = Get-SystemFernwartungName -Text ([System.IO.Path]::GetFileName($exe)) -Pfad $exe }
            if (-not $name) { continue }
            $e = & $eintrag $name
            $start = 'startet bei Bedarf'; $auto = $false
            if ([string]$d.StartMode -match '^(?i)auto') { $start = 'startet mit Windows'; $auto = $true } elseif ([string]$d.StartMode -match '^(?i)disabled') { $start = 'deaktiviert' }
            $zustand = 'gestoppt'; if (Get-SystemGleich ([string]$d.State) 'Running') { $zustand = 'laeuft' }
            $anzeige = [string]$d.DisplayName; if (-not $anzeige) { $anzeige = [string]$d.Name }
            $e.Dienste.Add(('"' + (ConvertTo-WaechterReinText $anzeige) + '" (' + $start + ', ' + $zustand + ')'))
            if ($auto) { $e.DienstAuto = $true }
            $n = & $pfadDazu $e $exe
            if ($auto) { & $autoBenutzer $e $n }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B12 Fernwartung (Dienste)' -Fehler $_ }
    }
    foreach ($s in $AutostartSchluessel) {
        foreach ($w in @(Get-WaechterRegistryWerte -Pfad $s)) {
            try {
                if ([string]::IsNullOrWhiteSpace([string]$w.Wert)) { continue }
                $exes = [System.Collections.Generic.List[string]]::new()
                $lesarten = Get-SystemAutostartPfade -Wert $w
                foreach ($ersetzt in @($true, $false)) {
                    foreach ($l in $lesarten) {
                        if ([bool]$l.Ersetzt -ne $ersetzt -or -not $l.Haupt) { continue }
                        $x = [string]$l.Haupt
                        if (-not $ersetzt -and $lesarten.Count -gt 1 -and -not (Get-SystemPfadIstAbsolut $x)) { continue }
                        if (-not $exes.Contains($x)) { $exes.Add($x) }
                    }
                }
                $name = Get-SystemFernwartungName -Text ([string]$w.Name)
                foreach ($x in $exes) {
                    if ($name) { break }
                    $name = Get-SystemFernwartungName -Text ($x.Substring($x.LastIndexOfAny([char[]]@([char]'\', [char]'/')) + 1)) -Pfad $x
                }
                if (-not $name) { continue }
                $e = & $eintrag $name
                $e.Autostart.Add(('Eintrag "' + $w.Name + '" in ' + $w.Schluessel))
                foreach ($x in $exes) {
                    $n = & $pfadDazu $e $x
                    & $autoBenutzer $e $n
                }
            } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B12 Fernwartung (Autostart)' -Fehler $_ }
        }
    }
    $shell = $null
    try {
        foreach ($o in $AutostartOrdner) {
            if (-not $o -or -not (Get-SystemWurzelFrei -Kontext $Kontext -Pfad $o)) { continue }
            $dateien = @(); try { $dateien = [System.IO.Directory]::GetFiles($o) } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B12 Fernwartung (Autostart-Ordner)' -Fehler $_ }
            foreach ($f in $dateien) {
                try {
                    if (Test-WaechterAusgeschlossen -Pfad $f) { continue }
                    $dn = [System.IO.Path]::GetFileName($f); $ziel = $f; $art = 'Datei'
                    if ($dn -match '(?i)\.lnk$') {
                        if (-not (Get-SystemDarfLesen $f)) { continue }
                        if ($null -eq $shell) { $shell = New-Object -ComObject WScript.Shell }
                        $ziel = [string]$shell.CreateShortcut($f).TargetPath; $art = 'Verknuepfung'
                    }
                    $name = Get-SystemFernwartungName -Text ([System.IO.Path]::GetFileNameWithoutExtension($dn))
                    if (-not $name -and $ziel) { $name = Get-SystemFernwartungName -Text ([System.IO.Path]::GetFileName($ziel)) -Pfad $ziel }
                    if (-not $name) { continue }
                    $e = & $eintrag $name
                    $e.Autostart.Add(($art + ' "' + $dn + '" im Autostart-Ordner ' + (Get-SystemKurzOrt $o)))
                    $n = & $pfadDazu $e $ziel
                    & $autoBenutzer $e $n
                } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B12 Fernwartung (Autostart-Ordner)' -Fehler $_ }
            }
        }
    } finally { if ($null -ne $shell) { try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($shell) } catch { } } }
    foreach ($pr in (Get-SystemInstallierteProgramme -Schluessel $UninstallSchluessel -Kontext $Kontext)) {
        try {
            $name = Get-SystemFernwartungName -Text ([string]$pr.Name)
            if (-not $name) { continue }
            $e = & $eintrag $name
            $txt = [string]$pr.Name; if ($pr.Version) { $txt += (' ' + $pr.Version) }
            if (-not (Get-SystemEnthalten $e.Installiert.ToArray() $txt)) { $e.Installiert.Add($txt) }
            if ($null -eq $e.Schluessel) { $e.Schluessel = [string]$pr.Schluessel }
            foreach ($sym in @($pr.Symbole)) { [void](& $pfadDazu $e (Get-SystemSymbolPfad ([string]$sym))) }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B12 Fernwartung (installierte Programme)' -Fehler $_ }
    }
    foreach ($p in $Prozesse) {
        if ($null -eq $p) { continue }
        try {
            $pname = [string]$p.Name; if (-not $pname) { continue }
            $exe = ConvertTo-WaechterNormPfad ([string]$p.ExecutablePath) -OhneUmgebung
            $name = Get-SystemFernwartungName -Text $pname -Pfad $exe -MitProzess
            if (-not $name) { continue }
            if ($exe -and (Test-WaechterAusgeschlossen -Pfad $exe)) { continue }
            $e = & $eintrag $name
            if ($e.Prozesse.Count -lt 5) { $e.Prozesse.Add(($pname + ' (PID ' + [int]$p.ProcessId + ')')) }
            [void](& $pfadDazu $e $exe)
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B12 Fernwartung (Prozesse)' -Fehler $_ }
    }
    foreach ($o in $DateiOrdner) {
        if (-not $o -or -not (Get-SystemWurzelFrei -Kontext $Kontext -Pfad $o)) { continue }
        $dateien = @(); try { $dateien = [System.IO.Directory]::GetFiles($o, '*.exe') } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B12 Fernwartung (Downloads/Desktop)' -Fehler $_ }
        foreach ($f in $dateien) {
            try {
                if (Test-WaechterAusgeschlossen -Pfad $f) { continue }
                $name = Get-SystemFernwartungName -Text ([System.IO.Path]::GetFileName($f)) -Pfad $f
                if (-not $name) { continue }
                $e = & $eintrag $name
                $n = & $pfadDazu $e $f
                if ($n -and -not (Get-SystemEnthalten $e.Dateien.ToArray() $n)) { $e.Dateien.Add($n) }
            } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B12 Fernwartung (Downloads/Desktop)' -Fehler $_ }
        }
    }
    foreach ($name in @($tools.Keys)) {
        try {
            $e = $tools[$name]
            $sigHaupt = $null; $hauptPfad = $null; $falsch = $null; $falschSig = $null; $geprueft = 0
            $kk = Get-SystemKonstanten
            $nichtGeprueft = [System.Collections.Generic.List[string]]::new()
            foreach ($p in $e.Pfade) {
                if ($geprueft -ge 4) { break }
                if (Test-WaechterAusgeschlossen -Pfad $p) { continue }
                $zug = Get-SystemZugriff $p
                if (-not $zug.Ok) { if ($nichtGeprueft.Count -lt 3) { $nichtGeprueft.Add(((ConvertTo-WaechterAnzeigeText $p) + ' (' + [string]$zug.Grund + ')')) }; continue }
                if (-not (Get-SystemDateiDa $p)) { continue }
                $geprueft++
                $sig = Get-SystemProzessSignatur -Kontext $Kontext -Pfad $p
                if ($null -eq $sigHaupt) { $sigHaupt = $sig; $hauptPfad = $p }
                if ($null -eq $falsch -and $kk.SigSchlecht.Contains([string]$sig.Status)) { $falsch = $p; $falschSig = $sig }
            }
            $teile = [System.Collections.Generic.List[string]]::new()
            if ($e.Installiert.Count -gt 0) { $teile.Add(('installiert (' + ($e.Installiert -join ', ') + ')')) }
            if ($e.Dienste.Count -gt 0) { $teile.Add(('Dienst ' + ($e.Dienste -join ', '))) }
            if ($e.Autostart.Count -gt 0) { $teile.Add(('Autostart: ' + ($e.Autostart -join ', '))) }
            if ($e.Prozesse.Count -gt 0) { $teile.Add(('laeuft gerade (' + ($e.Prozesse -join ', ') + ')')) }
            if ($e.Dateien.Count -gt 0) { $teile.Add(('Programmdatei ohne Installation: ' + ($e.Dateien -join ', '))) }
            $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('fernwartung')
            if ($e.Prozesse.Count -gt 0) { $ind.Add('fernwartung-laeuft') }
            $schwere = 'Info'
            $titel = 'Fernwartungsprogramm gefunden: ' + $name
            if ($e.Prozesse.Count -gt 0) { $titel = 'Fernwartungsprogramm laeuft: ' + $name }
            elseif ($e.Installiert.Count -gt 0 -or $e.Dienste.Count -gt 0) { $titel = 'Fernwartungsprogramm installiert: ' + $name }
            $text = $name + ' ist ein Fernwartungsprogramm: Damit kann jemand ueber das Internet Ihren Bildschirm sehen und den PC steuern. Gefunden: ' + ($teile -join '; ') + '.'
            if ($e.DienstAuto) { $text += ' Der Dienst startet mit Windows. Ist ein Kennwort fuer den unbeaufsichtigten Zugriff eingerichtet, kann sich jemand auch ohne Ihr Zutun verbinden.' }
            $text += ' Betrueger (z.B. angebliche Mitarbeiter von Microsoft, Bank oder Polizei am Telefon) und Angreifer nach einer Infektion nutzen solche Programme gern. Behalten Sie es nur, wenn Sie es selbst installiert haben und noch brauchen.'
            if ($null -ne $sigHaupt -and $null -eq $falsch) { $text += (' Die Programmdatei ist ' + (Get-SystemSignaturText $sigHaupt) + '.') }
            $ort = 'Fernwartung:' + $name
            if ($e.Pfade.Count -gt 0) { $ort = $e.Pfade[0] } elseif ($e.Schluessel) { $ort = $e.Schluessel }
            $aktion = New-WaechterAktion -Typ Keine
            $daten = @{ Hinweis = ('Gefunden: ' + ($teile -join '; ')) }
            if ($hauptPfad) { $daten.Ziel = $hauptPfad; $daten.ZielExistiert = $true; $daten.Signierer = [string]$sigHaupt.Signierer; $daten.SignaturStatus = [string]$sigHaupt.Status }
            $empf = 'Nur behalten, wenn Sie das Programm selbst installiert haben und brauchen. Sonst deinstallieren: Einstellungen > Apps > Installierte Apps > ' + $name + ' > Deinstallieren (eine Programmdatei ohne Installation einfach loeschen).'
            if ($null -ne $falsch) {
                $schwere = 'Mittel'; $ind.Add('fernwartung-unsigniert'); $ort = $falsch
                $titel = 'Fernwartungsprogramm ohne gueltige Signatur: ' + $name
                $text += (' Achtung: Die Programmdatei ' + $falsch + ' ist ' + (Get-SystemSignaturText $falschSig) + '. Echte Fernwartungsprogramme sind vom Hersteller signiert - das kann eine gefaelschte oder veraenderte Version mit Schadfunktion sein.')
                $daten.Ziel = $falsch; $daten.ZielExistiert = $true; $daten.Signierer = [string]$falschSig.Signierer; $daten.SignaturStatus = [string]$falschSig.Status
            }
            if ($e.AutoBenutzer.Count -gt 0) {
                $schwere = 'Mittel'; $ind.Add('fernwartung-autostart-benutzerordner')
                if ($null -eq $falsch) { $titel = 'Fernwartungsprogramm startet automatisch aus dem Benutzerordner: ' + $name }
                $text += (' Achtung: Das Programm startet automatisch aus einem Benutzerordner (' + (ConvertTo-WaechterAnzeigeText ($e.AutoBenutzer -join ', ')) + '). Normale Installationen liegen unter "C:\Program Files"; so richten Angreifer einen versteckten Fernzugriff ein.')
            }
            if ($e.AutoNetz.Count -gt 0) {
                $schwere = 'Hoch'; $ind.Add('netzwerkpfad')
                $titel = 'Fernwartungsprogramm startet automatisch von einem Netzwerkpfad: ' + $name
                $text += (' Achtung: Das Programm startet automatisch von einem Netzwerkpfad (' + (ConvertTo-WaechterAnzeigeText ($e.AutoNetz -join ', ')) + '; ' + $kk.NetzGrund + '). Wer diesen Ort kontrolliert, kann das Programm jederzeit austauschen.')
            }
            if ($null -ne $falsch -and (Register-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $falsch -Schwere $schwere)) {
                $da = Get-SystemDateiAktion -Pfad $falsch -Signatur $falschSig
                $aktion = $da.Aktion
                if ($da.DateiHash) { $daten.DateiHash = $da.DateiHash }
                if ([string]::Equals([string]$aktion.Typ, 'Datei', [System.StringComparison]::Ordinal)) { $empf = 'Programmdatei in Quarantaene verschieben (Aktion ausfuehren). Brauchen Sie das Programm, laden Sie es neu von der Seite des Herstellers. ' + $empf }
            }
            if ($nichtGeprueft.Count -gt 0) { $text += (' Nicht geprueft: ' + ($nichtGeprueft -join '; ') + '.') }
            if ($e.Prozesse.Count -gt 0) { $empf = 'Laeuft gerade eine Sitzung, die Sie nicht selbst wollten: Programm sofort beenden und die Internetverbindung trennen. ' + $empf }
            $empf += ' Hatte jemand Fremdes Zugriff: Passwoerter (E-Mail, Bank) von einem anderen Geraet aus aendern und bei Bankdaten sofort die Bank anrufen.'
            $fname = $name
            if ($ort -match '^(?:[a-zA-Z]:\\|\\\\)') { $fname = [System.IO.Path]::GetFileName($ort) } elseif ($ort -match '^(?i)HK(?:LM|CU):') { $fname = '' }
            New-WaechterFund -Modul System -Kategorie 'Fernwartung' -Schwere $schwere -Titel $titel -Beschreibung $text -Ort $ort -Name $fname -Wert '' `
                -Aktion $aktion -Empfehlung $empf -Indikatoren $ind.ToArray() -Daten $daten
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B12 Fernwartung' -Fehler $_ }
    }
}

function Get-SystemGeladeneTreiber {
    param([AllowNull()][psobject]$Kontext)
    $erg = @{ Treiber = $null; Geraete = (Get-SystemTabelle); Fehler = $null; NativAus = $false }
    $laufwerke = @()
    try { $laufwerke = [System.IO.DriveInfo]::GetDrives() } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (Laufwerke zuordnen)' -Fehler $_ }
    foreach ($lw in $laufwerke) {
        try {
            if ($lw.DriveType -eq [System.IO.DriveType]::Network) { continue }
            $b = ([string]$lw.Name).Substring(0, 2)
            $ziel = Get-WaechterDosGeraetZiel -Laufwerk $b
            if ($null -eq $ziel) { continue }
            $ziel = [string]$ziel
            if ($ziel.StartsWith('\Device\', [System.StringComparison]::OrdinalIgnoreCase) -and -not $erg.Geraete.ContainsKey($ziel)) { $erg.Geraete[$ziel] = $b }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (Laufwerke zuordnen)' -Fehler $_ }
    }
    try {
        $r = Get-WaechterGeladeneTreiber
        if ($null -eq $r) { $erg.NativAus = $true; return $erg }
        $liste = [System.Collections.Generic.List[string]]::new()
        foreach ($t in @($r.Treiber)) { if (-not [string]::IsNullOrEmpty([string]$t)) { $liste.Add([string]$t) } }
        if ($liste.Count -eq 0) {
            $grund = [string]$r.Fehler
            if (-not $grund) { $grund = 'Liste der geladenen Treiber ist leer' }
            $erg.Fehler = $grund
            return $erg
        }
        if (-not [string]::IsNullOrEmpty([string]$r.Fehler)) { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (geladene Treiber)' -Fehler ([string]$r.Fehler) }
        if ([int]$r.OhneName -gt 0) { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (geladene Treiber)' -Fehler ([string]$r.OhneName + ' geladene(r) Treiber ohne lesbaren Namen') }
        $erg.Treiber = [string[]]$liste.ToArray()
    } catch { $erg.Fehler = ('Liste der geladenen Treiber nicht lesbar: ' + $_.Exception.Message) }
    return $erg
}

function Get-SystemTreiberPfad {
    param([AllowNull()][string]$Pfad, [AllowNull()][string]$Windows, [AllowNull()][hashtable]$Geraete)
    if ([string]::IsNullOrWhiteSpace($Pfad)) { return $null }
    $o = [System.StringComparison]::OrdinalIgnoreCase
    $leer = $script:WaechterAsciiLeerraum
    $p = $Pfad.Trim($leer).Trim([char]34).Trim($leer)
    if ($p.Length -eq 0) { return $null }
    if (Test-WaechterNetzwerkPfad $p) { return (ConvertTo-WaechterNormPfad $p -OhneUmgebung) }
    $k = Get-SystemKonstanten
    $win = [string]$Windows
    if ([string]::IsNullOrEmpty($win)) { $win = [Environment]::GetFolderPath([Environment+SpecialFolder]::Windows) }
    $win = $win.TrimEnd([char]'\')
    if ($p.StartsWith('\SystemRoot\', $o)) { $p = $win + $p.Substring(11) }
    elseif ($p.StartsWith('\??\', [System.StringComparison]::Ordinal) -or $p.StartsWith('\\?\', [System.StringComparison]::Ordinal) -or
        $p.StartsWith('\\.\', [System.StringComparison]::Ordinal)) { $p = $p.Substring(4) }
    elseif ($p.StartsWith('\DosDevices\', $o)) { $p = $p.Substring(12) }
    elseif ($p.StartsWith('\GLOBAL??\', $o)) { $p = $p.Substring(10) }
    elseif ($p.StartsWith('\Device\', $o)) {
        $treffer = $null
        if ($null -ne $Geraete) {
            foreach ($g in @($Geraete.Keys)) {
                $gk = [string]$g
                if ($p.Length -gt $gk.Length -and $p.StartsWith($gk, $o) -and [int]$p[$gk.Length] -eq 92) { $treffer = [string]$Geraete[$g] + $p.Substring($gk.Length); break }
            }
        }
        if ($null -eq $treffer) { return $null }
        $p = $treffer
    } elseif ($p.StartsWith('\', [System.StringComparison]::Ordinal)) {
        if ($win.Length -lt 2) { return $null }
        $p = $win.Substring(0, 2) + $p
    } elseif (-not $k.TreiberLaufwerk.IsMatch($p)) {
        if ($p.StartsWith('SystemRoot\', $o)) { $p = $p.Substring(11) }
        if ($p.IndexOf([char]':') -ge 0) { return $null }
        $p = $win + '\' + $p
    }
    if (Test-WaechterNetzwerkPfad $p) { return (ConvertTo-WaechterNormPfad $p -OhneUmgebung) }
    if (-not $k.TreiberLaufwerk.IsMatch($p)) { return $null }
    return (ConvertTo-WaechterNormPfad $p -OhneUmgebung)
}

function Get-SystemTreiberBenutzerMuster {
    if ($null -ne $script:SystemTreiberBenutzerRx) { return $script:SystemTreiberBenutzerRx }
    $k = Get-SystemKonstanten
    $teile = [System.Collections.Generic.List[string]]::new()
    $teile.Add('^[a-z]:\\(?:users|temp|tmp|windows\\temp)\\')
    $teile.Add('^[a-z]:\\\$recycle\.bin\\')
    $ordner = [System.Collections.Generic.List[string]]::new()
    foreach ($t in (Get-SystemTempOrdner).Ordner) { $ordner.Add($t) }
    foreach ($art in @('AppData', 'LocalAppData', 'Profil', 'Benutzer', 'Desktop', 'Dokumente')) { $ordner.Add((Get-SystemBekannterOrdner -Art $art)) }
    $ordner.Add([string](Get-SystemDownloadsOrdner -Profil (Get-SystemBekannterOrdner -Art 'Profil')))
    foreach ($x in $ordner) {
        if ([string]::IsNullOrWhiteSpace($x)) { continue }
        $n = ConvertTo-WaechterNormPfad $x -OhneUmgebung
        if (-not $n -or $n.Length -le 3 -or -not $k.TreiberLaufwerk.IsMatch($n)) { continue }
        $teile.Add('^' + [regex]::Escape($n.TrimEnd([char]'\')) + '\\')
    }
    $script:SystemTreiberBenutzerRx = New-WaechterRegex -Muster ('(?:' + ($teile -join ')|(?:') + ')')
    return $script:SystemTreiberBenutzerRx
}

function Get-SystemLaufwerkArt {
    param([Parameter(Mandatory = $true)][string]$Buchstabe, [AllowNull()][hashtable]$Vorgabe, [AllowNull()][hashtable]$Cache)
    $b = $Buchstabe.Substring(0, 1).ToUpperInvariant()
    if ($null -ne $Vorgabe) {
        foreach ($schl in @($Vorgabe.Keys)) { if ([string]::Equals([string]$schl, $b, [System.StringComparison]::OrdinalIgnoreCase)) { return [string]$Vorgabe[$schl] } }
        return 'Fixed'
    }
    if ($null -ne $Cache -and $Cache.ContainsKey($b)) { return [string]$Cache[$b] }
    $art = 'Unknown'
    try { $art = [string]([System.IO.DriveInfo]::new($b)).DriveType } catch { $art = 'Unknown' }
    if ($null -ne $Cache) { $Cache[$b] = $art }
    return $art
}

function Get-SystemTreiberOrt {
    param([AllowNull()][string]$Roh, [Parameter(Mandatory = $true)][hashtable]$Daten, [AllowNull()][hashtable]$Cache)
    $k = Get-SystemKonstanten
    $r = [string]$Roh
    $gemerkt = $null
    if ($null -ne $Cache) {
        if (-not $Cache.ContainsKey('#Orte')) { $Cache['#Orte'] = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::Ordinal) }
        $gemerkt = $Cache['#Orte']
        $alt = $null
        if ($gemerkt.TryGetValue($r, [ref]$alt)) { return $alt }
    }
    $o = Get-SystemTreiberOrtNeu -Roh $r -Daten $Daten -Cache $Cache -Konstanten $k
    if ($null -ne $gemerkt) { $gemerkt[$r] = $o }
    return $o
}

function Get-SystemTreiberOrtNeu {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Roh, [Parameter(Mandatory = $true)][hashtable]$Daten, [AllowNull()][hashtable]$Cache,
        [Parameter(Mandatory = $true)][hashtable]$Konstanten)
    $k = $Konstanten
    $r = $Roh
    $o = @{ Roh = $r; Pfad = $null; Anzeige = (ConvertTo-WaechterAnzeigeText $r); Name = ''; Netz = $false; Benutzer = $false; Wechsel = $false
        LaufwerkArt = ''; Unsichtbar = (Get-SystemUnsichtbar $r); DriverStore = $false; Defender = $false }
    if ([string]::IsNullOrWhiteSpace($r)) { return $o }
    $p = Get-SystemTreiberPfad -Pfad $r -Windows ([string]$Daten.Windows) -Geraete $Daten.Geraete
    $text = $r; if ($p) { $text = [string]$p }
    $text = $text.TrimEnd($script:WaechterAsciiLeerraum).TrimEnd([char]34)
    $o.Name = $text.Substring($text.LastIndexOfAny([char[]]@([char]'\', [char]'/')) + 1)
    if (-not $p) { return $o }
    $o.Pfad = [string]$p; $o.Anzeige = ConvertTo-WaechterAnzeigeText $p
    if (Test-WaechterNetzwerkPfad $p) { $o.Netz = $true; return $o }
    $rx = $Daten.BenutzerMuster; if ($null -eq $rx) { $rx = Get-SystemTreiberBenutzerMuster }
    $o.Benutzer = $rx.IsMatch($p)
    $o.LaufwerkArt = Get-SystemLaufwerkArt -Buchstabe $p.Substring(0, 1) -Vorgabe $Daten.LaufwerkTyp -Cache $Cache
    $o.Wechsel = $k.TreiberWechsel.Contains($o.LaufwerkArt)
    $store = $null; $def = $null
    if ($null -ne $Cache -and $Cache.ContainsKey('#DriverStore')) { $store = [string]$Cache['#DriverStore']; $def = [string]$Cache['#Defender'] }
    else {
        $win = [string]$Daten.Windows; if (-not $win) { $win = Get-SystemBekannterOrdner -Art 'Windows' }
        $store = ''; if ($win) { $store = $win.TrimEnd([char]'\') + '\System32\DriverStore\' }
        $pd = Get-SystemBekannterOrdner -Art 'ProgramData'
        $def = ''; if ($pd) { $def = $pd + '\Microsoft\Windows Defender\' }
        if ($null -ne $Cache) { $Cache['#DriverStore'] = $store; $Cache['#Defender'] = $def }
    }
    if ($store) { $o.DriverStore = $p.StartsWith($store, [System.StringComparison]::OrdinalIgnoreCase) }
    if ($def) { $o.Defender = $p.StartsWith($def, [System.StringComparison]::OrdinalIgnoreCase) }
    return $o
}

function Get-SystemTreiberZustand {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $np = Get-SystemZugriff $Pfad
    if (-not $np.Ok) {
        $g = [string]$np.Grund; if (-not $g) { $g = (Get-SystemKonstanten).NetzGrund }
        return @{ Zustand = 'NichtGeprueft'; Grund = $g }
    }
    if ($np.Existiert) { return @{ Zustand = 'Da'; Grund = $null } }
    return @{ Zustand = 'Fehlt'; Grund = $null }
}

function Get-SystemTreiberGeladenMenge {
    param([AllowNull()][psobject]$Kontext, [Parameter(Mandatory = $true)][hashtable]$Daten)
    $m = Get-SystemMenge @()
    foreach ($r in @($Daten.Geladen)) {
        if ([string]::IsNullOrWhiteSpace([string]$r)) { continue }
        try {
            $p = Get-SystemTreiberPfad -Pfad ([string]$r) -Windows ([string]$Daten.Windows) -Geraete $Daten.Geraete
            if ($p) { [void]$m.Add([string]$p) }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (geladene Treiber)' -Fehler $_ }
    }
    return , $m
}

function Read-SystemDateiBytes {
    param([Parameter(Mandatory = $true)][System.IO.Stream]$Strom, [Parameter(Mandatory = $true)][long]$Ab, [Parameter(Mandatory = $true)][long]$Anzahl)
    if ($Ab -lt 0 -or $Ab -ge $Strom.Length -or $Anzahl -le 0) { return , ([byte[]]::new(0)) }
    $n = [int][Math]::Min($Anzahl, $Strom.Length - $Ab)
    $puffer = [byte[]]::new($n)
    [void]$Strom.Seek($Ab, [System.IO.SeekOrigin]::Begin)
    $gelesen = 0
    while ($gelesen -lt $n) {
        $r = $Strom.Read($puffer, $gelesen, $n - $gelesen)
        if ($r -le 0) { break }
        $gelesen += $r
    }
    if ($gelesen -lt $n) { $kurz = [byte[]]::new($gelesen); [Array]::Copy($puffer, $kurz, $gelesen); return , $kurz }
    return , $puffer
}

function Get-SystemPeDateiPos {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][object]$Abschnitte, [Parameter(Mandatory = $true)][long]$Rva)
    foreach ($s in $Abschnitte) {
        if ($Rva -ge $s[0] -and $Rva -lt ($s[0] + $s[1])) {
            $d = $Rva - $s[0]
            if ($d -ge $s[2]) { return [long]-1 }
            return [long]($s[3] + $d)
        }
    }
    return [long]-1
}

function Get-SystemResEintraege {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Daten, [Parameter(Mandatory = $true)][long]$Ab)
    $liste = [System.Collections.Generic.List[long[]]]::new()
    if ($Ab -lt 0 -or ($Ab + 16) -gt $Daten.Length) { return , $liste }
    $n = [Math]::Min(512, [int][BitConverter]::ToUInt16($Daten, [int]$Ab + 12) + [int][BitConverter]::ToUInt16($Daten, [int]$Ab + 14))
    $hoch = [long]2147483648; $rest = [long]2147483647
    for ($i = 0; $i -lt $n; $i++) {
        $e = [int]$Ab + 16 + (8 * $i)
        if (($e + 8) -gt $Daten.Length) { break }
        $name = [long][BitConverter]::ToUInt32($Daten, $e); $ziel = [long][BitConverter]::ToUInt32($Daten, $e + 4)
        $id = [long]-1; if (($name -band $hoch) -eq 0) { $id = $name }
        $dir = [long]0; if (($ziel -band $hoch) -ne 0) { $dir = [long]1 }
        $liste.Add([long[]]@($id, ($ziel -band $rest), $dir))
    }
    return , $liste
}

function Get-SystemVersionsBlockNamen {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Daten)
    $namen = [System.Collections.Generic.List[string]]::new()
    $uni = [System.Text.Encoding]::Unicode
    $oi = [System.StringComparison]::OrdinalIgnoreCase
    $stapel = [System.Collections.Generic.Stack[int[]]]::new()
    $stapel.Push([int[]]@(0, $Daten.Length, 0))
    $schritte = 0
    while ($stapel.Count -gt 0 -and $schritte -lt 2000) {
        $s = $stapel.Pop(); $pos = $s[0]; $ende = $s[1]; $tiefe = $s[2]
        while (($pos + 6) -le $ende -and $schritte -lt 2000) {
            $schritte++
            $laenge = [int][BitConverter]::ToUInt16($Daten, $pos)
            if ($laenge -lt 6 -or ($pos + $laenge) -gt $ende) { break }
            $wertLaenge = [int][BitConverter]::ToUInt16($Daten, $pos + 2)
            $typ = [int][BitConverter]::ToUInt16($Daten, $pos + 4)
            $blockEnde = $pos + $laenge
            $roh = $uni.GetString($Daten, $pos + 6, ([Math]::Min($blockEnde - $pos - 6, 256) -band -2))
            $nz = $roh.IndexOf([char]0)
            if ($nz -ge 0) {
                $schl = $roh.Substring(0, $nz)
                $w = ($pos + 6 + (2 * $nz) + 2 + 3) -band -4
                if ([string]::Equals($schl, 'OriginalFilename', $oi) -or [string]::Equals($schl, 'InternalName', $oi)) {
                    if ($w -lt $blockEnde) {
                        $wert = $uni.GetString($Daten, $w, (($blockEnde - $w) -band -2))
                        $wz = $wert.IndexOf([char]0); if ($wz -ge 0) { $wert = $wert.Substring(0, $wz) }
                        if ($wert.Length -gt 0) { $namen.Add($wert) }
                    }
                } elseif ($tiefe -lt 4) {
                    $wb = $wertLaenge; if ($typ -eq 1) { $wb = $wertLaenge * 2 }
                    $kind = ($w + $wb + 3) -band -4
                    if ($kind -lt $blockEnde) { $stapel.Push([int[]]@($kind, $blockEnde, ($tiefe + 1))) }
                }
            }
            $pos = ($blockEnde + 3) -band -4
        }
    }
    return , $namen
}

function Get-SystemPeVersionNamen {
    param([Parameter(Mandatory = $true)][string]$Pfad)
    $erg = @{ Ok = $false; Namen = [string[]]@(); Grund = ''; Ausnahme = $false }
    $np = Get-SystemZugriff $Pfad
    if (-not $np.Ok) { $erg.Grund = [string]$np.Grund; if (-not $erg.Grund) { $erg.Grund = (Get-SystemKonstanten).NetzGrund }; return $erg }
    if (-not $np.Existiert) { $erg.Grund = 'Datei nicht vorhanden'; return $erg }
    if ($np.NurOnline) { $erg.Grund = 'Datei liegt nur online vor und wird nicht heruntergeladen'; return $erg }
    $p = $Pfad; if ($np.Normiert) { $p = [string]$np.Normiert }
    $fs = $null
    try {
        $fs = [System.IO.File]::Open($p, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
        $kopf = Read-SystemDateiBytes -Strom $fs -Ab 0 -Anzahl 4096
        if ($kopf.Length -lt 64 -or $kopf[0] -ne 0x4D -or $kopf[1] -ne 0x5A) { $erg.Grund = 'kein Programmkopf'; return $erg }
        $pe = [BitConverter]::ToInt32($kopf, 0x3C)
        if ($pe -lt 4 -or $pe -gt 65536) { $erg.Grund = 'Programmkopf beschaedigt'; return $erg }
        if (($pe + 24) -gt $kopf.Length) { $kopf = Read-SystemDateiBytes -Strom $fs -Ab 0 -Anzahl ($pe + 4096) }
        if (($pe + 24) -gt $kopf.Length -or $kopf[$pe] -ne 0x50 -or $kopf[$pe + 1] -ne 0x45 -or $kopf[$pe + 2] -ne 0 -or $kopf[$pe + 3] -ne 0) { $erg.Grund = 'kein PE-Kopf'; return $erg }
        $anzAbschnitte = [int][BitConverter]::ToUInt16($kopf, $pe + 6)
        $optGroesse = [int][BitConverter]::ToUInt16($kopf, $pe + 20)
        $opt = $pe + 24
        $kopfEnde = $opt + $optGroesse + (40 * $anzAbschnitte)
        if ($anzAbschnitte -gt 96 -or $optGroesse -lt 2) { $erg.Grund = 'Programmkopf beschaedigt'; return $erg }
        if ($kopfEnde -gt $kopf.Length) { $kopf = Read-SystemDateiBytes -Strom $fs -Ab 0 -Anzahl $kopfEnde }
        if ($kopfEnde -gt $kopf.Length) { $erg.Grund = 'Programmkopf beschaedigt'; return $erg }
        $magic = [int][BitConverter]::ToUInt16($kopf, $opt)
        $anzOff = 92; $dirOff = 96
        if ($magic -eq 0x20B) { $anzOff = 108; $dirOff = 112 } elseif ($magic -ne 0x10B) { $erg.Grund = 'unbekannter Programmkopf'; return $erg }
        if (($dirOff + 24) -gt $optGroesse -or [long][BitConverter]::ToUInt32($kopf, $opt + $anzOff) -lt 3) { $erg.Ok = $true; return $erg }
        $resRva = [long][BitConverter]::ToUInt32($kopf, $opt + $dirOff + 16)
        $resGroesse = [long][BitConverter]::ToUInt32($kopf, $opt + $dirOff + 20)
        if ($resRva -eq 0 -or $resGroesse -eq 0) { $erg.Ok = $true; return $erg }
        $abschnitte = [System.Collections.Generic.List[long[]]]::new()
        for ($i = 0; $i -lt $anzAbschnitte; $i++) {
            $s = $opt + $optGroesse + (40 * $i)
            $vg = [long][BitConverter]::ToUInt32($kopf, $s + 8); $va = [long][BitConverter]::ToUInt32($kopf, $s + 12)
            $roh = [long][BitConverter]::ToUInt32($kopf, $s + 16); $rohAb = [long][BitConverter]::ToUInt32($kopf, $s + 20)
            $abschnitte.Add([long[]]@($va, [Math]::Max($vg, $roh), $roh, $rohAb))
        }
        $resAb = Get-SystemPeDateiPos -Abschnitte $abschnitte -Rva $resRva
        if ($resAb -lt 0) { $erg.Grund = 'Ressourcen liegen ausserhalb der Datei'; return $erg }
        $res = Read-SystemDateiBytes -Strom $fs -Ab $resAb -Anzahl ([Math]::Min($resGroesse, [long]1048576))
        $blaetter = [System.Collections.Generic.List[long[]]]::new()
        foreach ($e1 in (Get-SystemResEintraege -Daten $res -Ab 0)) {
            if ($e1[0] -ne 16 -or $e1[2] -ne 1) { continue }
            foreach ($e2 in (Get-SystemResEintraege -Daten $res -Ab $e1[1])) {
                if ($e2[2] -ne 1) { continue }
                foreach ($e3 in (Get-SystemResEintraege -Daten $res -Ab $e2[1])) {
                    if ($e3[2] -ne 0 -or ($e3[1] + 8) -gt $res.Length -or $blaetter.Count -ge 8) { continue }
                    $blaetter.Add([long[]]@([long][BitConverter]::ToUInt32($res, [int]$e3[1]), [long][BitConverter]::ToUInt32($res, [int]$e3[1] + 4)))
                }
            }
        }
        $namen = [System.Collections.Generic.List[string]]::new()
        $leer = $script:WaechterAsciiLeerraum
        foreach ($b in $blaetter) {
            $ab = Get-SystemPeDateiPos -Abschnitte $abschnitte -Rva $b[0]
            if ($ab -lt 0 -or $b[1] -lt 6) { continue }
            $block = Read-SystemDateiBytes -Strom $fs -Ab $ab -Anzahl ([Math]::Min($b[1], [long]65536))
            foreach ($n in (Get-SystemVersionsBlockNamen -Daten $block)) {
                $t = ([string]$n).Trim($leer).Trim([char]34).Trim($leer)
                $t = $t.Substring($t.LastIndexOfAny([char[]]@([char]'\', [char]'/')) + 1)
                if ($t -and -not (Get-SystemEnthalten -Liste $namen.ToArray() -Wert $t)) { $namen.Add($t) }
            }
        }
        $erg.Namen = [string[]]$namen.ToArray()
        $erg.Ok = $true
    } catch { $erg.Ok = $false; $erg.Ausnahme = $true; $erg.Grund = $_.Exception.Message }
    finally { if ($null -ne $fs) { $fs.Dispose() } }
    return $erg
}

function Get-SystemTreiberVersion {
    param([AllowNull()][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Pfad, [AllowNull()][hashtable]$Vorgabe)
    if ($null -ne $Vorgabe) {
        foreach ($s in @($Vorgabe.Keys)) { if (Get-SystemGleich ([string]$s) $Pfad) { return @{ Ok = $true; Namen = [string[]]@($Vorgabe[$s]); Grund = '' } } }
        return @{ Ok = $true; Namen = [string[]]@(); Grund = '' }
    }
    $tab = $null
    if ($null -ne $Kontext) {
        if (-not $Kontext.Cache.ContainsKey('System.PeVersion')) { $Kontext.Cache['System.PeVersion'] = Get-SystemTabelle }
        $tab = $Kontext.Cache['System.PeVersion']
        if ($tab.ContainsKey($Pfad)) { return $tab[$Pfad] }
    }
    $r = Get-SystemPeVersionNamen -Pfad $Pfad
    if ($null -ne $tab) { $tab[$Pfad] = $r }
    if ($r.Ausnahme -eq $true) {
        Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B4/B13 Treiber (Versionsinfo)' -Fehler ('Versionsinfo von ' + (ConvertTo-WaechterAnzeigeText $Pfad) + ' nicht lesbar, Abgleich nur ueber den Dateinamen: ' + [string]$r.Grund)
    }
    return $r
}

function Get-SystemTreiberListeTreffer {
    param([AllowNull()][string]$Name, [AllowNull()][AllowEmptyCollection()][string[]]$VersionNamen)
    $k = Get-SystemKonstanten
    $passend = ''; $nachVersion = $null
    foreach ($v in @($VersionNamen)) {
        if (-not $v -or -not $k.TreiberListeVersion.ContainsKey([string]$v)) { continue }
        $passend = [string]$v; $nachVersion = $k.TreiberListeVersion[$passend]; break
    }
    if ($Name -and $k.TreiberListeDatei.ContainsKey($Name)) { return @{ Eintrag = $k.TreiberListeDatei[$Name]; Umbenannt = $false; Version = $passend } }
    if ($null -ne $nachVersion) { return @{ Eintrag = $nachVersion; Umbenannt = $true; Version = $passend } }
    return $null
}

function Get-SystemTreiberSperrlisteAus {
    param([AllowNull()][psobject]$Kontext, [AllowNull()][hashtable]$Daten)
    if ($null -eq $Daten) {
        $schl = 'System.SperrlisteAus'
        if ($null -ne $Kontext -and $Kontext.Cache.ContainsKey($schl)) { return [bool]$Kontext.Cache[$schl] }
        $ci = 'HKLM:\SYSTEM\CurrentControlSet\Control\CI'
        $Daten = @{ Sperrliste = (Get-SystemRegZahl -Pfad ($ci + '\Config') -Name 'VulnerableDriverBlocklistEnable')
            SModus = (Get-SystemRegZahl -Pfad ($ci + '\Policy') -Name 'SkuPolicyRequired')
            SmartApp = (Get-SystemRegZahl -Pfad ($ci + '\Policy') -Name 'VerifiedAndReputablePolicyState')
            Hvci = (Get-SystemRegZahl -Pfad 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' -Name 'Enabled') }
        $aus = Get-SystemTreiberSperrlisteAus -Daten $Daten
        if ($null -ne $Kontext) { $Kontext.Cache[$schl] = $aus }
        return $aus
    }
    if ($Daten.Hvci -eq 1 -or $Daten.SModus -eq 1 -or $Daten.SmartApp -eq 1) { return $false }
    return ($null -ne $Daten.Sperrliste -and [int]$Daten.Sperrliste -eq 0)
}

function Get-SystemTreiberListeSatz {
    param([Parameter(Mandatory = $true)][hashtable]$Treffer, [AllowNull()][string]$Dateiname, [switch]$SperrlisteAus)
    $e = $Treffer.Eintrag
    $datei = ConvertTo-WaechterAnzeigeText $Dateiname
    if ($Treffer.Umbenannt) {
        $t = 'Die Datei heisst "' + $datei + '", laut ihrer Versionsinfo ist sie aber "' + (ConvertTo-WaechterAnzeigeText ([string]$Treffer.Version)) + '" - ein bekannter verwundbarer Treiber von ' + [string]$e.Werkzeug +
            ' unter falschem Namen. Genau so verstecken Treiber-Lader wie "' + ('kd' + 'mapper') + '" ihren Treiber, um eigenen Code an den Schutzfunktionen von Windows vorbei in den Windows-Kern zu bringen (Cheats, Rootkits, Virenschutz-Killer).'
    } else {
        $t = '"' + $datei + '" gehoert zu ' + [string]$e.Werkzeug + ' und steht auf oeffentlichen Listen verwundbarer Treiber. Schadprogramme und Cheat-Werkzeuge laden solche Treiber, um eigenen Code an den Schutzfunktionen von Windows vorbei in den Windows-Kern zu bringen oder den Virenschutz abzuschalten.'
    }
    $t += ' Beleg: ' + [string]$e.Beleg
    if ($SperrlisteAus) { $t += ' Die Microsoft-Sperrliste fuer anfaellige Treiber ist auf diesem PC ausgeschaltet, Windows haelt solche Treiber deshalb nicht auf.' }
    return $t
}

function Get-SystemTreiberDateiListe {
    param([AllowNull()][psobject]$Kontext, [Parameter(Mandatory = $true)][string]$Pfad, [Parameter(Mandatory = $true)][string]$Name,
        [AllowNull()][hashtable]$Vorgabe, [AllowNull()][regex]$BenutzerMuster, [switch]$SperrlisteAus)
    $v = Get-SystemTreiberVersion -Kontext $Kontext -Pfad $Pfad -Vorgabe $Vorgabe
    $tr = Get-SystemTreiberListeTreffer -Name $Name -VersionNamen $v.Namen
    if ($null -eq $tr) { return $null }
    $nameAnz = ConvertTo-WaechterAnzeigeText $Name
    $satz = Get-SystemTreiberListeSatz -Treffer $tr -Dateiname $Name -SperrlisteAus:$SperrlisteAus
    $erg = @{ Grund = $null; Treffer = $tr; Satz = $satz }
    if ($tr.Umbenannt) {
        $erg.Grund = @{ Schwere = 'Kritisch'; Kategorie = 'Treiber'; Ind = @('verwundbarer-treiber', 'verwundbarer-treiber-umbenannt', 'getarnte-datei'); Tarnung = $true
            Titel = ('Verwundbarer Treiber unter falschem Namen: ' + $nameAnz); Text = $satz; Verwundbar = $true; Treffer = $tr; SignaturSatz = $true }
        return $erg
    }
    $rx = $BenutzerMuster; if ($null -eq $rx) { $rx = Get-SystemTreiberBenutzerMuster }
    if ($rx.IsMatch($Pfad)) {
        $erg.Grund = @{ Schwere = 'Hoch'; Kategorie = 'Treiber'; Ind = @('verwundbarer-treiber', 'treiber-benutzerordner'); Tarnung = $false
            Titel = ('Verwundbarer Treiber in einem Benutzerordner: ' + $nameAnz); Verwundbar = $true; Treffer = $tr; SignaturSatz = $true
            Text = ($satz + ' Die Datei liegt in einem Ordner, in den jedes Programm schreiben kann (z.B. Temp, AppData, Downloads, Desktop oder Oeffentlich). Programme richten ihre Treiber nicht dort ein; so legen Treiber-Lader sie ab, bevor sie sie laden.') }
    }
    return $erg
}

function Get-SystemTreiberDienste {
    param([AllowNull()][psobject]$Kontext)
    $erg = @{ Dienste = $null; Fehler = $null }
    $basis = $null; $schl = $null
    $ohne = [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames
    try {
        $basis = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
        $schl = $basis.OpenSubKey('SYSTEM\CurrentControlSet\Services', $false)
        if ($null -eq $schl) { $erg.Fehler = 'Schluessel HKLM\SYSTEM\CurrentControlSet\Services nicht vorhanden'; return $erg }
        $liste = [System.Collections.Generic.List[object]]::new()
        $fehler = 0; $text = ''
        foreach ($name in $schl.GetSubKeyNames()) {
            $u = $null
            try {
                $u = $schl.OpenSubKey($name, $false)
                if ($null -eq $u) { continue }
                $typ = $u.GetValue('Type', $null)
                if (-not ($typ -is [int]) -or ([int]$typ -ne 1 -and [int]$typ -ne 2)) { continue }
                $liste.Add([pscustomobject]@{ Name = [string]$name; Bild = [string]$u.GetValue('ImagePath', $null, $ohne); Start = $u.GetValue('Start', $null); Typ = [int]$typ })
            } catch { $fehler++; if (-not $text) { $text = [string]$name + ': ' + $_.Exception.Message } }
            finally { if ($null -ne $u) { $u.Close() } }
        }
        if ($fehler -gt 0) { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (Dienste)' -Fehler ([string]$fehler + ' Dienst-Schluessel nicht lesbar, z.B. ' + $text) }
        $erg.Dienste = $liste.ToArray()
    } catch { $erg.Fehler = $_.Exception.Message }
    finally {
        if ($null -ne $schl) { $schl.Close() }
        if ($null -ne $basis) { $basis.Close() }
    }
    return $erg
}

function Get-SystemTreiberWechselText {
    param([Parameter(Mandatory = $true)][hashtable]$Ort)
    $lw = ''; if ($Ort.Pfad) { $lw = ([string]$Ort.Pfad).Substring(0, 2) }
    if ([string]::Equals([string]$Ort.LaufwerkArt, 'NoRootDirectory', [System.StringComparison]::OrdinalIgnoreCase)) {
        return ('Die Datei lag auf Laufwerk ' + $lw + ', das es gerade nicht gibt - typisch fuer einen USB-Stick, der wieder abgezogen wurde. Treiber kommen normalerweise nie von dort.')
    }
    $art = 'einem Wechsellaufwerk (z.B. USB-Stick)'
    if ([string]::Equals([string]$Ort.LaufwerkArt, 'CDRom', [System.StringComparison]::OrdinalIgnoreCase)) { $art = 'einem CD/DVD-Laufwerk bzw. einem eingebundenen Abbild (ISO)' }
    return ('Die Datei liegt auf Laufwerk ' + $lw + ', ' + $art + '. Treiber kommen normalerweise nie von dort.')
}

function Get-SystemTreiberDaten {
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    if ($Kontext.Cache.ContainsKey('System.Treiber')) { return $Kontext.Cache['System.Treiber'] }
    $d = @{ Sperrliste = $null; Hvci = $null; SModus = $null; SmartApp = $null; Build = 0; StartOptionen = $null; Windows = ''
        Installationen = @(); InstallationenFehler = $null; Ci = @(); CiFehler = $null; Geladen = $null; GeladenFehler = $null; GeladenNativAus = $false
        Dienste = $null; DiensteFehler = $null; Geraete = (Get-SystemTabelle); LaufwerkTyp = $null; Versionen = $null; BenutzerMuster = $null }
    $ci = 'HKLM:\SYSTEM\CurrentControlSet\Control\CI'
    $d.Sperrliste = Get-SystemRegZahl -Pfad ($ci + '\Config') -Name 'VulnerableDriverBlocklistEnable'
    $d.SModus = Get-SystemRegZahl -Pfad ($ci + '\Policy') -Name 'SkuPolicyRequired'
    $d.SmartApp = Get-SystemRegZahl -Pfad ($ci + '\Policy') -Name 'VerifiedAndReputablePolicyState'
    $d.Hvci = Get-SystemRegZahl -Pfad 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' -Name 'Enabled'
    $d.StartOptionen = Get-WaechterRegistryWert -Pfad 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name 'SystemStartOptions'
    $build = Get-SystemZahl (Get-WaechterRegistryWert -Pfad 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name 'CurrentBuildNumber')
    if ($null -eq $build) { $build = [Environment]::OSVersion.Version.Build }
    $d.Build = [int]$build
    $d.Windows = [Environment]::GetFolderPath([Environment+SpecialFolder]::Windows)
    $tage = [Math]::Max(90, [int]$Kontext.Tage)
    $seit = ([datetime]$Kontext.Startzeit).AddDays(-1 * $tage)
    $r = Get-SystemEreignisse -Protokoll 'System' -Ids @(7045) -Seit $seit -Max 1000
    $d.Installationen = $r.Ereignisse; $d.InstallationenFehler = $r.Fehler
    if ($r.Uebersprungen -gt 0) { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (Ereignis 7045)' -Fehler ([string]$r.Uebersprungen + ' Ereignis(se) nicht lesbar: ' + $r.ElementFehler) }
    $ciMax = 1000; if ($Kontext.Schnell) { $ciMax = 400 }
    $r = Get-SystemEreignisse -Protokoll 'Microsoft-Windows-CodeIntegrity/Operational' -Ids @(3001, 3002, 3003, 3004, 3023, 3033, 3036, 3077) -Seit $seit -Max $ciMax
    $d.Ci = $r.Ereignisse; $d.CiFehler = $r.Fehler
    if ($r.Uebersprungen -gt 0) { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (CodeIntegrity)' -Fehler ([string]$r.Uebersprungen + ' Ereignis(se) nicht lesbar: ' + $r.ElementFehler) }
    $g = Get-SystemGeladeneTreiber -Kontext $Kontext
    $d.Geladen = $g.Treiber; $d.GeladenFehler = $g.Fehler; $d.GeladenNativAus = ($g.NativAus -eq $true); $d.Geraete = $g.Geraete
    $s = Get-SystemTreiberDienste -Kontext $Kontext
    $d.Dienste = $s.Dienste; $d.DiensteFehler = $s.Fehler
    $Kontext.Cache['System.Treiber'] = $d
    return $d
}

function Find-SystemTreiberSperrliste {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][hashtable]$Daten)
    if ($Daten.Hvci -eq 1 -or $Daten.SModus -eq 1 -or $Daten.SmartApp -eq 1) { return }
    $wert = $Daten.Sperrliste
    $build = 0; if ($null -ne $Daten.Build) { $build = [int]$Daten.Build }
    $ort = 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Config'
    $weg = 'Windows-Sicherheit > Geraetesicherheit > Kernisolierung > "Microsoft-Sperrliste fuer anfaellige Treiber" einschalten und den PC neu starten.'
    $wozu = 'Die Sperrliste verhindert, dass Programme alte Treiber mit bekannten Sicherheitsluecken in den Windows-Kern laden. Genau solche Treiber nutzen Schadprogramme und Cheat-Werkzeuge, um den Virenschutz auszuschalten oder sich im Kern zu verstecken.'
    if ($null -ne $wert -and [int]$wert -eq 0) {
        New-WaechterFund -Modul System -Kategorie 'Treiber' -Schwere 'Mittel' -Titel 'Schutz vor anfaelligen Treibern ist ausgeschaltet' `
            -Beschreibung ('Die Microsoft-Sperrliste fuer anfaellige Treiber ist ausdruecklich ausgeschaltet (Wert VulnerableDriverBlocklistEnable = 0). ' + $wozu) `
            -Ort $ort -Name 'VulnerableDriverBlocklistEnable' -Wert '0' -Indikatoren @('treiber-sperrliste-aus') -Empfehlung $weg `
            -Daten @{ Quelle = 'Registry'; Hinweis = ('Windows-Build ' + $build) }
        return
    }
    if ($null -eq $wert -and $build -gt 0 -and $build -lt 22621) {
        New-WaechterFund -Modul System -Kategorie 'Treiber' -Schwere 'Niedrig' -Titel 'Schutz vor anfaelligen Treibern ist nicht eingeschaltet' `
            -Beschreibung ('Die Microsoft-Sperrliste fuer anfaellige Treiber ist nicht aktiv. Unter Windows 10 ist das ohne Speicher-Integritaet der Normalzustand, erst Windows 11 (ab Version 22H2) schaltet sie selbst ein - also kein Zeichen eines Angriffs. ' + $wozu) `
            -Ort $ort -Name 'VulnerableDriverBlocklistEnable' -Wert '' -Indikatoren @('treiber-sperrliste-aus', 'windows-standard') -Empfehlung $weg `
            -Daten @{ Quelle = 'Registry'; Hinweis = ('Windows-Build ' + $build + ', Wert nicht gesetzt') }
    }
}

function Find-SystemTreiberStart {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][hashtable]$Daten)
    $roh = [string]$Daten.StartOptionen
    if ([string]::IsNullOrWhiteSpace($roh)) { return }
    $k = Get-SystemKonstanten
    $ort = 'HKLM:\SYSTEM\CurrentControlSet\Control'
    $gesehen = Get-SystemMenge @()
    foreach ($teil in $roh.Split([char[]]@([char]32, [char]9, [char]'/'), [System.StringSplitOptions]::RemoveEmptyEntries)) {
        $schl = $teil; $gl = $teil.IndexOf([char]'='); if ($gl -ge 0) { $schl = $teil.Substring(0, $gl) }
        if (-not $gesehen.Add($schl)) { continue }
        $anz = ConvertTo-WaechterAnzeigeText $teil
        if ($k.StartKritisch.Contains($schl)) {
            New-WaechterFund -Modul System -Kategorie 'Treiber' -Schwere 'Kritisch' -Titel 'Treiber-Signaturpruefung ist abgeschaltet' `
                -Beschreibung ('Windows wurde mit der Startoption ' + $anz + ' gestartet. Damit prueft Windows nicht mehr, ob Treiber echt signiert sind: Jeder Treiber darf in den Windows-Kern, auch ein Schadprogramm. Das schaltet man nur zum Testen eigener Treiber ein; Rootkits und Cheat-Werkzeuge nutzen es, um ihre Treiber zu laden.') `
                -Ort $ort -Name 'SystemStartOptions' -Wert $teil -Indikatoren @('treiber-signaturpruefung-aus', 'startoption') -Daten @{ Quelle = 'Registry'; Hinweis = $roh } `
                -Empfehlung 'Wenn Sie keine eigenen Treiber entwickeln: Eingabeaufforderung als Administrator oeffnen, "bcdedit /set nointegritychecks off" eingeben und neu starten. Wurde Windows nur einmal ueber die erweiterten Startoptionen gestartet (F7, "Erzwingen der Treibersignatur deaktivieren"), reicht ein normaler Neustart. Danach einen vollstaendigen Virenscan machen.'
        } elseif ($k.StartHoch.Contains($schl)) {
            New-WaechterFund -Modul System -Kategorie 'Treiber' -Schwere 'Hoch' -Titel 'Windows laeuft im Testmodus fuer Treiber' `
                -Beschreibung ('Windows wurde mit der Startoption ' + $anz + ' gestartet (Testmodus; unten rechts auf dem Bildschirm steht dann meist "Testmodus"). Damit laedt Windows auch Treiber mit selbst erstellten Test-Signaturen, die niemand geprueft hat. Entwickler brauchen das zum Testen; Cheat-Werkzeuge und Schadprogramme schalten es ein, um eigene Treiber in den Windows-Kern zu laden.') `
                -Ort $ort -Name 'SystemStartOptions' -Wert $teil -Indikatoren @('treiber-testmodus', 'startoption') -Daten @{ Quelle = 'Registry'; Hinweis = $roh } `
                -Empfehlung 'Wenn Sie keine eigenen Treiber entwickeln: Eingabeaufforderung als Administrator oeffnen, "bcdedit /set testsigning off" eingeben und neu starten. Danach einen vollstaendigen Virenscan machen.'
        }
    }
}

function Find-SystemTreiberInstallationen {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][hashtable]$Daten,
        [AllowNull()][System.Collections.Generic.HashSet[string]]$Gemeldet, [AllowNull()][hashtable]$Cache)
    if ($Daten.InstallationenFehler) {
        Write-WaechterStatus -Typ Warnung ('B13 Treiber: System-Ereignisprotokoll nicht lesbar, installierte Treiber (Ereignis 7045) nicht geprueft (' + (ConvertTo-WaechterAnzeigeText ([string]$Daten.InstallationenFehler)) + ').')
    }
    $k = Get-SystemKonstanten
    $o = [System.StringComparison]::Ordinal
    $gruppen = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $reihe = [System.Collections.Generic.List[string]]::new()
    foreach ($e in @($Daten.Installationen)) {
        if ($null -eq $e) { continue }
        try {
            if ([int]$e.Id -ne 7045 -or @($e.Eigenschaften).Count -lt 2) { continue }
            if (-not (Get-SystemIstTreiberEreignis $e)) { continue }
            $dienst = [string]$e.Eigenschaften[0]; $bild = [string]$e.Eigenschaften[1]
            $unsichtbar = Get-SystemUnsichtbar ($dienst + '|' + $bild)
            $wahl = $null; $wahlRang = -1
            $lesarten = Get-WaechterUmgebungLesarten -Text $bild
            foreach ($l in $lesarten) {
                $lt = [string]$l.Text
                $lo = Get-SystemTreiberOrt -Roh $lt -Daten $Daten -Cache $Cache
                $lz = $null
                if ($lo.Pfad -and -not $lo.Netz) { $lz = Get-SystemTreiberZustand -Pfad $lo.Pfad }
                $lOffen = ((-not $lo.Pfad) -or ($null -ne $lz -and [string]::Equals([string]$lz.Zustand, 'NichtGeprueft', $o)))
                $rang = -1
                if ($lo.Netz -or $lo.Wechsel -or $lo.Benutzer -or $unsichtbar.Count -gt 0) { $rang = 4 }
                elseif ($lOffen) { $rang = 3 }
                elseif ($l.Verschachtelt) { $rang = 2 }
                if ($rang -gt $wahlRang) { $wahl = @{ Text = $lt; Ort = $lo; Zustand = $lz; Offen = $lOffen; Verschachtelt = [bool]$l.Verschachtelt; Lesart = [string]$l.Lesart }; $wahlRang = $rang }
            }
            if ($null -eq $wahl) { continue }
            $ort = $wahl.Ort
            $schl = [string]$wahl.Text; if ($ort.Pfad) { $schl = [string]$ort.Pfad }
            $g = $null
            if (-not $gruppen.TryGetValue($schl, [ref]$g)) {
                $g = @{ Ort = $ort; Zustand = $wahl.Zustand; Bild = $bild; Offen = $wahl.Offen; Verschachtelt = $false; Scanner = $false
                    Lesart = $null; LesartAndere = $null
                    Dienste = [System.Collections.Generic.List[string]]::new(); Zeiten = [System.Collections.Generic.List[datetime]]::new()
                    Unsichtbar = [System.Collections.Generic.List[string]]::new() }
                if ($lesarten.Count -gt 1) {
                    $andere = [System.Collections.Generic.List[string]]::new()
                    foreach ($l in $lesarten) { if (-not [string]::Equals([string]$l.Lesart, [string]$wahl.Lesart, $o)) { $andere.Add([string]$l.Text) } }
                    $g.Lesart = [string]$wahl.Lesart; $g.LesartAndere = ($andere -join ' | ')
                }
                $gruppen[$schl] = $g; $reihe.Add($schl)
            }
            if (-not (Get-SystemEnthalten -Liste $g.Dienste.ToArray() -Wert $dienst)) { $g.Dienste.Add($dienst) }
            if ($null -ne $e.Zeit) { $g.Zeiten.Add([datetime]$e.Zeit) }
            if ($wahl.Verschachtelt) { $g.Verschachtelt = $true }
            if ([string]::Equals([string]$wahl.Lesart, 'Prozess', [System.StringComparison]::Ordinal)) { $g.Scanner = $true }
            foreach ($c in $unsichtbar) { if (-not $g.Unsichtbar.Contains($c)) { $g.Unsichtbar.Add($c) } }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (Ereignis 7045)' -Fehler $_ }
    }
    if ($reihe.Count -eq 0) { return }
    $geladen = Get-SystemTreiberGeladenMenge -Kontext $Kontext -Daten $Daten
    foreach ($schl in $reihe) {
        try {
            $g = $gruppen[$schl]
            $ort = $g.Ort
            if ($null -ne $Gemeldet -and $Gemeldet.Contains($schl)) { continue }
            if ($ort.Pfad -and $null -ne $Gemeldet) { [void]$Gemeldet.Add([string]$ort.Pfad) }
            $erste = $null; $letzte = $null
            foreach ($z in $g.Zeiten) { if ($null -eq $erste -or $z -lt $erste) { $erste = $z }; if ($null -eq $letzte -or $z -gt $letzte) { $letzte = $z } }
            $wann = 'am ' + (Get-SystemTagText $letzte)
            if ($g.Zeiten.Count -gt 1) { $wann = [string]$g.Zeiten.Count + ' Mal (zuletzt am ' + (Get-SystemTagText $letzte) + ', zuerst am ' + (Get-SystemTagText $erste) + ')' }
            $namen = [System.Collections.Generic.List[string]]::new()
            foreach ($dn in $g.Dienste) { $namen.Add(('"' + (ConvertTo-WaechterAnzeigeText $dn) + '"')) }
            $wer = 'den Kernel-Treiber ' + $namen[0]
            if ($namen.Count -gt 1) { $wer = 'einen Kernel-Treiber unter den Dienstnamen ' + ($namen -join ', ') }
            $pfadAnz = [string]$ort.Anzeige; if (-not $ort.Pfad) { $pfadAnz = ConvertTo-WaechterAnzeigeText ([string]$g.Bild) }
            $texte = [System.Collections.Generic.List[string]]::new()
            $texte.Add(('Windows hat ' + $wann + ' ' + $wer + ' als Dienst eingerichtet. Datei: ' + $pfadAnz + '.'))
            $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('kernel-treiber'); $ind.Add('treiber-installiert')
            $titel = $null; $schwere = 'Hoch'
            if ($ort.Netz) {
                $ind.Add('netzwerkpfad'); if (-not $titel) { $titel = 'Treiber von einem Netzwerkpfad eingerichtet: ' }
                $texte.Add(('Die Datei liegt auf einem Netzwerkpfad (' + $k.NetzGrund + '). Treiber kommen nie aus dem Netz.'))
            }
            if ($g.Unsichtbar.Count -gt 0) {
                $ind.Add('unsichtbare-zeichen-pfad'); if (-not $titel) { $titel = 'Treiber mit getarntem Namen eingerichtet: ' }
                $texte.Add(('Dienstname oder Pfad enthalten unsichtbare Zeichen (' + ($g.Unsichtbar -join ', ') + '), damit sie harmlos aussehen.'))
            }
            if ($g.Offen) {
                $ind.Add('nicht-geprueft'); if (-not $titel) { $titel = 'Treiber eingerichtet, Datei nicht pruefbar: ' }
                $grund = 'Pfad keinem Laufwerk zuzuordnen'; if ($null -ne $g.Zustand -and $g.Zustand.Grund) { $grund = [string]$g.Zustand.Grund }
                $texte.Add(('Die Datei liess sich nicht pruefen (' + $grund + '). Ein Treiber, den der Waechter nicht pruefen kann, gilt als verdaechtig.'))
            }
            if ($ort.Wechsel) { $ind.Add('treiber-wechsellaufwerk'); if (-not $titel) { $titel = 'Treiber von einem Wechsellaufwerk eingerichtet: ' }; $texte.Add((Get-SystemTreiberWechselText $ort)) }
            if ($ort.Benutzer) {
                $ind.Add('treiber-benutzerordner'); if (-not $titel) { $titel = 'Treiber aus einem Benutzerordner eingerichtet: ' }
                $texte.Add('Die Datei liegt in einem Benutzerordner (z.B. Temp, AppData, Downloads, Desktop oder Dokumente). Echte Treiber werden nach C:\Windows\System32 oder in den Programmordner installiert; Treiber aus Benutzerordnern sind typisch fuer Werkzeuge, die Treiber an den Schutzfunktionen von Windows vorbei laden (Cheats, Rootkits, Virenschutz-Killer). Ausnahme: Diagnose-Programme wie CPU-Z, GPU-Z oder HWiNFO entpacken ihren Treiber beim Start in den Temp-Ordner.')
            }
            if ($g.Verschachtelt) {
                $ind.Add('verschachtelte-variable')
                if (-not $titel) { $titel = 'Treiber mit verschachtelter Umgebungsvariable eingerichtet: '; $schwere = 'Mittel' }
                $texte.Add(('Der Dateipfad enthaelt eine Umgebungsvariable, deren Wert wieder eine Variable enthaelt (' + (ConvertTo-WaechterAnzeigeText ([string]$g.Bild)) + '). Windows ersetzt nur einmal; der Pfad kann so anders aussehen, als die Datei wirklich liegt.'))
            }
            $bekannt = $false
            foreach ($dn in $g.Dienste) { if (Test-WaechterGemeldet -Kontext $Kontext -Art Dienst -Schluessel $dn -Schwere $schwere) { $bekannt = $true } }
            if ($bekannt) { continue }
            foreach ($dn in $g.Dienste) { [void](Register-WaechterGemeldet -Kontext $Kontext -Art Dienst -Schluessel $dn -Schwere $schwere) }
            $existiert = $false
            if ($null -ne $g.Zustand) {
                $zs = [string]$g.Zustand.Zustand
                if ([string]::Equals($zs, 'Da', $o)) { $existiert = $true; $texte.Add('Die Datei ist noch vorhanden.') }
                elseif ([string]::Equals($zs, 'Fehlt', $o)) { $texte.Add('Die Datei ist inzwischen geloescht.') }
            }
            if ($ort.Pfad -and $geladen.Contains([string]$ort.Pfad)) { $ind.Add('treiber-geladen'); $texte.Add('Der Treiber ist gerade im Windows-Kern geladen.') }
            if ($ort.Pfad -and (Test-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $ort.Pfad -Schwere 'Info')) { $texte.Add('Die Datei selbst ist als eigener Fund gemeldet.') }
            if ($g.Scanner) { $texte.Add('Diese Bewertung nutzt die Umgebungsvariablen deines Benutzerkontos. Windows selbst setzt bei Treibern die Werte des Systemkontos ein.') }
            $empf = 'Kennen Sie den Treiber nicht: PC vom Internet trennen, mit Microsoft Defender einen Offline-Scan machen (Windows-Sicherheit > Viren- & Bedrohungsschutz > Scanoptionen > Microsoft Defender Offline-Scan) und wichtige Passwoerter von einem anderen Geraet aus aendern. Die Treiberdatei nicht selbst oeffnen oder starten.'
            if ($ort.Benutzer -and -not ($ort.Netz -or $g.Unsichtbar.Count -gt 0)) { $empf ='Gehoert der Treiber zu einem Diagnose-Programm, das Sie benutzt haben (z.B. CPU-Z, GPU-Z, HWiNFO), ist nichts zu tun. ' + $empf }
            $daten = @{ Quelle = 'Ereignisprotokoll'; Ziel = [string]$ort.Pfad; ZielExistiert = [bool]$existiert; Aenderungszeit = (Get-SystemZeitText $letzte)
                Hinweis = ('Dienst(e): ' + ($namen -join ', ') + '; Ereignisse: ' + $g.Zeiten.Count) }
            if ($null -ne $g.Lesart) { $daten.Lesart = [string]$g.Lesart; $daten.LesartAndere = [string]$g.LesartAndere }
            New-WaechterFund -Modul System -Kategorie 'Treiber' -Schwere $schwere -Titel ($titel + (ConvertTo-WaechterAnzeigeText ([string]$g.Dienste[0]))) `
                -Beschreibung ($texte -join ' ') -Ort 'Ereignis:System:7045' -Name ([string]$g.Dienste[0]) -Wert ([string]$g.Bild) -Indikatoren $ind.ToArray() -Empfehlung $empf `
                -Daten $daten
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (Ereignis 7045)' -Fehler $_ }
    }
}

function Find-SystemTreiberGeladen {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][hashtable]$Daten,
        [AllowNull()][System.Collections.Generic.HashSet[string]]$Gemeldet, [AllowNull()][hashtable]$Cache)
    if ($null -eq $Daten.Geladen) {
        if ($Daten.GeladenNativAus -eq $true) {
            Write-WaechterStatus -Typ Detail 'B13 Treiber: geladene Treiber nicht geprueft (Systemfunktionen nicht verfuegbar, Grund siehe Warnung dazu).'
            return
        }
        $grund = [string]$Daten.GeladenFehler; if (-not $grund) { $grund = 'unbekannter Grund' }
        Write-WaechterStatus -Typ Warnung ('B13 Treiber: geladene Treiber nicht geprueft, die Liste ist nicht lesbar (' + (ConvertTo-WaechterAnzeigeText $grund) + ').')
        return
    }
    $k = Get-SystemKonstanten
    $o = [System.StringComparison]::Ordinal
    $gesehen = Get-SystemMenge @()
    foreach ($roh in @($Daten.Geladen)) {
        try {
            if ([string]::IsNullOrWhiteSpace([string]$roh)) { continue }
            $ort = Get-SystemTreiberOrt -Roh ([string]$roh) -Daten $Daten -Cache $Cache
            if ($k.TreiberKopie.IsMatch($ort.Name)) { continue }
            $schl = [string]$roh; if ($ort.Pfad) { $schl = [string]$ort.Pfad }
            if (-not $gesehen.Add($schl)) { continue }
            if ($null -ne $Gemeldet -and $Gemeldet.Contains($schl)) { continue }
            $zustand = @{ Zustand = 'NichtGeprueft'; Grund = 'Pfad keinem Laufwerk zuzuordnen' }
            if ($ort.Netz) { $zustand = @{ Zustand = 'NichtGeprueft'; Grund = $k.NetzGrund } }
            elseif ($ort.Pfad) { $zustand = Get-SystemTreiberZustand -Pfad $ort.Pfad }
            $fehlt = [string]::Equals([string]$zustand.Zustand, 'Fehlt', $o)
            $offen = [string]::Equals([string]$zustand.Zustand, 'NichtGeprueft', $o)
            if ($fehlt -and $ort.Defender) { continue }
            $verdacht = ($ort.Benutzer -or $ort.Wechsel -or $ort.Netz -or $ort.Unsichtbar.Count -gt 0 -or $offen)
            if (-not ($fehlt -or $verdacht)) { continue }
            $nurStore = ($fehlt -and $ort.DriverStore -and -not $verdacht)
            $nameAnz = ConvertTo-WaechterAnzeigeText $ort.Name
            $pfadAnz = [string]$ort.Anzeige
            $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('kernel-treiber'); $ind.Add('treiber-geladen')
            $texte = [System.Collections.Generic.List[string]]::new()
            $texte.Add(('Der Treiber "' + $nameAnz + '" ist gerade im Windows-Kern geladen (' + $pfadAnz + ').'))
            $titel = $null
            if ($ort.Netz) {
                $ind.Add('netzwerkpfad'); if (-not $titel) { $titel = 'Treiber von einem Netzwerkpfad geladen: ' }
                $texte.Add(('Die Datei liegt auf einem Netzwerkpfad (' + $k.NetzGrund + '). Treiber kommen nie aus dem Netz.'))
            }
            if ($ort.Unsichtbar.Count -gt 0) {
                $ind.Add('unsichtbare-zeichen-pfad'); if (-not $titel) { $titel = 'Geladener Treiber mit getarntem Pfad: ' }
                $texte.Add(('Der Pfad enthaelt unsichtbare Zeichen (' + ($ort.Unsichtbar -join ', ') + '), damit er harmlos aussieht.'))
            }
            if ($offen -and -not $ort.Netz) {
                $ind.Add('nicht-geprueft'); if (-not $titel) { $titel = 'Geladener Treiber, Datei nicht pruefbar: ' }
                $texte.Add(('Ob die Datei da ist, liess sich nicht pruefen (' + [string]$zustand.Grund + '). Ein Treiber, den der Waechter nicht pruefen kann, gilt als verdaechtig.'))
            }
            if ($fehlt) {
                $ind.Add('treiber-datei-fehlt')
                if ($nurStore) {
                    $ind.Add('driverstore'); $titel = 'Geladener Treiber ohne Datei (nach einem Treiber-Update): '
                    $texte.Add('Die Datei lag im Treiberspeicher von Windows (DriverStore) und ist dort nicht mehr vorhanden. Das passiert, wenn ein Treiber aktualisiert wurde und der alte bis zum naechsten Neustart geladen bleibt.')
                } else {
                    if (-not $titel) { $titel = 'Geladener Treiber ohne Datei auf der Festplatte: ' }
                    $texte.Add('Die Datei gibt es nicht (mehr). Schadprogramme und Cheat-Werkzeuge loeschen ihren Treiber nach dem Laden, damit man ihn nicht findet. Manche Werkzeuge (z.B. Process Explorer oder CPU-Z) machen das ebenfalls; haben Sie so eines seit dem letzten Neustart benutzt, ist der Fund wahrscheinlich harmlos.')
                }
            }
            if ($ort.Wechsel) { $ind.Add('treiber-wechsellaufwerk'); if (-not $titel) { $titel = 'Treiber von einem Wechsellaufwerk geladen: ' }; $texte.Add((Get-SystemTreiberWechselText $ort)) }
            if ($ort.Benutzer) {
                $ind.Add('treiber-benutzerordner'); if (-not $titel) { $titel = 'Treiber aus einem Benutzerordner geladen: ' }
                $texte.Add('Die Datei liegt in einem Benutzerordner (z.B. Temp, AppData, Downloads, Desktop oder Dokumente). Echte Treiber liegen in C:\Windows\System32 oder im Programmordner; Treiber aus Benutzerordnern sind typisch fuer Werkzeuge, die Treiber an den Schutzfunktionen von Windows vorbei laden. Ausnahme: Diagnose-Programme wie CPU-Z, GPU-Z oder HWiNFO entpacken ihren Treiber beim Start in den Temp-Ordner.')
            }
            $schwere = 'Hoch'; if ($nurStore) { $schwere = 'Niedrig' }
            if ($ort.Pfad -and (Test-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $ort.Pfad -Schwere $schwere)) { continue }
            $aktion = $null; $fundDaten = @{ Quelle = 'Geladene Treiber (Kernel)'; Ziel = [string]$ort.Pfad; ZielExistiert = [string]::Equals([string]$zustand.Zustand, 'Da', $o) }
            if ($fundDaten.ZielExistiert -and (Get-SystemDarfLesen $ort.Pfad)) {
                $sig = Get-SystemSignaturKurz -Pfad $ort.Pfad
                $texte.Add(('Die Datei ist ' + (Get-SystemSignaturText $sig) + '.'))
                $fundDaten.Signierer = [string]$sig.Signierer; $fundDaten.SignaturStatus = [string]$sig.Status
                $da = Get-SystemDateiAktion -Pfad $ort.Pfad -Signatur $sig
                $aktion = $da.Aktion
                if ($da.DateiHash) { $fundDaten.DateiHash = $da.DateiHash }
                if ($da.Geschuetzt) { $texte.Add('Die Datei ist gueltig von Microsoft signiert und wird deshalb nicht in Quarantaene verschoben.') }
            }
            if ($nurStore) {
                $empf = 'PC neu starten; danach ist der neue Treiber geladen. Bleibt der Fund nach dem Neustart bestehen, erneut scannen.'
            } else {
                $empf = 'PC neu starten (der Treiber wird dann entladen) und erneut scannen. Kommt der Fund wieder, laedt ihn ein Programm bei jedem Start: PC vom Internet trennen, mit Microsoft Defender einen Offline-Scan machen (Windows-Sicherheit > Viren- & Bedrohungsschutz > Scanoptionen > Microsoft Defender Offline-Scan) und wichtige Passwoerter von einem anderen Geraet aus aendern.'
                if ($null -ne $aktion -and [string]::Equals([string]$aktion.Typ, 'Datei', $o)) { $empf = 'Kennen Sie den Treiber nicht: Datei in Quarantaene verschieben (Aktion ausfuehren) und den PC neu starten. ' + $empf }
            }
            if ($ort.Pfad) { [void](Register-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel $ort.Pfad -Schwere $schwere) }
            $fundOrt = [string]$ort.Pfad; if (-not $fundOrt) { $fundOrt = [string]$roh }
            New-WaechterFund -Modul System -Kategorie 'Treiber' -Schwere $schwere -Titel ($titel + $nameAnz) -Beschreibung ($texte -join ' ') `
                -Ort $fundOrt -Name $ort.Name -Wert ([string]$roh) -Aktion $aktion -Empfehlung $empf -Indikatoren $ind.ToArray() -Daten $fundDaten
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (geladene Treiber)' -Fehler $_ }
    }
}

function Find-SystemTreiberCodeIntegritaet {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][hashtable]$Daten)
    if ($Daten.CiFehler) {
        Write-WaechterStatus -Typ Warnung ('B13 Treiber: Protokoll Microsoft-Windows-CodeIntegrity/Operational nicht lesbar, blockierte Treiber nicht geprueft (' + (ConvertTo-WaechterAnzeigeText ([string]$Daten.CiFehler)) + ').')
        return
    }
    $k = Get-SystemKonstanten
    $gruende = @{ 3001 = 'ohne gueltige Signatur geladen'; 3003 = 'ohne gueltige Signatur geladen, Kernel-Debugger aktiv'; 3002 = 'Signatur nicht pruefbar'
        3004 = 'Signatur ungueltig oder Datei beschaedigt'; 3023 = 'von Microsoft gesperrt'; 3033 = 'Signatur reicht nicht aus'; 3036 = 'Zertifikat widerrufen'
        3077 = 'von einer Sicherheitsrichtlinie blockiert' }
    $geladen = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $blockiert = [System.Collections.Generic.Dictionary[string, object]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($e in @($Daten.Ci)) {
        if ($null -eq $e) { continue }
        try {
            $id = [int]$e.Id
            if (-not $gruende.ContainsKey($id)) { continue }
            $eig = @($e.Eigenschaften)
            $datei = ''; if ($eig.Count -gt 1) { $datei = [string]$eig[1] }
            if ([string]::IsNullOrWhiteSpace($datei)) { continue }
            $iProz = 5; if ($id -eq 3033 -or $id -eq 3077) { $iProz = 3 }
            $proz = ''; if ($eig.Count -gt $iProz) { $proz = [string]$eig[$iProz] }
            $prozName = $proz.Substring($proz.LastIndexOf([char]'\') + 1)
            $istTreiber = ($id -eq 3001) -or $datei.EndsWith('.sys', [System.StringComparison]::OrdinalIgnoreCase) -or [string]::Equals($prozName, 'System', [System.StringComparison]::OrdinalIgnoreCase)
            if (-not $istTreiber) { continue }
            $pfad = Get-SystemTreiberPfad -Pfad $datei -Windows ([string]$Daten.Windows) -Geraete $Daten.Geraete
            $anzeige = $datei; if ($pfad) { $anzeige = [string]$pfad }
            $ziel = $blockiert; if ($id -eq 3001 -or $id -eq 3003) { $ziel = $geladen }
            $schl = $anzeige + '|' + $id
            $g = $null
            if (-not $ziel.TryGetValue($schl, [ref]$g)) { $g = @{ Pfad = $anzeige; Id = $id; Anzahl = 0; Zuletzt = [datetime]::MinValue }; $ziel[$schl] = $g }
            $g.Anzahl = [int]$g.Anzahl + 1
            if ($null -ne $e.Zeit -and [datetime]$e.Zeit -gt [datetime]$g.Zuletzt) { $g.Zuletzt = [datetime]$e.Zeit }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (CodeIntegrity)' -Fehler $_ }
    }
    $ort = 'Ereignis:Microsoft-Windows-CodeIntegrity/Operational'
    foreach ($art in @('geladen', 'blockiert')) {
        $tab = $blockiert; if ([string]::Equals($art, 'geladen', [System.StringComparison]::Ordinal)) { $tab = $geladen }
        if ($tab.Count -eq 0) { continue }
        try {
            $sortiert = @($tab.Values | Sort-Object -Property @{ Expression = { [datetime]$_.Zuletzt } } -Descending)
            $eintraege = [System.Collections.Generic.List[string]]::new()
            $alle = [System.Collections.Generic.List[string]]::new()
            $verwundbar = [System.Collections.Generic.List[string]]::new()
            foreach ($g in $sortiert) {
                $name = ([string]$g.Pfad).Substring(([string]$g.Pfad).LastIndexOfAny([char[]]@([char]'\', [char]'/')) + 1)
                $tr = Get-SystemTreiberListeTreffer -Name $name
                if ($null -ne $tr -and -not $verwundbar.Contains([string]$tr.Eintrag.Name)) { $verwundbar.Add([string]$tr.Eintrag.Name) }
                $tag = 'unbekannt'; if ([datetime]$g.Zuletzt -gt [datetime]::MinValue) { $tag = Get-SystemTagText $g.Zuletzt }
                $zeile = $tag + ' ' + (ConvertTo-WaechterAnzeigeText ([string]$g.Pfad)) + ' (' + $gruende[[int]$g.Id] + ', ' + $g.Anzahl + ' Mal)'
                $alle.Add($zeile)
                if ($eintraege.Count -lt 10) { $eintraege.Add($zeile) }
            }
            $liste = $eintraege -join '; '
            if ($alle.Count -gt $eintraege.Count) { $liste += ('; und ' + ($alle.Count - $eintraege.Count) + ' weitere') }
            if ([string]::Equals($art, 'geladen', [System.StringComparison]::Ordinal)) {
                New-WaechterFund -Modul System -Kategorie 'Treiber' -Schwere 'Mittel' -Titel 'Treiber ohne gueltige Signatur wurden geladen' `
                    -Beschreibung ('Windows hat in den letzten 90 Tagen Treiber ohne gueltige Signatur in den Windows-Kern geladen: ' + $liste + '. Das geht nur, wenn die Treiber-Signaturpruefung abgeschaltet war (Testmodus, Startoption) oder ein Kernel-Debugger lief. Cheat-Werkzeuge und Rootkits nutzen genau das.') `
                    -Ort $ort -Name 'Unsignierte Treiber geladen' -Wert '' -Indikatoren @('kernel-treiber', 'unsignierter-treiber-geladen', 'codeintegrity') `
                    -Empfehlung 'Kennen Sie die Treiber nicht (z.B. aus eigener Treiberentwicklung): vollstaendigen Virenscan machen und pruefen, ob der Testmodus aktiv ist (eigener Fund). Den Treiber ueber das zugehoerige Programm deinstallieren.' `
                    -Daten @{ Quelle = 'Ereignisprotokoll'; Hinweis = ($alle -join '; ') }
            } else {
                $schwere = 'Info'; $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('kernel-treiber'); $ind.Add('treiber-blockiert'); $ind.Add('codeintegrity')
                $zusatz = ''
                if ($verwundbar.Count -gt 0) {
                    $schwere = 'Mittel'; $ind.Add('verwundbarer-treiber')
                    $zusatz = ' Darunter ist ein Treiber aus der Liste bekannter verwundbarer Treiber (' + ($verwundbar -join ', ') + '): Jemand hat versucht, ihn zu laden - typisch fuer Werkzeuge wie "' + ('kd' + 'mapper') + '", die eigenen Code an den Schutzfunktionen vorbei in den Windows-Kern bringen. Windows hat das verhindert.'
                    if (Get-SystemTreiberSperrlisteAus -Daten $Daten) { $zusatz += ' Die Microsoft-Sperrliste fuer anfaellige Treiber ist auf diesem PC inzwischen ausgeschaltet; so einen Ladeversuch haelt Windows dann nicht mehr auf.' }
                }
                New-WaechterFund -Modul System -Kategorie 'Treiber' -Schwere $schwere -Titel 'Windows hat Treiber blockiert (letzte 90 Tage)' `
                    -Beschreibung ('Windows hat in den letzten 90 Tagen diese Treiber nicht geladen oder ihre Signatur nicht anerkannt: ' + $liste + '. Das ist meist harmlos: alte oder beschaedigte Treiber, oder Treiber, die Microsoft wegen Sicherheitsluecken sperrt. Es zeigt aber auch, wenn ein Programm versucht hat, einen gesperrten Treiber zu laden.' + $zusatz) `
                    -Ort $ort -Name 'Blockierte Treiber' -Wert '' -Indikatoren $ind.ToArray() `
                    -Empfehlung 'Keine Aktion noetig, nur zur Information. Kennen Sie einen der Namen nicht und taucht er immer wieder auf: das zugehoerige Programm suchen und deinstallieren.' `
                    -Daten @{ Quelle = 'Ereignisprotokoll'; Hinweis = ($alle -join '; ') }
            }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (CodeIntegrity)' -Fehler $_ }
    }
}

function Get-SystemTreiberListePruefung {
    param([AllowNull()][psobject]$Kontext, [Parameter(Mandatory = $true)][hashtable]$Ort, [Parameter(Mandatory = $true)][hashtable]$Daten)
    $namen = [string[]]@()
    if ($Ort.Pfad -and -not $Ort.Netz) {
        $v = Get-SystemTreiberVersion -Kontext $Kontext -Pfad ([string]$Ort.Pfad) -Vorgabe $Daten.Versionen
        $namen = [string[]]@($v.Namen)
    }
    return (Get-SystemTreiberListeTreffer -Name ([string]$Ort.Name) -VersionNamen $namen)
}

function Get-SystemTreiberKandidat {
    param([Parameter(Mandatory = $true)][object]$Liste, [Parameter(Mandatory = $true)][object]$Reihe, [Parameter(Mandatory = $true)][string]$Schluessel,
        [Parameter(Mandatory = $true)][hashtable]$Ort, [Parameter(Mandatory = $true)][hashtable]$Treffer, [AllowNull()][string]$Roh)
    $c = $null
    if ($Liste.TryGetValue($Schluessel, [ref]$c)) { return $c }
    $c = @{ Ort = $Ort; Treffer = $Treffer; Roh = [string]$Roh; Registry = $false; Geladen = $false; Verschachtelt = $false; Echt = $false
        ScannerDienste = [System.Collections.Generic.List[string]]::new()
        Ereignisdienste = [System.Collections.Generic.List[string]]::new(); Zeiten = [System.Collections.Generic.List[datetime]]::new() }
    $Liste[$Schluessel] = $c; [void]$Reihe.Add($Schluessel)
    return $c
}

function Find-SystemTreiberVerwundbar {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][hashtable]$Daten,
        [AllowNull()][System.Collections.Generic.HashSet[string]]$Gemeldet, [AllowNull()][hashtable]$Cache)
    $k = Get-SystemKonstanten
    $o = [System.StringComparison]::Ordinal
    $vgl = [System.StringComparer]::OrdinalIgnoreCase
    $kand = [System.Collections.Generic.Dictionary[string, object]]::new($vgl)
    $reihe = [System.Collections.Generic.List[string]]::new()
    $dienstZiel = [System.Collections.Generic.Dictionary[string, object]]::new($vgl)
    $dienstDatei = [System.Collections.Generic.Dictionary[string, object]]::new($vgl)
    $diensteLesbar = ($null -ne $Daten.Dienste)
    if (-not $diensteLesbar) {
        $grund = [string]$Daten.DiensteFehler; if (-not $grund) { $grund = 'unbekannter Grund' }
        Write-WaechterStatus -Typ Warnung ('B13 Treiber: eingerichtete Treiber-Dienste nicht lesbar (' + (ConvertTo-WaechterAnzeigeText $grund) + '); ein geladener verwundbarer Treiber gilt deshalb als ohne Dienst.')
    }
    foreach ($d in @($Daten.Dienste)) {
        if ($null -eq $d) { continue }
        try {
            $name = [string]$d.Name
            $bild = [string]$d.Bild
            if ([string]::IsNullOrWhiteSpace($bild)) { $bild = 'System32\drivers\' + $name + '.sys' }
            $gesehen = [System.Collections.Generic.HashSet[string]]::new($vgl)
            foreach ($erw in (Get-WaechterUmgebungLesarten -Text $bild)) {
                $system = [string]::Equals([string]$erw.Lesart, 'Systemkonto', $o)
                $ort = Get-SystemTreiberOrt -Roh ([string]$erw.Text) -Daten $Daten -Cache $Cache
                $schl = [string]$erw.Text; if ($ort.Pfad) { $schl = [string]$ort.Pfad }
                $neu = $gesehen.Add($schl)
                if ($system) {
                    $l = $null
                    if (-not $dienstZiel.TryGetValue($schl, [ref]$l)) { $l = [System.Collections.Generic.List[string]]::new(); $dienstZiel[$schl] = $l }
                    $l.Add($name)
                    if ($ort.Name) {
                        $l = $null
                        if (-not $dienstDatei.TryGetValue([string]$ort.Name, [ref]$l)) { $l = [System.Collections.Generic.List[object]]::new(); $dienstDatei[[string]$ort.Name] = $l }
                        $l.Add(@{ Name = $name; Schl = $schl; Anzeige = [string]$ort.Anzeige })
                    }
                }
                $tr = Get-SystemTreiberListePruefung -Kontext $Kontext -Ort $ort -Daten $Daten
                if ($null -eq $tr) { continue }
                $c = Get-SystemTreiberKandidat -Liste $kand -Reihe $reihe -Schluessel $schl -Ort $ort -Treffer $tr -Roh $bild
                $c.Registry = $true
                if ($erw.Verschachtelt) { $c.Verschachtelt = $true }
                if ($system) { $c.Echt = $true }
                elseif ($neu -and -not (Get-SystemEnthalten -Liste $c.ScannerDienste.ToArray() -Wert $name)) { $c.ScannerDienste.Add($name) }
            }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (verwundbare Treiber, Dienste)' -Fehler $_ }
    }
    foreach ($roh in @($Daten.Geladen)) {
        if ([string]::IsNullOrWhiteSpace([string]$roh)) { continue }
        try {
            $ort = Get-SystemTreiberOrt -Roh ([string]$roh) -Daten $Daten -Cache $Cache
            if ($k.TreiberKopie.IsMatch($ort.Name)) { continue }
            $tr = Get-SystemTreiberListePruefung -Kontext $Kontext -Ort $ort -Daten $Daten
            if ($null -eq $tr) { continue }
            $schl = [string]$roh; if ($ort.Pfad) { $schl = [string]$ort.Pfad }
            $c = Get-SystemTreiberKandidat -Liste $kand -Reihe $reihe -Schluessel $schl -Ort $ort -Treffer $tr -Roh ([string]$roh)
            $c.Geladen = $true; $c.Echt = $true
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (verwundbare Treiber, geladen)' -Fehler $_ }
    }
    foreach ($e in @($Daten.Installationen)) {
        if ($null -eq $e) { continue }
        $dienst = $null; $bild = $null
        try {
            if ([int]$e.Id -ne 7045 -or @($e.Eigenschaften).Count -lt 2) { continue }
            if (-not (Get-SystemIstTreiberEreignis $e)) { continue }
            $dienst = [string]$e.Eigenschaften[0]; $bild = [string]$e.Eigenschaften[1]
        } catch { continue }
        try {
            $gesehen = [System.Collections.Generic.HashSet[string]]::new($vgl)
            foreach ($erw in (Get-WaechterUmgebungLesarten -Text $bild)) {
                $ort = Get-SystemTreiberOrt -Roh ([string]$erw.Text) -Daten $Daten -Cache $Cache
                $tr = Get-SystemTreiberListePruefung -Kontext $Kontext -Ort $ort -Daten $Daten
                if ($null -eq $tr) { continue }
                $schl = [string]$erw.Text; if ($ort.Pfad) { $schl = [string]$ort.Pfad }
                $c = Get-SystemTreiberKandidat -Liste $kand -Reihe $reihe -Schluessel $schl -Ort $ort -Treffer $tr -Roh $bild
                if ($gesehen.Add($schl)) {
                    if (-not (Get-SystemEnthalten -Liste $c.Ereignisdienste.ToArray() -Wert $dienst)) { $c.Ereignisdienste.Add($dienst) }
                    if ($null -ne $e.Zeit) { $c.Zeiten.Add([datetime]$e.Zeit) }
                }
                if ($erw.Verschachtelt) { $c.Verschachtelt = $true }
                if ([string]::Equals([string]$erw.Lesart, 'Systemkonto', $o)) { $c.Echt = $true }
            }
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (verwundbare Treiber, 7045)' -Fehler $_ }
    }
    if ($reihe.Count -eq 0) { return }
    $sperreAus = Get-SystemTreiberSperrlisteAus -Daten $Daten
    $b4 = $null; if ($Kontext.Cache.ContainsKey('System.TreiberListeGemeldet')) { $b4 = $Kontext.Cache['System.TreiberListeGemeldet'] }
    foreach ($schl in $reihe) {
        try {
            $c = $kand[$schl]; $ort = $c.Ort; $tr = $c.Treffer; $eintrag = $tr.Eintrag
            if ($null -ne $Gemeldet) { [void]$Gemeldet.Add($schl) }
            if ($null -ne $b4 -and $ort.Pfad -and $b4.Contains([string]$ort.Pfad)) { continue }
            $dienste = [System.Collections.Generic.List[string]]::new()
            $l = $null; if ($dienstZiel.TryGetValue($schl, [ref]$l)) { foreach ($n in $l) { $dienste.Add([string]$n) } }
            $anderswo = [System.Collections.Generic.List[string]]::new()
            foreach ($dn in @([string]$ort.Name, [string]$eintrag.Name)) {
                $l = $null
                if (-not $dn -or -not $dienstDatei.TryGetValue($dn, [ref]$l)) { continue }
                foreach ($x in $l) {
                    if (Get-SystemGleich ([string]$x.Schl) $schl) { continue }
                    $t = '"' + (ConvertTo-WaechterAnzeigeText ([string]$x.Name)) + '" (' + [string]$x.Anzeige + ')'
                    if (-not $anderswo.Contains($t)) { $anderswo.Add($t) }
                }
            }
            $zustand = $null
            if ($ort.Pfad -and -not $ort.Netz) { $zustand = Get-SystemTreiberZustand -Pfad ([string]$ort.Pfad) }
            $zs = ''; if ($null -ne $zustand) { $zs = [string]$zustand.Zustand }
            $vorhanden = [string]::Equals($zs, 'Da', $o); $fehlt = [string]::Equals($zs, 'Fehlt', $o)
            $offen = ((-not $ort.Pfad) -or [string]::Equals($zs, 'NichtGeprueft', $o))
            if ($fehlt -and -not $c.Geladen -and $c.Zeiten.Count -eq 0) { continue }
            $alleDienste = [System.Collections.Generic.List[string]]::new()
            foreach ($dn in @($dienste.ToArray()) + @($c.Ereignisdienste.ToArray())) { if ($dn -and -not (Get-SystemEnthalten -Liste $alleDienste.ToArray() -Wert $dn)) { $alleDienste.Add($dn) } }
            $ind = [System.Collections.Generic.List[string]]::new(); $ind.Add('kernel-treiber'); $ind.Add('verwundbarer-treiber')
            $texte = [System.Collections.Generic.List[string]]::new()
            $texte.Add((Get-SystemTreiberListeSatz -Treffer $tr -Dateiname ([string]$ort.Name) -SperrlisteAus:$sperreAus))
            $hoch = $false; $ohneDienst = $false
            if ($ort.Benutzer) {
                $hoch = $true; $ind.Add('treiber-benutzerordner')
                $texte.Add('Die Datei liegt in einem Ordner, in den jedes Programm schreiben kann (z.B. Temp, AppData, Downloads, Desktop oder Oeffentlich). Programme richten ihre Treiber nicht dort ein; so legen Treiber-Lader sie ab.')
            }
            if ($ort.Wechsel) { $hoch = $true; $ind.Add('treiber-wechsellaufwerk'); $texte.Add((Get-SystemTreiberWechselText $ort)) }
            if ($ort.Netz) { $hoch = $true; $ind.Add('netzwerkpfad'); $texte.Add(('Die Datei liegt auf einem Netzwerkpfad (' + $k.NetzGrund + '). Treiber kommen nie aus dem Netz.')) }
            if ($ort.Unsichtbar.Count -gt 0) { $hoch = $true; $ind.Add('unsichtbare-zeichen-pfad'); $texte.Add(('Der Pfad enthaelt unsichtbare Zeichen (' + ($ort.Unsichtbar -join ', ') + '), damit er harmlos aussieht.')) }
            if ($offen -and -not $ort.Netz) {
                $hoch = $true; $ind.Add('nicht-geprueft')
                $grund = 'Pfad keinem Laufwerk zuzuordnen'; if ($null -ne $zustand -and $zustand.Grund) { $grund = [string]$zustand.Grund }
                $texte.Add(('Die Datei liess sich nicht pruefen (' + $grund + '). Ein Treiber, den der Waechter nicht pruefen kann, gilt als verdaechtig.'))
            }
            $namen = [System.Collections.Generic.List[string]]::new()
            foreach ($dn in $dienste) { $namen.Add(('"' + (ConvertTo-WaechterAnzeigeText $dn) + '"')) }
            if ($namen.Count -gt 0) { $texte.Add(('Er ist als Dienst ' + ($namen -join ', ') + ' eingerichtet.')) }
            if ($c.ScannerDienste.Count -gt 0) {
                $sn = [System.Collections.Generic.List[string]]::new()
                foreach ($dn in $c.ScannerDienste) { $sn.Add(('"' + (ConvertTo-WaechterAnzeigeText $dn) + '"')); if (-not (Get-SystemEnthalten -Liste $alleDienste.ToArray() -Wert $dn)) { $alleDienste.Add($dn) } }
                $texte.Add(('Der Dienst ' + ($sn -join ', ') + ' zeigt nur mit den Umgebungsvariablen deines Benutzerkontos auf diese Datei. Windows selbst setzt bei Treibern die Werte des Systemkontos ein.'))
            } elseif (-not $c.Echt) { $texte.Add('Diese Bewertung nutzt die Umgebungsvariablen deines Benutzerkontos. Windows selbst setzt bei Treibern die Werte des Systemkontos ein.') }
            if ($c.Zeiten.Count -gt 0) {
                $ind.Add('treiber-installiert')
                $letzte = $null; foreach ($z in $c.Zeiten) { if ($null -eq $letzte -or $z -gt $letzte) { $letzte = $z } }
                $en = [System.Collections.Generic.List[string]]::new(); $alleBekannt = ($dienste.Count -gt 0)
                foreach ($dn in $c.Ereignisdienste) {
                    $en.Add(('"' + (ConvertTo-WaechterAnzeigeText $dn) + '"'))
                    if (-not (Get-SystemEnthalten -Liste $dienste.ToArray() -Wert $dn)) { $alleBekannt = $false }
                }
                if ($alleBekannt) { $t = 'Windows hat den Dienst zuletzt am ' + (Get-SystemTagText $letzte) + ' eingerichtet' }
                else { $t = 'Windows hat ihn zuletzt am ' + (Get-SystemTagText $letzte) + ' als Dienst ' + ($en -join ', ') + ' eingerichtet' }
                if ($diensteLesbar -and $dienste.Count -eq 0) { $t += '; inzwischen ist kein Dienst mehr dafuer eingerichtet' }
                $texte.Add(($t + '.'))
            }
            if ($c.Geladen) {
                $ind.Add('treiber-geladen'); $texte.Add('Der Treiber ist gerade im Windows-Kern geladen.')
                if (-not $diensteLesbar) {
                    $hoch = $true; $texte.Add('Ob ein Dienst fuer ihn eingerichtet ist, liess sich nicht pruefen; ein Treiber, den der Waechter nicht pruefen kann, gilt als verdaechtig.')
                } elseif ($dienste.Count -eq 0) {
                    $hoch = $true; $ohneDienst = $true; $ind.Add('treiber-ohne-dienst')
                    $t = 'Fuer ihn ist aber kein Dienst eingerichtet. So arbeiten Treiber-Lader: Sie richten den Treiber kurz ein, laden ihn und entfernen die Spuren gleich wieder.'
                    if ($anderswo.Count -gt 0) { $t += ' Der eingerichtete Dienst ' + ($anderswo -join ', ') + ' zeigt auf eine andere Datei; geladen ist aber diese.' }
                    $texte.Add($t)
                }
                if ($fehlt) { $hoch = $true; $ind.Add('treiber-datei-fehlt'); $texte.Add('Die Datei gibt es nicht mehr, obwohl der Treiber geladen ist. Treiber-Lader loeschen ihren Treiber nach dem Laden, damit man ihn nicht findet.') }
            } elseif ($fehlt) { $texte.Add('Die Datei ist inzwischen geloescht.') }
            if ($c.Verschachtelt) {
                $ind.Add('verschachtelte-variable')
                $texte.Add('Der Dateipfad enthaelt eine Umgebungsvariable, deren Wert wieder eine Variable enthaelt; Windows ersetzt nur einmal, der Pfad kann so anders aussehen, als die Datei wirklich liegt.')
            }
            if ($tr.Umbenannt) { $schwere = 'Kritisch'; $ind.Add('verwundbarer-treiber-umbenannt'); $titel = 'Verwundbarer Treiber unter falschem Namen: ' }
            elseif ($hoch) {
                $schwere = 'Hoch'; $titel = 'Verwundbarer Treiber an verdaechtiger Stelle: '
                if ($ohneDienst) { $titel = 'Verwundbarer Treiber ohne eingerichteten Dienst geladen: ' }
            } else {
                $schwere = 'Mittel'; $titel = 'Bekannter verwundbarer Treiber: '
                if ($fehlt) { $texte.Add('Der Pfad ist ein ueblicher Ort fuer Treiber (Programm- oder Windows-Ordner); vermutlich gehoerte er zu einem installierten Programm.') }
                else { $texte.Add('Die Datei liegt an einem ueblichen Ort fuer Treiber (Programm- oder Windows-Ordner) und gehoert vermutlich zu einem installierten Programm.') }
                $texte.Add('Neuere Versionen des Programms bringen den Treiber oft repariert mit.')
            }
            $schon = $false; $schonGleich = $false
            $pruefSchl = [System.Collections.Generic.List[object]]::new()
            if ($ort.Pfad) { $pruefSchl.Add(@('Datei', [string]$ort.Pfad)) }
            foreach ($dn in $alleDienste) { $pruefSchl.Add(@('Dienst', [string]$dn)) }
            foreach ($ps in $pruefSchl) {
                if (Test-WaechterGemeldet -Kontext $Kontext -Art $ps[0] -Schluessel $ps[1] -Schwere 'Info') { $schon = $true }
                if (Test-WaechterGemeldet -Kontext $Kontext -Art $ps[0] -Schluessel $ps[1] -Schwere $schwere) { $schonGleich = $true }
            }
            if ($schonGleich -and -not $tr.Umbenannt) { continue }
            if ($schon) { $texte.Add('Der Dienst bzw. die Datei ist zusaetzlich als eigener Fund gemeldet.') }
            $quellen = [System.Collections.Generic.List[string]]::new()
            if ($c.Registry) { $quellen.Add('Treiber-Dienste (Registry)') }
            if ($c.Geladen) { $quellen.Add('Geladene Treiber (Kernel)') }
            if ($c.Zeiten.Count -gt 0) { $quellen.Add('Ereignisprotokoll (7045)') }
            $fundDaten = @{ Quelle = ($quellen -join ', '); Ziel = [string]$ort.Pfad; ZielExistiert = [bool]$vorhanden
                Hinweis = ('Liste verwundbarer Treiber: ' + [string]$eintrag.Name + '. ' + [string]$eintrag.Beleg) }
            if ($tr.Version) { $fundDaten.Versionsname = [string]$tr.Version }
            if ($alleDienste.Count -gt 0) { $fundDaten.Dienste = ($alleDienste -join ', ') }
            $aktion = $null
            if ($vorhanden -and (Get-SystemDarfLesen ([string]$ort.Pfad))) {
                $sig = Get-SystemSignaturKurz -Pfad ([string]$ort.Pfad)
                $texte.Add(('Die Datei ist ' + (Get-SystemSignaturText $sig) + '.'))
                $fundDaten.Signierer = [string]$sig.Signierer; $fundDaten.SignaturStatus = [string]$sig.Status
                if (-not [string]::Equals($schwere, 'Mittel', $o)) {
                    $dak = Get-SystemDateiAktion -Pfad ([string]$ort.Pfad) -Signatur $sig
                    $aktion = $dak.Aktion
                    if ($dak.DateiHash) { $fundDaten.DateiHash = $dak.DateiHash }
                    if ($dak.Geschuetzt) { $texte.Add('Die Datei ist gueltig von Microsoft signiert und wird deshalb nicht in Quarantaene verschoben.') }
                }
            }
            if ([string]::Equals($schwere, 'Mittel', $o)) {
                $empf = 'Aktualisiere das zugehoerige Programm auf die neueste Version oder deinstalliere es, wenn du es nicht brauchst (Einstellungen > Apps). Kennst du kein Programm, zu dem der Treiber gehoert, mach einen vollstaendigen Virenscan.'
            } else {
                $empf = 'Kennst du den Treiber nicht: '
                if ($null -ne $aktion -and [string]::Equals([string]$aktion.Typ, 'Datei', $o)) { $empf += 'Datei in Quarantaene verschieben (Aktion ausfuehren), ' }
                $empf += 'den PC neu starten, vom Internet trennen und mit Microsoft Defender einen Offline-Scan machen (Windows-Sicherheit > Viren- & Bedrohungsschutz > Scanoptionen > Microsoft Defender Offline-Scan). Wichtige Passwoerter danach von einem anderen Geraet aus aendern. Die Treiberdatei nicht selbst oeffnen oder starten.'
            }
            if ($sperreAus) { $empf += ' Schalte ausserdem die Microsoft-Sperrliste fuer anfaellige Treiber wieder ein (Windows-Sicherheit > Geraetesicherheit > Kernisolierung) und starte den PC neu.' }
            if ($ort.Pfad) { [void](Register-WaechterGemeldet -Kontext $Kontext -Art Datei -Schluessel ([string]$ort.Pfad) -Schwere $schwere) }
            foreach ($dn in $alleDienste) { [void](Register-WaechterGemeldet -Kontext $Kontext -Art Dienst -Schluessel $dn -Schwere $schwere) }
            $fundOrt = [string]$ort.Pfad; if (-not $fundOrt) { $fundOrt = [string]$c.Roh }
            New-WaechterFund -Modul System -Kategorie 'Treiber' -Schwere $schwere -Titel ($titel + (ConvertTo-WaechterAnzeigeText ([string]$ort.Name))) `
                -Beschreibung ($texte -join ' ') -Ort $fundOrt -Name ([string]$ort.Name) -Wert ([string]$c.Roh) -Aktion $aktion -Empfehlung $empf `
                -Indikatoren $ind.ToArray() -Daten $fundDaten
        } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (verwundbare Treiber)' -Fehler $_ }
    }
}

function Find-SystemTreiberBewertung {
    param([Parameter(Mandatory = $true)][psobject]$Kontext, [Parameter(Mandatory = $true)][hashtable]$Daten)
    $gemeldet = Get-SystemMenge @()
    $cache = Get-SystemTabelle
    try { Find-SystemTreiberSperrliste -Kontext $Kontext -Daten $Daten } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (Sperrliste)' -Fehler $_ }
    try { Find-SystemTreiberStart -Kontext $Kontext -Daten $Daten } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (Startoptionen)' -Fehler $_ }
    try { Find-SystemTreiberVerwundbar -Kontext $Kontext -Daten $Daten -Gemeldet $gemeldet -Cache $cache } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (verwundbare Treiber)' -Fehler $_ }
    try { Find-SystemTreiberInstallationen -Kontext $Kontext -Daten $Daten -Gemeldet $gemeldet -Cache $cache } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (Ereignis 7045)' -Fehler $_ }
    try { Find-SystemTreiberGeladen -Kontext $Kontext -Daten $Daten -Gemeldet $gemeldet -Cache $cache } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (geladene Treiber)' -Fehler $_ }
    try { Find-SystemTreiberCodeIntegritaet -Kontext $Kontext -Daten $Daten } catch { Write-SystemElementFehler -Kontext $Kontext -Pruefung 'B13 Treiber (CodeIntegrity)' -Fehler $_ }
}

function Get-SystemDefenderNamen {
    param([AllowNull()][hashtable]$Defender, [AllowNull()][hashtable]$Ereignisse)
    $menge = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    if ($null -ne $Defender -and $null -ne $Defender.Erkennungen) {
        foreach ($e in $Defender.Erkennungen) {
            if ($null -eq $e) { continue }
            foreach ($p in @($e.Dateien)) { if ($p) { [void]$menge.Add([System.IO.Path]::GetFileName([string]$p)) } }
        }
    }
    if ($null -ne $Ereignisse) {
        foreach ($e in @($Ereignisse['Defender'])) {
            if ($null -eq $e -or @(1116, 1117) -notcontains [int]$e.Id -or @($e.Eigenschaften).Count -lt 22) { continue }
            foreach ($teil in ([string]$e.Eigenschaften[21]).Split(';')) {
                $p = Get-SystemPfadAusRessource $teil
                if ($p) { [void]$menge.Add([System.IO.Path]::GetFileName($p)) }
            }
        }
    }
    $erg = [System.Collections.Generic.List[string]]::new()
    foreach ($n in $menge) { if ($n) { $erg.Add($n) } }
    return [string[]]$erg.ToArray()
}

function Invoke-SystemQuelle {
    param([Parameter(Mandatory = $true)][string]$SqPruefung, [Parameter(Mandatory = $true)][scriptblock]$SqBlock, [AllowNull()][psobject]$SqKontext)
    try { Invoke-WaechterPruefung -Pruefung $SqPruefung -Block $SqBlock }
    catch {
        $sqFehler = $_
        try { Write-WaechterElementFehler -Kontext $SqKontext -Pruefung $SqPruefung -Fehler $sqFehler }
        catch { Write-WaechterStatus -Typ Warnung ($SqPruefung + ': Quelle uebersprungen, der Fehler liess sich nicht beschreiben.') }
    }
}

function Invoke-WaechterSystem {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][psobject]$Kontext)
    $zustand = @{
        Defender = (Get-SystemDefenderLeer)
        Ereignisse = @{ Defender = @(); System = @(); PowerShell = @(); Security = @(); Fehler = @{} }
        DefenderNamen = [string[]]@()
    }
    Write-WaechterStatus -Typ Fortschritt -Text 'Defender-Zustand lesen' -Prozent 0
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B1 Defender-Zustand' -SqBlock {
        $zustand.Defender = Get-SystemDefenderDaten -Kontext $Kontext -Voll
        foreach ($f in $zustand.Defender.Fehler) { Write-WaechterStatus -Typ Warnung ('Defender: ' + (ConvertTo-WaechterAnzeigeText ([string]$f)) + ' (die betroffenen Defender-Angaben fehlen im Ergebnis).') }
    }
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B1 Ereignisprotokolle lesen' -SqBlock {
        $zustand.Ereignisse = Get-SystemEreignisDaten -Kontext $Kontext
        foreach ($p in @($zustand.Ereignisse.Fehler.Keys)) { Write-WaechterStatus -Typ Warnung ('Ereignisprotokoll ' + $p + ' nicht lesbar: ' + (ConvertTo-WaechterAnzeigeText ([string]$zustand.Ereignisse.Fehler[$p])) + ' (diese Ereignisse wurden nicht geprueft).') }
    }
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B1 Defender-Erkennungen' -SqBlock {
        $zustand.DefenderNamen = Get-SystemDefenderNamen -Defender $zustand.Defender -Ereignisse $zustand.Ereignisse
    }
    Write-WaechterStatus -Typ Fortschritt -Text 'Defender-Einstellungen pruefen' -Prozent 8
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B2 Defender-Einstellungen' -SqBlock {
        $aend = @()
        try { $aend = Get-SystemDefenderAenderungen -Ereignisse @($zustand.Ereignisse['Defender']) }
        catch { Write-WaechterElementFehler -Kontext $Kontext -Pruefung 'B2 Defender-Aenderungen (Ereignis 5007)' -Fehler $_ }
        Find-SystemDefenderBewertung -Kontext $Kontext -Daten $zustand.Defender -Aenderungen $aend
    }
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B2 Defender-Richtlinien' -SqBlock { Find-SystemDefenderRichtlinien -Kontext $Kontext }
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B2 Defender-Verlauf' -SqBlock { Find-SystemDefenderVerlauf -Kontext $Kontext -Daten $zustand.Defender }
    Write-WaechterStatus -Typ Fortschritt -Text 'Laufende Prozesse und Netzwerk pruefen' -Prozent 14
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B3 Prozesse' -SqBlock { Find-SystemProzesse -Kontext $Kontext -DefenderNamen $zustand.DefenderNamen }
    Write-WaechterStatus -Typ Fortschritt -Text 'Getarnte Dateien suchen' -Prozent 25
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B4 Getarnte Dateien' -SqBlock { Find-SystemGetarnteDateien -Kontext $Kontext -DefenderNamen $zustand.DefenderNamen }
    Write-WaechterStatus -Typ Fortschritt -Text 'DLL-Sideloading pruefen' -Prozent 50
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B5 DLL-Sideloading' -SqBlock { Find-SystemDllSideloading -Kontext $Kontext }
    Write-WaechterStatus -Typ Fortschritt -Text 'hosts-Datei pruefen' -Prozent 62
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B6 hosts' -SqBlock { Find-SystemHosts -Kontext $Kontext }
    Write-WaechterStatus -Typ Fortschritt -Text 'Proxy und Firewall pruefen' -Prozent 66
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B7 Proxy' -SqBlock { Find-SystemProxy -Kontext $Kontext }
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B7 Firewall' -SqBlock { Find-SystemFirewall -Kontext $Kontext }
    Write-WaechterStatus -Typ Fortschritt -Text 'Browser pruefen' -Prozent 72
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B8 Browser-Richtlinien' -SqBlock { Find-SystemBrowserRichtlinien -Kontext $Kontext }
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B8 Firefox-Richtlinien' -SqBlock { Find-SystemFirefoxRichtlinien -Kontext $Kontext }
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B8 Browser-Verknuepfungen' -SqBlock { Find-SystemBrowserVerknuepfungen -Kontext $Kontext }
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B8 Browser-Erweiterungen' -SqBlock { Find-SystemErweiterungen -Kontext $Kontext }
    Write-WaechterStatus -Typ Fortschritt -Text 'Discord pruefen' -Prozent 82
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B8 Discord-Injektion' -SqBlock { Find-SystemDiscordBewertung -Kontext $Kontext }
    Write-WaechterStatus -Typ Fortschritt -Text 'Ereignisprotokolle auswerten' -Prozent 86
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B9 Ereignisprotokolle' -SqBlock { Find-SystemEreignisBewertung -Kontext $Kontext -Ereignisse $zustand.Ereignisse -Defender $zustand.Defender }
    Write-WaechterStatus -Typ Fortschritt -Text 'Treiber pruefen' -Prozent 89
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B13 Treiber' -SqBlock { Find-SystemTreiberBewertung -Kontext $Kontext -Daten (Get-SystemTreiberDaten -Kontext $Kontext) }
    Write-WaechterStatus -Typ Fortschritt -Text 'Skript-Schutz und Konten pruefen' -Prozent 92
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B10 Skript-Schutz' -SqBlock { Find-SystemSkriptSchutz -Kontext $Kontext }
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B10 Konten' -SqBlock { Find-SystemKonten -Kontext $Kontext }
    Write-WaechterStatus -Typ Fortschritt -Text 'Stammzertifikate pruefen' -Prozent 96
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B11 Zertifikate' -SqBlock { Find-SystemZertifikate -Kontext $Kontext }
    Write-WaechterStatus -Typ Fortschritt -Text 'Fernwartungsprogramme pruefen' -Prozent 98
    Invoke-SystemQuelle -SqKontext $Kontext -SqPruefung 'B12 Fernwartung' -SqBlock { Find-SystemFernwartung -Kontext $Kontext }
    try { Write-SystemElementFehlerSumme -Kontext $Kontext } catch { Write-WaechterElementFehler -Kontext $Kontext -Pruefung 'System: Fehlersumme' -Fehler $_ }
    Write-WaechterStatus -Typ Fortschritt -Text 'System-Pruefung abgeschlossen' -Prozent 100
}
