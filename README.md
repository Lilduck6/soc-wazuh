<p align="center">
  <img src="design/banniere.png" width="100%" alt="Wazuh + Suricata : de vraies attaques, détectées puis bloquées automatiquement, sur deux machines virtuelles isolées">
</p>

<p align="center">
  <img alt="Wazuh 4.14" src="https://img.shields.io/badge/Wazuh-4.14-4ee0a1?style=flat-square&labelColor=0a1220">
  <img alt="Suricata 8" src="https://img.shields.io/badge/Suricata-8-4ee0a1?style=flat-square&labelColor=0a1220">
  <img alt="MITRE ATT&CK" src="https://img.shields.io/badge/MITRE-ATT%26CK-ff7a6b?style=flat-square&labelColor=0a1220">
  <img alt="VirtualBox" src="https://img.shields.io/badge/VirtualBox-7-7cb7ff?style=flat-square&labelColor=0a1220">
  <img alt="Ubuntu 26.04" src="https://img.shields.io/badge/Ubuntu-26.04-7cb7ff?style=flat-square&labelColor=0a1220">
</p>

Un petit centre de supervision de la sécurité (SOC), monté sur deux machines virtuelles isolées. Je lance de vraies attaques contre une cible, je vérifie qu'elles sont **détectées**, **corrélées** puis **bloquées** automatiquement, et je sais lire les alertes.

> Projet personnel d'apprentissage, réalisé pendant mon Bachelor administrateur d'infrastructure sécurisée (IPSSI). Ce n'est pas un SOC de production : c'est la preuve que je sais monter la chaîne détection, alerte et réaction.

<table align="center">
  <tr>
    <td align="center"><b>93</b><br><sub>alertes utiles</sub></td>
    <td align="center"><b>20</b><br><sub>détections différentes</sub></td>
    <td align="center"><b>11</b><br><sub>techniques MITRE ATT&CK</sub></td>
    <td align="center"><b>60 s</b><br><sub>blocage automatique</sub></td>
  </tr>
</table>

## Architecture

<img src="design/architecture.png" width="100%" alt="L'attaquant lance quatre attaques contre soc-cible (Apache, SSH, Suricata, agent Wazuh) ; l'agent envoie journaux et événements à soc-wazuh (serveur, indexeur, tableau de bord) ; la réponse active bloque l'attaquant pendant 60 secondes">

- **soc-wazuh** : Wazuh « tout en un » (serveur, indexeur, tableau de bord).
- **soc-cible** : cible volontairement vulnérable, avec **Suricata 8** (règles Emerging Threats Open : 53 753 signatures, plus 3 règles écrites pour le labo) dont le journal `eve.json` est lu par l'agent Wazuh. Surveillance de l'intégrité des fichiers (`/etc/ssh`, `/var/www/html`).
- **Attaquant** : le WSL du PC. Les scripts de `attaques/` **refusent toute cible hors `192.168.56.0/24`**.
- Les deux VM s'installent sans clavier (autoinstall Ubuntu 26.04) et n'acceptent que des clés SSH.

## Les quatre attaques

| | Script | Attaque | Ce qui a été détecté |
|---|---|---|---|
| 01 | `01-scan-ports.sh` | Balayage de ports (nmap) | Suricata : « Possible Nmap User-Agent » |
| 02 | `02-force-brute-ssh.sh` | Force brute SSH (hydra) | règle Wazuh 5763 (niveau 10), puis **blocage automatique** de l'attaquant au pare-feu (651), déblocage 60 s plus tard (652) |
| 03 | `03-attaques-web.sh` | Injection SQL, XSS, `../../etc/passwd`, user-agents d'outils | règles web de Wazuh et Suricata sur les mêmes requêtes |
| 04 | `04-apres-intrusion.sh` | Création d'un compte sudo, dépôt puis suppression d'un `shell.php` | création d'utilisateur (5902), ajout au groupe sudo (2947), fichier ajouté et supprimé (554, 553) |

## Le compte rendu

Page générée à partir des vraies alertes du serveur Wazuh, rien n'est saisi à la main : [`rapport/index.html`](rapport/index.html) (à ouvrir dans un navigateur).

<img src="media/rapport-1.png" width="100%" alt="Compte rendu : chiffres clés, architecture et premier tableau, la détection du balayage de ports par Suricata">

<img src="media/rapport-2.png" width="100%" alt="Compte rendu : alertes de la force brute SSH avec la réponse active, puis des attaques web, avec les techniques MITRE ATT&CK associées">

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
- La détection de vulnérabilités de Wazuh est désactivée : sa base de CVE (environ 11 Go, plus autant de fichiers temporaires) ne tient pas dans le disque de la VM.
- À ne lancer que sur son propre labo : ne visez jamais un système qui ne vous appartient pas.

## Suite possible

Agent Wazuh sur Windows, règles de détection supplémentaires liées à MITRE ATT&CK, liaison avec la supervision Zabbix.

## Auteur

Conçu et monté par Alexandre Ducret. [Voir les autres projets](https://github.com/Lilduck6).
