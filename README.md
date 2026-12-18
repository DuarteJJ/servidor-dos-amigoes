# Servidor dos Amigões — Modpack

Minecraft **1.21.1** + **NeoForge 21.1.268** · Create e mais de 350 mods · IP: `amigoes.jogar.io`

**Página de instalação:** https://duartejj.github.io/servidor-dos-amigoes/

## Download

**[Instalador-Servidor-dos-Amigoes.zip](https://github.com/DuarteJJ/servidor-dos-amigoes/releases/latest/download/Instalador-Servidor-dos-Amigoes.zip)** (TLauncher e launcher oficial)

O passo a passo com imagens está na [página de instalação](https://duartejj.github.io/servidor-dos-amigoes/).

## Como funciona

O instalador entrega o modpack completo: os mods são baixados direto do CurseForge/Modrinth (com SHA-256 conferido), e as configs, resourcepacks e shaders vão dentro do zip. O jogo já funciona logo depois de instalar.

As **atualizações** chegam pelo **[AutoModpack](https://modrinth.com/project/automodpack)**, que o instalador também coloca:

- **Toda vez que o jogo abre** (ou ao entrar no servidor), ele confere o servidor e instala o que mudou: mods novos, mods removidos, configs alteradas. Ninguém precisa rodar o instalador de novo.
- O `instalador/automodpack-bootstrap.json` traz a impressão digital do servidor, então o jogo confia nele de primeira, sem tela de verificação.
- O login é pelo **Nedologin**: o jogo de cada um gera uma senha aleatória e entra sozinho. Se alguém trocar de PC, um admin libera o nick com `/nedologin unregister <nick>`.

## O que o instalador faz

1. Instala o NeoForge (usa o Java que já existir no PC ou baixa um portátil só para isso)
2. Guarda os mods antigos em `mods_backup_(data)`
3. Baixa os mods do CurseForge/Modrinth e confere o SHA-256 de cada um
4. Copia configs, resourcepacks (já ativados) e shaders
5. Coloca o AutoModpack em `mods` e o arquivo de confiança do servidor em `automodpack/`
6. Deixa o jogo em português e configura as teclas (voice chat no `Ç`, push-to-talk no `V`)
7. Adiciona `amigoes.jogar.io` na lista de multiplayer, sem apagar os outros servidores
8. Cria o perfil no launcher oficial, se ele existir (8 GB de RAM, ou 6 GB em PCs com menos de 16 GB)

## Mudar o modpack (para o dono)

1. Mude os mods pelo app do CurseForge, na instância `Modpack novo`.
2. Rode o `publicar-modpack.ps1` (fica fora deste repositório, em `ferramentas` da pasta do servidor). Ele separa os mods de servidor e de cliente e envia tudo por SFTP.
3. Reinicie o servidor no painel. Os amigos recebem as mudanças sozinhos.

## Nova versão do instalador

O `gerar-versao.ps1` lê a instância `Modpack novo` do CurseForge, monta a lista de mods com os links e copia configs, resourcepacks e shaders. Gere uma versão nova de vez em quando (depois de mudar bastante o pack), para quem instala do zero já pegar tudo atualizado, e sempre que mudar o NeoForge, o AutoModpack, as teclas ou o endereço do servidor:

```powershell
powershell -ExecutionPolicy Bypass -File ferramentas\gerar-versao.ps1 -Versao 2.0.1
git add -A; git commit -m "Versao 2.0.1"; git push
gh release create v2.0.1 dist\Instalador-Servidor-dos-Amigoes.zip --title "v2.0.1" --notes "O que mudou..."
```

Os links de download sempre apontam para a release mais recente.

## Imagens do tutorial

As imagens dos slides (`docs/img/passo-N.png`) são desenhadas em `ferramentas/tutorial/cenas.html`. Depois de mudar uma tela, rode:

```powershell
powershell -ExecutionPolicy Bypass -File ferramentas\tutorial\gerar-imagens.ps1
```

Os textos dos slides ficam no fim de `docs/index.html` (lista `passos`).
