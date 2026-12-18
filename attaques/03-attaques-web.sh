#!/usr/bin/env bash
# Requetes web typiques d'une attaque : injection SQL, XSS, parcours de dossiers, outils d'attaque connus.
# Attendu dans Wazuh : regles web (31101 a 31171 : injection SQL, XSS, scanners d'attaque).
set -euo pipefail
CIBLE="${1:-192.168.56.21}"
case "$CIBLE" in 192.168.56.*) ;; *) echo "Refus : la cible doit etre dans le reseau du labo 192.168.56.0/24."; exit 1;; esac
U="http://$CIBLE"
req() { curl -s -o /dev/null -w "%{http_code}  $1\n" "${@:2}"; }
req "injection SQL"        -G "$U/index.html" --data-urlencode "id=1' OR '1'='1' --"
req "injection SQL UNION"  -G "$U/index.html" --data-urlencode "id=1 UNION SELECT username,password FROM users"
req "XSS"                  -G "$U/index.html" --data-urlencode "q=<script>alert(document.cookie)</script>"
req "parcours de dossiers" --path-as-is "$U/../../../../etc/passwd"
req "inclusion de fichier" -G "$U/index.php" --data-urlencode "page=../../../../etc/passwd"
req "sqlmap (agent)"       -A "sqlmap/1.8#stable (https://sqlmap.org)" "$U/index.html?id=1"
req "nikto (agent)"        -A "Mozilla/5.00 (Nikto/2.5.0) (Evasions:None) (Test:001)" "$U/"
for chemin in /admin /phpmyadmin /wp-login.php /.env /.git/config /backup.zip; do
  req "sondage $chemin" "$U$chemin"
done
