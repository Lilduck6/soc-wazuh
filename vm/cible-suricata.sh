#!/usr/bin/env bash
# A lancer en root sur soc-cible : installe Suricata (detection d'intrusion reseau) sur la carte du labo,
# charge les regles Emerging Threats Open + 3 regles ecrites pour le labo, et envoie le journal a l'agent Wazuh.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
INTERFACE="${1:-lab}"
RESEAU="${2:-192.168.56.0/24}"

apt-get install -y suricata jq
CONF=/etc/suricata/suricata.yaml

# 1. Interface ecoutee, reseau protege, controle des sommes de controle (faux positifs dans une VM).
sed -i "0,/^\(\s*- interface:\).*/s||\1 ${INTERFACE}|" "$CONF"   # seulement la premiere (AF_PACKET), pas l'entree "default"
sed -i "0,/^\s*HOME_NET:.*/s||    HOME_NET: \"[${RESEAU}]\"|" "$CONF"
sed -i "s|checksum-checks: auto|checksum-checks: no|" "$CONF" || true
grep -n 'interface:' "$CONF" | head -3

# 2. Trois regles du labo, avec identifiants hors plage officielle (9000000+).
mkdir -p /var/lib/suricata/rules
cat > /var/lib/suricata/rules/local.rules <<'REGLES'
alert tcp any any -> $HOME_NET 22 (msg:"LABO SSH rafale de connexions (force brute probable)"; flow:to_server; flags:S; threshold:type threshold, track by_src, count 8, seconds 20; classtype:attempted-recon; sid:9000001; rev:1;)
alert http any any -> $HOME_NET any (msg:"LABO acces a un shell web (shell.php)"; flow:established,to_server; http.uri; content:"shell.php"; nocase; classtype:web-application-attack; sid:9000002; rev:1;)
alert http any any -> $HOME_NET any (msg:"LABO injection SQL UNION SELECT dans l'URL"; flow:established,to_server; http.uri; content:"union"; nocase; content:"select"; nocase; distance:0; classtype:web-application-attack; sid:9000003; rev:1;)
REGLES
if ! grep -q 'local.rules' "$CONF"; then
  sed -i '0,/^rule-files:/s##rule-files:\n  - local.rules#' "$CONF"
fi

# 3. Regles Emerging Threats Open, puis controle de la configuration.
suricata-update --no-test 2>&1 | tail -5
suricata -T -c "$CONF" -v 2>&1 | tail -3

# 4. L'agent Wazuh lit le journal eve.json de Suricata (Wazuh sait deja l'interpreter).
OSSEC=/var/ossec/etc/ossec.conf
if [ -f "$OSSEC" ] && ! grep -q 'suricata/eve.json' "$OSSEC"; then
  # Le fichier a deux sections </ossec_config> : on ne complete que la derniere.
  python3 - "$OSSEC" <<'PY'
import sys
chemin = sys.argv[1]
texte = open(chemin, encoding="utf-8").read()
bloc = """  <localfile>
    <log_format>json</log_format>
    <location>/var/log/suricata/eve.json</location>
  </localfile>
"""
fin = texte.rstrip().rfind("</ossec_config>")
open(chemin, "w", encoding="utf-8").write(texte[:fin] + bloc + texte[fin:])
PY
  systemctl restart wazuh-agent || true
fi

systemctl enable --now suricata
sleep 8
systemctl is-active suricata
