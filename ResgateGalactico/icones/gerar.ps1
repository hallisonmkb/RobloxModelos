# Gera os ícones dos produtos e passes Robux (PNG 512x512) a partir de HTML, com o Chrome ou o
# Edge em modo "headless". Correr na pasta do projeto:  powershell -File assets\icones\gerar.ps1
# Para mudar um ícone: editar a lista abaixo (emoji, título, cores) e correr de novo.

$ErrorActionPreference = "Stop"
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path

$browser = @(
	"$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
	"${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
	"${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
	"$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $browser) { throw "Não encontrei o Chrome nem o Edge." }

# nome do ficheiro, emoji principal, emoji pequeno (canto), título, cor de dentro, cor de fora
$icons = @(
	@("saco-de-creditos", "&#x1F4B0;", "&#x2728;", "CR&Eacute;DITOS", "#ffd45c", "#b3560a"),
	@("cofre-de-creditos", "&#x1F48E;", "&#x1F4B0;", "COFRE", "#7df0ff", "#0b3f9c"),
	@("banquete-galactico", "&#x1F356;", "&#x1F31F;", "BANQUETE", "#ffb07a", "#8c1f3c"),
	@("pacote-de-iniciante", "&#x1F381;", "&#x1F680;", "INICIANTE", "#9dff9a", "#0c6b52"),
	@("reviver-com-a-carga", "&#x1F496;", "&#x1F4E6;", "REVIVER", "#ff9ecb", "#8a1456"),
	@("subir-de-nivel", "&#x2B50;", "&#x2B06;&#xFE0F;", "N&Iacute;VEL +1", "#fff07a", "#b06a00"),
	@("laboratorio-instantaneo", "&#x1F9EA;", "&#x26A1;", "INSTANT&Acirc;NEO", "#8dffe0", "#0a5a7a"),
	@("passe-vip", "&#x1F451;", "&#x2728;", "VIP", "#ffe27a", "#6a3aa8"),
	@("passe-renda-x2", "&#x1F4B8;", "&#x1F43E;", "RENDA &times;2", "#b7ff7a", "#0f6a2a"),
	@("passe-tanque-infinito", "&#x1F525;", "&#x267E;&#xFE0F;", "TANQUE &infin;", "#ffc27a", "#a3200f"),
	@("passe-broca-turbo", "&#x26CF;&#xFE0F;", "&#x26A1;", "BROCA TURBO", "#c9d6ff", "#2a3a8f"),
	@("passe-mochila-extra", "&#x1F392;", "&#x2795;", "MOCHILA +1", "#9ad8ff", "#12406e")
)

foreach ($i in $icons) {
	$name, $emoji, $small, $title, $inner, $outer = $i
	$html = @"
<!doctype html><html><head><meta charset="utf-8"><style>
html,body{margin:0;width:512px;height:512px;overflow:hidden}
body{background:radial-gradient(circle at 50% 38%, $inner 0%, $outer 78%);font-family:"Segoe UI Emoji","Segoe UI",sans-serif;position:relative}
.stars{position:absolute;inset:0;background-image:radial-gradient(#ffffffcc 1.6px,transparent 2px),radial-gradient(#ffffff88 1.2px,transparent 1.6px);background-size:74px 74px,46px 46px;background-position:10px 20px,30px 8px;opacity:.55}
.ring{position:absolute;left:66px;top:36px;width:380px;height:380px;border-radius:50%;background:radial-gradient(circle,#ffffff66 0%,#ffffff10 62%,transparent 70%)}
.emoji{position:absolute;left:0;top:44px;width:512px;text-align:center;font-size:250px;line-height:1.15;filter:drop-shadow(0 14px 14px #0007)}
.small{position:absolute;right:54px;top:44px;font-size:96px;filter:drop-shadow(0 8px 8px #0007);transform:rotate(12deg)}
.title{position:absolute;left:0;bottom:30px;width:512px;text-align:center;font:900 62px "Segoe UI Black","Arial Black",sans-serif;color:#fff;letter-spacing:1px;-webkit-text-stroke:10px #1a1030;paint-order:stroke fill;text-shadow:0 6px 0 #0006}
.frame{position:absolute;inset:0;border:14px solid #ffffff55;border-radius:56px;box-sizing:border-box}
</style></head><body><div class="stars"></div><div class="ring"></div><div class="emoji">$emoji</div><div class="small">$small</div><div class="title">$title</div><div class="frame"></div></body></html>
"@
	$htmlPath = Join-Path $dir "$name.html"
	$pngPath = Join-Path $dir "$name.png"
	[System.IO.File]::WriteAllText($htmlPath, $html, (New-Object System.Text.UTF8Encoding($false)))
	$url = "file:///" + ($htmlPath -replace "\\", "/")
	$proc = Start-Process -FilePath $browser -Wait -PassThru -WindowStyle Hidden -ArgumentList @(
		"--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
		"--window-size=512,512", "--default-background-color=00000000",
		"--user-data-dir=`"$env:TEMP\rg-icones-perfil`"",
		"--screenshot=`"$pngPath`"", "`"$url`""
	)
	Remove-Item $htmlPath -ErrorAction SilentlyContinue
	if (Test-Path $pngPath) { Write-Output "ok  $name.png" } else { Write-Output "FALHOU  $name" }
}
