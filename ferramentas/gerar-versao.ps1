# Gera uma nova versao do modpack a partir da instancia do CurseForge.
# Uso: powershell -ExecutionPolicy Bypass -File ferramentas\gerar-versao.ps1 -Versao 1.0.1
#      (opcional) -PastaMods "$env:APPDATA\.minecraft\mods"   para usar outra pasta de mods
#
# - Atualiza instalador\modpack.json (lista de mods, links, SHA-256) e instalador\config
# - Confere se todos os links do CurseForge funcionam
# - Gera em dist\:
#     Instalador-Servidor-dos-Amigoes.zip   (TLauncher / launcher oficial)

param(
    [Parameter(Mandatory = $true)][string]$Versao,
    [string]$Instancia = 'C:\Users\joaov\curseforge\minecraft\Instances\ifk mine',
    # pasta de onde vem a lista de mods (padrao: a da instancia). Mods que nao
    # estao registrados no CurseForge sao procurados no Modrinth pelo SHA-1.
    [string]$PastaMods = ''
)
if (-not $PastaMods) { $PastaMods = Join-Path $Instancia 'mods' }

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$repo = Split-Path $PSScriptRoot -Parent
$ins  = Join-Path $repo 'instalador'
$dist = Join-Path $repo 'dist'
$utf8 = New-Object Text.UTF8Encoding($false)

$pack = [IO.File]::ReadAllText((Join-Path $ins 'modpack.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
$inst = [IO.File]::ReadAllText((Join-Path $Instancia 'minecraftinstance.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json

# --- mods
$jars = Get-ChildItem $PastaMods -Filter *.jar | Sort-Object Name
$addons = @{}
foreach ($a in $inst.installedAddons) {
    $h = $null
    $p = Join-Path (Join-Path $Instancia 'mods') $a.installedFile.fileName
    if (Test-Path $p) { $h = (Get-FileHash $p -Algorithm SHA256).Hash }
    $addons[$a.installedFile.fileName] = @{ addon = $a; sha256 = $h }
}
# CurseForge so vale se o arquivo for identico ao da instancia
$semCf = @($jars | Where-Object {
    -not $addons.ContainsKey($_.Name) -or
    $addons[$_.Name].sha256 -ne (Get-FileHash $_.FullName -Algorithm SHA256).Hash })

# --- Modrinth (busca pelo SHA-1)
$modrinth = @{}
if ($semCf) {
    $sha1 = @{}
    foreach ($j in $semCf) { $sha1[$j.Name] = (Get-FileHash $j.FullName -Algorithm SHA1).Hash.ToLower() }
    $body = @{ hashes = @($sha1.Values); algorithm = 'sha1' } | ConvertTo-Json
    $resp = Invoke-RestMethod -Method Post 'https://api.modrinth.com/v2/version_files' -Body $body `
        -ContentType 'application/json' -UserAgent 'amigoes-modpack-build/1.0'
    foreach ($j in $semCf) {
        $v = $resp.($sha1[$j.Name])
        if ($v) { $modrinth[$j.Name] = @{ versao = $v; arquivo = ($v.files | Where-Object { $_.hashes.sha1 -eq $sha1[$j.Name] })[0] } }
    }
    $faltando = $semCf | Where-Object { -not $modrinth.ContainsKey($_.Name) }
    if ($faltando) { throw "Mods sem link no CurseForge nem no Modrinth: $($faltando.Name -join ', ')" }
}

$mods = @()
foreach ($j in $jars) {
    if ($modrinth.ContainsKey($j.Name)) {
        $mr = $modrinth[$j.Name]
        $url = $mr.arquivo.url
    } else {
        $a = $addons[$j.Name].addon
        $url = $a.installedFile.downloadUrl -replace ' ', '%20'
    }
    $r = Invoke-WebRequest -UseBasicParsing -Method Head $url -UserAgent 'amigoes-modpack-build/1.0'
    if ([int64]$r.Headers['Content-Length'] -ne $j.Length) { throw "Tamanho diferente no CDN: $($j.Name)" }
    $m = [ordered]@{
        arquivo = $j.Name
        url     = $url
        tamanho = $j.Length
        sha256  = (Get-FileHash $j.FullName -Algorithm SHA256).Hash.ToLower()
    }
    if ($modrinth.ContainsKey($j.Name)) {
        $m.mrProjeto = $mr.versao.project_id
        $m.mrVersao  = $mr.versao.id
    } else {
        $m.cfProjeto = $a.addonID
        $m.cfArquivo = $a.installedFile.id
    }
    $mods += $m
}
Write-Host "Mods conferidos: $($mods.Count)"

$pack.versao = $Versao
$pack.mods = $mods
[IO.File]::WriteAllText((Join-Path $ins 'modpack.json'), ($pack | ConvertTo-Json -Depth 6), $utf8)

# --- configs (sem arquivos pessoais/da maquina de quem gera)
$excluir = @(
    'jei\world',                              # pastas dos seus mundos/servidores
    'voicechat\voicechat-client.properties',  # seu microfone e alto-falante
    'voicechat\username-cache.json',
    'voicechat\player-volumes.properties',
    'jade\usernamecache.json',
    'sodium-fingerprint.json'                 # identificacao do seu PC
)
$cfgDst = Join-Path $ins 'config'
Remove-Item $cfgDst -Recurse -Force -ErrorAction SilentlyContinue
Copy-Item (Join-Path $Instancia 'config') $cfgDst -Recurse
foreach ($e in $excluir) { Remove-Item (Join-Path $cfgDst $e) -Recurse -Force -ErrorAction SilentlyContinue }

# configs de mods que nao estao na instancia do CurseForge: vem da pasta config
# ao lado de -PastaMods (ex.: .minecraft\config). So os arquivos listados aqui.
$configsExtras = @(
    'inventoryprofilesnext\inventoryprofiles.json'   # sem a barra de perfis e sem as setas do auto refill
)
$cfgExtra = Join-Path (Split-Path $PastaMods -Parent) 'config'
foreach ($c in $configsExtras) {
    $o = Join-Path $cfgExtra $c
    if (-not (Test-Path $o)) { throw "Config extra nao encontrada: $o" }
    $d = Join-Path $cfgDst $c
    New-Item -ItemType Directory -Force (Split-Path $d -Parent) | Out-Null
    Copy-Item $o $d -Force
}

# zip com "/" nos caminhos (o ZipFile do PowerShell 5.1 usa "\", que quebra CurseForge/Prism/MultiMC)
function Zipar($pasta, $destino, $prefixo = '') {
    $fs = [IO.File]::Open($destino, 'Create')
    $zip = New-Object IO.Compression.ZipArchive($fs, [IO.Compression.ZipArchiveMode]::Create)
    $base = (Resolve-Path $pasta).Path.TrimEnd('\') + '\'
    foreach ($f in Get-ChildItem $pasta -Recurse -File) {
        $nome = $prefixo + $f.FullName.Substring($base.Length).Replace('\', '/')
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f.FullName, $nome, 'Optimal')
    }
    $zip.Dispose(); $fs.Dispose()
}

# --- dist
Remove-Item $dist -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $dist | Out-Null

# 1) instalador
$tmp = Join-Path $dist 'tmp\Instalador-Servidor-dos-Amigoes'
New-Item -ItemType Directory -Force $tmp | Out-Null
Copy-Item (Join-Path $ins '*') $tmp -Recurse
Zipar $tmp (Join-Path $dist 'Instalador-Servidor-dos-Amigoes.zip') 'Instalador-Servidor-dos-Amigoes/'

Remove-Item (Join-Path $dist 'tmp') -Recurse -Force
Get-ChildItem $dist | ForEach-Object { Write-Host ("{0}  {1:N0} KB" -f $_.Name, ($_.Length / 1KB)) }
Write-Host "Versao $Versao gerada em $dist"
