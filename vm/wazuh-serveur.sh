#!/usr/bin/env bash
# A lancer en root sur soc-wazuh : installe Wazuh (serveur + indexeur + tableau de bord) sur la machine.
# Resultat : https://192.168.56.20 (utilisateur admin) ; mots de passe dans /root/wazuh-passwords.txt
set -euo pipefail
VERSION_SERIE="${1:-4.14}"

# L'installation automatique d'Ubuntu n'utilise que la moitie du disque : on prend tout (l'indexeur grossit).
lvextend -l +100%FREE -r /dev/mapper/ubuntu--vg-ubuntu--lv || true
df -h / | tail -1

cd /root
curl -fsSLO "https://packages.wazuh.com/${VERSION_SERIE}/wazuh-install.sh"
# -a : tout sur une seule machine ; -i : ignore le test de materiel (labo avec peu de memoire).
bash wazuh-install.sh -a -i 2>&1 | tee /root/wazuh-install.log

tar -O -xf wazuh-install-files.tar wazuh-install-files/wazuh-passwords.txt > /root/wazuh-passwords.txt
chmod 600 /root/wazuh-passwords.txt /root/wazuh-install-files.tar
/var/ossec/bin/wazuh-control info | grep -E 'WAZUH_VERSION'
