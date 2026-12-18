# Reglages et fonctions partages par les scripts du PC hote. (Sans accents : Windows PowerShell 5.1.)
$ErrorActionPreference = "Stop"

$VBox      = Join-Path $env:ProgramFiles "Oracle\VirtualBox\VBoxManage.exe"
$Projet    = Split-Path $PSScriptRoot -Parent
$DossierVM = Join-Path $env:USERPROFILE "VirtualBox VMs"
$CleSsh    = Join-Path $Projet ".cle\soc_ed25519"
$Utilisateur = "alexandre"

# Reseau du labo : carte 1 = NAT (Internet, pour installer), carte 2 = reseau prive hote seul (le labo).
$HoteSeul  = "VirtualBox Host-Only Ethernet Adapter"      # 192.168.56.1 sur le PC
$Machines = @(
    @{ Nom = "soc-wazuh"; Hote = "wazuh";  Ip = "192.168.56.20"; MemoireMo = 6144; Cpu = 2; DisqueMo = 40960; MacNat = "080027C30001"; MacLab = "080027C30002" },
    @{ Nom = "soc-cible"; Hote = "cible";  Ip = "192.168.56.21"; MemoireMo = 2560; Cpu = 1; DisqueMo = 12288; MacNat = "080027C40001"; MacLab = "080027C40002" }
)

function Invoke-VBox {
    & $VBox @args
    if ($LASTEXITCODE -ne 0) { throw "VBoxManage a echoue : $($args -join ' ')" }
}

function Assert-VBox {
    if (-not (Test-Path $VBox)) { throw "VirtualBox introuvable." }
    if (-not (Test-Path $CleSsh)) {
        New-Item -ItemType Directory -Force (Split-Path $CleSsh) | Out-Null
        & ssh-keygen -t ed25519 -N '""' -C soc-lab -f $CleSsh | Out-Null
    }
    # Le client SSH de Windows refuse une cle lisible par d'autres comptes.
    & icacls $CleSsh /inheritance:r | Out-Null
    & icacls $CleSsh /grant:r "$($env:USERNAME):(R)" | Out-Null
}

function Get-EtatVm([string]$Nom) {
    foreach ($l in (& $VBox showvminfo $Nom --machinereadable)) {
        if ($l -match '^VMState="(.*)"$') { return $Matches[1] }
    }
    return "inconnu"
}

# Cree une image ISO (ISO 9660 + Joliet) a partir d'un dossier, avec l'outil integre a Windows (IMAPI2).
# Utilisee pour le disque "cidata" que lit l'installation automatique d'Ubuntu.
function New-Iso([string]$Source, [string]$Destination, [string]$Etiquette) {
    if (-not ("EcrivainIso" -as [type])) {
        Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;
public static class EcrivainIso {
    public static void Enregistrer(object flux, string chemin) {
        IStream entree = (IStream)flux;
        byte[] tampon = new byte[65536];
        IntPtr lus = Marshal.AllocHGlobal(4);
        try {
            using (FileStream sortie = File.Create(chemin)) {
                while (true) {
                    entree.Read(tampon, tampon.Length, lus);
                    int n = Marshal.ReadInt32(lus);
                    if (n <= 0) break;
                    sortie.Write(tampon, 0, n);
                }
            }
        } finally { Marshal.FreeHGlobal(lus); }
    }
}
"@
    }
    $image = New-Object -ComObject IMAPI2FS.MsftFileSystemImage
    $image.FileSystemsToCreate = 3          # ISO 9660 + Joliet (cloud-init lit les deux)
    $image.FreeMediaBlocks = 0
    $image.VolumeName = $Etiquette
    $image.Root.AddTree((Resolve-Path $Source).Path, $false)
    $resultat = $image.CreateResultImage()
    [EcrivainIso]::Enregistrer($resultat.ImageStream, $Destination)
}

# Texte "user-data" de l'installation automatique d'Ubuntu Server pour une machine du labo.
function New-UserData($m, [string]$clePublique) {
    $macNat = ($m.MacNat -replace '(..)(?!$)', '$1:').ToLower()
    $macLab = ($m.MacLab -replace '(..)(?!$)', '$1:').ToLower()
    return @"
#cloud-config
autoinstall:
  version: 1
  refresh-installer:
    update: no
  locale: fr_FR.UTF-8
  keyboard:
    layout: fr
  identity:
    hostname: $($m.Hote)
    username: $Utilisateur
    password: "$($script:HashInutilise)"
  ssh:
    install-server: true
    allow-pw: false
    authorized-keys:
      - $clePublique
  storage:
    layout:
      name: lvm
  network:
    version: 2
    ethernets:
      nat:
        match:
          macaddress: "$macNat"
        set-name: nat
        dhcp4: true
      lab:
        match:
          macaddress: "$macLab"
        set-name: lab
        addresses: [$($m.Ip)/24]
  updates: security
  late-commands:
    - echo '$Utilisateur ALL=(ALL) NOPASSWD:ALL' > /target/etc/sudoers.d/90-labo
    - chmod 440 /target/etc/sudoers.d/90-labo
  shutdown: poweroff
"@
}
# Mot de passe verrouille : on ne se connecte que par cle SSH.
$script:HashInutilise = '!'
