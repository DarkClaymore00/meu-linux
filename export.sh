#!/usr/bin/env bash
# Creditos: setup inspirado no projeto script-installation de @rodrigodinizedubr (https://github.com/rodrigodinizedubr/script-installation)
# export.sh - fotografa as configuracoes desta maquina para dentro do projeto
set -euo pipefail

cd "$(dirname "$0")"
mkdir -p config packages dotfiles

# Filtro aplicado a tudo que vem do dconf:
#  - /home/                 caminhos pessoais (ex.: papel de parede)
#  - overridden-settings=   estado interno do Tiling Assistant, nao e configuracao
FILTRO='/home/|^overridden-settings='

# Cada area exportada vira um arquivo em config/ e uma linha em
# config/dconf-map.txt (caminho + arquivo), que o install.sh le.
: > config/dconf-map.txt
export_dconf() {
    local path="$1" file="$2"
    dconf dump "$path" | grep -vE "$FILTRO" > "config/$file" || true
    echo "$path $file" >> config/dconf-map.txt
}

echo "[1/5] Salvando configuracoes do GNOME..."
export_dconf /org/gnome/shell/extensions/ extensions.dconf
export_dconf /com/gexperts/Tilix/ tilix.dconf
export_dconf /org/gnome/desktop/interface/ interface.dconf
export_dconf /org/gnome/desktop/wm/preferences/ wm-preferences.dconf
export_dconf /org/gnome/desktop/app-folders/ app-folders.dconf

# Ordem dos apps na grade de aplicativos (guardada como uma unica chave)
LAYOUT="$(dconf read /org/gnome/shell/app-picker-layout || true)"
if [ -n "$LAYOUT" ]; then
    printf '[/]\napp-picker-layout=%s\n' "$LAYOUT" | grep -vE "$FILTRO" > config/app-picker.dconf || true
    echo "/org/gnome/shell/ app-picker.dconf" >> config/dconf-map.txt
fi

# Atalho personalizado: so a secao do Tilix (Ctrl+T). As outras entradas
# (custom0 e flameshot) nao estao ativas na lista de atalhos e ficam de fora.
dconf dump /org/gnome/settings-daemon/plugins/media-keys/ \
    | awk '/^\[/ {p = ($0 == "[/]" || $0 == "[custom-keybindings/tilix]")} p' \
    | grep -vE "$FILTRO" > config/atalhos.dconf || true
if [ -s config/atalhos.dconf ]; then
    echo "/org/gnome/settings-daemon/plugins/media-keys/ atalhos.dconf" >> config/dconf-map.txt
fi

gsettings get org.gnome.shell favorite-apps > config/favorite-apps.txt
gsettings get org.gnome.shell enabled-extensions > config/enabled-extensions.txt

echo "[2/5] Salvando listas de pacotes..."
apt-mark showmanual > packages/apt-manual-raw.txt
flatpak list --app --columns=application > packages/flatpak.txt
ls /etc/apt/sources.list.d/ > packages/repos-extras.txt
if command -v code >/dev/null 2>&1; then
    code --list-extensions > packages/vscode-extensions-raw.txt
fi

echo "[3/5] Copiando dotfiles..."
cp ~/.zshrc dotfiles/zshrc
cp ~/.zsh_prompt dotfiles/zsh_prompt

echo "[4/5] Procurando dados pessoais..."
if grep -rniE "/home/|token|secret|passw|api[_-]?key" config dotfiles; then
    echo "ATENCAO: revise as linhas acima antes de publicar."
else
    echo "Nada suspeito encontrado."
fi

echo "[5/5] Resumo:"
echo "  areas do dconf exportadas: $(wc -l < config/dconf-map.txt)"
echo "  extensoes do VS Code (lista bruta): $(wc -l < packages/vscode-extensions-raw.txt 2>/dev/null || echo 0)"
