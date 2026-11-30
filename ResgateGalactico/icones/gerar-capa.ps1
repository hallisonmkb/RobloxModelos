# Gera o ícone (512x512) e a capa (1920x1080) do jogo, a partir de HTML, com o Chrome ou o Edge
# em modo "headless". Correr:  powershell -File assets\icones\gerar-capa.ps1

$ErrorActionPreference = "Stop"
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path

$browser = @(
	"$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
	"${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
	"${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
	"$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $browser) { throw "Não encontrei o Chrome nem o Edge." }

$common = @"
html,body{margin:0;overflow:hidden}
body{position:relative;font-family:"Segoe UI Emoji","Segoe UI",sans-serif;
background:radial-gradient(circle at 50% 30%, #4a2f9c 0%, #1a1147 45%, #070418 100%)}
.stars{position:absolute;inset:0;background-image:radial-gradient(#ffffffdd 1.8px,transparent 2.2px),radial-gradient(#ffffff99 1.2px,transparent 1.6px),radial-gradient(#9fd8ffaa 2.4px,transparent 3px);background-size:97px 97px,53px 53px,211px 211px;background-position:13px 29px,31px 7px,80px 120px}
.e{position:absolute;filter:drop-shadow(0 16px 16px #000a)}
.t{position:absolute;left:0;width:100%;text-align:center;color:#fff;font-family:"Segoe UI Black","Arial Black",sans-serif;font-weight:900;-webkit-text-stroke:var(--s) #160a33;paint-order:stroke fill;text-shadow:0 8px 0 #0008}
.y{color:#ffd45c}
"@

$iconHtml = @"
<!doctype html><html><head><meta charset="utf-8"><style>
$common
html,body{width:512px;height:512px}
.glow{position:absolute;left:56px;top:30px;width:400px;height:400px;border-radius:50%;background:radial-gradient(circle,#7fe9ff55 0%,#7fe9ff10 60%,transparent 70%)}
</style></head><body><div class="stars"></div><div class="glow"></div>
<div class="e" style="left:22px;top:60px;font-size:270px;transform:scaleX(-1)">&#x1F996;</div>
<div class="e" style="right:14px;top:14px;font-size:150px">&#x1F680;</div>
<div class="e" style="right:30px;top:196px;font-size:120px">&#x1F418;</div>
<div class="e" style="left:20px;top:14px;font-size:90px;transform:rotate(-12deg)">&#x1FA90;</div>
<div class="t" style="--s:12px;bottom:74px;font-size:72px;letter-spacing:1px">RESGATE</div>
<div class="t y" style="--s:12px;bottom:6px;font-size:66px;letter-spacing:1px">GAL&Aacute;CTICO</div>
</body></html>
"@

$coverHtml = @"
<!doctype html><html><head><meta charset="utf-8"><style>
$common
html,body{width:1920px;height:1080px}
.glow{position:absolute;left:560px;top:60px;width:800px;height:800px;border-radius:50%;background:radial-gradient(circle,#7fe9ff44 0%,#7fe9ff10 60%,transparent 70%)}
.ground{position:absolute;left:-10%;bottom:-420px;width:120%;height:640px;border-radius:50%;background:radial-gradient(ellipse at 50% 0%,#b9a98f 0%,#6f5f4c 55%,#3a2f25 100%)}
.tag{position:absolute;left:0;width:100%;bottom:54px;text-align:center;color:#fff;font:800 54px "Segoe UI",sans-serif;text-shadow:0 4px 8px #000c}
</style></head><body><div class="stars"></div><div class="glow"></div><div class="ground"></div>
<div class="e" style="left:60px;top:300px;font-size:540px;transform:scaleX(-1)">&#x1F996;</div>
<div class="e" style="right:40px;top:270px;font-size:440px">&#x1F409;</div>
<div class="e" style="left:800px;top:280px;font-size:300px">&#x1F680;</div>
<div class="e" style="left:1010px;top:600px;font-size:220px">&#x1F418;</div>
<div class="e" style="left:780px;top:650px;font-size:180px">&#x1F981;</div>
<div class="e" style="left:610px;top:690px;font-size:150px">&#x1F430;</div>
<div class="e" style="left:640px;top:270px;font-size:130px;transform:rotate(-14deg)">&#x1FA90;</div>
<div class="e" style="left:1150px;top:290px;font-size:110px;transform:rotate(20deg)">&#x1F6F8;</div>
<div class="t" style="--s:22px;top:36px;font-size:170px;letter-spacing:4px">RESGATE <span class="y">GAL&Aacute;CTICO</span></div>
<div class="tag">Cave &middot; Fuja dos ca&ccedil;adores &middot; Monte o seu zoo espacial</div>
</body></html>
"@

function Render($name, $html, $w, $h) {
	$htmlPath = Join-Path $dir "$name.html"
	$pngPath = Join-Path $dir "$name.png"
	[System.IO.File]::WriteAllText($htmlPath, $html, (New-Object System.Text.UTF8Encoding($false)))
	$url = "file:///" + ($htmlPath -replace "\\", "/")
	Start-Process -FilePath $browser -Wait -WindowStyle Hidden -ArgumentList @(
		"--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
		"--window-size=$w,$h", "--user-data-dir=`"$env:TEMP\rg-icones-perfil`"",
		"--screenshot=`"$pngPath`"", "`"$url`""
	) | Out-Null
	Remove-Item $htmlPath -ErrorAction SilentlyContinue
	if (Test-Path $pngPath) { Write-Output "ok  $name.png" } else { Write-Output "FALHOU  $name" }
}

Render "jogo-icone" $iconHtml 512 512
Render "jogo-capa" $coverHtml 1920 1080
