# Instalador do modpack do Servidor dos Amigoes
# Funciona com TLauncher e com o launcher oficial do Minecraft.
# Os mods sao baixados direto do CurseForge/Modrinth e conferidos por SHA-256.

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$src   = $PSScriptRoot
$stamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
$utf8  = New-Object Text.UTF8Encoding($false)

function Escrever($txt, $cor = 'White') { Write-Host $txt -ForegroundColor $cor }
function Sair($cod) { exit $cod }

$packFile = Join-Path $src 'modpack.json'
if (-not (Test-Path $packFile)) {
    Escrever 'ERRO: arquivo modpack.json nao encontrado.' Red
    Escrever 'Extraia o .zip inteiro antes de rodar o instalador.' Yellow
    Sair 1
}
$pack = [IO.File]::ReadAllText($packFile, [Text.Encoding]::UTF8) | ConvertFrom-Json
$VersionId = $pack.versionId

# ---------------------------------------------------------------- fogo (so enfeite)
# Simulacao classica de fogo: o calor nasce na base, sobe e esfria aos poucos.
$fogoCs = @'
using System;
using System.Text;
using System.Threading;
using System.Runtime.InteropServices;
public static class Fogo {
    [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int n);
    [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr h, out uint m);
    [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr h, uint m);
    static readonly string Rampa = " .,:;-=+*#%@";
    static readonly int[] Cor = { 16, 52, 88, 124, 160, 196, 202, 208, 214, 220, 226, 228, 229, 230, 231 };
    const int Max = 40;
    public static bool Cores() {
        IntPtr h = GetStdHandle(-11); uint m;
        if (!GetConsoleMode(h, out m)) return false;
        return SetConsoleMode(h, m | 0x0004);
    }
    public static void Rodar(int ms, string texto) {
        int w = Math.Min(Console.WindowWidth - 1, 140), hh = 13;
        if (w < 30) return;
        Random r = new Random();
        int[,] q = new int[hh + 1, w];
        double[] bx = new double[40], by = new double[40], bv = new double[40];
        for (int i = 0; i < bx.Length; i++) { bx[i] = -1; }
        for (int i = 0; i < hh; i++) Console.WriteLine();
        int topo = Console.CursorTop - hh;
        Console.Write("\x1b[?25l");
        DateTime fim = DateTime.Now.AddMilliseconds(ms);
        int quadro = 0;
        StringBuilder sb = new StringBuilder();
        while (DateTime.Now < fim) {
            // combustivel na base, com falhas para tremular
            double rampaIni = Math.Min(1.0, quadro / 12.0);
            for (int x = 0; x < w; x++) q[hh, x] = (int)((r.Next(10) < 8 ? Max - r.Next(6) : r.Next(Max / 2)) * rampaIni);
            // o calor sobe, espalha para os lados e esfria
            for (int y = 0; y < hh; y++) {
                for (int x = 0; x < w; x++) {
                    int sx = Math.Min(w - 1, Math.Max(0, x + r.Next(3) - 1));
                    int v = q[y + 1, sx] - r.Next(7) - (r.Next(4) == 0 ? 2 : 0);
                    q[y, x] = v < 0 ? 0 : v;
                }
            }
            // brasas que sobem soltas
            for (int i = 0; i < bx.Length; i++) {
                if (bx[i] < 0) { if (r.Next(8) == 0) { bx[i] = r.Next(w); by[i] = hh - 1; bv[i] = 0.3 + r.NextDouble() * 0.6; } continue; }
                by[i] -= bv[i]; bx[i] += r.NextDouble() - 0.5;
                if (by[i] < 0 || bx[i] < 0 || bx[i] >= w) bx[i] = -1;
            }
            sb.Length = 0;
            int ultima = -1;
            for (int y = 0; y < hh; y++) {
                sb.Append("\x1b[").Append(topo + y + 1).Append(";1H");
                int tx = -1;
                if (texto != null && y == hh / 2) tx = (w - texto.Length) / 2;
                for (int x = 0; x < w; x++) {
                    if (tx >= 0 && x >= tx && x < tx + texto.Length) {
                        sb.Append("\x1b[1;38;5;231m").Append(texto[x - tx]).Append("\x1b[22m"); ultima = -1; continue;
                    }
                    bool brasa = false;
                    for (int i = 0; i < bx.Length; i++) if (bx[i] >= 0 && (int)bx[i] == x && (int)by[i] == y) { brasa = true; break; }
                    int v = q[y, x];
                    if (brasa && v < Max / 3) {
                        sb.Append("\x1b[38;5;214m").Append(r.Next(2) == 0 ? '\'' : '.'); ultima = -1; continue;
                    }
                    int ci = v * (Cor.Length - 1) / Max;
                    if (ci != ultima) { sb.Append("\x1b[38;5;").Append(Cor[ci]).Append('m'); ultima = ci; }
                    sb.Append(Rampa[v * (Rampa.Length - 1) / Max]);
                }
            }
            sb.Append("\x1b[0m");
            Console.Write(sb.ToString());
            quadro++;
            Thread.Sleep(33);
        }
        Console.Write("\x1b[0m\x1b[" + (topo + hh + 1) + ";1H\x1b[?25h");
    }
}
'@
function MostrarFogo($ms, $texto) {
    try {
        if ([Console]::IsOutputRedirected) { return }
        if (-not ('Fogo' -as [type])) { Add-Type -TypeDefinition $fogoCs -ErrorAction Stop }
        if ([Fogo]::Cores()) { [Fogo]::Rodar($ms, $texto) }
    } catch { }
}

Clear-Host
MostrarFogo 3000 ' SERVIDOR DOS AMIGOES '
Escrever '=====================================================' Green
Escrever "   $($pack.nome) - instalador do modpack v$($pack.versao)" Green
Escrever "   Minecraft $($pack.minecraft) + Fabric $($pack.fabricLoader) - $($pack.mods.Count) mods" Green
Escrever '=====================================================' Green
Escrever ''

# ---------------------------------------------------------------- onde instalar
# O TLauncher pode usar uma pasta propria (ex.: quem tambem tem o jogo original).
$oficial = Join-Path $env:APPDATA '.minecraft'
$tlProps = Join-Path $env:APPDATA '.tlauncher\tlauncher-2.0.properties'
$tlDir = $null
if (Test-Path $tlProps) {
    $l = Get-Content $tlProps | Where-Object { $_ -match '^minecraft\.gamedir=' } | Select-Object -First 1
    if ($l) { $tlDir = ($l -replace '^minecraft\.gamedir=', '') -replace '\\(.)', '$1' }
}
if ($tlDir -and ($tlDir.TrimEnd('\') -ne $oficial)) {
    Escrever 'Encontrei o TLauncher usando uma pasta separada:' Cyan
    Escrever "  [1] TLauncher        $tlDir"
    Escrever "  [2] Launcher oficial $oficial"
    Escrever '  [3] Os dois'
    Escrever ''
    $op = Read-Host 'Onde instalar? (1, 2 ou 3) [1]'
    switch -Regex ($op) {
        '^2' { $destinos = @($oficial) }
        '^3' { $destinos = @($tlDir, $oficial) }
        default { $destinos = @($tlDir) }
    }
} else {
    $destinos = @($oficial)
}
Escrever ''
foreach ($d in $destinos) { Escrever "Pasta do Minecraft: $d" }
Escrever ''
Escrever 'O instalador vai:'
Escrever '  1. Instalar o Fabric'
Escrever '  2. Guardar seus mods atuais em uma pasta de backup'
Escrever '  3. Baixar os mods do modpack (direto do CurseForge/Modrinth)'
Escrever '  4. Copiar as configs do modpack'
Escrever '  5. Deixar o jogo em portugues e ajustar as teclas'
Escrever "  6. Adicionar o servidor $($pack.servidor.ip) na lista de multiplayer"
Escrever '  7. Criar o perfil no launcher oficial (se voce usar)'
Escrever ''
Escrever 'FECHE o Minecraft e o launcher antes de continuar!' Yellow
Escrever ''
$r = Read-Host 'Continuar? (S/N)'
if ($r -notmatch '^[sSyY]') { Escrever 'Cancelado.'; Sair 0 }
Escrever ''

# O TLauncher aberto (as vezes escondido perto do relogio) regrava as configs dele ao fechar
function LauncherAberto {
    @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
        ($_.Name -match '^(java|javaw|TLauncher.*)\.exe$') -and $_.CommandLine -and
        ($_.CommandLine -match '\.tlauncher|TLauncher|KnotClient|net\.minecraft')
    })
}
$abertos = LauncherAberto
if ($abertos.Count -gt 0) {
    Escrever 'O TLauncher ou o Minecraft ainda esta aberto (pode estar escondido perto do relogio).' Yellow
    $r = Read-Host 'Posso fechar ele para voce? (S/N)'
    if ($r -match '^[sSyY]') {
        $abertos | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
        Start-Sleep -Seconds 2
        Escrever '      Fechado.' Green
    } else {
        Escrever 'Feche o TLauncher e o Minecraft e rode o instalador de novo.' Yellow
        Sair 1
    }
    Escrever ''
}

function Hash($p) { (Get-FileHash $p -Algorithm SHA256).Hash.ToLower() }
$cache = Join-Path $env:TEMP 'amigoes-modpack-cache'
New-Item -ItemType Directory -Force $cache | Out-Null

foreach ($mc in $destinos) {
if ($destinos.Count -gt 1) { Escrever "===== Instalando em $mc =====" Magenta }
New-Item -ItemType Directory -Force $mc | Out-Null

# ---------------------------------------------------------------- 1. Fabric
Escrever '[1/7] Instalando Fabric...' Cyan
$verDst = Join-Path $mc "versions\$VersionId"
New-Item -ItemType Directory -Force $verDst | Out-Null
Copy-Item (Join-Path $src "versions\$VersionId\$VersionId.json") $verDst -Force
# O TLauncher usa este jar como o proprio jogo, entao ele precisa ser o
# Minecraft de verdade (baixado da Mojang), e nao um arquivo vazio.
$jar = Join-Path $verDst "$VersionId.jar"
$cj = $pack.clienteJar
function Sha1($p) { (Get-FileHash $p -Algorithm SHA1).Hash.ToLower() }
$jarOk = (Test-Path $jar) -and ((Get-Item $jar).Length -eq $cj.tamanho) -and ((Sha1 $jar) -eq $cj.sha1)
if (-not $jarOk) {
    $jarCache = Join-Path $cache 'client-1.21.1.jar'
    if ((Test-Path $jarCache) -and ((Sha1 $jarCache) -eq $cj.sha1)) {
        Copy-Item $jarCache $jar -Force; $jarOk = $true
    } else {
        Escrever '      Baixando o Minecraft 1.21.1 (27 MB, direto da Mojang)...'
        $wcj = New-Object Net.WebClient
        for ($t = 1; $t -le 3 -and -not $jarOk; $t++) {
            try {
                $wcj.DownloadFile($cj.url, $jar)
                if ((Sha1 $jar) -eq $cj.sha1) { $jarOk = $true; Copy-Item $jar $jarCache -Force }
            } catch { Start-Sleep -Seconds 2 }
        }
    }
}
if (-not $jarOk) {
    if (Test-Path $jar) { Remove-Item $jar -Force }
    Escrever '      ERRO: nao consegui baixar o Minecraft 1.21.1. Verifique sua internet e rode de novo.' Red
    Sair 1
}
Escrever '      OK' Green

# ---------------------------------------------------------------- 2. Backup
Escrever '[2/7] Fazendo backup dos mods atuais...' Cyan
$modsDst = Join-Path $mc 'mods'
$bk = $null
if ((Test-Path $modsDst) -and (Get-ChildItem $modsDst -Force | Select-Object -First 1)) {
    $bk = Join-Path $mc "mods_backup_$stamp"
    Rename-Item $modsDst $bk
    Escrever "      Mods antigos guardados em: $bk" Green
} else {
    Escrever '      Nenhum mod antigo encontrado.' Green
}
New-Item -ItemType Directory -Force $modsDst | Out-Null

# ---------------------------------------------------------------- 3. Mods
Escrever "[3/7] Baixando $($pack.mods.Count) mods..." Cyan
$wc = New-Object Net.WebClient
$wc.Headers.Add('User-Agent', 'amigoes-modpack-installer/1.0')
$falhas = @()
$i = 0
foreach ($m in $pack.mods) {
    $i++
    $dst = Join-Path $modsDst $m.arquivo
    # reaproveita o mod se ja existia igual no backup (reinstalacao/atualizacao)
    if ($bk) {
        $old = Join-Path $bk $m.arquivo
        if ((Test-Path $old) -and ((Hash $old) -eq $m.sha256)) {
            Copy-Item $old $dst
            Escrever ("      [{0,2}/{1}] {2} (ja tinha)" -f $i, $pack.mods.Count, $m.arquivo) DarkGray
            continue
        }
    }
    # reaproveita o que ja foi baixado (ex.: instalando nas duas pastas)
    $cached = Join-Path $cache $m.arquivo
    if ((Test-Path $cached) -and ((Hash $cached) -eq $m.sha256)) {
        Copy-Item $cached $dst
        Escrever ("      [{0,2}/{1}] {2}" -f $i, $pack.mods.Count, $m.arquivo)
        continue
    }
    $ok = $false
    for ($t = 1; $t -le 3 -and -not $ok; $t++) {
        try {
            $wc.DownloadFile($m.url, $dst)
            if ((Hash $dst) -eq $m.sha256) { $ok = $true } else { Remove-Item $dst -Force }
        } catch { Start-Sleep -Seconds 2 }
    }
    if ($ok) {
        Copy-Item $dst $cached -Force
        Escrever ("      [{0,2}/{1}] {2}" -f $i, $pack.mods.Count, $m.arquivo)
    } else {
        Escrever ("      [{0,2}/{1}] {2} FALHOU" -f $i, $pack.mods.Count, $m.arquivo) Red
        $falhas += $m.arquivo
    }
}
if ($falhas.Count -gt 0) {
    Escrever ''
    Escrever "ERRO: $($falhas.Count) mod(s) nao baixaram. Verifique sua internet e rode o instalador de novo." Red
    Escrever 'Mods que falharam:' Red
    $falhas | ForEach-Object { Escrever "   $_" Red }
    Sair 1
}
Escrever '      Todos os mods baixados e conferidos.' Green

# ---------------------------------------------------------------- 4. Configs
Escrever '[4/7] Copiando configs...' Cyan
$cfgDst = Join-Path $mc 'config'
if (Test-Path $cfgDst) { Copy-Item $cfgDst (Join-Path $mc "config_backup_$stamp") -Recurse }
New-Item -ItemType Directory -Force $cfgDst | Out-Null
Copy-Item (Join-Path $src 'config\*') $cfgDst -Recurse -Force
Escrever '      OK' Green

# ---------------------------------------------------------------- 5. Idioma e teclas
Escrever '[5/7] Idioma portugues e teclas...' Cyan
$opt = Join-Path $mc 'options.txt'
$linhas = New-Object System.Collections.ArrayList
if (Test-Path $opt) {
    Copy-Item $opt (Join-Path $mc "options_backup_$stamp.txt")
    [void]$linhas.AddRange([string[]][IO.File]::ReadAllLines($opt, [Text.Encoding]::UTF8))
}
function Definir($chave, $valor, $seAtual) {
    for ($k = 0; $k -lt $linhas.Count; $k++) {
        if ($linhas[$k].StartsWith("$chave`:")) {
            $atual = $linhas[$k].Substring($chave.Length + 1)
            if ($null -eq $seAtual -or $seAtual -contains $atual) { $linhas[$k] = "$chave`:$valor" }
            return
        }
    }
    [void]$linhas.Add("$chave`:$valor")
}
Definir 'lang' $pack.idioma $null
foreach ($t in $pack.teclas) { Definir $t.chave $t.valor @($t.seAtual) }
[IO.File]::WriteAllLines($opt, [string[]]$linhas, $utf8)
Escrever '      OK' Green

# ---------------------------------------------------------------- 6. Servidor
Escrever '[6/7] Adicionando servidor na lista de multiplayer...' Cyan
function NbtStr([string]$s) {
    $b = $utf8.GetBytes($s)
    [byte[]](@([byte](($b.Length -shr 8) -band 0xFF), [byte]($b.Length -band 0xFF)) + $b)
}
function NbtTagStr($nome, $valor) { [byte[]](@([byte]8) + (NbtStr $nome) + (NbtStr $valor)) }
$entrada = [byte[]]((NbtTagStr 'name' $pack.servidor.nome) + (NbtTagStr 'ip' $pack.servidor.ip) + @([byte]0))
$sd = Join-Path $mc 'servers.dat'
try {
    if (Test-Path $sd) {
        $b = [IO.File]::ReadAllBytes($sd)
        $txt = [Text.Encoding]::ASCII.GetString($b)
        if ($txt.Contains($pack.servidor.ip)) {
            Escrever '      O servidor ja estava na lista.' Green
        } else {
            $cab = [byte[]](@(10, 0, 0, 9) + (NbtStr 'servers'))
            $igual = $b.Length -ge 18
            for ($k = 0; $igual -and $k -lt $cab.Length; $k++) { if ($b[$k] -ne $cab[$k]) { $igual = $false } }
            if (-not $igual) { throw 'formato desconhecido' }
            Copy-Item $sd (Join-Path $mc "servers_backup_$stamp.dat")
            $n = ([int]$b[14] -shl 24) -bor ([int]$b[15] -shl 16) -bor ([int]$b[16] -shl 8) -bor [int]$b[17]
            $n++
            $b[13] = 10
            $b[14] = [byte](($n -shr 24) -band 0xFF); $b[15] = [byte](($n -shr 16) -band 0xFF)
            $b[16] = [byte](($n -shr 8) -band 0xFF);  $b[17] = [byte]($n -band 0xFF)
            $novo = New-Object byte[] ($b.Length + $entrada.Length)
            [Array]::Copy($b, 0, $novo, 0, 18)
            [Array]::Copy($entrada, 0, $novo, 18, $entrada.Length)
            [Array]::Copy($b, 18, $novo, 18 + $entrada.Length, $b.Length - 18)
            [IO.File]::WriteAllBytes($sd, $novo)
            Escrever '      Servidor adicionado no topo da lista.' Green
        }
    } else {
        $novo = [byte[]](@(10, 0, 0, 9) + (NbtStr 'servers') + @(10, 0, 0, 0, 1) + $entrada + @([byte]0))
        [IO.File]::WriteAllBytes($sd, $novo)
        Escrever '      Servidor adicionado.' Green
    }
} catch {
    Escrever "      Nao consegui adicionar automaticamente. Adicione na mao: $($pack.servidor.ip)" Yellow
}

# ---------------------------------------------------------------- 7. Perfil launcher oficial
Escrever '[7/7] Perfil no launcher oficial...' Cyan
$lp = Join-Path $mc 'launcher_profiles.json'
if (Test-Path $lp) {
    $lpBk = Join-Path $mc "launcher_profiles_backup_$stamp.json"
    Copy-Item $lp $lpBk
    try {
        $json = [IO.File]::ReadAllText($lp, [Text.Encoding]::UTF8) | ConvertFrom-Json
        if (-not $json.profiles) { $json | Add-Member -NotePropertyName profiles -NotePropertyValue ([pscustomobject]@{}) }
        $agora = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
        $perfil = [pscustomobject]@{
            name          = $pack.nome
            type          = 'custom'
            icon          = 'Grass'
            lastVersionId = $VersionId
            created       = $agora
            lastUsed      = $agora
            javaArgs      = "-Xmx$($pack.memoria) -XX:+UnlockExperimentalVMOptions -XX:+UseG1GC -XX:G1NewSizePercent=20 -XX:G1ReservePercent=20 -XX:MaxGCPauseMillis=50 -XX:G1HeapRegionSize=32M"
        }
        $json.profiles | Add-Member -NotePropertyName 'servidor-dos-amigoes' -NotePropertyValue $perfil -Force
        [IO.File]::WriteAllText($lp, ($json | ConvertTo-Json -Depth 32), $utf8)
        Escrever "      Perfil criado (RAM: $($pack.memoria))." Green
    } catch {
        Copy-Item $lpBk $lp -Force
        Escrever "      Nao consegui criar o perfil. No launcher, crie uma instalacao com a versao $VersionId." Yellow
    }
} else {
    Escrever '      Launcher oficial nao encontrado, pulando (normal no TLauncher).' Green
}
Escrever ''
}  # fim do foreach ($mc in $destinos)

# ---------------------------------------------------------------- memoria do TLauncher
if (Test-Path $tlProps) {
    $minMb = [int]($pack.memoria -replace '[^0-9]', '') * 1024
    $props = [IO.File]::ReadAllLines($tlProps)
    $mudou = $false
    for ($k = 0; $k -lt $props.Count; $k++) {
        if ($props[$k] -match '^(minecraft\.memory\.ram\d*)=(\d+)$' -and [int]$matches[2] -lt $minMb) {
            $props[$k] = "$($matches[1])=$minMb"; $mudou = $true
        }
        # "Usar o idioma do TLauncher no Minecraft" troca o pt_br por pt_pt a cada vez que o jogo abre
        if ($props[$k] -eq 'minecraft.language=true') {
            $props[$k] = 'minecraft.language=false'; $mudou = $true
        }
    }
    if ($mudou) {
        Copy-Item $tlProps "$tlProps.backup_$stamp"
        [IO.File]::WriteAllLines($tlProps, $props)
        Escrever "TLauncher ajustado (memoria minima $minMb MB, idioma portugues do Brasil)." Green
    }
}

Escrever ''
MostrarFogo 3000 ' PRONTO! BOA JOGATINA '
Escrever '=====================================================' Green
Escrever '   PRONTO! Modpack instalado.' Green
Escrever '=====================================================' Green
Escrever ''
Escrever 'TLAUNCHER:' Cyan
Escrever "  - Escolha a versao: $VersionId"
Escrever '  - Confira se a memoria esta em pelo menos 6 GB (engrenagem)'
Escrever 'LAUNCHER OFICIAL:' Cyan
Escrever "  - Escolha o perfil `"$($pack.nome)`""
Escrever ''
Escrever "O servidor $($pack.servidor.ip) ja esta na aba Multijogador." Green
Escrever 'Na primeira vez no servidor: /register suasenha suasenha' Yellow
Escrever ''
