# Gera as imagens do tutorial (docs/img/passo-N.png) a partir de cenas.html.
# Requer: Microsoft Edge.
# Uso: powershell -ExecutionPolicy Bypass -File ferramentas\tutorial\gerar-imagens.ps1

$ErrorActionPreference = 'Continue'  # o Edge escreve avisos no stderr
$aqui = $PSScriptRoot
$docs = Join-Path (Split-Path (Split-Path $aqui -Parent) -Parent) 'docs'
$edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
$perfil = Join-Path $env:TEMP 'amigoes-tutorial\edge'
New-Item -ItemType Directory -Force $perfil | Out-Null

$cenas = 'file:///' + ((Join-Path $aqui 'cenas.html') -replace '\\', '/' -replace ' ', '%20')
foreach ($n in 1..12) {
    $saida = Join-Path $docs "img\passo-$n.png"
    & $edge --headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files --user-data-dir="$perfil" `
        --force-device-scale-factor=1 --virtual-time-budget=3000 --window-size=1200,720 --screenshot="$saida" "$cenas#s$n" 2>$null | Out-Null
}
# muda a versao das imagens na pagina para o navegador nao mostrar as antigas do cache
$index = Join-Path $docs 'index.html'
$v = Get-Date -Format 'yyyyMMddHHmm'
$html = [IO.File]::ReadAllText($index)
$html = [regex]::Replace($html, "var versaoImg = '[^']*';", "var versaoImg = '$v';")
[IO.File]::WriteAllText($index, $html, (New-Object Text.UTF8Encoding($false)))
Write-Host 'Imagens geradas em docs\img'