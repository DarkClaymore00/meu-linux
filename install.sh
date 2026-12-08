#!/usr/bin/env bash
# Creditos: setup inspirado no projeto script-installation de @rodrigodinizedubr (https://github.com/rodrigodinizedubr/script-installation)
# install.sh - instala apps e aplica as configuracoes deste projeto.
# Rode como USUARIO COMUM (nao use sudo na frente). O script pede a senha
# quando precisar. Use --dry-run para ver o que ele faria sem alterar nada.
set -euo pipefail

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$BASE_DIR"

DRY_RUN=false
WITH_WINE=false
WITH_THIRDPARTY=false
WITH_GNOME=true
SET_ZSH=false

usage() {
    cat <<'EOF'
Uso: ./install.sh [opcoes]

  --dry-run, -n   Mostra o que seria feito, sem alterar nada
  --wine          Instala Wine (ativa a arquitetura i386)
  --terceiros     Adiciona repositorios oficiais e instala Chrome, VS Code,
                  Spotify, Claude Desktop e Docker
  --sem-gnome     Nao aplica configuracoes do GNOME
  --zsh-padrao    Troca o shell padrao para zsh (pede sua senha)
  --help, -h      Mostra esta ajuda
EOF
}

for arg in "$@"; do
    case "$arg" in
        --dry-run|-n) DRY_RUN=true ;;
        --wine) WITH_WINE=true ;;
        --terceiros) WITH_THIRDPARTY=true ;;
        --sem-gnome) WITH_GNOME=false ;;
        --zsh-padrao) SET_ZSH=true ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Opcao desconhecida: $arg"; usage; exit 1 ;;
    esac
done

# ---------- utilitarios ----------
info() { echo -e "\e[32m[INFO]\e[0m $*"; }
warn() { echo -e "\e[33m[AVISO]\e[0m $*"; }
err()  { echo -e "\e[31m[ERRO]\e[0m $*"; }

run() {
    if $DRY_RUN; then
        echo "  [teste] $*"
    else
        "$@"
    fi
}

# Le uma lista: ignora comentarios (#) e linhas vazias.
read_list() {
    sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$1"
}

# ---------- log ----------
mkdir -p logs
LOG="logs/install-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$LOG") 2>&1

$DRY_RUN && warn "MODO DE TESTE: nada sera alterado no sistema."

# ---------- verificacoes ----------
if [ "$(id -u)" -eq 0 ]; then
    err "Nao rode como root. Rode: ./install.sh (o script pede a senha quando precisar)."
    exit 1
fi

if [ ! -f /etc/os-release ]; then
    err "Nao encontrei /etc/os-release. Sistema nao suportado."
    exit 1
fi
# shellcheck source=/dev/null
. /etc/os-release
case "${ID:-}:${ID_LIKE:-}" in
    debian:*|*:*debian*) ;;
    *) err "Este projeto e para Debian e derivados. Detectado: ${PRETTY_NAME:-desconhecido}"; exit 1 ;;
esac

IS_GNOME=false
case "${XDG_CURRENT_DESKTOP:-}" in
    *GNOME*) IS_GNOME=true ;;
esac

# ---------- leitura automatica da maquina ----------
USUARIO="$(id -un)"
HOSTNAME_ATUAL="$(hostname)"
CPU_VENDOR="$(awk '/vendor_id/ {print $3; exit}' /proc/cpuinfo 2>/dev/null || true)"
PCI="$(lspci -nn 2>/dev/null || true)"

REDE_TIPO="desconhecida"
if command -v nmcli >/dev/null 2>&1; then
    REDE_TIPO="$(nmcli -t -f TYPE connection show --active 2>/dev/null | awk 'NR==1{print}' || true)"
    [ -n "$REDE_TIPO" ] || REDE_TIPO="sem conexao ativa"
fi

info "Sistema:   ${PRETTY_NAME:-?}"
info "Usuario:   $USUARIO"
info "Pasta:     $HOME"
info "Maquina:   $HOSTNAME_ATUAL (o nome NAO sera alterado)"
info "CPU:       ${CPU_VENDOR:-desconhecida}"
info "Rede:      $REDE_TIPO"
info "GNOME:     $($IS_GNOME && echo sim || echo nao)"

if command -v curl >/dev/null 2>&1; then
    if curl -fsSI --max-time 8 https://deb.debian.org >/dev/null 2>&1; then
        info "Internet:  ok"
    elif $DRY_RUN; then
        warn "Sem internet (ignorado no modo de teste)."
    else
        err "Sem acesso a internet. Conecte-se e rode de novo."
        exit 1
    fi
fi

if ! $DRY_RUN; then
    info "Pedindo permissao de administrador (sudo)..."
    sudo -v
fi

# ---------- backup das configuracoes atuais ----------
BACKUP_DIR="$HOME/.local/share/meu-linux/backup-$(date +%Y%m%d-%H%M%S)"
if ! $DRY_RUN && $WITH_GNOME && $IS_GNOME; then
    mkdir -p "$BACKUP_DIR"
    while read -r dpath dfile; do
        [ -n "$dpath" ] || continue
        dconf dump "$dpath" > "$BACKUP_DIR/$dfile" 2>/dev/null || true
    done < <(read_list config/dconf-map.txt)
    gsettings get org.gnome.shell favorite-apps > "$BACKUP_DIR/favorite-apps.txt" 2>/dev/null || true
    gsettings get org.gnome.shell enabled-extensions > "$BACKUP_DIR/enabled-extensions.txt" 2>/dev/null || true
    info "Backup das suas configuracoes atuais em: $BACKUP_DIR"
fi

# ---------- pacotes apt ----------
apt_install_list() {
    local file="$1" label="${2:-$1}" pkg
    local to_install=() unavailable=() already=0

    if [ ! -f "$file" ]; then
        warn "Lista nao encontrada: $file"
        return 0
    fi

    while IFS= read -r pkg; do
        [ -n "$pkg" ] || continue
        if dpkg -s "$pkg" >/dev/null 2>&1; then
            already=$((already + 1))
        elif apt-cache show "$pkg" >/dev/null 2>&1; then
            to_install+=("$pkg")
        else
            unavailable+=("$pkg")
        fi
    done < <(read_list "$file")

    info "$label: ${already} ja instalados, ${#to_install[@]} a instalar, ${#unavailable[@]} indisponiveis."
    if [ "${#unavailable[@]}" -gt 0 ]; then
        warn "Indisponiveis nos seus repositorios: ${unavailable[*]}"
    fi
    if [ "${#to_install[@]}" -gt 0 ]; then
        run sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y "${to_install[@]}"
    fi
}

info "Atualizando lista de pacotes..."
run sudo apt-get update

info "Instalando aplicativos..."
apt_install_list packages/apt-apps.txt

# ---------- drivers e firmware conforme o hardware ----------
hw_packages() {
    case "$CPU_VENDOR" in
        GenuineIntel) echo intel-microcode ;;
        AuthenticAMD) echo amd64-microcode ;;
    esac
    if grep -qi 'realtek' <<<"$PCI"; then echo firmware-realtek; fi
    if grep -qi 'atheros' <<<"$PCI"; then echo firmware-atheros; fi
    if grep -qiE 'network controller.*intel' <<<"$PCI"; then echo firmware-iwlwifi; fi
    if grep -qiE 'vga.*intel|display.*intel' <<<"$PCI"; then echo firmware-intel-graphics; fi
    if grep -qiE 'audio.*intel' <<<"$PCI"; then echo firmware-sof-signed; fi
}

info "Verificando drivers para o seu hardware..."
HW_LIST="$(mktemp)"
hw_packages > "$HW_LIST"
if [ -s "$HW_LIST" ]; then
    info "Detectado para esta maquina: $(tr '\n' ' ' < "$HW_LIST")"
    apt_install_list "$HW_LIST" "drivers do hardware"
else
    info "Nenhum driver extra identificado."
fi
rm -f "$HW_LIST"

# ---------- wine (opcional) ----------
if $WITH_WINE; then
    info "Preparando Wine..."
    if ! dpkg --print-foreign-architectures | grep -qx i386; then
        run sudo dpkg --add-architecture i386
        run sudo apt-get update
    fi
    apt_install_list packages/apt-wine.txt
else
    info "Wine ignorado (use --wine para instalar)."
fi

# ---------- repositorios de terceiros (opcional) ----------
repo_present() {
    grep -rqs -- "$1" /etc/apt/sources.list /etc/apt/sources.list.d/ 2>/dev/null
}

write_root_file() {
    local dest="$1" content="$2"
    if $DRY_RUN; then
        echo "  [teste] gravar $dest com:"
        echo "$content" | sed 's/^/          /'
    else
        printf '%s\n' "$content" | sudo tee "$dest" >/dev/null
    fi
}

# fetch_key URL DESTINO MODO [IMPRESSAO_DIGITAL_ESPERADA]
#   MODO: dearmor (converte para .gpg binario) ou asc (guarda como veio)
fetch_key() {
    local url="$1" dest="$2" mode="$3" expected="${4:-}" tmp fpr
    if $DRY_RUN; then
        echo "  [teste] baixar chave $url -> $dest ($mode)"
        return 0
    fi
    tmp="$(mktemp)"
    if ! curl -fsSL --max-time 30 "$url" -o "$tmp" || [ ! -s "$tmp" ]; then
        err "Nao consegui baixar a chave: $url"
        rm -f "$tmp"
        return 1
    fi
    fpr="$(gpg --show-keys --with-colons "$tmp" 2>/dev/null | awk -F: '/^fpr:/ && !f {print $10; f=1}' || true)"
    if [ -z "$fpr" ]; then
        err "O arquivo baixado nao e uma chave valida: $url"
        rm -f "$tmp"
        return 1
    fi
    if [ -n "$expected" ] && [ "$fpr" != "$expected" ]; then
        err "Impressao digital diferente do esperado ($fpr). Chave NAO instalada."
        rm -f "$tmp"
        return 1
    fi
    info "Chave para $dest (impressao digital: $fpr)"
    sudo install -d -m 0755 "$(dirname "$dest")"
    if [ "$mode" = dearmor ]; then
        gpg --dearmor < "$tmp" | sudo tee "$dest" >/dev/null
    else
        sudo install -m 0644 "$tmp" "$dest"
    fi
    sudo chmod 0644 "$dest"
    rm -f "$tmp"
}

setup_thirdparty_repos() {
    local arch
    arch="$(dpkg --print-architecture)"
    if [ "$arch" != amd64 ]; then
        warn "Repositorios de terceiros: so amd64 e suportado (esta maquina: $arch). Ignorando."
        return 0
    fi

    info "Instalando ferramentas para repositorios (ca-certificates, curl, gpg)..."
    run sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y ca-certificates curl gpg

    # --- Google Chrome ---
    if repo_present "dl.google.com/linux/chrome"; then
        info "Repositorio do Google Chrome ja configurado."
    elif fetch_key https://dl.google.com/linux/linux_signing_key.pub /usr/share/keyrings/google-chrome.gpg dearmor; then
        info "Adicionando repositorio do Google Chrome..."
        write_root_file /etc/apt/sources.list.d/google-chrome.list \
            "deb [arch=amd64 signed-by=/usr/share/keyrings/google-chrome.gpg] https://dl.google.com/linux/chrome/deb/ stable main"
        # Evita que o pacote do Chrome crie um segundo arquivo de repositorio.
        write_root_file /etc/default/google-chrome \
            "repo_add_once=false
repo_reenable_on_distupgrade=false"
    else
        warn "Nao foi possivel configurar o repositorio do Chrome."
    fi

    # --- Visual Studio Code ---
    if repo_present "packages.microsoft.com/repos/code"; then
        info "Repositorio do VS Code ja configurado."
    elif fetch_key https://packages.microsoft.com/keys/microsoft.asc /usr/share/keyrings/microsoft.gpg dearmor; then
        info "Adicionando repositorio do VS Code..."
        write_root_file /etc/apt/sources.list.d/vscode.sources \
            "Types: deb
URIs: https://packages.microsoft.com/repos/code
Suites: stable
Components: main
Architectures: amd64,arm64,armhf
Signed-By: /usr/share/keyrings/microsoft.gpg"
    else
        warn "Nao foi possivel configurar o repositorio do VS Code."
    fi

    # --- Spotify ---
    # A chave do Spotify e trocada de tempos em tempos. Se o apt acusar
    # NO_PUBKEY, confira o endereco atual em https://www.spotify.com/download/linux/
    if repo_present "repository.spotify.com"; then
        info "Repositorio do Spotify ja configurado."
    elif fetch_key https://download.spotify.com/debian/pubkey_5384CE82BA52C83A.asc /usr/share/keyrings/spotify.gpg dearmor; then
        info "Adicionando repositorio do Spotify..."
        write_root_file /etc/apt/sources.list.d/spotify.list \
            "deb [signed-by=/usr/share/keyrings/spotify.gpg] https://repository.spotify.com stable non-free"
    else
        warn "Nao foi possivel configurar o repositorio do Spotify."
    fi

    # --- Claude Desktop ---
    if repo_present "downloads.claude.ai/claude-desktop"; then
        info "Repositorio do Claude Desktop ja configurado."
    elif fetch_key https://downloads.claude.ai/claude-desktop/key.asc /usr/share/keyrings/claude-desktop-archive-keyring.asc asc 31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE; then
        info "Adicionando repositorio do Claude Desktop..."
        write_root_file /etc/apt/sources.list.d/claude-desktop.list \
            "deb [arch=amd64,arm64 signed-by=/usr/share/keyrings/claude-desktop-archive-keyring.asc] https://downloads.claude.ai/claude-desktop/apt/stable stable main"
    else
        warn "Nao foi possivel configurar o repositorio do Claude Desktop."
    fi

    # --- Docker (so Debian, porque usa o nome da versao) ---
    if [ "${ID:-}" != debian ]; then
        warn "Docker: repositorio oficial so e configurado em Debian puro. Ignorando."
    elif repo_present "download.docker.com/linux"; then
        info "Repositorio do Docker ja configurado."
    elif fetch_key https://download.docker.com/linux/debian/gpg /etc/apt/keyrings/docker.asc asc; then
        info "Adicionando repositorio do Docker..."
        write_root_file /etc/apt/sources.list.d/docker.sources \
            "Types: deb
URIs: https://download.docker.com/linux/debian
Suites: ${VERSION_CODENAME}
Components: stable
Architectures: ${arch}
Signed-By: /etc/apt/keyrings/docker.asc"
    else
        warn "Nao foi possivel configurar o repositorio do Docker."
    fi
}

if $WITH_THIRDPARTY; then
    info "Configurando repositorios de terceiros..."
    setup_thirdparty_repos
    info "Atualizando lista de pacotes com os novos repositorios..."
    run sudo apt-get update
    apt_install_list packages/apt-thirdparty.txt "apps de terceiros"
else
    info "Apps de terceiros ignorados (use --terceiros: Chrome, VS Code, Spotify, Claude Desktop, Docker)."
fi

# ---------- flatpak ----------
if [ -f packages/flatpak.txt ]; then
    info "Configurando Flathub e apps Flatpak..."
    run sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    while IFS= read -r app; do
        [ -n "$app" ] || continue
        if command -v flatpak >/dev/null 2>&1 && flatpak info "$app" >/dev/null 2>&1; then
            info "$app ja esta instalado."
        else
            run sudo flatpak install -y --noninteractive flathub "$app"
        fi
    done < <(read_list packages/flatpak.txt)
fi

# ---------- configuracoes do GNOME ----------
dconf_load() {
    local path="$1" file="$2"
    if [ ! -s "$file" ]; then
        warn "Arquivo vazio ou ausente: $file"
        return 0
    fi
    if $DRY_RUN; then
        echo "  [teste] dconf load $path < $file"
    else
        dconf load "$path" < "$file"
    fi
}

build_favorites() {
    local item out=""
    local dirs=(
        /usr/share/applications
        /usr/local/share/applications
        "$HOME/.local/share/applications"
        /var/lib/flatpak/exports/share/applications
        "$HOME/.local/share/flatpak/exports/share/applications"
    )
    while IFS= read -r item; do
        [ -n "$item" ] || continue
        local d
        for d in "${dirs[@]}"; do
            if [ -f "$d/$item" ]; then
                out+="'$item', "
                break
            fi
        done
    done < <(tr ',' '\n' < config/favorite-apps.txt | sed -e "s/[][']//g" -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
    if [ -n "$out" ]; then
        echo "[${out%, }]"
    fi
}

if $WITH_GNOME && $IS_GNOME; then
    info "Aplicando configuracoes do GNOME e do Tilix..."
    while read -r dpath dfile; do
        [ -n "$dpath" ] || continue
        dconf_load "$dpath" "config/$dfile"
    done < <(read_list config/dconf-map.txt)

    if [ -s config/enabled-extensions.txt ]; then
        run gsettings set org.gnome.shell enabled-extensions "$(cat config/enabled-extensions.txt)"
    fi

    if [ -s config/favorite-apps.txt ]; then
        FAVS="$(build_favorites)"
        if [ -n "$FAVS" ]; then
            info "Barra de tarefas (so apps instalados): $FAVS"
            run gsettings set org.gnome.shell favorite-apps "$FAVS"
        fi
    fi
elif $WITH_GNOME; then
    warn "GNOME nao detectado nesta sessao; configuracoes visuais ignoradas."
fi

# ---------- dotfiles ----------
install_dotfile() {
    local src="$1" dest="$2"
    if [ ! -f "$src" ]; then
        warn "Nao encontrado: $src"
        return 0
    fi
    if [ -f "$dest" ] && cmp -s "$src" "$dest"; then
        info "$dest ja esta igual."
        return 0
    fi
    if [ -f "$dest" ]; then
        run cp "$dest" "$dest.bak-$(date +%Y%m%d-%H%M%S)"
        info "Backup do arquivo antigo criado ao lado de $dest"
    fi
    run cp "$src" "$dest"
}

info "Copiando dotfiles..."
install_dotfile dotfiles/zshrc "$HOME/.zshrc"
install_dotfile dotfiles/zsh_prompt "$HOME/.zsh_prompt"

if $SET_ZSH; then
    run chsh -s "$(command -v zsh || echo /usr/bin/zsh)"
else
    info "Shell padrao mantido (use --zsh-padrao para trocar para zsh)."
fi

# ---------- extensoes do VS Code ----------
if [ -f packages/vscode-extensions.txt ] && command -v code >/dev/null 2>&1; then
    info "Instalando extensoes do VS Code..."
    INSTALADAS="$(code --list-extensions 2>/dev/null || true)"
    while IFS= read -r ext; do
        [ -n "$ext" ] || continue
        if grep -qixF "$ext" <<<"$INSTALADAS"; then
            continue
        fi
        run code --install-extension "$ext"
    done < <(read_list packages/vscode-extensions.txt)
fi

# ---------- fim ----------
echo
info "Concluido. Log salvo em: $LOG"
if $WITH_THIRDPARTY; then
    warn "Docker: para usar sem sudo, rode 'sudo usermod -aG docker \$USER' (esse grupo equivale a acesso root; decida com consciencia)."
    warn "Docker Desktop, Obsidian e Packet Tracer nao sao instalados por este script (veja o README)."
else
    warn "Apps de terceiros NAO foram instalados. Rode de novo com --terceiros para incluir."
fi
warn "Faca logout e login para o GNOME carregar as extensoes."
warn "Wireshark: para capturar sem root, rode 'sudo dpkg-reconfigure wireshark-common' e entre no grupo 'wireshark'."
$DRY_RUN && warn "Isto foi um teste. Rode sem --dry-run para aplicar de verdade."
exit 0
