$script:BerichtHtmlVorlage = $null

$script:BerichtHtmlGrenzen = @{ Titel = 200; Kurz = 200; Ort = 2000; Name = 500; Wert = 4000; Text = 2000; Indikator = 300; OrtKurz = 80; Kopf = 300; ModulFehler = 500 }
$script:BerichtHtmlMaxIndikatoren = 30
$script:BerichtHtmlMaxFunde = 20000
$script:BerichtHtmlMaxOffen = 25
$script:BerichtHtmlMaxMarken = 20000
$script:BerichtHtmlBlock = 1000

$script:BerichtHtmlSchild = 'M5 3l5.5 4.2C12.2 6.4 14 6 16 6s3.8.4 5.5 1.2L27 3l-1 7v5.5c0 7-4.4 11.5-10 13.5C10.4 27 6 22.5 6 15.5V10z'
$script:BerichtHtmlHaken = '<path class="aus" d="M11.2 16.6l3.3 3.3 6.4-6.8" fill="none" stroke="#FFFFFF" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>'
$script:BerichtHtmlAchtung = '<path class="aus" d="M16 11.6v6.8" fill="none" stroke="#FFFFFF" stroke-width="2.8" stroke-linecap="round"/><circle class="aus-f" cx="16" cy="22.6" r="1.6" fill="#FFFFFF"/>'

function Get-BerichtHtmlCss {
    return @'
:root{
color-scheme:light dark;
--af-bg:#F2F3F6;
--af-surface:#FFFFFF;
--af-surface2:#F7F8FA;
--af-line:#E1E4EA;
--af-ink:#161A23;
--af-ink2:#586174;
--af-brand:#D6005C;
--af-brand-tint:#FCE7F0;
--af-on-brand:#FFFFFF;
--af-ok:#127A4B;
--af-ok-tint:#E6F4EC;
--af-kritisch:#B3261E;
--af-kritisch-tint:#FCE8E6;
--af-hoch:#B54708;
--af-hoch-tint:#FDEFE3;
--af-mittel:#8A6100;
--af-mittel-tint:#FBF3DB;
--af-niedrig:#175CD3;
--af-niedrig-tint:#E8F0FE;
--af-info:#5B6475;
--af-info-tint:#EEF0F3;
--schrift:"Segoe UI",system-ui,sans-serif;
--schrift-titel:Bahnschrift,"Segoe UI",sans-serif;
--schrift-mono:"Cascadia Mono",Consolas,monospace;
--groesse:14px;
--zeile:20px;
--groesse-klein:12.5px;
--zeile-klein:18px;
--radius:8px;
--radius-panel:12px;
--radius-marke:4px;
--radius-pille:999px;
--rand-seite:32px;
--innen:20px;
--abstand:16px;
}
@media screen and (prefers-color-scheme:dark){
:root{
--af-bg:#111318;
--af-surface:#191C22;
--af-surface2:#20242C;
--af-line:#2B3039;
--af-ink:#ECEEF2;
--af-ink2:#A0A7B4;
--af-brand:#FF4D94;
--af-brand-tint:#36172A;
--af-on-brand:#14070D;
--af-ok:#5FD39B;
--af-ok-tint:#243935;
--af-kritisch:#FF8A80;
--af-kritisch-tint:#3E2E31;
--af-hoch:#FFB37A;
--af-hoch-tint:#3E3430;
--af-mittel:#F2C94C;
--af-mittel-tint:#3C3829;
--af-niedrig:#8AB4F8;
--af-niedrig-tint:#2B3444;
--af-info:#A0A7B4;
--af-info-tint:#2F3239;
}
}
*,*::before,*::after{box-sizing:border-box}
html{background:var(--af-bg)}
body{margin:0;background:var(--af-bg);color:var(--af-ink);font-family:var(--schrift);font-size:var(--groesse);line-height:var(--zeile);-webkit-text-size-adjust:100%;text-size-adjust:100%}
[hidden]{display:none!important}
.seite{max-width:1200px;margin:0 auto;padding:var(--rand-seite)}
a{color:var(--af-brand)}
:focus-visible{outline:2px solid var(--af-brand);outline-offset:2px}
h1,h2,h3{margin:0;font-family:var(--schrift-titel);font-weight:600;color:var(--af-ink)}
h1{font-size:28px;line-height:34px}
h2{font-size:17px;line-height:24px;margin:0 0 12px}
h3{font-size:15px;line-height:22px}
h4{margin:0;font-size:var(--groesse);line-height:var(--zeile);font-weight:600}
code,.m{font-family:var(--schrift-mono);font-size:var(--groesse-klein);line-height:var(--zeile-klein)}
.n{color:var(--af-ink2);font-weight:400}
.karte{background:var(--af-surface);border:1px solid var(--af-line);border-radius:var(--radius-panel);padding:var(--innen);margin:0 0 var(--abstand)}
.sk{--sf:var(--af-kritisch);--st:var(--af-kritisch-tint)}
.sh{--sf:var(--af-hoch);--st:var(--af-hoch-tint)}
.sm{--sf:var(--af-mittel);--st:var(--af-mittel-tint)}
.sn{--sf:var(--af-niedrig);--st:var(--af-niedrig-tint)}
.si{--sf:var(--af-info);--st:var(--af-info-tint)}
.gut{--sf:var(--af-ok);--st:var(--af-ok-tint)}
.punkt::before,.st::before,.grp h3::before,.kachel .name::before{content:"";width:8px;height:8px;border-radius:50%;background:var(--sf);flex:none}
.marke{display:flex;align-items:center;gap:10px;margin:0 0 16px}
.logo{width:30px;height:30px;flex:none;color:var(--af-brand)}
.logo .aus{stroke:var(--af-surface)}
.produkt{font-family:var(--schrift-titel);font-size:17px;line-height:24px;font-weight:600}
.unter{margin:4px 0 0;color:var(--af-ink2)}
.daten{display:grid;grid-template-columns:repeat(auto-fill,minmax(200px,1fr));gap:12px 24px;margin:20px 0 0;padding:16px 0 0;border-top:1px solid var(--af-line)}
.daten div{min-width:0}
.daten dt{color:var(--af-ink2);font-size:var(--groesse-klein);line-height:var(--zeile-klein)}
.daten dd{margin:2px 0 0;overflow-wrap:anywhere}
.daten .breit{grid-column:1/-1}
.band{display:flex;flex-wrap:wrap;padding:0;overflow:hidden}
.emblem{flex:0 0 136px;min-height:136px;display:flex;align-items:center;justify-content:center;background:var(--st);color:var(--sf)}
.emblem svg{width:76px;height:76px}
.emblem .aus{stroke:var(--st)}
.emblem .aus-f{fill:var(--st)}
.aussage{flex:1 1 420px;min-width:0;padding:24px 28px}
.aussage h2{font-size:30px;line-height:36px;margin:0}
.was{margin:10px 0 0;max-width:760px}
.was h3{font-family:var(--schrift);font-size:var(--groesse);line-height:var(--zeile)}
.was p{margin:2px 0 0;color:var(--af-ink2);font-size:15px;line-height:22px}
.kacheln{display:grid;grid-template-columns:repeat(5,minmax(0,1fr));gap:12px;margin:20px 0 0}
.kachel{display:block;padding:12px 16px;border:1px solid var(--af-line);border-radius:var(--radius);background:var(--af-surface);color:var(--af-ink);text-decoration:none}
a.kachel:hover{background:var(--af-surface2)}
.kachel .zahl{display:block;font-family:var(--schrift-titel);font-size:32px;line-height:36px;font-weight:600;font-variant-numeric:tabular-nums}
.kachel .name{display:flex;align-items:center;gap:6px;color:var(--af-ink2)}
.kachel.z0 .zahl{color:var(--af-ink2)}
.kachel.z0 .name::before{opacity:.4}
.hinweis{margin:12px 0 0;color:var(--af-ink2)}
.tabelle{overflow-x:auto;border:1px solid var(--af-line);border-radius:var(--radius)}
table{width:100%;border-collapse:collapse;font-variant-numeric:tabular-nums}
th,td{text-align:left;padding:10px 12px;border-bottom:1px solid var(--af-line);vertical-align:top}
th{font-size:var(--groesse-klein);line-height:var(--zeile-klein);font-weight:600;color:var(--af-ink2);background:var(--af-surface2)}
tbody tr:last-child td{border-bottom:0}
th.r,td.r{text-align:right}
td.fe{color:var(--af-ink2);overflow-wrap:anywhere}
.st{display:inline-flex;align-items:center;gap:6px}
.st-ok{--sf:var(--af-ok)}
.st-fe{--sf:var(--af-kritisch)}
.st-x{--sf:var(--af-ink2)}
.legende{margin:0;color:var(--af-ink2);font-size:var(--groesse-klein);line-height:var(--zeile-klein)}
.filter{display:flex;flex-wrap:wrap;align-items:center;gap:8px 10px;margin:16px 0 0;padding:12px 0;border-top:1px solid var(--af-line);border-bottom:1px solid var(--af-line)}
.chips{display:flex;flex-wrap:wrap;gap:6px}
button,select,input{font:inherit;color:var(--af-ink)}
.chip,.knopf,.filter select,.filter input[type="search"]{height:34px;padding:0 12px;border:1px solid var(--af-line);border-radius:var(--radius);background:var(--af-surface)}
.chip{display:inline-flex;align-items:center;gap:6px;height:32px;font-size:13px;cursor:pointer}
.chip[aria-pressed="true"]{background:var(--af-brand-tint);border-color:var(--af-brand-tint);color:var(--af-brand);font-weight:600}
.chip[aria-pressed="true"] .n{color:inherit}
.knopf{font-weight:600;cursor:pointer}
.chip:hover,.knopf:hover,.kopie:hover{background:var(--af-surface2)}
.chip[aria-pressed="true"]:hover{background:var(--af-brand-tint)}
.filter input[type="search"]{flex:1 1 220px;min-width:160px}
.fc{display:inline-flex;align-items:center;gap:8px;cursor:pointer}
.fc input{width:18px;height:18px;margin:0;accent-color:var(--af-brand)}
.anzahl{margin-left:auto;color:var(--af-ink2);font-size:var(--groesse-klein)}
.grp{margin:20px 0 0}
.grp h3{display:flex;align-items:center;gap:8px;margin:0 0 8px}
details.f{margin:0 0 8px;background:var(--af-surface);border:1px solid var(--af-line);border-radius:var(--radius);content-visibility:auto;contain-intrinsic-size:auto 50px}
details.f>summary{display:flex;align-items:center;gap:12px;min-height:48px;padding:10px 14px;border-radius:var(--radius);cursor:pointer;list-style:none;min-width:0}
details.f>summary::-webkit-details-marker{display:none}
details.f>summary::before{content:"";flex:none;width:7px;height:7px;border-right:2px solid var(--af-ink2);border-bottom:2px solid var(--af-ink2);transform:rotate(-45deg)}
details.f[open]>summary::before{transform:rotate(45deg)}
details.f>summary:hover{background:var(--af-surface2)}
details.f[open]>summary{border-bottom:1px solid var(--af-line);border-radius:var(--radius) var(--radius) 0 0}
.b{flex:none;display:inline-block;min-width:70px;padding:2px 10px;border-radius:var(--radius-pille);background:var(--st);color:var(--sf);font-size:var(--groesse-klein);line-height:var(--zeile-klein);font-weight:600;text-align:center}
.ti{flex:0 1 auto;min-width:0;font-weight:600;overflow-wrap:anywhere}
.bek{flex:none;padding:2px 10px;border-radius:var(--radius-pille);background:var(--af-ok-tint);color:var(--af-ok);font-size:var(--groesse-klein);line-height:var(--zeile-klein);font-weight:600}
.ort{flex:0 1 auto;min-width:0;max-width:45%;margin-left:auto;overflow:hidden;white-space:nowrap;text-overflow:ellipsis;color:var(--af-ink2);font-family:var(--schrift-mono);font-size:var(--groesse-klein)}
.fb{padding:14px 20px 18px 39px}
.tx{margin:0 0 12px;white-space:pre-wrap;overflow-wrap:anywhere}
.kv{display:grid;grid-template-columns:max-content minmax(0,1fr);gap:8px 20px;margin:0}
.kv dt{color:var(--af-ink2);font-size:var(--groesse-klein)}
.kv dd{margin:0;min-width:0;white-space:pre-wrap;overflow-wrap:anywhere}
.hash{-webkit-user-select:all;user-select:all}
.kopie{height:28px;margin:0 0 0 8px;padding:0 10px;border:1px solid var(--af-line);border-radius:var(--radius);background:var(--af-surface);font-size:var(--groesse-klein);font-weight:600;cursor:pointer;vertical-align:middle}
.lbl{display:block;margin:16px 0 6px;color:var(--af-ink2);font-size:var(--groesse-klein);line-height:var(--zeile-klein)}
pre.w{margin:0;padding:12px 14px;max-height:420px;overflow:auto;background:var(--af-surface2);border:1px solid var(--af-line);border-radius:var(--radius);color:var(--af-ink);font-family:var(--schrift-mono);font-size:var(--groesse-klein);line-height:21px;white-space:pre-wrap;overflow-wrap:anywhere}
.empf{margin:16px 0 0;padding:12px 14px;border-radius:var(--radius);background:var(--af-surface2)}
.empf p{margin:2px 0 0;color:var(--af-ink2);white-space:pre-wrap;overflow-wrap:anywhere}
.ind{display:flex;flex-wrap:wrap;gap:6px;margin:0;padding:0;list-style:none}
.ind li{padding:2px 8px;border:1px solid var(--af-line);border-radius:var(--radius);background:var(--af-surface2);font-size:var(--groesse-klein);line-height:var(--zeile-klein);overflow-wrap:anywhere}
.ind li.mehr{color:var(--af-ink2)}
.meta{display:flex;flex-wrap:wrap;gap:4px 24px;margin:16px 0 0;padding:12px 0 0;border-top:1px solid var(--af-line);color:var(--af-ink2);font-size:var(--groesse-klein);line-height:var(--zeile-klein)}
.meta b{font-weight:600;color:var(--af-ink)}
.meta code{color:var(--af-ink)}
.mk,.mq{display:inline-block;margin:0 2px;padding:0 6px;border-radius:var(--radius-marke);font-family:var(--schrift);font-size:12px;line-height:18px;font-style:normal;white-space:nowrap}
.mk{background:var(--af-hoch-tint);color:var(--af-hoch);font-weight:600}
.mq{background:var(--af-info-tint);color:var(--af-ink2)}
.hid{background:var(--af-mittel-tint);text-decoration:underline dotted var(--af-mittel);text-underline-offset:3px}
.cut{color:var(--af-ink2);font-family:var(--schrift);font-style:italic}
.keine{display:flex;align-items:center;gap:16px}
.keine .ikon{width:40px;height:40px;flex:none;color:var(--af-ok)}
.keine .ikon .aus{stroke:var(--af-surface)}
.keine h2{margin:0}
.keine p{margin:2px 0 0;color:var(--af-ink2)}
.fuss{display:flex;flex-wrap:wrap;justify-content:center;gap:4px 24px;margin:24px 0 0;padding:16px 0 0;border-top:1px solid var(--af-line);color:var(--af-ink2);font-size:var(--groesse-klein);line-height:var(--zeile-klein)}
.fuss p{margin:0}
@media (max-width:760px){
.seite{padding:16px}
.kacheln{grid-template-columns:repeat(2,minmax(0,1fr))}
.emblem{flex-basis:100%;min-height:96px}
.emblem svg{width:56px;height:56px}
.aussage{padding:20px}
.aussage h2{font-size:24px;line-height:30px}
.ort{display:none}
.fb{padding:14px}
}
@media (prefers-reduced-motion:no-preference){
details.f>summary::before{transition:transform .15s ease}
}
@media print{
:root{--af-bg:#FFFFFF}
body{font-size:10.5pt;line-height:1.4}
.seite{max-width:none;padding:0}
.filter,.kopie{display:none!important}
details.f{content-visibility:visible;break-inside:avoid}
pre.w{max-height:none;overflow:visible}
a{color:inherit}
}
'@
}

function Get-BerichtHtmlSkript {
    return @'
(function () {
  'use strict';
  var d = document;
  function liste(wurzel, wahl) {
    return Array.prototype.slice.call(wurzel.querySelectorAll(wahl));
  }
  liste(d, 'button.kopie').forEach(function (b) {
    var ziel = b.parentNode.querySelector('code');
    if (!ziel) { return; }
    var uhrKopie = 0;
    function melden(text) {
      b.textContent = text;
      window.clearTimeout(uhrKopie);
      uhrKopie = window.setTimeout(function () { b.textContent = 'Kopieren'; }, 1500);
    }
    function markieren() {
      var bereich = d.createRange();
      bereich.selectNodeContents(ziel);
      var auswahl = window.getSelection();
      auswahl.removeAllRanges();
      auswahl.addRange(bereich);
      var ok = false;
      try { ok = d.execCommand('copy'); } catch (fehler) { ok = false; }
      melden(ok ? 'Kopiert' : 'Markiert, mit Strg+C kopieren');
    }
    b.addEventListener('click', function () {
      var text = ziel.textContent;
      var ablage = navigator.clipboard;
      if (ablage) {
        if (typeof ablage.writeText === 'function') {
          ablage.writeText(text).then(function () { melden('Kopiert'); }, markieren);
          return;
        }
      }
      markieren();
    });
    b.hidden = false;
  });
  var leiste = d.getElementById('filter');
  if (!leiste) { return; }
  var funde = liste(d, 'details.f');
  var gruppen = liste(d, 'section.grp');
  var knoepfe = liste(leiste, 'button[data-s]');
  var modul = d.getElementById('f-modul');
  var aktion = d.getElementById('f-aktion');
  var suche = d.getElementById('f-suche');
  var zahl = d.getElementById('f-zahl');
  var wahl = 'alle';
  var texte = null;
  var uhr = 0;
  function index() {
    if (texte === null) {
      texte = funde.map(function (f) { return f.textContent.toLowerCase(); });
    }
    return texte;
  }
  function anwenden() {
    var q = suche.value.trim().toLowerCase();
    var m = modul.value;
    var nurAktion = aktion.checked;
    var t = q ? index() : null;
    var sichtbar = 0;
    funde.forEach(function (f, i) {
      var ok = true;
      if (wahl !== 'alle') { ok = f.getAttribute('data-s') === wahl; }
      if (ok) { if (m !== '') { ok = f.getAttribute('data-m') === m; } }
      if (ok) { if (nurAktion) { ok = f.getAttribute('data-a') === '1'; } }
      if (ok) { if (q) { ok = t[i].indexOf(q) !== -1; } }
      if (f.hidden === ok) { f.hidden = !ok; }
      if (ok) { sichtbar += 1; }
    });
    gruppen.forEach(function (g) {
      g.hidden = g.querySelector('details.f:not([hidden])') === null;
    });
    zahl.textContent = sichtbar + ' von ' + funde.length + ' Funden angezeigt';
  }
  knoepfe.forEach(function (b) {
    b.addEventListener('click', function () {
      wahl = b.getAttribute('data-s');
      knoepfe.forEach(function (x) { x.setAttribute('aria-pressed', x === b ? 'true' : 'false'); });
      anwenden();
    });
  });
  modul.addEventListener('change', anwenden);
  aktion.addEventListener('change', anwenden);
  suche.addEventListener('input', function () {
    window.clearTimeout(uhr);
    uhr = window.setTimeout(anwenden, 150);
  });
  function alle(offen) {
    funde.forEach(function (f) { if (!f.hidden) { f.open = offen; } });
  }
  d.getElementById('f-auf').addEventListener('click', function () { alle(true); });
  d.getElementById('f-zu').addEventListener('click', function () { alle(false); });
  var vorDruck = null;
  window.addEventListener('beforeprint', function () {
    vorDruck = funde.map(function (f) { return f.open; });
    funde.forEach(function (f) { f.open = true; });
  });
  window.addEventListener('afterprint', function () {
    if (vorDruck !== null) {
      funde.forEach(function (f, i) { f.open = vorDruck[i]; });
      vorDruck = null;
    }
  });
  leiste.hidden = false;
  anwenden();
}());
'@
}

function Get-BerichtHtmlKlasse {
    param([Parameter(Mandatory = $true)][int[]]$Paare)
    $bs = [string][char]92
    $sb = [System.Text.StringBuilder]::new()
    for ($i = 0; $i + 1 -lt $Paare.Length; $i += 2) {
        [void]$sb.Append($bs).Append('u').Append($Paare[$i].ToString('X4'))
        if ($Paare[$i + 1] -ne $Paare[$i]) { [void]$sb.Append('-').Append($bs).Append('u').Append($Paare[$i + 1].ToString('X4')) }
    }
    return $sb.ToString()
}

function Get-BerichtHtmlVorlage {
    if ($null -ne $script:BerichtHtmlVorlage) { return $script:BerichtHtmlVorlage }

    $klasse = Get-BerichtHtmlKlasse @(0x00, 0x08, 0x0B, 0x1F, 0x7F, 0x9F, 0xA0, 0xA0, 0xAD, 0xAD, 0x34F, 0x34F, 0x61C, 0x61C,
        0x115F, 0x1160, 0x17B4, 0x17B5, 0x180B, 0x180F, 0x2000, 0x200F, 0x2028, 0x202F, 0x205F, 0x206F, 0x3000, 0x3000,
        0x3164, 0x3164, 0xFE00, 0xFE0F, 0xFEFF, 0xFEFF, 0xFFA0, 0xFFA0, 0xFFF0, 0xFFFF)
    $ersatz = Get-BerichtHtmlKlasse @(0xD800, 0xDFFF)
    $hoch = Get-BerichtHtmlKlasse @(0xD800, 0xDBFF)
    $tief = Get-BerichtHtmlKlasse @(0xDC00, 0xDFFF)
    $ebene14 = Get-BerichtHtmlKlasse @(0xDB40, 0xDB40)
    $tagTief = Get-BerichtHtmlKlasse @(0xDC00, 0xDC7F)
    $vsTief = Get-BerichtHtmlKlasse @(0xDD00, 0xDDEF)
    $schnell = New-WaechterRegex -MitGrossKlein -Muster ('[' + $klasse + '\t' + $ersatz + ']| {8}|&lt;U\+[0-9A-F]{4,6}&gt;')
    $teile = New-WaechterRegex -MitGrossKlein -Muster ('(?<ws> {8,})|(?<tab>\t+)|(?<mk>&lt;U\+(?<mh>[0-9A-F]{4,6})&gt;(?:&lt;U\+\k<mh>&gt;)*)' +
        '|(?<tag>(?:[' + $ebene14 + '][' + $tagTief + '])+)|(?<vs>(?:[' + $ebene14 + '][' + $vsTief + '])+)' +
        '|(?<ls>[' + $hoch + '](?![' + $tief + '])|(?<![' + $hoch + '])[' + $tief + '])|(?<inv>(?<ic>[' + $klasse + '])\k<ic>*)')
    $ueberlauf = New-WaechterRegex -MitGrossKlein -Muster ('(?:[' + $ebene14 + '][' + $tagTief + $vsTief + ']|[' + $hoch + '](?![' + $tief + '])|(?<![' + $hoch + '])[' + $tief + ']|[' + $klasse + '])+')

    $namen = [System.Collections.Generic.Dictionary[int,string]]::new()
    $bereich = {
        param([int]$Von, [int]$Bis, [string]$Text)
        for ($c = $Von; $c -le $Bis; $c++) { $namen[$c] = $Text }
    }
    & $bereich 0x00 0x1F 'Steuerzeichen'
    & $bereich 0x7F 0x7F 'DEL (L&#246;schzeichen)'
    & $bereich 0x80 0x9F 'C1-Steuerzeichen'
    & $bereich 0x115F 0x1160 'Hangul-F&#252;llzeichen (unsichtbar)'
    & $bereich 0x17B4 0x17B5 'Khmer-Vokalzeichen (unsichtbar)'
    & $bereich 0x180B 0x180F 'Mongolischer Variationsselektor'
    & $bereich 0x2000 0x200A 'Sonder-Leerzeichen'
    & $bereich 0x2061 0x2064 'Unsichtbarer Operator'
    & $bereich 0x206A 0x206F 'Veraltetes Formatzeichen'
    & $bereich 0xFE00 0xFE0F 'Variationsselektor'
    & $bereich 0xFFF0 0xFFF8 'Nicht zugewiesenes Sonderzeichen'
    & $bereich 0xFFF9 0xFFFB 'Interlinear-Steuerzeichen (unsichtbar)'
    & $bereich 0xFFFE 0xFFFF 'Nichtzeichen'
    $einzeln = @{
        0x00 = 'NUL (Nullzeichen)'; 0x07 = 'BEL (Klingel)'; 0x08 = 'BS (R&#252;ckschritt)'; 0x0B = 'VT (vertikaler Tabulator)'
        0x0C = 'FF (Seitenvorschub)'; 0x0D = 'CR (Wagenr&#252;cklauf ohne Zeilenvorschub)'; 0x1B = 'ESC (Terminal-Steuerfolge)'
        0x85 = 'NEL (n&#228;chste Zeile)'; 0x9B = 'CSI (Terminal-Steuerfolge)'; 0xA0 = 'NBSP (gesch&#252;tztes Leerzeichen)'
        0xAD = 'SHY (weiches Trennzeichen, unsichtbar)'; 0x34F = 'CGJ (unsichtbarer Verbinder)'; 0x61C = 'ALM (Richtungsmarke, Bidi)'
        0x180E = 'MVS (mongolischer Vokaltrenner)'; 0x200B = 'ZWSP (Leerzeichen ohne Breite)'; 0x200C = 'ZWNJ (Nichtverbinder ohne Breite)'
        0x200D = 'ZWJ (Verbinder ohne Breite)'; 0x200E = 'LRM (Richtungsmarke links-nach-rechts, Bidi)'; 0x200F = 'RLM (Richtungsmarke rechts-nach-links, Bidi)'
        0x2028 = 'LS (Zeilentrenner)'; 0x2029 = 'PS (Absatztrenner)'; 0x202A = 'LRE (Bidi-Einbettung links-nach-rechts)'
        0x202B = 'RLE (Bidi-Einbettung rechts-nach-links)'; 0x202C = 'PDF (Ende der Bidi-Einbettung)'
        0x202D = 'LRO (Bidi-&#220;berschreibung links-nach-rechts)'; 0x202E = 'RLO (Bidi-&#220;berschreibung rechts-nach-links)'
        0x202F = 'NNBSP (schmales gesch&#252;tztes Leerzeichen)'; 0x205F = 'MMSP (mittleres mathematisches Leerzeichen)'
        0x2060 = 'WJ (Wortverbinder, unsichtbar)'; 0x2065 = 'Nicht zugewiesenes Formatzeichen'; 0x2066 = 'LRI (Bidi-Isolat links-nach-rechts)'
        0x2067 = 'RLI (Bidi-Isolat rechts-nach-links)'; 0x2068 = 'FSI (Bidi-Isolat, erste starke Richtung)'; 0x2069 = 'PDI (Ende des Bidi-Isolats)'
        0x3000 = 'IDSP (ideografisches Leerzeichen)'; 0x3164 = 'Hangul-F&#252;llzeichen (unsichtbar)'; 0xFEFF = 'BOM/ZWNBSP (Leerzeichen ohne Breite)'
        0xFFA0 = 'Hangul-F&#252;llzeichen (unsichtbar)'; 0xFFFC = 'Objekt-Ersatzzeichen'; 0xFFFD = 'Ersatzzeichen (ung&#252;ltige Kodierung)'
    }
    foreach ($k in $einzeln.Keys) { $namen[[int]$k] = [string]$einzeln[$k] }
    $leise = [System.Collections.Generic.HashSet[int]]::new()
    foreach ($c in @(0x00A0, 0x202F, 0x205F, 0x3000, 0xFFFC, 0xFFFD)) { [void]$leise.Add($c) }
    for ($c = 0x2000; $c -le 0x200A; $c++) { [void]$leise.Add($c) }
    for ($c = 0xFE00; $c -le 0xFE0F; $c++) { [void]$leise.Add($c) }

    $css = (Get-BerichtHtmlCss).Replace("`r`n", "`n").Trim()
    $js = (Get-BerichtHtmlSkript).Replace("`r`n", "`n").Trim()
    foreach ($teil in @($css, $js)) {
        if ($teil.IndexOfAny([char[]]@('<', '&')) -ge 0) { throw 'Bericht-Vorlage: CSS und Skript duerfen weder < noch & enthalten.' }
    }
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $cssHash = [Convert]::ToBase64String($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($css)))
        $jsHash = [Convert]::ToBase64String($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($js)))
    } finally { $sha.Dispose() }
    $svgKopf = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32" aria-hidden="true" focusable="false"'
    $schild = '<path d="' + $script:BerichtHtmlSchild + '" fill="currentColor"/>'

    $script:BerichtHtmlVorlage = @{
        Schnelltest    = $schnell
        Teile          = $teile
        Ueberlauf      = $ueberlauf
        Namen          = $namen
        Leise          = $leise
        Trenner        = [string][char]0xE000
        TrennerZeichen = [char]0xE000
        Kultur         = [System.Globalization.CultureInfo]::GetCultureInfo('de-DE')
        SchwereIndex   = @{ 'Kritisch' = 0; 'Hoch' = 1; 'Mittel' = 2; 'Niedrig' = 3; 'Info' = 4 }
        PfadTrenner    = [char[]]@([char]'\', [char]'/')
        Css            = $css
        Js             = $js
        Csp            = "default-src 'none'; style-src 'sha256-$cssHash'; img-src data:; script-src 'sha256-$jsHash'; base-uri 'none'; form-action 'none'"
        Logo           = $svgKopf + ' class="logo">' + $schild + $script:BerichtHtmlHaken + '</svg>'
        IkonOk         = $svgKopf + ' class="ikon">' + $schild + $script:BerichtHtmlHaken + '</svg>'
        EmblemOk       = $svgKopf + '>' + $schild + $script:BerichtHtmlHaken + '</svg>'
        EmblemWarnung  = $svgKopf + '>' + $schild + $script:BerichtHtmlAchtung + '</svg>'
    }
    return $script:BerichtHtmlVorlage
}

function ConvertTo-BerichtHtml {
    [CmdletBinding()]
    param([Parameter(Position = 0)][AllowNull()][AllowEmptyString()][string]$Text, [switch]$Klartext, [AllowNull()][hashtable]$Budget)
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    $k = $Text.Replace("`r`n", "`n").Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;').Replace("'", '&#39;')
    $v = Get-BerichtHtmlVorlage
    if ($v.Schnelltest.IsMatch($k)) { $k = ConvertTo-BerichtHtmlMarken -Kodiert $k -Klartext:$Klartext -Budget $Budget }
    return $k
}

function ConvertTo-BerichtHtmlListe {
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyCollection()][string[]]$Texte, [switch]$Klartext)
    if ($null -eq $Texte -or $Texte.Length -eq 0) { return , ([string[]]@()) }
    $v = Get-BerichtHtmlVorlage
    $markenBudget = @{ Rest = [int]$script:BerichtHtmlMaxMarken }
    $n = $Texte.Length
    $groesse = [Math]::Max(1, [int]$script:BerichtHtmlBlock)
    $aus = [string[]]::new($n)
    for ($start = 0; $start -lt $n; $start += $groesse) {
        $anzahl = [Math]::Min($groesse, $n - $start)
        $teile = (ConvertTo-BerichtHtml -Text ([string]::Join($v.Trenner, $Texte, $start, $anzahl)) -Klartext:$Klartext -Budget $markenBudget).Split($v.TrennerZeichen)
        if ($teile.Length -eq $anzahl) { [Array]::Copy($teile, 0, $aus, $start, $anzahl); continue }
        for ($i = $start; $i -lt $start + $anzahl; $i++) { $aus[$i] = ConvertTo-BerichtHtml -Text $Texte[$i] -Klartext:$Klartext -Budget $markenBudget }
    }
    return , $aus
}

function ConvertTo-BerichtHtmlMarken {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Kodiert, [switch]$Klartext, [AllowNull()][hashtable]$Budget)
    $v = Get-BerichtHtmlVorlage
    $namen = $v.Namen
    $leise = $v.Leise
    $trenner = $v.TrennerZeichen
    $lf = [char]10
    $sb = [System.Text.StringBuilder]::new($Kodiert.Length + 512)
    $pos = 0
    $hidEnde = -1
    $name = $null
    $grenze = [int]$script:BerichtHtmlMaxMarken
    if ($null -ne $Budget) { $grenze = [Math]::Max(0, [int]$Budget.Rest) }
    $treffer = 0
    $voll = $false
    foreach ($m in $v.Teile.Matches($Kodiert)) {
        if ($treffer -ge $grenze) { $voll = $true; break }
        $treffer++
        $idx = $m.Index
        $len = $m.Length
        if ($hidEnde -ge 0 -and $idx -ge $hidEnde) {
            [void]$sb.Append($Kodiert, $pos, $hidEnde - $pos).Append('</span>')
            $pos = $hidEnde
            $hidEnde = -1
        }
        $g = $m.Groups
        if ($g['mk'].Success) {
            $hex = $g['mh'].Value
            $cp = [Convert]::ToInt32($hex, 16)
            if (-not $namen.ContainsKey($cp)) { continue }
        }
        if ($idx -gt $pos) { [void]$sb.Append($Kodiert, $pos, $idx - $pos) }
        $laut = $true
        $text = ''
        $klar = $null
        $titel = 'Unsichtbares Zeichen'
        if ($g['ws'].Success) {
            $text = [string]$len + ' Leerzeichen'
            $klar = '[' + $text + ']'
            $titel = [string]$len + ' Leerzeichen in Folge'
            $laut = ($len -ge 20)
        } elseif ($g['tab'].Success) {
            if ($len -eq 1) { $text = '&#8594;'; $klar = '[Tab]'; $titel = 'Tabulator' }
            else { $text = [string]$len + ' Tabulatoren'; $klar = '[' + $text + ']'; $titel = [string]$len + ' Tabulatoren in Folge' }
            $laut = ($len -ge 4)
        } elseif ($g['mk'].Success) {
            $anzahl = [int]($len / (10 + $hex.Length))
            $text = '[U+' + $hex + ']'
            if ($anzahl -gt 1) { $text += '&#215;' + $anzahl }
            if ($namen.TryGetValue($cp, [ref]$name)) { $titel = $name }
            $laut = -not $leise.Contains($cp)
        } elseif ($g['tag'].Success) {
            $anzahl = [int]($len / 2)
            $dek = [System.Text.StringBuilder]::new($anzahl)
            for ($p = $idx + 1; $p -lt $idx + $len; $p += 2) {
                $c = [int]$Kodiert[$p] - 0xDC00
                if ($c -ge 0x20 -and $c -le 0x7E) { [void]$dek.Append([char]$c) }
            }
            $text = '[Tag-Zeichen&#215;' + $anzahl
            if ($dek.Length -gt 0) { $text += ': &quot;' + (ConvertTo-BerichtHtml -Text $dek.ToString() -Klartext) + '&quot;' }
            $text += ']'
            $titel = 'Unicode-Tag-Zeichen (unsichtbar, hier dekodiert)'
        } elseif ($g['vs'].Success) {
            $text = '[Variationsselektor&#215;' + [int]($len / 2) + ']'
            $titel = 'Variationsselektoren U+E0100-E01EF (unsichtbar, k&#246;nnen Daten verstecken)'
        } elseif ($g['ls'].Success) {
            $text = '[U+' + ([int]$Kodiert[$idx]).ToString('X4') + ']'
            $titel = 'Einzelnes Ersatzzeichen (ung&#252;ltiges UTF-16)'
        } else {
            $cp = [int]$Kodiert[$idx]
            $text = '[U+' + $cp.ToString('X4') + ']'
            if ($len -gt 1) { $text += '&#215;' + $len }
            if ($namen.TryGetValue($cp, [ref]$name)) { $titel = $name }
            $laut = -not $leise.Contains($cp)
        }
        if ($Klartext) {
            if ($null -eq $klar) { $klar = $text }
            [void]$sb.Append($klar)
        } else {
            $klasse = 'mq'
            if ($laut) { $klasse = 'mk' }
            [void]$sb.Append('<span class="').Append($klasse).Append('" title="').Append($titel).Append('">').Append($text).Append('</span>')
        }
        $pos = $idx + $len
        if ($laut -and -not $Klartext -and $hidEnde -lt 0) {
            $ende = $Kodiert.IndexOf($lf, $pos)
            $tr = $Kodiert.IndexOf($trenner, $pos)
            if ($ende -lt 0 -or ($tr -ge 0 -and $tr -lt $ende)) { $ende = $tr }
            if ($ende -lt 0) { $ende = $Kodiert.Length }
            if ($ende -gt $pos) { [void]$sb.Append('<span class="hid">'); $hidEnde = $ende }
        }
    }
    if ($voll) {
        if ($hidEnde -ge 0) { [void]$sb.Append('</span>'); $hidEnde = -1 }
        $ersatz = '<span class="mk" title="Unsichtbares Zeichen (Markengrenze erreicht, Codepunkt nicht angezeigt)">[unsichtbar]</span>'
        if ($Klartext) { $ersatz = '[unsichtbar]' }
        [void]$sb.Append($v.Ueberlauf.Replace($Kodiert.Substring($pos), $ersatz))
        $pos = $Kodiert.Length
    }
    if ($hidEnde -ge 0) {
        [void]$sb.Append($Kodiert, $pos, $hidEnde - $pos).Append('</span>')
        $pos = $hidEnde
    }
    if ($pos -lt $Kodiert.Length) { [void]$sb.Append($Kodiert, $pos, $Kodiert.Length - $pos) }
    if ($null -ne $Budget) { $Budget.Rest = [Math]::Max(0, $grenze - $treffer) }
    return $sb.ToString()
}

function Get-BerichtHtmlSchnitt {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text, [Parameter(Mandatory = $true)][int]$Max)
    if ($Max -le 0) { return 0 }
    if ($Text.Length -le $Max) { return $Text.Length }
    $n = $Max
    if ([char]::IsHighSurrogate($Text[$n - 1])) { $n-- }
    if ($n -gt 0) {
        $lt = $Text.LastIndexOf([char]'<', $n - 1, [Math]::Min($n, 10))
        if ($lt -ge 0 -and $Text.IndexOf([char]'>', $lt, $n - $lt) -lt 0 -and [string]::CompareOrdinal($Text, $lt, '<U+', 0, 3) -eq 0) { $n = $lt }
    }
    return $n
}

function Get-BerichtHtmlGekappt {
    param(
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Text,
        [Parameter(Mandatory = $true)][int]$Max,
        [Parameter(Mandatory = $true)][object]$Kapp,
        [Parameter(Mandatory = $true)][int]$Index,
        [ValidateSet('Wert', 'Text', 'Kurz')][string]$Art = 'Text'
    )
    if ($Text.Length -le $Max) { return $Text }
    $n = Get-BerichtHtmlSchnitt -Text $Text -Max $Max
    if ($Art -eq 'Kurz') {
        $Kapp[$Index] = '<span class="cut">&#8230;</span>'
    } else {
        $was = 'Text'
        if ($Art -eq 'Wert') { $was = 'Wert' }
        $gesamt = $Text.Length.ToString('N0', (Get-BerichtHtmlVorlage).Kultur)
        $Kapp[$Index] = '<span class="cut"> &#8230; [gek&#252;rzt, ' + $gesamt + ' Zeichen gesamt &#8211; voller ' + $was + ' im JSON-Bericht]</span>'
    }
    return $Text.Substring(0, $n)
}

function Get-BerichtHtmlKurz {
    param([AllowNull()][AllowEmptyString()][string]$Text, [int]$Max = 300)
    if ($Text.Length -le $Max) { return $Text }
    return ($Text.Substring(0, (Get-BerichtHtmlSchnitt -Text $Text -Max $Max)) + [char]0x2026)
}

function Get-BerichtHtmlFeld {
    param([AllowNull()][object]$Objekt, [Parameter(Mandatory = $true)][string]$Name)
    if ($null -eq $Objekt) { return $null }
    if ($Objekt -is [System.Collections.IDictionary]) {
        if ($Objekt.Contains($Name)) { return $Objekt[$Name] }
        return $null
    }
    $p = $Objekt.PSObject.Properties[$Name]
    if ($null -eq $p) { return $null }
    return $p.Value
}

function Get-BerichtHtmlWahr {
    param([AllowNull()][object]$Wert)
    if ($null -eq $Wert) { return $false }
    if ($Wert -is [bool]) { return $Wert }
    if ($Wert -is [System.Management.Automation.SwitchParameter]) { return $Wert.IsPresent }
    $t = ([string]$Wert).Trim()
    return ($t -eq 'True' -or $t -eq '1' -or $t -eq 'Ja')
}

function Get-BerichtHtmlDauer {
    param([long]$Ms)
    if ($Ms -lt 0) { $Ms = 0 }
    $de = (Get-BerichtHtmlVorlage).Kultur
    if ($Ms -lt 1000) { return ([string]$Ms + ' ms') }
    if ($Ms -lt 60000) { return (([double]$Ms / 1000.0).ToString('0.0', $de) + ' s') }
    $sek = [long][Math]::Floor($Ms / 1000.0)
    $min = [long][Math]::Floor($sek / 60.0)
    if ($min -lt 60) { return ('{0} min {1:00} s' -f $min, ($sek % 60)) }
    return ('{0} h {1:00} min' -f [long][Math]::Floor($min / 60.0), ($min % 60))
}

function New-BerichtHtmlDokument {
    [CmdletBinding()]
    param(
        [AllowNull()][AllowEmptyCollection()][object[]]$Funde,
        [AllowNull()][object]$Kontext,
        [AllowNull()][AllowEmptyCollection()][object[]]$Module,
        [long]$DauerMs = 0,
        [AllowNull()][AllowEmptyString()][string]$JsonPfad
    )
    $v = Get-BerichtHtmlVorlage
    $de = $v.Kultur
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $nl = "`n"
    $ell = [string][char]0x2026
    $sKey = @('kritisch', 'hoch', 'mittel', 'niedrig', 'info')
    $sKlasse = @('sk', 'sh', 'sm', 'sn', 'si')
    $sName = @('Kritisch', 'Hoch', 'Mittel', 'Niedrig', 'Info')
    $sigText = @{ 'Gueltig' = 'G&#252;ltig'; 'Ungueltig' = 'Ung&#252;ltig'; 'Fehlt' = 'Fehlt'; 'Unbekannt' = 'Unbekannt' }

    $produkt = 'ONIDEV Shield'; if ($script:WaechterProdukt) { $produkt = [string]$script:WaechterProdukt }
    $titel = 'ONIDEV Shield - Waechter-Engine'; if ($script:WaechterTitel) { $titel = [string]$script:WaechterTitel }
    $creator = 'ONIDEV Shield by Oni'; if ($script:WaechterCreator) { $creator = [string]$script:WaechterCreator }
    $github = 'https://github.com/iamtherealcat'; if ($script:WaechterGitHub) { $github = [string]$script:WaechterGitHub }
    $email = 'iamtherealcat@web.de'; if ($script:WaechterEmail) { $email = [string]$script:WaechterEmail }
    $version = [string]$script:WaechterVersion
    if (-not $version) { $version = [string](Get-BerichtHtmlFeld $Kontext 'Version') }
    if (-not $version) { $version = '?' }
    $computer = [string](Get-BerichtHtmlFeld $Kontext 'Computername')
    $benutzer = [string](Get-BerichtHtmlFeld $Kontext 'Benutzername')
    $windows = [string](Get-BerichtHtmlFeld $Kontext 'Windows')
    $modus = [string](Get-BerichtHtmlFeld $Kontext 'Modus')
    $tage = Get-BerichtHtmlFeld $Kontext 'Tage'
    $istAdmin = Get-BerichtHtmlFeld $Kontext 'IstAdmin'
    $adminText = 'Unbekannt'
    if ($null -ne $istAdmin) { if (Get-BerichtHtmlWahr $istAdmin) { $adminText = 'Ja' } else { $adminText = 'Nein' } }
    $berichtTitel = 'Scan'
    if ($modus -eq 'KomplettScan') { $berichtTitel = 'Complete Scan' } elseif ($modus -eq 'ProjektScan') { $berichtTitel = 'Projekt-Scan' }
    $modusText = $modus
    if ($modus -eq 'Scan' -or $modus -eq 'KomplettScan' -or $modus -eq 'ProjektScan') { $modusText = $berichtTitel }
    if (($modus -eq 'Scan' -or $modus.Length -eq 0) -and $null -ne $tage -and ([string]$tage).Length -gt 0) { $modusText = $modusText + ', ' + [string]$tage + ' Tage' }
    if (Get-BerichtHtmlWahr (Get-BerichtHtmlFeld $Kontext 'Schnell')) { $modusText = $modusText + ', schnell' }
    if (Get-BerichtHtmlWahr (Get-BerichtHtmlFeld $Kontext 'MitDefender')) { $modusText = $modusText + ', mit Windows Defender' }
    $pfade = [System.Collections.Generic.List[string]]::new()
    foreach ($p in (Get-BerichtHtmlFeld $Kontext 'ProjektPfade')) { if ($null -ne $p -and ([string]$p).Length -gt 0) { $pfade.Add([string]$p) } }
    $erstellt = Get-Date
    $startZeit = $null
    $sz = Get-BerichtHtmlFeld $Kontext 'Startzeit'
    if ($sz -is [datetime]) { $startZeit = $sz }
    elseif ($null -ne $sz) {
        $tmp = [datetime]::MinValue
        if ([datetime]::TryParse([string]$sz, $inv, [System.Globalization.DateTimeStyles]::None, [ref]$tmp)) { $startZeit = $tmp }
    }
    if ($null -eq $startZeit) { $startZeit = $erstellt }
    $jsonName = ''
    if (-not [string]::IsNullOrWhiteSpace($JsonPfad)) {
        try { $jsonName = [System.IO.Path]::GetFileName($JsonPfad) } catch { $jsonName = $JsonPfad }
    }

    $eimer = [object[]]::new(5)
    for ($e = 0; $e -lt 5; $e++) { $eimer[$e] = [System.Collections.Generic.List[object]]::new() }
    $schwereIndex = $v.SchwereIndex
    $anzahlGesamt = 0
    if ($null -ne $Funde) {
        foreach ($f in $Funde) {
            if ($null -eq $f) { continue }
            $bi = $schwereIndex[[string]$f.Schwere]
            if ($null -eq $bi) { $bi = 4 }
            $eimer[$bi].Add($f)
            $anzahlGesamt++
        }
    }
    $zahl = [int[]]::new(5)
    for ($e = 0; $e -lt 5; $e++) { $zahl[$e] = $eimer[$e].Count }

    $gTitel = [int]$script:BerichtHtmlGrenzen.Titel; $gKurz = [int]$script:BerichtHtmlGrenzen.Kurz
    $gOrt = [int]$script:BerichtHtmlGrenzen.Ort; $gName = [int]$script:BerichtHtmlGrenzen.Name
    $gWert = [int]$script:BerichtHtmlGrenzen.Wert; $gText = [int]$script:BerichtHtmlGrenzen.Text
    $gInd = [int]$script:BerichtHtmlGrenzen.Indikator; $gOrtKurz = [int]$script:BerichtHtmlGrenzen.OrtKurz
    $maxInd = [int]$script:BerichtHtmlMaxIndikatoren
    $maxFunde = [int]$script:BerichtHtmlMaxFunde
    $geplant = [int][Math]::Min($anzahlGesamt, $maxFunde)
    $roh = [System.Collections.Generic.List[string]]::new([int][Math]::Max(16, $geplant * 23))
    $kapp = [System.Collections.Generic.Dictionary[int,string]]::new()
    $basis = [System.Collections.Generic.List[int]]::new($geplant + 1)
    $indAnz = [System.Collections.Generic.List[int]]::new($geplant + 1)
    $indMehr = [System.Collections.Generic.List[int]]::new($geplant + 1)
    $modNr = [System.Collections.Generic.List[int]]::new($geplant + 1)
    $mitAktion = [System.Collections.Generic.List[bool]]::new($geplant + 1)
    $bekannt = [System.Collections.Generic.List[bool]]::new($geplant + 1)
    $modIndex = [System.Collections.Generic.Dictionary[string,int]]::new([System.StringComparer]::Ordinal)
    $modNamen = [System.Collections.Generic.List[string]]::new()
    $pfadTrenner = $v.PfadTrenner
    $isoZeit = [regex]::new('\A([0-9]{4})-([0-9]{2})-([0-9]{2})T([0-9]{2}:[0-9]{2}:[0-9]{2})\z', [System.Text.RegularExpressions.RegexOptions]::CultureInvariant, $script:WaechterRegexZeitlimit)
    $gezeigt = [int[]]::new(5)
    $anzahlGezeigt = 0
    $mi = 0
    $irgendBekannt = $false
    for ($e = 0; $e -lt 5; $e++) {
        foreach ($f in $eimer[$e]) {
            if ($anzahlGezeigt -ge $maxFunde) { break }
            $anzahlGezeigt++
            $gezeigt[$e]++
            $b = $roh.Count
            $basis.Add($b)
            $t = [string]$f.Titel; if ($t.Length -gt $gTitel) { $t = Get-BerichtHtmlGekappt -Text $t -Max $gTitel -Kapp $kapp -Index $b -Art Kurz }; $roh.Add($t)
            $mod = [string]$f.Modul; if ($mod.Length -gt $gKurz) { $mod = Get-BerichtHtmlGekappt -Text $mod -Max $gKurz -Kapp $kapp -Index ($b + 1) -Art Kurz }; $roh.Add($mod)
            $t = [string]$f.Kategorie; if ($t.Length -gt $gKurz) { $t = Get-BerichtHtmlGekappt -Text $t -Max $gKurz -Kapp $kapp -Index ($b + 2) -Art Kurz }; $roh.Add($t)
            $ort = [string]$f.Ort
            $t = $ort; if ($t.Length -gt $gOrt) { $t = Get-BerichtHtmlGekappt -Text $t -Max $gOrt -Kapp $kapp -Index ($b + 3) -Art Text }; $roh.Add($t)
            $t = [string]$f.Name; if ($t.Length -gt $gName) { $t = Get-BerichtHtmlGekappt -Text $t -Max $gName -Kapp $kapp -Index ($b + 4) -Art Text }; $roh.Add($t)
            $t = [string]$f.Wert; if ($t.Length -gt $gWert) { $t = Get-BerichtHtmlGekappt -Text $t -Max $gWert -Kapp $kapp -Index ($b + 5) -Art Wert }; $roh.Add($t)
            $t = [string]$f.Beschreibung; if ($t.Length -gt $gText) { $t = Get-BerichtHtmlGekappt -Text $t -Max $gText -Kapp $kapp -Index ($b + 6) -Art Text }; $roh.Add($t)
            $t = [string]$f.Empfehlung; if ($t.Length -gt $gText) { $t = Get-BerichtHtmlGekappt -Text $t -Max $gText -Kapp $kapp -Index ($b + 7) -Art Text }; $roh.Add($t)
            $typ = [string]$f.Aktion.Typ; if ($typ.Length -gt $gKurz) { $typ = Get-BerichtHtmlGekappt -Text $typ -Max $gKurz -Kapp $kapp -Index ($b + 8) -Art Kurz }; $roh.Add($typ)
            $t = [string]$f.Id; if ($t.Length -gt $gKurz) { $t = Get-BerichtHtmlGekappt -Text $t -Max $gKurz -Kapp $kapp -Index ($b + 9) -Art Kurz }; $roh.Add($t)
            $zeile = [string]$f.Zeile; if ($zeile.Length -gt $gKurz) { $zeile = Get-BerichtHtmlGekappt -Text $zeile -Max $gKurz -Kapp $kapp -Index ($b + 10) -Art Kurz }; $roh.Add($zeile)
            $wl = [string]$f.Whitelist; if ($wl.Length -gt $gKurz) { $wl = Get-BerichtHtmlGekappt -Text $wl -Max $gKurz -Kapp $kapp -Index ($b + 11) -Art Kurz }; $roh.Add($wl)
            $t = [string]$f.Zeit
            if ($t.Length -eq 19 -and $t[10] -ceq 'T') { $t = $isoZeit.Replace($t, '$3.$2.$1 $4') }
            elseif ($t.Length -gt $gKurz) { $t = Get-BerichtHtmlGekappt -Text $t -Max $gKurz -Kapp $kapp -Index ($b + 12) -Art Kurz }
            $roh.Add($t)
            $t = [string]$f.Punkte; if ($t.Length -gt $gKurz) { $t = Get-BerichtHtmlGekappt -Text $t -Max $gKurz -Kapp $kapp -Index ($b + 13) -Art Kurz }; $roh.Add($t)
            $t = $ort
            if ($t.Length -gt 64) {
                $p = $t.LastIndexOfAny($pfadTrenner)
                if ($p -gt 0 -and $p -lt $t.Length - 1) { $t = $ell + $t.Substring($p) }
                if ($t.Length -gt $gOrtKurz) { $t = $t.Substring(0, (Get-BerichtHtmlSchnitt -Text $t -Max $gOrtKurz)) + $ell }
            }
            if ($zeile.Length -gt 0) { $t = $t + ':' + $zeile }
            $roh.Add($t)
            $t = [string]$f.Sha256; if ($t.Length -gt $gKurz) { $t = Get-BerichtHtmlGekappt -Text $t -Max $gKurz -Kapp $kapp -Index ($b + 15) -Art Kurz }; $roh.Add($t)
            $t = [string]$f.Signatur; if ($t.Length -gt $gKurz) { $t = Get-BerichtHtmlGekappt -Text $t -Max $gKurz -Kapp $kapp -Index ($b + 16) -Art Kurz }; $roh.Add($t)
            $t = [string]$f.Signierer; if ($t.Length -gt $gName) { $t = Get-BerichtHtmlGekappt -Text $t -Max $gName -Kapp $kapp -Index ($b + 17) -Art Text }; $roh.Add($t)
            $t = [string]$f.Dateityp; if ($t.Length -gt $gKurz) { $t = Get-BerichtHtmlGekappt -Text $t -Max $gKurz -Kapp $kapp -Index ($b + 18) -Art Kurz }; $roh.Add($t)
            $ni = 0; $mehr = 0
            $ind = $f.Indikatoren
            if ($null -ne $ind) {
                $gelesen = 0
                foreach ($x in $ind) {
                    if ($ni -ge $maxInd) { break }
                    $gelesen++
                    $s = [string]$x
                    if ($s.Length -eq 0) { continue }
                    if ($s.Length -gt $gInd) { $s = Get-BerichtHtmlGekappt -Text $s -Max $gInd -Kapp $kapp -Index $roh.Count -Art Kurz }
                    $roh.Add($s)
                    $ni++
                }
                $alle = 1
                if ($ind -is [System.Collections.ICollection]) { $alle = $ind.Count }
                $mehr = $alle - $gelesen
                if ($mehr -lt 0) { $mehr = 0 }
            }
            $indAnz.Add($ni)
            $indMehr.Add($mehr)
            if (-not $modIndex.TryGetValue($mod, [ref]$mi)) { $mi = $modNamen.Count; $modIndex.Add($mod, $mi); $modNamen.Add($mod) }
            $modNr.Add($mi)
            $istBekannt = ($wl.Length -gt 0)
            if ($istBekannt) { $irgendBekannt = $true }
            $bekannt.Add($istBekannt)
            $mitAktion.Add(((-not $istBekannt) -and $typ.Length -gt 0 -and $typ -ne 'Keine'))
        }
    }

    $kod = ConvertTo-BerichtHtmlListe -Texte $roh.ToArray()
    foreach ($paar in $kapp.GetEnumerator()) { $kod[$paar.Key] = $kod[$paar.Key] + $paar.Value }
    $modKod = ConvertTo-BerichtHtmlListe -Texte $modNamen.ToArray()

    $sb = [System.Text.StringBuilder]::new([int][Math]::Min(67108864, 65536 + $anzahlGezeigt * 1600))

    $titelText = $berichtTitel + ' - Bericht vom ' + $startZeit.ToString('dd.MM.yyyy HH:mm', $inv)
    if ($computer.Length -gt 0) { $titelText = $titelText + ' (' + (Get-BerichtHtmlKurz $computer 80) + ')' }
    $titelText = $titelText + ' - ' + $produkt
    [void]$sb.Append('<!DOCTYPE html>').Append($nl).Append('<html lang="de">').Append($nl).Append('<head>').Append($nl)
    [void]$sb.Append('<meta charset="utf-8"/>').Append($nl)
    [void]$sb.Append('<meta http-equiv="Content-Security-Policy" content="').Append($v.Csp).Append('"/>').Append($nl)
    [void]$sb.Append('<meta name="referrer" content="no-referrer"/>').Append($nl)
    [void]$sb.Append('<meta name="viewport" content="width=device-width, initial-scale=1"/>').Append($nl)
    [void]$sb.Append('<meta name="color-scheme" content="light dark"/>').Append($nl)
    [void]$sb.Append('<meta name="generator" content="').Append((ConvertTo-BerichtHtml -Text ($titel + ' ' + $version) -Klartext)).Append('"/>').Append($nl)
    [void]$sb.Append('<title>').Append((ConvertTo-BerichtHtml -Text $titelText -Klartext)).Append('</title>').Append($nl)
    [void]$sb.Append('<style>').Append($v.Css).Append('</style>').Append($nl)
    [void]$sb.Append('</head>').Append($nl).Append('<body>').Append($nl).Append('<div class="seite">').Append($nl)

    $modulListe = [System.Collections.Generic.List[object]]::new()
    if ($null -ne $Module) { foreach ($m in $Module) { if ($null -ne $m) { $modulListe.Add($m) } } }
    $modulFehler = 0
    foreach ($m in $modulListe) { if ([string](Get-BerichtHtmlFeld $m 'Status') -eq 'fehler') { $modulFehler++ } }
    $nichtsZuTun = ' Du musst nichts tun.'
    $fehlerSatz = ''
    if ($modulFehler -gt 0) {
        $nichtsZuTun = ''
        if ($modulFehler -eq 1) { $fehlerSatz = ' Ein Modul hat einen Fehler gemeldet; seine Bereiche sind vielleicht nicht vollst&#228;ndig gepr&#252;ft (siehe Module).' }
        else { $fehlerSatz = ' ' + $modulFehler.ToString('N0', $de) + ' Module haben einen Fehler gemeldet; ihre Bereiche sind vielleicht nicht vollst&#228;ndig gepr&#252;ft (siehe Module).' }
    }

    $k = $zahl[0]; $h = $zahl[1]; $mn = $zahl[2] + $zahl[3]; $i0 = $zahl[4]
    $statusKlasse = 'gut'; $statusText = 'Keine verd&#228;chtigen Funde'; $emblem = $v.EmblemOk
    $wasText = 'Der Scan hat nichts Verd&#228;chtiges gefunden.' + $nichtsZuTun
    $quarantaene = ' Unbekannte oder verd&#228;chtige Eintr&#228;ge verschiebst du in der App in die Quarant&#228;ne (oder &#252;ber Start-Waechter.cmd, Men&#252; 3). Das l&#228;sst sich jederzeit r&#252;ckg&#228;ngig machen. L&#246;sche im Zweifel nichts.'
    if ($k -gt 0) {
        $statusKlasse = 'sk'; $emblem = $v.EmblemWarnung
        if ($k -eq 1) { $statusText = '1 kritischer Fund' } else { $statusText = $k.ToString('N0', $de) + ' kritische Funde' }
        $wasText = 'Pr&#252;fe zuerst die kritischen Funde: Titel, Ort und Wert.' + $quarantaene
    } elseif ($h -gt 0) {
        $statusKlasse = 'sh'; $emblem = $v.EmblemWarnung
        if ($h -eq 1) { $statusText = '1 Fund mit hoher Schwere' } else { $statusText = $h.ToString('N0', $de) + ' Funde mit hoher Schwere' }
        $wasText = 'Pr&#252;fe zuerst die Funde mit hoher Schwere: Titel, Ort und Wert.' + $quarantaene
    } elseif ($mn -gt 0) {
        $statusKlasse = 'sm'; $emblem = $v.EmblemWarnung
        if ($zahl[3] -eq $mn) { $statusKlasse = 'sn' }
        if ($mn -eq 1) { $statusText = '1 Auff&#228;lligkeit' } else { $statusText = $mn.ToString('N0', $de) + ' Auff&#228;lligkeiten' }
        $wasText = 'Es gibt keine kritischen oder hohen Funde. Auff&#228;lligkeiten sind oft harmlos; sieh sie dir bei Gelegenheit an.'
    } elseif ($i0 -gt 0) {
        $statusKlasse = 'si'; $statusText = 'Nur Hinweise'
        $wasText = 'Es gibt nur Hinweise, keine Auff&#228;lligkeiten.' + $nichtsZuTun
    }
    $wasText = $wasText + $fehlerSatz
    if ($irgendBekannt) { $wasText = $wasText + ' Funde mit dem Zusatz &#8222;Bekannt&#8220; sind bekannte, legitime Eintr&#228;ge.' }

    [void]$sb.Append('<header class="karte kopf" id="kopf">').Append($nl)
    [void]$sb.Append('<div class="marke">').Append($v.Logo).Append('<span class="produkt">').Append((ConvertTo-BerichtHtml $produkt)).Append('</span></div>').Append($nl)
    [void]$sb.Append('<h1>').Append((ConvertTo-BerichtHtml $berichtTitel)).Append('</h1>').Append($nl)
    [void]$sb.Append('<p class="unter">Bericht vom ').Append($startZeit.ToString('dd.MM.yyyy', $inv)).Append(', ').Append($startZeit.ToString('HH:mm', $inv)).Append(' Uhr</p>').Append($nl)
    [void]$sb.Append('<dl class="daten">').Append($nl)
    [void]$sb.Append('<div><dt>Computer</dt><dd>').Append((ConvertTo-BerichtHtml (Get-BerichtHtmlKurz $computer))).Append('</dd></div>').Append($nl)
    [void]$sb.Append('<div><dt>Benutzer</dt><dd>').Append((ConvertTo-BerichtHtml (Get-BerichtHtmlKurz $benutzer))).Append('</dd></div>').Append($nl)
    [void]$sb.Append('<div><dt>Gestartet</dt><dd>').Append($startZeit.ToString('dd.MM.yyyy HH:mm:ss', $inv)).Append('</dd></div>').Append($nl)
    [void]$sb.Append('<div><dt>Dauer</dt><dd>').Append((Get-BerichtHtmlDauer $DauerMs)).Append('</dd></div>').Append($nl)
    [void]$sb.Append('<div><dt>Administratorrechte</dt><dd>').Append($adminText).Append('</dd></div>').Append($nl)
    [void]$sb.Append('<div><dt>Modus</dt><dd>').Append((ConvertTo-BerichtHtml (Get-BerichtHtmlKurz $modusText))).Append('</dd></div>').Append($nl)
    [void]$sb.Append('<div><dt>Windows</dt><dd>').Append((ConvertTo-BerichtHtml (Get-BerichtHtmlKurz $windows))).Append('</dd></div>').Append($nl)
    [void]$sb.Append('<div><dt>Engine-Version</dt><dd>').Append((ConvertTo-BerichtHtml (Get-BerichtHtmlKurz $version 80))).Append('</dd></div>').Append($nl)
    if ($pfade.Count -gt 0) {
        [void]$sb.Append('<div class="breit"><dt>Projektpfade</dt><dd class="m">')
        $maxPfade = [Math]::Min($pfade.Count, 20)
        for ($p = 0; $p -lt $maxPfade; $p++) {
            if ($p -gt 0) { [void]$sb.Append('<br/>') }
            [void]$sb.Append((ConvertTo-BerichtHtml (Get-BerichtHtmlKurz $pfade[$p])))
        }
        if ($pfade.Count -gt $maxPfade) { [void]$sb.Append('<br/>+').Append(($pfade.Count - $maxPfade).ToString('N0', $de)).Append(' weitere') }
        [void]$sb.Append('</dd></div>').Append($nl)
    }
    if ($jsonName.Length -gt 0) {
        [void]$sb.Append('<div class="breit"><dt>JSON-Bericht (vollst&#228;ndige Werte)</dt><dd class="m">').Append((ConvertTo-BerichtHtml (Get-BerichtHtmlKurz $jsonName))).Append('</dd></div>').Append($nl)
    }
    [void]$sb.Append('</dl>').Append($nl).Append('</header>').Append($nl)

    [void]$sb.Append('<main>').Append($nl)
    [void]$sb.Append('<section class="karte band ').Append($statusKlasse).Append('" id="zusammenfassung" aria-labelledby="t-zus">').Append($nl)
    [void]$sb.Append('<div class="emblem">').Append($emblem).Append('</div>').Append($nl)
    [void]$sb.Append('<div class="aussage">').Append($nl)
    [void]$sb.Append('<h2 id="t-zus">').Append($statusText).Append('</h2>').Append($nl)
    [void]$sb.Append('<div class="was"><h3>Was jetzt tun?</h3><p>').Append($wasText).Append('</p></div>').Append($nl)
    if ($adminText -eq 'Nein') {
        [void]$sb.Append('<p class="hinweis">Der Scan lief ohne Administratorrechte. Einige Bereiche konnten deshalb nicht vollst&#228;ndig gepr&#252;ft werden.</p>').Append($nl)
    }
    [void]$sb.Append('<div class="kacheln">').Append($nl)
    for ($e = 0; $e -lt 5; $e++) {
        $z = $zahl[$e].ToString('N0', $de)
        if ($zahl[$e] -gt 0 -and $gezeigt[$e] -gt 0) {
            [void]$sb.Append('<a class="kachel ').Append($sKlasse[$e]).Append('" href="#g-').Append($sKey[$e]).Append('"><span class="zahl">').Append($z).Append('</span><span class="name">').Append($sName[$e]).Append('</span></a>').Append($nl)
        } else {
            [void]$sb.Append('<div class="kachel ').Append($sKlasse[$e])
            if ($zahl[$e] -eq 0) { [void]$sb.Append(' z0') }
            [void]$sb.Append('"><span class="zahl">').Append($z).Append('</span><span class="name">').Append($sName[$e]).Append('</span></div>').Append($nl)
        }
    }
    [void]$sb.Append('</div>').Append($nl).Append('</div>').Append($nl).Append('</section>').Append($nl)

    if ($modulListe.Count -gt 0) {
        [void]$sb.Append('<section class="karte" id="module" aria-labelledby="t-mod">').Append($nl).Append('<h2 id="t-mod">Module</h2>').Append($nl)
        [void]$sb.Append('<div class="tabelle"><table>').Append($nl)
        [void]$sb.Append('<thead><tr><th>Modul</th><th>Status</th><th class="r">Dauer</th><th class="r">Funde</th><th>Fehler</th></tr></thead>').Append($nl).Append('<tbody>').Append($nl)
        foreach ($m in $modulListe) {
            $status = [string](Get-BerichtHtmlFeld $m 'Status')
            $stKlasse = 'st-x'; $stText = ConvertTo-BerichtHtml (Get-BerichtHtmlKurz $status 80)
            if ($status -eq 'fertig') { $stKlasse = 'st-ok'; $stText = 'Fertig' }
            elseif ($status -eq 'fehler') { $stKlasse = 'st-fe'; $stText = 'Fehler' }
            $dauerText = ''
            $md = (Get-BerichtHtmlFeld $m 'DauerMs') -as [long]
            if ($null -ne $md) { $dauerText = Get-BerichtHtmlDauer $md }
            $anzahlText = ''
            $ma = (Get-BerichtHtmlFeld $m 'Anzahl') -as [long]
            if ($null -ne $ma) { $anzahlText = $ma.ToString('N0', $de) }
            $fehlerHtml = ConvertTo-BerichtHtml (Get-BerichtHtmlKurz ([string](Get-BerichtHtmlFeld $m 'Fehler')) ([int]$script:BerichtHtmlGrenzen.ModulFehler))
            $pf = (Get-BerichtHtmlFeld $m 'PruefFehler') -as [long]
            if ($null -ne $pf -and $pf -gt 0) {
                if ($fehlerHtml.Length -gt 0) { $fehlerHtml = $fehlerHtml + '<br/>' }
                $fehlerHtml = $fehlerHtml + $pf.ToString('N0', $de) + ' Einzelpr&#252;fung'
                if ($pf -ne 1) { $fehlerHtml = $fehlerHtml + 'en' }
                $fehlerHtml = $fehlerHtml + ' fehlgeschlagen'
            }
            [void]$sb.Append('<tr><td>').Append((ConvertTo-BerichtHtml (Get-BerichtHtmlKurz ([string](Get-BerichtHtmlFeld $m 'Name')) 120))).Append('</td>')
            [void]$sb.Append('<td><span class="st ').Append($stKlasse).Append('">').Append($stText).Append('</span></td>')
            [void]$sb.Append('<td class="r">').Append($dauerText).Append('</td><td class="r">').Append($anzahlText).Append('</td><td class="fe">').Append($fehlerHtml).Append('</td></tr>').Append($nl)
        }
        [void]$sb.Append('</tbody>').Append($nl).Append('</table></div>').Append($nl).Append('</section>').Append($nl)
    }

    if ($anzahlGezeigt -eq 0) {
        [void]$sb.Append('<section class="karte keine" id="keine-funde" aria-labelledby="t-funde">').Append($v.IkonOk)
        [void]$sb.Append('<div><h2 id="t-funde">Funde</h2><p>Der Scan hat in den gepr&#252;ften Bereichen nichts Verd&#228;chtiges gefunden.</p></div></section>').Append($nl)
    } else {
        [void]$sb.Append('<section class="karte" id="funde" aria-labelledby="t-funde">').Append($nl)
        [void]$sb.Append('<h2 id="t-funde">Funde <span class="n">(').Append($anzahlGesamt.ToString('N0', $de)).Append(')</span></h2>').Append($nl)
        [void]$sb.Append('<p class="legende">Unsichtbare Zeichen erscheinen als <span class="mk">[U+202E]</span>, lange Leerzeichenfolgen als <span class="mq">12 Leerzeichen</span>, Tabulatoren als <span class="mq">&#8594;</span>. <span class="hid">Hervorgehoben</span> ist Text, der nach auff&#228;lligen Zeichen folgt und versteckt sein kann. Lange Felder sind gek&#252;rzt; vollst&#228;ndig stehen sie im JSON-Bericht.</p>').Append($nl)
        if ($anzahlGesamt -gt $anzahlGezeigt) {
            [void]$sb.Append('<p class="hinweis">Angezeigt werden die ersten ').Append($anzahlGezeigt.ToString('N0', $de)).Append(' von ').Append($anzahlGesamt.ToString('N0', $de)).Append(' Funden (nach Schwere). Alle Funde stehen im JSON-Bericht.</p>').Append($nl)
        }
        [void]$sb.Append('<div class="filter" id="filter" hidden="hidden" role="search">').Append($nl).Append('<div class="chips" role="group" aria-label="Schwere">')
        [void]$sb.Append('<button type="button" class="chip" data-s="alle" aria-pressed="true">Alle <span class="n">').Append($anzahlGezeigt.ToString('N0', $de)).Append('</span></button>')
        for ($e = 0; $e -lt 5; $e++) {
            if ($gezeigt[$e] -eq 0) { continue }
            [void]$sb.Append('<button type="button" class="chip punkt ').Append($sKlasse[$e]).Append('" data-s="').Append($sKey[$e]).Append('" aria-pressed="false">').Append($sName[$e]).Append(' <span class="n">').Append($gezeigt[$e].ToString('N0', $de)).Append('</span></button>')
        }
        [void]$sb.Append('</div>').Append($nl)
        [void]$sb.Append('<select id="f-modul" aria-label="Modul"><option value="">Alle Module</option>')
        for ($q = 0; $q -lt $modKod.Length; $q++) { [void]$sb.Append('<option value="').Append($q).Append('">').Append($modKod[$q]).Append('</option>') }
        [void]$sb.Append('</select>').Append($nl)
        [void]$sb.Append('<label class="fc"><input type="checkbox" id="f-aktion"/>Nur mit Aktion</label>').Append($nl)
        [void]$sb.Append('<input type="search" id="f-suche" placeholder="Titel, Ort oder Wert suchen" aria-label="Funde durchsuchen" autocomplete="off"/>').Append($nl)
        [void]$sb.Append('<button type="button" class="knopf" id="f-auf">Alle aufklappen</button><button type="button" class="knopf" id="f-zu">Alle zuklappen</button>').Append($nl)
        [void]$sb.Append('<span class="anzahl" id="f-zahl" aria-live="polite"></span>').Append($nl).Append('</div>').Append($nl)

        $offenErlaubt = (($gezeigt[0] + $gezeigt[1]) -le [int]$script:BerichtHtmlMaxOffen)
        $i = 0
        for ($e = 0; $e -lt 5; $e++) {
            if ($gezeigt[$e] -eq 0) { continue }
            $cls = $sKlasse[$e]
            $kopfDetails = '<details class="f ' + $cls + '" data-s="' + $sKey[$e] + '" data-m="'
            $kopfSummary = '"><summary><span class="b ' + $cls + '">' + $sName[$e] + '</span><span class="ti">'
            $offen = ($offenErlaubt -and $e -le 1)
            [void]$sb.Append('<section class="grp ').Append($cls).Append('" id="g-').Append($sKey[$e]).Append('" data-s="').Append($sKey[$e]).Append('" aria-label="').Append($sName[$e]).Append('">').Append($nl)
            [void]$sb.Append('<h3>').Append($sName[$e]).Append(' <span class="n">(').Append($gezeigt[$e].ToString('N0', $de)).Append(')</span></h3>').Append($nl)
            for ($j = 0; $j -lt $gezeigt[$e]; $j++) {
                $b = $basis[$i]
                [void]$sb.Append($kopfDetails).Append($modNr[$i])
                if ($mitAktion[$i]) { [void]$sb.Append('" data-a="1') }
                if ($offen) { [void]$sb.Append('" open="open') }
                [void]$sb.Append($kopfSummary).Append($kod[$b]).Append('</span>')
                if ($bekannt[$i]) { [void]$sb.Append('<span class="bek">Bekannt</span>') }
                [void]$sb.Append('<span class="ort">').Append($kod[$b + 14]).Append('</span></summary>').Append($nl)
                [void]$sb.Append('<div class="fb">')
                $x = $kod[$b + 6]; if ($x.Length -gt 0) { [void]$sb.Append('<p class="tx">').Append($x).Append('</p>') }
                [void]$sb.Append('<dl class="kv"><dt>Modul</dt><dd>').Append($kod[$b + 1]).Append('</dd><dt>Kategorie</dt><dd>').Append($kod[$b + 2]).Append('</dd><dt>Ort</dt><dd class="m">').Append($kod[$b + 3]).Append('</dd>')
                $x = $kod[$b + 4]; if ($x.Length -gt 0) { [void]$sb.Append('<dt>Name</dt><dd class="m">').Append($x).Append('</dd>') }
                $x = $kod[$b + 10]; if ($x.Length -gt 0) { [void]$sb.Append('<dt>Zeile</dt><dd>').Append($x).Append('</dd>') }
                $x = $kod[$b + 18]; if ($x.Length -gt 0) { [void]$sb.Append('<dt>Dateityp</dt><dd>').Append($x).Append('</dd>') }
                $x = $kod[$b + 16]; if ($x.Length -gt 0) { $y = $sigText[$x]; if ($null -ne $y) { $x = $y }; [void]$sb.Append('<dt>Signatur</dt><dd>').Append($x).Append('</dd>') }
                $x = $kod[$b + 17]; if ($x.Length -gt 0) { [void]$sb.Append('<dt>Signierer</dt><dd>').Append($x).Append('</dd>') }
                $x = $kod[$b + 15]; if ($x.Length -gt 0) { [void]$sb.Append('<dt>SHA-256</dt><dd><code class="hash">').Append($x).Append('</code><button type="button" class="kopie" hidden="hidden" aria-label="SHA-256 kopieren">Kopieren</button></dd>') }
                [void]$sb.Append('</dl>')
                $x = $kod[$b + 5]; if ($x.Length -gt 0) { [void]$sb.Append('<span class="lbl">Wert</span><pre class="w">').Append($x).Append('</pre>') }
                $x = $kod[$b + 7]; if ($x.Length -gt 0) { [void]$sb.Append('<div class="empf"><h4>Empfehlung</h4><p>').Append($x).Append('</p></div>') }
                $ni = $indAnz[$i]; $mehr = $indMehr[$i]
                if ($ni -gt 0 -or $mehr -gt 0) {
                    [void]$sb.Append('<span class="lbl">Indikatoren</span><ul class="ind">')
                    for ($q = 0; $q -lt $ni; $q++) { [void]$sb.Append('<li>').Append($kod[$b + 19 + $q]).Append('</li>') }
                    if ($mehr -gt 0) { [void]$sb.Append('<li class="mehr">+').Append($mehr.ToString('N0', $de)).Append(' weitere</li>') }
                    [void]$sb.Append('</ul>')
                }
                $x = $kod[$b + 8]; if ($x.Length -eq 0) { $x = 'Keine' }
                [void]$sb.Append('<p class="meta"><span>Aktion <b>').Append($x).Append('</b></span><span>Id <code>').Append($kod[$b + 9]).Append('</code></span>')
                $x = $kod[$b + 13]; if ($x.Length -gt 0 -and $x -ne '0') { [void]$sb.Append('<span>Punkte ').Append($x).Append('</span>') }
                $x = $kod[$b + 12]; if ($x.Length -gt 0) { [void]$sb.Append('<span>Gefunden ').Append($x).Append('</span>') }
                $x = $kod[$b + 11]; if ($x.Length -gt 0) { [void]$sb.Append('<span>Bekannt laut Regel <code>').Append($x).Append('</code></span>') }
                [void]$sb.Append('</p></div></details>').Append($nl)
                $i++
            }
            [void]$sb.Append('</section>').Append($nl)
        }
        [void]$sb.Append('</section>').Append($nl)
    }
    [void]$sb.Append('</main>').Append($nl)

    [void]$sb.Append('<footer class="fuss">').Append($nl)
    [void]$sb.Append('<p>').Append((ConvertTo-BerichtHtml $creator)).Append('</p>').Append($nl)
    [void]$sb.Append('<p>GitHub <a href="').Append((ConvertTo-BerichtHtml $github -Klartext)).Append('" rel="noopener noreferrer">').Append((ConvertTo-BerichtHtml $github)).Append('</a></p>').Append($nl)
    [void]$sb.Append('<p>E-Mail <a href="mailto:').Append((ConvertTo-BerichtHtml $email -Klartext)).Append('">').Append((ConvertTo-BerichtHtml $email)).Append('</a></p>').Append($nl)
    [void]$sb.Append('<p>Engine-Version ').Append((ConvertTo-BerichtHtml (Get-BerichtHtmlKurz $version 80))).Append('</p>').Append($nl)
    [void]$sb.Append('<p>Erstellt am ').Append($erstellt.ToString('dd.MM.yyyy', $inv)).Append(' um ').Append($erstellt.ToString('HH:mm:ss', $inv)).Append(' Uhr</p>').Append($nl)
    [void]$sb.Append('</footer>').Append($nl).Append('</div>').Append($nl)
    [void]$sb.Append('<script>').Append($v.Js).Append('</script>').Append($nl)
    [void]$sb.Append('</body>').Append($nl).Append('</html>').Append($nl)
    return $sb.ToString()
}

function New-WaechterBericht {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][AllowEmptyCollection()][AllowNull()][object[]]$Funde,
        [Parameter(Mandatory = $true)][psobject]$Kontext,
        [AllowNull()][object[]]$Module,
        [long]$DauerMs = 0,
        [string]$JsonPfad,
        [Parameter(Mandatory = $true)][string]$HtmlPfad
    )
    $tmp = $null
    try {
        $uhr = [System.Diagnostics.Stopwatch]::StartNew()
        if ([string]::IsNullOrWhiteSpace($HtmlPfad)) { throw 'Kein Zielpfad (-HtmlPfad) angegeben.' }
        $ziel = $HtmlPfad
        if (-not [System.IO.Path]::IsPathRooted($ziel)) {
            $ziel = [System.IO.Path]::Combine((Get-Location -PSProvider FileSystem).ProviderPath, $ziel)
        }
        $ziel = [System.IO.Path]::GetFullPath($ziel)
        $ordner = [System.IO.Path]::GetDirectoryName($ziel)
        if ([string]::IsNullOrEmpty($ordner) -or [string]::IsNullOrEmpty([System.IO.Path]::GetFileName($ziel))) { throw ('Ungueltiger Zielpfad: ' + $ziel) }
        if (-not [System.IO.Directory]::Exists($ordner)) { [void][System.IO.Directory]::CreateDirectory($ordner) }
        $html = New-BerichtHtmlDokument -Funde $Funde -Kontext $Kontext -Module $Module -DauerMs $DauerMs -JsonPfad $JsonPfad
        $tmp = [System.IO.Path]::Combine($ordner, ('.' + [System.IO.Path]::GetFileName($ziel) + '.' + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.tmp'))
        [System.IO.File]::WriteAllText($tmp, $html, [System.Text.UTF8Encoding]::new($false))
        if ([System.IO.File]::Exists($ziel)) {
            try { [System.IO.File]::Replace($tmp, $ziel, [System.Management.Automation.Language.NullString]::Value) }
            catch { [System.IO.File]::Copy($tmp, $ziel, $true); [System.IO.File]::Delete($tmp) }
        } else {
            [System.IO.File]::Move($tmp, $ziel)
        }
        $tmp = $null
        $uhr.Stop()
        Write-WaechterStatus -Typ Detail ('HTML-Bericht erstellt (' + $uhr.ElapsedMilliseconds + ' ms): ' + $ziel)
        return $ziel
    } catch {
        $meldung = $_.Exception.Message
        try { Write-WaechterStatus -Typ Warnung ('HTML-Bericht konnte nicht erstellt werden: ' + $meldung) } catch { }
        return $null
    } finally {
        if ($null -ne $tmp) { try { if ([System.IO.File]::Exists($tmp)) { [System.IO.File]::Delete($tmp) } } catch { } }
    }
}
