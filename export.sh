#!/usr/bin/env bash
# export.sh - fotografa as configuracoes desta maquina para dentro do projeto 
set -euo pipefail

cd "$(dirname "$0")"
mkdir -p config packages dotfiles 

echo "[1/4] Salvando configuracoes do GNOME..."
dconf dump /org/gnome/shell/extensions/ | grep -v "/home/" > config/extensions.dconf
dconf dump /com/gexperts/Tilix/ > config/tilix.dconf
gsettings get org.gnome.shell favorite-apps > config/favorite-apps.txt
gsettings get org.gnome.shell enabled-extensions > config/enabled-extensions.txt

echo "[2/4] Salvando listas de pacotes..."
apt-mark showmanual > packages/apt-manual-raw.txt
flatpak list --app --columns=application > packages/flatpak.txt
ls /etc/apt/sources.list.d/ > packages/repos-extras.txt

echo "[3/4] Copiando dotfiles..."
cp ~/.zshrc dotfiles/zshrc
cp ~/.zsh_prompt dotfiles/zsh_prompt

echo "[4/4] Procurando dados pessoais..."
if grep -rniE "/home/|token|secret|passw|api[_-]?key" config dotfiles; then
	echo "ATENCAO: revise as linhas acima antes de publicar."
else
	echo "Nada suspeito encontrado."
fi
