# Gera o ícone (512x512) e as capas (1920x1080) do jogo a partir de capturas do próprio jogo
# (pasta "fontes"), recortando a parte sem botões e pondo o título por cima.
# Correr:  powershell -File assets\icones\gerar-fotos.ps1
# Recorte = x, y, largura e altura medidos numa captura de 2000x1125 (serve para qualquer
# resolução 16:9, porque é convertido em proporção).

$ErrorActionPreference = "Stop"
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path

$browser = @(
	"$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
	"${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
	"${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
	"$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $browser) { throw "Não encontrei o Chrome nem o Edge." }

$css = @"
html,body{margin:0;overflow:hidden;background:#000}
body{position:relative;font-family:"Segoe UI",sans-serif}
img{position:absolute;filter:saturate(1.25) contrast(1.08)}
.shade{position:absolute;inset:0}
.t{position:absolute;left:0;width:100%;text-align:center;color:#fff;font-family:"Segoe UI Black","Arial Black",sans-serif;font-weight:900;-webkit-text-stroke:var(--s) #160a33;paint-order:stroke fill;text-shadow:0 8px 0 #0008}
.y{color:#ffd45c}
.tag{position:absolute;left:0;width:100%;bottom:34px;text-align:center;color:#fff;font:800 56px "Segoe UI",sans-serif;-webkit-text-stroke:10px #160a33;paint-order:stroke fill}
"@

# Devolve o <img> já posicionado para mostrar só o recorte pedido, a encher a imagem de saída.
function Crop($file, $x, $y, $w, $h, $outW) {
	$imgW = [math]::Round($outW * 2000 / $w)
	$imgH = [math]::Round($imgW * 1125 / 2000)
	$left = - [math]::Round($x / 2000 * $imgW)
	$top = - [math]::Round($y / 1125 * $imgH)
	return "<img src=`"fontes/$file`" style=`"width:${imgW}px;height:${imgH}px;left:${left}px;top:${top}px`">"
}

$iconHtml = @"
<!doctype html><html><head><meta charset="utf-8"><style>
$css
html,body{width:512px;height:512px}
.shade{background:linear-gradient(#0000 55%,#160a33cc 82%,#160a33 100%)}
</style></head><body>
$(Crop "savana-trex.webp" 685 425 430 430 512)
<div class="shade"></div>
<div class="t" style="--s:12px;bottom:70px;font-size:72px;letter-spacing:1px">RESGATE</div>
<div class="t y" style="--s:12px;bottom:4px;font-size:66px;letter-spacing:1px">GAL&Aacute;CTICO</div>
</body></html>
"@

$coverHtml = @"
<!doctype html><html><head><meta charset="utf-8"><style>
$css
html,body{width:1920px;height:1080px}
.shade{background:linear-gradient(#160a3300 55%,#160a33dd 82%,#160a33 100%)}
</style></head><body>
$(Crop "savana-trex.webp" 215 380 972 547 1920)
<div class="shade"></div>
<div class="t" style="--s:22px;bottom:120px;font-size:160px;letter-spacing:4px">RESGATE <span class="y">GAL&Aacute;CTICO</span></div>
<div class="tag">Cave &middot; Fuja do T-Rex &middot; Monte o seu zoo espacial</div>
</body></html>
"@

# Capa da estação: captura tirada com o modo foto do jogo (tecla P), sem letreiros.
$cover2Html = @"
<!doctype html><html><head><meta charset="utf-8"><style>
$css
html,body{width:1920px;height:1080px}
.shade{background:linear-gradient(#160a3300 62%,#160a33dd 86%,#160a33 100%)}
</style></head><body>
$(Crop "estacao.png" 227 141 1559 877 1920)
<div class="shade"></div>
<div class="t" style="--s:22px;bottom:120px;font-size:160px;letter-spacing:4px">RESGATE <span class="y">GAL&Aacute;CTICO</span></div>
<div class="tag">Viaje pelo espa&ccedil;o &middot; Tr&ecirc;s planetas para explorar</div>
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

Render "jogo-icone-foto" $iconHtml 512 512
Render "jogo-capa-foto" $coverHtml 1920 1080
Render "jogo-capa-estacao" $cover2Html 1920 1080
