# Gera uma nova versao do modpack a partir da instancia do CurseForge.
# Uso: powershell -ExecutionPolicy Bypass -File ferramentas\gerar-versao.ps1 -Versao 1.0.1
#
# - Atualiza instalador\modpack.json (lista de mods, links, SHA-256) e instalador\config
# - Confere se todos os links do CurseForge funcionam
# - Gera em dist\:
#     Instalador-Servidor-dos-Amigoes.zip   (TLauncher / launcher oficial)
#     Servidor-dos-Amigoes-CurseForge.zip   (CurseForge, Prism, MultiMC)

param(
    [Parameter(Mandatory = $true)][string]$Versao,
    [string]$Instancia = 'C:\Users\joaov\curseforge\minecraft\Instances\ifk mine'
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

$pack = [IO.File]::ReadAllText((Join-Path $ins 'modpack.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json
$inst = [IO.File]::ReadAllText((Join-Path $Instancia 'minecraftinstance.json'), [Text.Encoding]::UTF8) | ConvertFrom-Json

# --- mods
$jars = Get-ChildItem (Join-Path $Instancia 'mods') -Filter *.jar
$addons = @{}
foreach ($a in $inst.installedAddons) { $addons[$a.installedFile.fileName] = $a }
$semCf = $jars | Where-Object { -not $addons.ContainsKey($_.Name) }
if ($semCf) { throw "Mods sem registro no CurseForge (adicione pelo app): $($semCf.Name -join ', ')" }

$mods = @()
foreach ($j in $jars) {
    $a = $addons[$j.Name]
    $url = $a.installedFile.downloadUrl -replace ' ', '%20'
    $r = Invoke-WebRequest -UseBasicParsing -Method Head $url -UserAgent 'amigoes-modpack-build/1.0'
    if ([int64]$r.Headers['Content-Length'] -ne $j.Length) { throw "Tamanho diferente no CDN: $($j.Name)" }
    $mods += [ordered]@{
        arquivo   = $j.Name
        url       = $url
        tamanho   = $j.Length
        sha256    = (Get-FileHash $j.FullName -Algorithm SHA256).Hash.ToLower()
        cfProjeto = $a.addonID
        cfArquivo = $a.installedFile.id
    }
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

# 2) pacote CurseForge (manifest + overrides)
$cf = Join-Path $dist 'tmp\cf'
$ov = Join-Path $cf 'overrides'
New-Item -ItemType Directory -Force $ov | Out-Null
Copy-Item (Join-Path $ins 'config') (Join-Path $ov 'config') -Recurse
$opt = @("lang:$($pack.idioma)") + ($pack.teclas | ForEach-Object { "$($_.chave):$($_.valor)" })
[IO.File]::WriteAllLines((Join-Path $ov 'options.txt'), [string[]]$opt, $utf8)
function NbtStr([string]$s) { $b = $utf8.GetBytes($s); [byte[]](@([byte](($b.Length -shr 8) -band 0xFF), [byte]($b.Length -band 0xFF)) + $b) }
function NbtTagStr($n, $v) { [byte[]](@([byte]8) + (NbtStr $n) + (NbtStr $v)) }
$ent = [byte[]]((NbtTagStr 'name' $pack.servidor.nome) + (NbtTagStr 'ip' $pack.servidor.ip) + @([byte]0))
[IO.File]::WriteAllBytes((Join-Path $ov 'servers.dat'), [byte[]](@(10, 0, 0, 9) + (NbtStr 'servers') + @(10, 0, 0, 0, 1) + $ent + @([byte]0)))
$manifest = [ordered]@{
    minecraft       = [ordered]@{ version = $pack.minecraft; modLoaders = @([ordered]@{ id = "fabric-$($pack.fabricLoader)"; primary = $true }) }
    manifestType    = 'minecraftModpack'
    manifestVersion = 1
    name            = $pack.nome
    version         = $Versao
    author          = 'DuarteJJ'
    files           = @($mods | ForEach-Object { [ordered]@{ projectID = $_.cfProjeto; fileID = $_.cfArquivo; required = $true } })
    overrides       = 'overrides'
}
[IO.File]::WriteAllText((Join-Path $cf 'manifest.json'), ($manifest | ConvertTo-Json -Depth 6), $utf8)
Zipar $cf (Join-Path $dist 'Servidor-dos-Amigoes-CurseForge.zip')

Remove-Item (Join-Path $dist 'tmp') -Recurse -Force
Get-ChildItem $dist | ForEach-Object { Write-Host ("{0}  {1:N0} KB" -f $_.Name, ($_.Length / 1KB)) }
Write-Host "Versao $Versao gerada em $dist"
