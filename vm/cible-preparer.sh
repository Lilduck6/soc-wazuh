#!/usr/bin/env bash
# A lancer en root sur soc-cible : en fait une cible VOLONTAIREMENT exposee (labo isole) et y installe l'agent Wazuh.
# Usage : cible-preparer.sh <adresse du serveur Wazuh> <version de l'agent, comme celle du serveur : 4.14.x>
set -euo pipefail
MANAGER="${1:?adresse du serveur Wazuh}"
VERSION="${2:?version de l agent, ex. 4.14.1}"
export DEBIAN_FRONTEND=noninteractive

apt-get update -y
apt-get install -y apache2 curl gnupg iptables

# Cible : Apache + connexion SSH par mot de passe (c'est ce que l'attaque de force brute visera).
printf 'PasswordAuthentication yes\n' > /etc/ssh/sshd_config.d/10-cible-labo.conf
systemctl reload ssh
id demo >/dev/null 2>&1 || useradd -m -s /bin/bash demo
echo 'demo:demo2026' | chpasswd          # mot de passe faible exprès : c'est un piège de labo, sur un reseau prive

# Agent Wazuh, exactement a la version du serveur (un agent plus recent que le serveur est refuse).
curl -fsS https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --dearmor -o /usr/share/keyrings/wazuh.gpg
echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" > /etc/apt/sources.list.d/wazuh.list
apt-get update -y
WAZUH_MANAGER="$MANAGER" WAZUH_AGENT_NAME="cible" apt-get install -y "wazuh-agent=${VERSION}-1"

# Surveillance en temps reel des fichiers sensibles (en plus des reglages par defaut).
CONF=/var/ossec/etc/ossec.conf
if ! grep -q 'realtime="yes">/var/www' "$CONF"; then
  sed -i '0,/<syscheck>/s##<syscheck>\n    <directories realtime="yes" check_all="yes">/etc/ssh,/var/www/html</directories>#' "$CONF"
fi
systemctl daemon-reload
systemctl enable --now wazuh-agent
sleep 5
systemctl is-active wazuh-agent
