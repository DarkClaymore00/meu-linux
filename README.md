# meu-linux

Setup de **Debian 13 (trixie) com GNOME** que dá para reproduzir em outra máquina com um comando: aplicativos, extensões, barra de tarefas, terminal e atalhos.

O script lê as informações da própria máquina (usuário, pasta pessoal, CPU, rede, hardware) e não traz nada fixo no código. O nome do computador nunca é alterado.

> **Créditos:** este projeto parte do [script-installation](https://github.com/rodrigodinizedubr/script-installation), de @rodrigodinizedubr (meu professor). Eu instalei o meu Debian com ele e depois o personalizei e fiz alterações. Veja a seção "Créditos e licença" no fim.

> **Status:** testado no Debian 13 com GNOME, em modo de teste (`--dry-run`) e rodando como um segundo usuário na mesma máquina. A instalação do zero numa máquina limpa **ainda não foi validada**. Rode sempre o `--dry-run` primeiro e, se puder, teste numa máquina virtual.

## Antes de começar

O instalador **substitui** estas configurações do usuário que rodar o script:

- extensões do GNOME ativas, barra de favoritos, pastas e ordem da tela de aplicativos;
- lista de atalhos de teclado personalizados (veja o aviso do Ctrl+T abaixo);
- `~/.zshrc` e `~/.zsh_prompt`.

Antes de aplicar, ele guarda uma cópia em `~/.local/share/meu-linux/backup-DATA/` (e o `.zshrc` antigo ao lado do novo). Veja a seção "Desfazer".

**Aviso do Ctrl+T:** o projeto cria o atalho global `Ctrl+T`, que abre o Tilix. No GNOME, um atalho assim pode tomar a tecla dos programas e tirar o "nova aba" do navegador. Para remover: `dconf reset /org/gnome/settings-daemon/plugins/media-keys/custom-keybindings`.

## Requisitos

- Debian 13 (ou derivado) com GNOME e internet.
- Um usuário comum com permissão de `sudo`. No instalador do Debian, deixar a senha do root em branco já cria o seu usuário no grupo `sudo`.
- Os repositórios de terceiros (`--terceiros`) funcionam só em amd64 (e o do Docker só em Debian puro).

## Como usar

```bash
sudo apt install -y git
git clone https://github.com/DarkClaymore00/meu-linux.git
cd meu-linux
./install.sh --dry-run
./install.sh
```

Rode como usuário comum, **sem** `sudo` na frente. O script pede a senha quando precisar. Depois, faça logout e login para o GNOME carregar as extensões.

| Opção | O que faz |
|---|---|
| `--dry-run`, `-n` | Mostra o que seria feito, sem alterar nada |
| `--terceiros` | Adiciona os repositórios oficiais e instala Chrome, VS Code, Spotify, Claude Desktop e Docker |
| `--wine` | Instala o Wine (ativa a arquitetura i386) |
| `--sem-gnome` | Não aplica as configurações do GNOME |
| `--zsh-padrao` | Troca o shell padrão para zsh (pede a senha) |

Cada execução grava um log em `logs/`. Nada é instalado duas vezes: o que já existe é pulado.

## O que é instalado

**Pacotes do Debian (`packages/apt-apps.txt`)**

- Terminal e visual: `zsh`, `tilix`, `fastfetch`, `tealdeer`, `fonts-firacode`, `fonts-noto-color-emoji`, `jp2a`, `sl`
- Ferramentas: `git`, `curl`, `wget`, `pass`, `nmap`, `wireshark`, `traceroute`, `rsync`, `zenity`, `netcat-traditional`, `inetutils-telnet`
- GNOME: `flatpak`, `gnome-software-plugin-flatpak`, `gnome-tweaks`, `gnome-shell-extension-manager`, `dconf-editor` e as extensões `dashtodock`, `tiling-assistant` e `appindicator`
- Aplicativos: `flameshot`, `obs-studio`, `shotcut`, `timeshift`, `gufw`, `ufw` e o LibreOffice (Writer, Calc, Impress)

**Drivers conforme o hardware**

O script identifica a CPU e as placas com `lscpu`/`lspci` e instala só o que combina: `intel-microcode` ou `amd64-microcode`, e os firmwares de Realtek, Atheros, Wi-Fi Intel, vídeo Intel e áudio Intel, quando existirem na máquina.

**Flatpak (Flathub)**

Zen Browser, Steam, Hidamari, GDM Settings e Mission Center.

**Com `--wine`**

`wine`, `wine64`, `wine32:i386`, `winetricks`, `fonts-wine` e os drivers Vulkan e Mesa de 32 bits.

**Com `--terceiros`**

Google Chrome, Visual Studio Code, Spotify, Claude Desktop e Docker Engine (`docker-ce`, `docker-ce-cli`, `containerd.io`, `docker-buildx-plugin`, `docker-compose-plugin`). Cada um vem pelo repositório oficial do fabricante. O script baixa a chave de assinatura, confere que é uma chave válida e só então cria o repositório. No Claude Desktop, ele também compara a impressão digital da chave com a publicada na documentação oficial. Repositórios que você já tem são reaproveitados.

**Configurações aplicadas (GNOME)**

- Modo escuro e botões de janela: minimizar, maximizar e fechar.
- Dash to Dock na lateral esquerda, fixo e transparente, junto com Tiling Assistant, Vitals e Unlock Dialog Background (veja os passos manuais).
- Tilix com o tema Dracula e transparência.
- Pastas e ordem da tela de aplicativos.
- Barra de favoritos: só entram os apps que existem na máquina.
- Atalho `Ctrl+T` para abrir o Tilix.
- Extensões do VS Code de `packages/vscode-extensions.txt` (as que exigem conta, como as da OpenAI, vêm comentadas).
- `.zshrc` com histórico, autocompletar e o prompt personalizado.

## O que o script não faz (passo a passo manual)

**1. Extensões Vitals e Unlock Dialog Background.** Não estão nos repositórios do Debian. Abra o **Extension Manager** (já instalado), vá na aba "Procurar", pesquise cada nome e instale. Depois, faça logout e login. O projeto já deixa as duas listadas como ativas, então elas ligam sozinhas quando existirem.

**2. Papel de parede e fundo da tela de bloqueio.** Não vêm no projeto. Escolha o seu em *Configurações > Plano de fundo*. O fundo da tela de bloqueio é definido nas opções da extensão Unlock Dialog Background.

**3. Cisco Packet Tracer.** Exige conta da Cisco Networking Academy (netacad.com) e a licença não permite redistribuir o instalador. Crie a conta, baixe o `.deb` e instale com `sudo apt install ./NOME-DO-ARQUIVO.deb`. A licença é aceita por você na primeira execução.

**4. Docker Desktop.** Baixe pelo site oficial do Docker (documentação do Docker Desktop para Linux). Ele precisa de suporte a KVM na máquina.

**5. Docker sem `sudo`.** Rode `sudo usermod -aG docker $USER` e faça logout e login. Atenção: o grupo `docker` equivale a acesso root, então decida com consciência.

**6. Obsidian.** Instale com `flatpak install flathub md.obsidian.Obsidian` ou baixe o `.deb` em obsidian.md.

**7. Wireshark sem root.** Rode `sudo dpkg-reconfigure wireshark-common`, responda "Sim" e depois `sudo usermod -aG wireshark $USER`. Faça logout e login.

**8. Contas e logins.** Navegadores, Spotify, Steam, Claude Desktop e o resto precisam do seu login.

**9. Git e SSH.** O script não configura seu nome nem seu e-mail:

```bash
git config --global user.name "Seu Nome"
git config --global user.email "voce@exemplo.com"
ssh-keygen -t ed25519 -C "voce@exemplo.com"
cat ~/.ssh/id_ed25519.pub
```

Cole a chave **pública** (a que termina em `.pub`) no GitHub, em *Settings > SSH and GPG keys*. Nunca compartilhe o arquivo sem `.pub`. Teste com `ssh -T git@github.com`.

**10. Hidamari e tela de login.** O Hidamari (papel de parede animado) e o GDM Settings (tela de login) são instalados, mas cada um precisa ser configurado por você.

**11. AppIndicator.** A extensão é instalada, mas fica desativada, como no setup original. Ative no Extension Manager se quiser os ícones de bandeja.

**12. Shell zsh.** Use `./install.sh --zsh-padrao` ou rode `chsh -s $(which zsh)`.

## Desfazer

Os backups ficam em `~/.local/share/meu-linux/backup-DATA/`. Cada arquivo corresponde a um caminho listado em `config/dconf-map.txt`. Para restaurar um deles:

```bash
dconf load /org/gnome/shell/extensions/ < ~/.local/share/meu-linux/backup-DATA/extensions.dconf
```

Restaurar traz de volta os valores guardados, mas não apaga chaves novas criadas pelo projeto. O `.zshrc` antigo fica ao lado do novo, com o sufixo `.bak-DATA`.

## Atualizar com o seu próprio setup

```bash
./export.sh
```

O script fotografa o seu sistema para dentro do projeto e procura dados pessoais nos arquivos gerados. **Leia o resultado antes de publicar.** As listas `apt-manual-raw.txt` e `repos-extras.txt` são só para consulta e ficam fora do git.

## Estrutura

```text
meu-linux/
├── install.sh          instalador (use --dry-run primeiro)
├── export.sh           fotografa o sistema atual para o projeto
├── config/             configurações do GNOME, Tilix, atalhos e favoritos
├── dotfiles/           zshrc e prompt
├── packages/           listas de pacotes (apt, Flatpak, VS Code)
└── logs/               logs das execuções (não vai para o git)
```

## Privacidade

O projeto nunca copia senhas, chaves SSH, tokens, dados de navegador, contas online nem o seu `.gitconfig`. O `export.sh` descarta caminhos da pasta pessoal (como o do papel de parede) e o histórico de uso dos programas, e `logs/` fica fora do git.

## Créditos e licença

**Este projeto parte do [script-installation](https://github.com/rodrigodinizedubr/script-installation), de @rodrigodinizedubr (meu professor).** Eu instalei o meu Debian com esse projeto, que foi feito para máquina virtual, e depois o personalizei e fiz alterações. Este repositório registra o resultado.

**Do projeto original vieram:**

- a ideia de automatizar a instalação em módulos, com modo de teste e relatório;
- o ponto de partida do setup visual e dos aplicativos: a configuração do Dash to Dock (os valores são os dele), o tema Dracula e a transparência do Tilix, a extensão Dracula do VS Code e vários dos aplicativos que ele instala.

**O que eu alterei e acrescentei:**

- adaptei para uma máquina real: Guest Additions desligado e rede mantida pelo NetworkManager, em vez de reescrever a configuração de rede;
- modo escuro, pastas e ordem da tela de aplicativos, atalho do Tilix, extensões Vitals e Unlock Dialog Background;
- um instalador que lê o usuário, a pasta pessoal, a CPU e o hardware da própria máquina em vez de valores fixos, com modo de teste, backup das configurações e repositórios oficiais opcionais;
- um `export.sh` que fotografa o sistema e filtra dados pessoais.

Os scripts `install.sh` e `export.sh` e as listas deste repositório não copiam o código do projeto original. O repositório dele não declara licença, então nenhum código dele está incluído aqui.

Este repositório é um projeto de aprendizado e vem sem garantia. A licença MIT vale apenas para o conteúdo deste repositório. Veja o arquivo `LICENSE`.
