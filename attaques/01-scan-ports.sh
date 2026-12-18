#!/usr/bin/env bash
# Reconnaissance : balayage des ports et des versions de la cible. (Reseau du labo uniquement.)
set -euo pipefail
CIBLE="${1:-192.168.56.21}"
case "$CIBLE" in 192.168.56.*) ;; *) echo "Refus : la cible doit etre dans le reseau du labo 192.168.56.0/24."; exit 1;; esac
nmap -sV -T4 -p 1-1024 "$CIBLE"
