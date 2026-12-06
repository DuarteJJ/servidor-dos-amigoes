# Gera as imagens do tutorial, os slides e o vídeo.
# Requer: Microsoft Edge e o pacote Python imageio-ffmpeg (py -3 -m pip install --user imageio-ffmpeg)
# Uso: powershell -ExecutionPolicy Bypass -File ferramentas\tutorial\gerar-video.ps1

$ErrorActionPreference = 'Continue'  # o Edge escreve avisos no stderr
$aqui = $PSScriptRoot
$docs = Join-Path (Split-Path (Split-Path $aqui -Parent) -Parent) 'docs'
$edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
$ff   = (py -3 -c "import imageio_ffmpeg as f; print(f.get_ffmpeg_exe())").Trim()
$tmp  = Join-Path $env:TEMP 'amigoes-tutorial'
$perfil = Join-Path $tmp 'edge'
New-Item -ItemType Directory -Force $tmp, (Join-Path $tmp 'slides'), (Join-Path $docs 'video') | Out-Null

function Url($arq) { 'file:///' + ($arq -replace '\\', '/' -replace ' ', '%20') }
function Foto($url, $saida, $w, $h) {
    & $edge --headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files --user-data-dir="$perfil" `
        --force-device-scale-factor=1 --virtual-time-budget=3000 --window-size="$w,$h" --screenshot="$saida" $url 2>$null | Out-Null
}

# 1) imagens dos passos (docs/img/passo-N.png)
$cenas = Url (Join-Path $aqui 'cenas.html')
1..12 | ForEach-Object { Foto "$cenas#s$_" (Join-Path $docs "img\passo-$_.png") 1200 720 }

# 2) slides 1920x1080
$slides = Url (Join-Path $aqui 'slides.html')
$ids = @('intro') + (1..12 | ForEach-Object { "p$_" }) + @('fim')
for ($k = 0; $k -lt $ids.Count; $k++) { Foto "$slides#$($ids[$k])" (Join-Path $tmp ("slides\{0:D2}.png" -f $k)) 1920 1080 }

# 3) vídeo com transição
$dur  = @(4.5, 6, 6, 5, 6, 6, 5.5, 6, 6.5, 6.5, 7, 6, 7.5, 5)
$fade = 0.6
$inv  = [Globalization.CultureInfo]::InvariantCulture
$a = @('-y', '-hide_banner', '-loglevel', 'error')
for ($k = 0; $k -lt $dur.Count; $k++) { $a += @('-loop', '1', '-framerate', '30', '-t', $dur[$k].ToString($inv), '-i', (Join-Path $tmp ("slides\{0:D2}.png" -f $k))) }
$f = ''; $prev = '[0:v]'; $acc = 0
for ($k = 1; $k -lt $dur.Count; $k++) {
    $acc += $dur[$k - 1] - $fade
    $out = if ($k -eq $dur.Count - 1) { '[v]' } else { "[x$k]" }
    $f += "$prev[$($k):v]xfade=transition=fade:duration=$($fade.ToString($inv)):offset=$($acc.ToString('0.###', $inv))$out;"
    $prev = "[x$k]"
}
$f += '[v]format=yuv420p[vo]'
$a += @('-filter_complex', $f, '-map', '[vo]', '-r', '30', '-c:v', 'libx264', '-preset', 'slow', '-crf', '20', '-tune', 'stillimage', '-movflags', '+faststart', (Join-Path $docs 'video\tutorial.mp4'))
& $ff @a
& $ff -y -hide_banner -loglevel error -i (Join-Path $tmp 'slides\00.png') -vf scale=1280:720 (Join-Path $docs 'img\video-capa.png')
Write-Host ("Video: {0:N1} MB" -f ((Get-Item (Join-Path $docs 'video\tutorial.mp4')).Length / 1MB))
