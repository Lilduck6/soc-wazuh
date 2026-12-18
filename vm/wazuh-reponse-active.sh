#!/usr/bin/env bash
# A lancer en root sur soc-wazuh : reponse active. Apres une force brute SSH (regles 5712 et 5763),
# l'agent de la cible bloque l'adresse de l'attaquant au pare-feu pendant 60 secondes.
set -euo pipefail
CONF=/var/ossec/etc/ossec.conf
if grep -q 'labo-soc-reponse-active' "$CONF"; then echo "deja en place"; exit 0; fi
python3 - "$CONF" <<'PY'
import sys
chemin = sys.argv[1]
texte = open(chemin, encoding="utf-8").read()
bloc = """
  <!-- labo-soc-reponse-active -->
  <active-response>
    <command>firewall-drop</command>
    <location>local</location>
    <rules_id>5712,5763</rules_id>
    <timeout>60</timeout>
  </active-response>

"""
fin = texte.rstrip().rfind("</ossec_config>")
open(chemin, "w", encoding="utf-8").write(texte[:fin] + bloc + texte[fin:])
PY
systemctl restart wazuh-manager
sleep 5
systemctl is-active wazuh-manager
