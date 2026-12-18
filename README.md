# Labo SOC : Wazuh + Suricata

Un petit centre de supervision de la sécurité (SOC) monté sur deux machines virtuelles isolées. Je lance de vraies attaques contre une cible, je vérifie qu'elles sont **détectées**, **corrélées** puis **bloquées** automatiquement, et je sais lire les alertes.

> Projet personnel d'apprentissage (Bachelor administrateur d'infrastructure sécurisée, IPSSI). Ce n'est pas un SOC de production : c'est la preuve que je sais monter la chaîne détection, alerte et réaction.

## Architecture

```
  WSL Ubuntu (attaquant)            réseau hôte seul 192.168.56.0/24
  nmap · hydra · curl  ───────────────────────────────┐
                                                      ▼
   soc-wazuh  192.168.56.20  ◄──── agent ────  soc-cible  192.168.56.21
   Wazuh 4.14 (serveur,                         Apache · SSH (faible exprès)
   indexeur, tableau de bord)                   Suricata 8 · agent Wazuh
```

- **soc-wazuh** : Wazuh « tout en un » (serveur, indexeur, tableau de bord).
- **soc-cible** : cible volontairement vulnérable, avec **Suricata 8** (règles Emerging Threats Open, 53 753 signatures, plus 3 règles écrites pour le labo) dont le journal `eve.json` est lu par l'agent Wazuh. Surveillance de l'intégrité des fichiers (`/etc/ssh`, `/var/www/html`).
- **Attaquant** : le WSL du PC. Les scripts de `attaques/` **refusent toute cible hors `192.168.56.0/24`**.
- Les deux VM s'installent sans clavier (autoinstall Ubuntu 26.04) et n'acceptent que des clés SSH.

## Les quatre attaques

| Script | Attaque | Ce qui a été détecté |
|---|---|---|
| `01-scan-ports.sh` | Balayage de ports (nmap) | Suricata : « Possible Nmap User-Agent » |
| `02-force-brute-ssh.sh` | Force brute SSH (hydra) | règle Wazuh 5763 (niveau 10), puis **blocage automatique** de l'attaquant au pare-feu (651), déblocage 60 s plus tard (652) |
| `03-attaques-web.sh` | Injection SQL, XSS, `../../etc/passwd`, user-agents d'outils | règles web de Wazuh et Suricata sur les mêmes requêtes |
| `04-apres-intrusion.sh` | Création d'un compte sudo, dépôt puis suppression d'un `shell.php` | création d'utilisateur (5902), ajout au groupe sudo (2947), fichier ajouté et supprimé (554, 553) |

Résultat : **20 détections différentes, 93 alertes utiles, 11 techniques MITRE ATT&CK** (T1110, T1190, T1136, T1548…). Le compte rendu complet, généré depuis les vraies alertes, est dans [`rapport/index.html`](rapport/index.html).

## Reproduire

Prérequis : Windows, VirtualBox 7, une ISO Ubuntu Server, un WSL avec `nmap` et `hydra`. Environ 8,5 Go de RAM et 40 Go de disque.

```powershell
hote\1-creer-vms.ps1 -IsoUbuntu <chemin de l'ISO>   # crée les deux VM
hote\2-installer-ubuntu.ps1                         # installation automatique
```

Puis, dans les VM : `vm/wazuh-serveur.sh` (serveur), `vm/cible-preparer.sh <ip du serveur> <version>` (agent), `vm/cible-suricata.sh`, `vm/wazuh-reponse-active.sh`, et enfin les scripts de `attaques/` depuis le WSL.

Les clés SSH et les mots de passe générés restent hors du dépôt (`.cle/`, `.secrets/`).

## Limites assumées

- Cible volontairement vulnérable (compte `demo` au mot de passe faible, SSH par mot de passe) : c'est un piège de labo, sur un réseau privé à l'hôte.
- L'attaquant apparaît avec l'adresse de mon PC, donc le blocage coupe aussi mon administration pendant 60 s.
- La détection de vulnérabilités de Wazuh est désactivée : sa base de CVE (~11 Go plus autant de fichiers temporaires) ne tient pas dans le disque de la VM.
- À ne lancer que sur son propre labo : ne visez jamais un système qui ne vous appartient pas.

## Suite possible

Agent Wazuh sur Windows, règles de détection supplémentaires liées à MITRE ATT&CK, liaison avec la supervision Zabbix.
