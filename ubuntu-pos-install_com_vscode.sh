#!/bin/bash
# Script de Pós-Instalação Ubuntu 22.04 - Organizado
# shellcheck disable=SC1091,SC2002,SC2103,SC2164,SC2162,SC2181

# [ETAPA 1] - Validações Iniciais e Dependências Base
# ------------------------------------------------------------------------------
# Impedir execução como Root
if [ "$(id -u)" -eq 0 ]; then
    echo "Erro: Não execute este script com sudo direto. O script pedirá senha quando necessário."
    exit 1
fi

# Silenciar os avisos do Python
export PYTHONWARNINGS=ignore

# Lock file - Evita execução duplicada
LOCKFILE="/tmp/pos_install.lock"
if [ -e "$LOCKFILE" ]; then
    echo "O script já está em execução ou foi interrompido incorretamente."
    exit 1
fi
touch "$LOCKFILE"
trap 'rm -f "$LOCKFILE"' EXIT # Garante que o arquivo suma ao sair

# Verificação de Conexão com a Internet
echo "Verificando conexão com a internet..."
if ! ping -c 1 8.8.8.8 &>/dev/null; then
    echo "Sem conexão com a internet. Verifique sua rede e tente novamente."
    exit 1
fi
if ! ping -c 1 google.com &>/dev/null; then
    echo "Não pôde resolver nomes. Verifique sua rede e tente novamente."
    exit 1
fi

source /etc/lsb-release
sudo apt update -qq

echo "Iniciando configurações de base e segurança..."

# Pacotes essenciais para gerenciar repositórios e conexões seguras
# - apt-transport-https/ca-certificates: Suporte a download seguro
# - software-properties-common: Gerenciamento de PPAs
# - dirmngr/gnupg: Gerenciamento de chaves de segurança
sudo apt -y install curl apt-transport-https ca-certificates software-properties-common dirmngr

# Configuração do GPG Agent
sudo mkdir -m 700 -p /root/.gnupg
gpgconf --kill gpg-agent
gpgconf --launch gpg-agent

# Ajustes de sistema: Desativar avisos de upgrade e limpar referências de CD-ROM
sudo sed -i 's/^Prompt=.*/Prompt=never/' /etc/update-manager/release-upgrades
sudo sed -i.bak '/^deb cdrom:/s/^/#/' /etc/apt/sources.list

# [ETAPA 2] - Adicionando Repositórios Externos (Chaves GPG e Listas)
# ------------------------------------------------------------------------------
echo "Adicionando repositórios externos (Browsers, Dev Tools, Remote Desktop)..."

# Função simples para adicionar chaves e repositórios (Reduz repetição no script)
# AnyDesk
curl -fsSL https://keys.anydesk.com/repos/DEB-GPG-KEY | sudo gpg --dearmor -o /etc/apt/trusted.gpg.d/anydesk.gpg
echo "deb http://deb.anydesk.com/ all main" | sudo tee /etc/apt/sources.list.d/anydesk-stable.list > /dev/null

# Team Viewer
curl -fSsL https://linux.teamviewer.com/pubkey/currentkey.asc | sudo gpg --dearmor | sudo tee /usr/share/keyrings/teamview.gpg > /dev/null
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/teamview.gpg] http://linux.teamviewer.com/deb stable main" | sudo tee /etc/apt/sources.list.d/teamviewer.list > /dev/null

# Vivaldi
curl -fSsL https://repo.vivaldi.com/archive/linux_signing_key.pub | sudo gpg --dearmor -o /usr/share/keyrings/vivaldi.gpg
echo -e 'deb [arch=amd64 signed-by=/usr/share/keyrings/vivaldi.gpg] https://repo.vivaldi.com/archive/deb/ stable main' | sudo tee /etc/apt/sources.list.d/vivaldi.list > /dev/null

# Opera
curl -fsSL https://deb.opera.com/archive.key | sudo gpg --dearmor -o /usr/share/keyrings/opera.gpg
echo -e 'deb [arch=amd64 signed-by=/usr/share/keyrings/opera.gpg] https://deb.opera.com/opera-stable/ stable non-free' | sudo tee /etc/apt/sources.list.d/opera.list > /dev/null

# Google Chrome
curl -fSsL https://dl.google.com/linux/linux_signing_key.pub | sudo gpg --dearmor -o /usr/share/keyrings/google-chrome.gpg
echo 'deb [arch=amd64 signed-by=/usr/share/keyrings/google-chrome.gpg] http://dl.google.com/linux/chrome/deb/ stable main' | sudo tee /etc/apt/sources.list.d/google-chrome.list > /dev/null

# Microsoft Edge & VSCode
curl -fsSL https://packages.microsoft.com/keys/microsoft.asc | sudo gpg --dearmor -o /etc/apt/trusted.gpg.d/packages.microsoft.gpg
echo "deb [arch=amd64] https://packages.microsoft.com/repos/edge stable main" | sudo tee /etc/apt/sources.list.d/microsoft-edge.list
echo "deb [arch=amd64] https://packages.microsoft.com/repos/code stable main" | sudo tee /etc/apt/sources.list.d/vscode.list > /dev/null

# VSCodium (Telemetria-free VSCode)
curl -fSsL https://gitlab.com/paulcarroty/vscodium-deb-rpm-repo/raw/master/pub.gpg | sudo gpg --dearmor -o /usr/share/keyrings/vscodium.gpg
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/vscodium.gpg] https://download.vscodium.com/debs vscodium main" | sudo tee /etc/apt/sources.list.d/vscodium.list > /dev/null

# DBeaver
curl -fsSL https://dbeaver.io/debs/dbeaver.gpg.key | sudo gpg --dearmor -o /etc/apt/trusted.gpg.d/dbeaver.gpg
echo "deb [arch=amd64] https://dbeaver.io/debs/dbeaver-ce /" | sudo tee /etc/apt/sources.list.d/dbeaver.list > /dev/null

# OpenFortiGUI App
# https://hadler.me/linux/openfortigui/ https://apt.iteas.at/
# sudo apt-key adv --recv-keys --keyserver keyserver.ubuntu.com 23CAE45582EB0928
gpg -k && sudo -S gpg --no-default-keyring --keyring /usr/share/keyrings/iteas-keyring.gpg --keyserver hkp://keyserver.ubuntu.com:80 --recv-keys 23CAE45582EB0928
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/iteas-keyring.gpg] https://apt.iteas.at/iteas ""$DISTRIB_CODENAME"" main" | sudo tee /etc/apt/sources.list.d/iteas.list >> /dev/null

# NodeJS (Nodesource 22.x)
curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -

# Atualiza após adicionar novos repositórios
sudo apt update


# [ETAPA 3] - Instalação de Aplicativos via APT
# ------------------------------------------------------------------------------
echo "Instalando pacotes nativos..."

# Desenvolvimento & Terminal
# - git/make: Compilação e controle de versão
# - jq/shfmt/shellcheck: Ferramentas para manipulação de JSON e scripts
sudo apt -y install git make jq shfmt shellcheck curl openssh-server sshpass

# Linguagens e Runtimes (NodeJS, Java)
sudo apt -y install nodejs default-jdk

# Dependências para outros pacotes
sudo apt -y install mtools freerdp2-x11

# Compactadores
sudo apt -y install p7zip-full p7zip-rar rar unrar

# Navegadores e Ferramentas de Acesso Remoto
sudo apt -y install chromium-browser rustdesk # anydesk (Retirado, terá que instalar a versão antiga, 6, manualmente)
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y teamviewer -o Dpkg::Options::="--force-confold"

# Utilitários de Interface e Nautilus
# - dconf-editor: Configurações avançadas de GNOME
# - meld: ferramenta gr�fica para diff e merge de arquivos
# - nautilus-admin: Abrir pastas como root pelo gerenciador de arquivos
sudo apt -y install dconf-editor python3-nautilus gtkhash meld
# Retirado: nautilus-admin nautilus-image-converter

# --- VSCode/VSCodium ---

# Instalação VSCode e restauração de backup de extensões
sudo apt -y install code
# Instalação VSCodium e restauração de backup de extensões
# sudo apt -y install codium

# Backup de extensões e configurações
# mkdir -p "$HOME/.config/VSCodium/User"
# curl -JLk -o /tmp/vscodium_backup.tar.gz "https://github.com/elppans/vscodeum/raw/refs/heads/main/vscodium_backup/vscodium_backup_20250226_170128.tar.gz"
# tar -xzf /tmp/vscodium_backup.tar.gz -C "$HOME"/.config/VSCodium/User/

# Instala extensões listadas no backup
# xargs -L 1 codium --install-extension < "$HOME/.config/VSCodium/User/extensions_list.txt"
curl -JLk -o /usr/local/bin/vscodeum-extensions "https://raw.githubusercontent.com/elppans/vscodeum/refs/heads/main/usr/local/bin/vscodeum-extensions"
sudo chmod +x /usr/local/bin/vscodeum-extensions
# curl -JLk -o /tmp/vscodium_extensions.txt "https://raw.githubusercontent.com/elppans/vscodeum-ext/refs/heads/main/vscodium_extensions.txt"
# /usr/local/bin/vscodeum-extensions import /tmp/vscodium_extensions.txt

# Gerenciador de banco de dados
sudo apt -y install dbeaver-ce # Retornado. esta versão está melhor que o do Flatpak

# VPN openFortiGUI
sudo apt -y install openfortigui

# Editor de texto kate
# sudo apt -y install kate # Movido para sessão Flatpak

# Suporte a VPN via Network Manager
sudo apt -y install network-manager-fortisslvpn-gnome \
network-manager-gnome \
network-manager-iodine-gnome \
network-manager-l2tp-gnome \
network-manager-openconnect-gnome \
network-manager-openvpn-gnome \
network-manager-pptp-gnome \
network-manager-ssh-gnome \
network-manager-sstp-gnome \
network-manager-vpnc-gnome

# [ETAPA 4] - Flatpak e Snap
# ------------------------------------------------------------------------------
echo "Configurando Flatpak e Snap..."

# Flatpak e Repositório Flathub
sudo apt -y install flatpak
sudo flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
sudo flatpak install -y flathub com.rtosta.zapzap
sudo flatpak install -y flathub com.github.marktext.marktext
# sudo flatpak install -y flathub org.kde.kate # Com VSCode, o Kate não é mais necessário
# sudo flatpak install -y flathub io.dbeaver.DBeaverCommunity # Versão apt é melhor

# --- INSTALAÇÃO DO WINE VIA FLATPAK ---

# RECOMENDADO: Versão 11.0 com tecnologia WOW64. 
# Permite rodar apps de 32 bits em sistema 64 bits sem instalar bibliotecas i386 extras no Ubuntu.
sudo flatpak install flathub org.winehq.Wine//wow64-25.08 -y

# ALTERNATIVO: Versão 11.0 Estável Tradicional. 
# Exige que o sistema tenha bibliotecas de 32 bits instaladas para rodar programas Windows de 32 bits.
# flatpak install flathub org.winehq.Wine//stable-25.08 -y

echo -e '#!/bin/bash\n/usr/bin/flatpak run org.winehq.Wine $@\n' | sudo tee /usr/local/bin/wine &>/dev/null
echo -e '#!/bin/bash\n/usr/bin/flatpak run --command=winetricks org.winehq.Wine $@\n' | sudo tee /usr/local/bin/winetricks &>/dev/null
sudo chmod +x /usr/local/bin/wine /usr/local/bin/winetricks

# Snap (Apps clássicos e editores)
# sudo snap install marktext # Movido para sessão Flatpak
sudo snap install prettier --beta
# sudo snap install kate --classic


# [ETAPA 5] - Customizações (Templates e Nautilus Actions)
# ------------------------------------------------------------------------------
echo "Aplicando customizações de usuário..."

# Modelos de arquivos (Templates para o menu 'Novo Documento')
git clone https://github.com/elppans/ubuntu_file_templates.git /tmp/ubuntu_file_templates
cp -a /tmp/ubuntu_file_templates/. "$(xdg-user-dir TEMPLATES)"

# Extensões em python para o Nautilus (Dependência: nautilus-python)
git clone https://github.com/elppans/nautilus-extensions-py.git /tmp/nautilus-extensions-py
sudo cp -a /tmp/nautilus-extensions-py/*.py /usr/share/nautilus-python/extensions

# Action Scripts para conversão de imagens
#git clone https://github.com/elppans/el-images.git /tmp/imagens
#cd /tmp/imagens
#./install.sh

# Actions for Nautilus (Menu de contexto personalizado) 	=	 RETIRADO, NÃO USO MAIS
# cd /tmp && git clone https://github.com/elppans/actions-for-nautilus.git
# cd actions-for-nautilus && sudo make install_global
# mkdir -p "$HOME"/.local/share/actions-for-nautilus "$HOME"/.local/share/applications
# cp -rf /usr/share/actions-for-nautilus-configurator/sample-config.json "$HOME"/.local/share/actions-for-nautilus/config.json
# cp -rf /usr/share/applications/actions-for-nautilus-configurator.desktop "$HOME"/.local/share/applications
# echo "NoDisplay=true" >> ~/.local/share/applications/actions-for-nautilus-configurator.desktop

echo "Fechando o nautilus..."
nautilus -q &>/dev/null

# Ajustes de configurações via dconf

# Configurações do Nautilus
# Ativa a opção para mostrar a criação de links e exclusão permanente no Nautilus
dconf write /org/gnome/nautilus/preferences/show-create-link true
# dconf write /org/gnome/nautilus/preferences/show-delete-permanently true = RETIRADO/DESATIVADO

# Ajustes de configurações via gsettings

# Configurações gerais do Gnome
gsettings set org.gnome.desktop.sound allow-volume-above-100-percent true
gsettings set org.gnome.desktop.interface clock-show-weekday true
gsettings set org.gnome.desktop.interface clock-show-seconds true
gsettings set org.gnome.desktop.interface show-battery-percentage true
gsettings set org.gnome.shell.weather automatic-location true

# Ajustes de configurações de terceiros

# Desativando aviso de update do DBeaver, apt/snap/flatpak
mkdir -p "$HOME"/.local/share/DBeaverData/workspace6/.metadata/.plugins/org.eclipse.core.runtime/.settings/
mkdir -p "$HOME"/.var/app/io.dbeaver.DBeaverCommunity/data/DBeaverData/workspace6/.metadata/.plugins/org.eclipse.core.runtime/.settings/
mkdir -p "$HOME"/snap/dbeaver-ce/current/.local/share/DBeaverData/workspace6/.metadata/.plugins/org.eclipse.core.runtime/.settings/
# sed -i 's/ui.auto.update.check=true/ui.auto.update.check=false/g' "$HOME"/.local/share/DBeaverData/workspace6/.metadata/.plugins/org.eclipse.core.runtime/.settings/org.jkiss.dbeaver.core.prefs
# sed -i 's/ui.auto.update.check=true/ui.auto.update.check=false/g' "$HOME"/.var/app/io.dbeaver.DBeaverCommunity/data/DBeaverData/workspace6/.metadata/.plugins/org.eclipse.core.runtime/.settings/org.jkiss.dbeaver.core.prefs
# sed -i 's/ui.auto.update.check=true/ui.auto.update.check=false/g' "$HOME"/snap/dbeaver-ce/current/.local/share/DBeaverData/workspace6/.metadata/.plugins/org.eclipse.core.runtime/.settings/org.jkiss.dbeaver.core.prefs
echo "ui.auto.update.check=false" | tee -a "$HOME"/.local/share/DBeaverData/workspace6/.metadata/.plugins/org.eclipse.core.runtime/.settings/org.jkiss.dbeaver.core.prefs
echo "ui.auto.update.check=false" | tee -a "$HOME"/.var/app/io.dbeaver.DBeaverCommunity/data/DBeaverData/workspace6/.metadata/.plugins/org.eclipse.core.runtime/.settings/org.jkiss.dbeaver.core.prefs
echo "ui.auto.update.check=false" | tee -a "$HOME"/snap/dbeaver-ce/current/.local/share/DBeaverData/workspace6/.metadata/.plugins/org.eclipse.core.runtime/.settings/org.jkiss.dbeaver.core.prefs

# [ETAPA 6] - Finalização do Sistema
# ------------------------------------------------------------------------------
echo "Limpando o sistema e atualizando pacotes finais..."

# Remove jogos inúteis instalados por padrão
sudo apt -y remove gnome-sudoku gnome-mahjongg gnome-mines aisleriot \
nautilus-extension-gnome-terminal

# Atualização geral
sudo apt -y upgrade
sudo snap refresh

# Limpeza de pacotes Flatpak

# autoremove: remove runtimes e extensões sem uso.
flatpak uninstall --unused -y

# clean / autoclean: não há comando específico, mas dá para limpar temporários e objetos órfãos.
sudo rm -rf /var/tmp/flatpak-cache-*
sudo flatpak repair
flatpak repair --user

# Flatpak: dados de apps que já foram desinstalados
flatpak uninstall --delete-data

# Limpeza de pacotes Snap

# autoremove: o mais próximo é remover as revisões antigas (desativadas).
LANG=C snap list --all | awk '/disabled/{print $1, $3}' |
while read -r nome rev; do
    sudo snap remove "$nome" --revision="$rev"
done

# clean: apaga o cache de downloads.
sudo sh -c 'rm -rf /var/lib/snapd/cache/*'

# autoclean: não há equivalente. Você pode reduzir o acúmulo limitando as revisões guardadas (o mínimo é 2).
sudo snap set system refresh.retain=2

# apaga todos os snapshots, sem pedir confirmação:
snap saved | awk '$1 ~ /^[0-9]+$/ {print $1}' | sort -u |
while read -r id; do
    sudo snap forget "$id"
done

# Limpeza de cache
sudo apt -y autoremove
sudo apt clean
sudo apt autoclean

echo -e '\n\n'
for i in $(seq 5 -1 1) ; do echo -ne "Concluído! O sistema será reiniciado em $i Segundos.\r" ; sleep 1 ; done
echo
sudo reboot


# USAR ESTES
# https://github.com/elppans/archlinux-meta/blob/main/custom/git_nautilus-scripts.sh
# https://github.com/elppans/archlinux-meta/blob/main/custom/git_templates.sh
# https://raw.githubusercontent.com/elppans/nautilus-baobab/refs/heads/main/usr/share/nautilus-python/extensions/nautilus-baobab.py
# https://github.com/elppans/vscodeum

