# Gera uma nova versao do instalador a partir da instancia do CurseForge.
# Uso: powershell -ExecutionPolicy Bypass -File ferramentas\gerar-versao.ps1 -Versao 2.0.1
#
# - Atualiza instalador\modpack.json (lista de mods com links do CurseForge/Modrinth e SHA-256)
# - Copia configs, resourcepacks e shaderpacks da instancia para instalador\
# - Mods que nao estao no CurseForge nem no Modrinth vao dentro do zip (instalador\mods-extras)
# - Gera dist\Instalador-Servidor-dos-Amigoes.zip
#
# O instalador entrega o modpack completo. Depois disso, as mudancas chegam pelo
# AutoModpack (publicar-modpack.ps1 na pasta do servidor). Gere um instalador novo
# de vez em quando para quem instalar do zero nao baixar tudo duas vezes.

param(
    [Parameter(Mandatory = $true)][string]$Versao,
    [string]$Instancia = 'C:\Users\joaov\curseforge\minecraft\Instances\Modpack novo'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$repo = Split-Path $PSScriptRoot -Parent
$ins  = Join-Path $repo 'instalador'
$dist = Join-Path $repo 'dist'
$utf8 = New-Object Text.UTF8Encoding($false)
$ua   = 'amigoes-modpack-build/2.0'

$pack = [IO.File]::ReadAllText((Join-Path $ins 'modpack.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
$inst = [IO.File]::ReadAllText((Join-Path $Instancia 'minecraftinstance.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json

# --- mods
$jars = @(Get-ChildItem -LiteralPath (Join-Path $Instancia 'mods') -Filter *.jar | Sort-Object Name)
$sha256 = @{}; $sha1 = @{}
foreach ($j in $jars) {
    $sha256[$j.Name] = (Get-FileHash -LiteralPath $j.FullName -Algorithm SHA256).Hash.ToLower()
    $sha1[$j.Name]   = (Get-FileHash -LiteralPath $j.FullName -Algorithm SHA1).Hash.ToLower()
}

# CurseForge: so vale se o arquivo for identico ao que a instancia registrou
$cf = @{}
# (o arquivo local pode ter "%2B" onde o CurseForge registra "+")
$porNome = @{}
foreach ($j in $jars) { $porNome[[uri]::UnescapeDataString($j.Name)] = $j.Name }
foreach ($a in $inst.installedAddons) {
    $n = $porNome[$a.installedFile.fileName]
    if ($n -and $a.installedFile.downloadUrl) {
        $len = (Get-Item -LiteralPath (Join-Path (Join-Path $Instancia 'mods') $n)).Length
        if ($a.installedFile.fileLength -eq $len) { $cf[$n] = $a }
    }
}

# Modrinth (pelo SHA-1) para o resto
$resto = @($jars | Where-Object { -not $cf.ContainsKey($_.Name) })
$mr = @{}
if ($resto) {
    $body = @{ hashes = @($resto | ForEach-Object { $sha1[$_.Name] }); algorithm = 'sha1' } | ConvertTo-Json
    $resp = Invoke-RestMethod -Method Post 'https://api.modrinth.com/v2/version_files' -Body $body -ContentType 'application/json' -UserAgent $ua
    foreach ($j in $resto) {
        $v = $resp.($sha1[$j.Name])
        if ($v) { $mr[$j.Name] = @{ versao = $v; arquivo = ($v.files | Where-Object { $_.hashes.sha1 -eq $sha1[$j.Name] })[0] } }
    }
}

# Mods do CurseForge colocados a mao (fora do app), com o id do arquivo
$manuais = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'curseforge-manuais.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json

$extrasDir = Join-Path $ins 'mods-extras'
Remove-Item -LiteralPath $extrasDir -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $extrasDir | Out-Null

$mods = @()
foreach ($j in $jars) {
    $m = [ordered]@{ arquivo = $j.Name; tamanho = $j.Length; sha256 = $sha256[$j.Name] }
    if ($mr.ContainsKey($j.Name)) {
        $m.url = $mr[$j.Name].arquivo.url
        $m.mrProjeto = $mr[$j.Name].versao.project_id
    } elseif ($cf.ContainsKey($j.Name)) {
        # o CDN do CurseForge precisa dos espacos e colchetes codificados
        $u = $cf[$j.Name].installedFile.downloadUrl
        $i = $u.LastIndexOf('/')
        $m.url = $u.Substring(0, $i + 1) + [uri]::EscapeDataString([uri]::UnescapeDataString($u.Substring($i + 1)))
        $m.cfProjeto = $cf[$j.Name].addonID
    } elseif ($manuais.PSObject.Properties.Name -contains $j.Name) {
        # baixado do CurseForge fora do app: link montado pelo id do arquivo
        $id = [int64]$manuais.($j.Name).arquivo
        $m.url = 'https://edge.forgecdn.net/files/{0}/{1}/{2}' -f [math]::Floor($id / 1000), ($id % 1000), [uri]::EscapeDataString($j.Name)
        $m.cfProjeto = $manuais.($j.Name).projeto
    } else {
        # sem link publico: vai dentro do zip
        Copy-Item -LiteralPath $j.FullName -Destination (Join-Path $extrasDir $j.Name)
        $m.extra = $true
        Write-Host "  dentro do zip: $($j.Name)" -ForegroundColor Yellow
    }
    $mods += $m
}

# confere se todos os links respondem com o tamanho certo
$ruins = @()
foreach ($m in $mods | Where-Object { $_.url }) {
    try {
        $r = Invoke-WebRequest -UseBasicParsing -Method Head $m.url -UserAgent $ua -MaximumRedirection 5
        if ([int64]$r.Headers['Content-Length'] -ne $m.tamanho) { $ruins += "$($m.arquivo) (tamanho diferente)" }
    } catch { $ruins += "$($m.arquivo) ($($_.Exception.Message))" }
}
if ($ruins) { throw "Links com problema:`n  " + ($ruins -join "`n  ") }
Write-Host ("Mods: {0} ({1} Modrinth, {2} CurseForge, {3} dentro do zip)" -f $mods.Count,
    @($mods | Where-Object { $_.mrProjeto }).Count, @($mods | Where-Object { $_.cfProjeto }).Count, @($mods | Where-Object { $_.extra }).Count)

$pack.versao = $Versao
$pack | Add-Member -NotePropertyName mods -NotePropertyValue $mods -Force
[IO.File]::WriteAllText((Join-Path $ins 'modpack.json'), ($pack | ConvertTo-Json -Depth 6), $utf8)

# --- configs (sem arquivos pessoais/da maquina de quem gera)
$excluir = @(
    'jei\world', 'jei\server',
    'voicechat\voicechat-client.properties', 'voicechat\username-cache.json',
    'voicechat\player-volumes.properties', 'voicechat\category-volumes.properties',
    'sodium-fingerprint.json'
)
$cfgDst = Join-Path $ins 'config'
Remove-Item -LiteralPath $cfgDst -Recurse -Force -ErrorAction SilentlyContinue
Copy-Item -LiteralPath (Join-Path $Instancia 'config') -Destination $cfgDst -Recurse
foreach ($e in $excluir) { Remove-Item -LiteralPath (Join-Path $cfgDst $e) -Recurse -Force -ErrorAction SilentlyContinue }
Get-ChildItem -LiteralPath $cfgDst -Recurse -File -Filter *.bak | Remove-Item -Force

# --- resourcepacks e shaderpacks (so os .zip; as pastas de shader sao geradas no PC de cada um)
foreach ($f in 'resourcepacks', 'shaderpacks') {
    $d = Join-Path $ins $f
    Remove-Item -LiteralPath $d -Recurse -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force $d | Out-Null
    $o = Join-Path $Instancia $f
    if (Test-Path -LiteralPath $o) { Get-ChildItem -LiteralPath $o -File | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $d } }
}

# zip com "/" nos caminhos (o ZipFile do PowerShell 5.1 usa "\")
function Zipar($pasta, $destino, $prefixo = '') {
    $fs = [IO.File]::Open($destino, 'Create')
    $zip = New-Object IO.Compression.ZipArchive($fs, [IO.Compression.ZipArchiveMode]::Create)
    $base = (Resolve-Path -LiteralPath $pasta).Path.TrimEnd('\') + '\'
    foreach ($f in Get-ChildItem -LiteralPath $pasta -Recurse -File) {
        $nome = $prefixo + $f.FullName.Substring($base.Length).Replace('\', '/')
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f.FullName, $nome, 'Optimal')
    }
    $zip.Dispose(); $fs.Dispose()
}

Remove-Item $dist -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $dist | Out-Null
Zipar $ins (Join-Path $dist 'Instalador-Servidor-dos-Amigoes.zip') 'Instalador-Servidor-dos-Amigoes/'
Get-ChildItem $dist | ForEach-Object { Write-Host ("{0}  {1:N0} KB" -f $_.Name, ($_.Length / 1KB)) }
Write-Host "Versao $Versao gerada em $dist"
