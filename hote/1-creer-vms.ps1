# Cree les VM du labo (serveur Wazuh + cible Linux) et leur disque d'installation automatique.
# Usage : .\1-creer-vms.ps1 -IsoUbuntu C:\...\ubuntu-26.04.1-live-server-amd64.iso
param([Parameter(Mandatory)][string]$IsoUbuntu)
. (Join-Path $PSScriptRoot "commun.ps1")
Assert-VBox

# Empreinte : le fichier SHA256SUMS publie par Ubuntu est cense etre a cote de l'ISO.
$sommes = Join-Path (Split-Path $IsoUbuntu) "SHA256SUMS"
if (Test-Path $sommes) {
    $nom = Split-Path $IsoUbuntu -Leaf
    $attendu = (Get-Content $sommes | Where-Object { $_ -match [regex]::Escape($nom) } | Select-Object -First 1) -split " " | Select-Object -First 1
    if ((Get-FileHash -Algorithm SHA256 $IsoUbuntu).Hash -ne $attendu.ToUpper()) { throw "Empreinte SHA256 differente : ISO corrompue." }
    Write-Host "OK     empreinte de l'ISO"
} else { Write-Host "ATTENTION  pas de SHA256SUMS a cote de l'ISO : empreinte non verifiee" }

$clePublique = (Get-Content "$CleSsh.pub" -Raw).Trim()
$existantes = (& $VBox list vms) -join "`n"

foreach ($m in $Machines) {
    $nom = $m.Nom
    if ($existantes -match "`"$nom`"") { throw "La VM $nom existe deja." }

    # Disque "cidata" : l'installateur d'Ubuntu y trouve la reponse a toutes ses questions.
    $dossierSeed = Join-Path $env:TEMP "seed-$nom"
    Remove-Item -Recurse -Force $dossierSeed -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force $dossierSeed | Out-Null
    [IO.File]::WriteAllText((Join-Path $dossierSeed "user-data"), ((New-UserData $m $clePublique) -replace "`r`n", "`n"))
    [IO.File]::WriteAllText((Join-Path $dossierSeed "meta-data"), "instance-id: $nom`n")
    $isoSeed = Join-Path $DossierVM "$nom-cidata.iso"
    New-Item -ItemType Directory -Force $DossierVM | Out-Null
    New-Iso $dossierSeed $isoSeed "CIDATA"

    Invoke-VBox createvm --name $nom --platform-architecture x86 --ostype Ubuntu_64 --basefolder $DossierVM --register
    Invoke-VBox modifyvm $nom --memory $m.MemoireMo --cpus $m.Cpu --firmware=efi --graphicscontroller vmsvga `
        --audio-enabled=off --usb-ohci=off --usb-ehci=off --usb-xhci=off --vrde=off --recording=off `
        --nic1 nat --mac-address1 $m.MacNat `
        --nic2 hostonly --host-only-adapter2 $HoteSeul --mac-address2 $m.MacLab
    # Pas d'etat enregistre : il ecrirait la memoire sur le disque du PC.
    Invoke-VBox setextradata $nom GUI/RestrictedCloseActions SaveState
    $disque = Join-Path $DossierVM "$nom\systeme.vdi"
    Invoke-VBox createmedium disk --filename $disque --size $m.DisqueMo
    Invoke-VBox storagectl $nom --name SATA --add sata --portcount 4
    Invoke-VBox storageattach $nom --storagectl SATA --port 0 --device 0 --type hdd --medium $disque
    Invoke-VBox storageattach $nom --storagectl SATA --port 1 --device 0 --type dvddrive --medium $IsoUbuntu
    Invoke-VBox storageattach $nom --storagectl SATA --port 2 --device 0 --type dvddrive --medium $isoSeed
    Write-Host "OK     VM $nom creee ($($m.MemoireMo) Mo, $($m.Cpu) cpu, IP labo $($m.Ip))"
}
Write-Host ""
Write-Host "Etape suivante : .\2-installer-ubuntu.ps1"
