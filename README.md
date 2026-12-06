# Servidor dos Amigões — Modpack

Minecraft **1.21.1** + **Fabric 0.20.1** · 92 mods · IP: `amigoes.jogar.io`

**Página de instalação:** https://duartejj.github.io/servidor-dos-amigoes/

## Download

**[Instalador-Servidor-dos-Amigoes.zip](https://github.com/DuarteJJ/servidor-dos-amigoes/releases/latest/download/Instalador-Servidor-dos-Amigoes.zip)** (TLauncher e launcher oficial)

O passo a passo com imagens está na [página de instalação](https://duartejj.github.io/servidor-dos-amigoes/).

## O que o instalador faz

1. Instala o Fabric 1.21.1
2. Guarda os mods antigos em `mods_backup_(data)`
3. Baixa os mods direto do CurseForge e confere o SHA-256 de cada um
4. Copia as configs do modpack
5. Deixa o jogo em português e configura as teclas (voice chat no `Ç`, push-to-talk no `V`, schematics no `.`)
6. Adiciona `amigoes.jogar.io` na lista de multiplayer, sem apagar os outros servidores
7. Cria o perfil no launcher oficial, se ele existir

## Imagens do tutorial

As imagens em `docs/img`, os slides e o vídeo `docs/video/tutorial.mp4` são gerados por:

```powershell
powershell -ExecutionPolicy Bypass -File ferramentas\tutorial\gerar-video.ps1
```

Para mudar uma tela, edite `ferramentas/tutorial/cenas.html`; para mudar os textos do vídeo, `ferramentas/tutorial/slides.html`.

## Publicar uma versão nova (para o dono do modpack)

1. Mude os mods pelo app do CurseForge, na instância `ifk mine`
2. Rode:
   ```powershell
   powershell -ExecutionPolicy Bypass -File ferramentas\gerar-versao.ps1 -Versao 1.0.1
   ```
3. Faça commit e crie a release:
   ```powershell
   git add -A; git commit -m "Versao 1.0.1"; git push
   gh release create v1.0.1 dist\Instalador-Servidor-dos-Amigoes.zip --title "v1.0.1" --notes "O que mudou..."
   ```

Os links de download sempre apontam para a release mais recente.
