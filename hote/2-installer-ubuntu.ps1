# Lance l'installation automatique d'Ubuntu sur chaque VM, attend la fin, retire les disques d'installation
# et redemarre la VM sur son disque (sans fenetre).
# Usage : .\2-installer-ubuntu.ps1 [-Nom soc-wazuh]
param([string]$Nom = "")
. (Join-Path $PSScriptRoot "commun.ps1")
Assert-VBox

function Send-Texte([string]$vm, [string]$texte) {
    Invoke-VBox controlvm $vm keyboardputstring $texte
    Invoke-VBox controlvm $vm keyboardputscancode 1c 9c      # Entree
}

foreach ($m in $Machines) {
    if ($Nom -and $m.Nom -ne $Nom) { continue }
    $vm = $m.Nom
    if ((Get-EtatVm $vm) -ne "poweroff") { throw "La VM $vm doit etre eteinte." }
    Invoke-VBox startvm $vm --type headless
    Write-Host "..     $vm demarre : installation automatique (10 a 20 minutes)"

    # L'installateur demande "Continue with autoinstall? (yes|no)" : on repond oui, plusieurs fois (sans danger).
    $debut = Get-Date
    foreach ($attente in 75, 20, 20, 20) {
        Start-Sleep -Seconds $attente
        if ((Get-EtatVm $vm) -ne "running") { break }
        Send-Texte $vm "yes"
    }
    while ((Get-EtatVm $vm) -eq "running") {
        if (((Get-Date) - $debut).TotalMinutes -gt 45) { throw "$vm : installation trop longue (45 min)." }
        Start-Sleep -Seconds 15
    }
    if ((Get-EtatVm $vm) -ne "poweroff") { throw "$vm : etat inattendu $(Get-EtatVm $vm)" }
    Write-Host "OK     $vm installee en $([int]((Get-Date) - $debut).TotalMinutes) min"

    Invoke-VBox storageattach $vm --storagectl SATA --port 1 --device 0 --type dvddrive --medium none
    Invoke-VBox storageattach $vm --storagectl SATA --port 2 --device 0 --type dvddrive --medium none
    Invoke-VBox startvm $vm --type headless
    Write-Host "OK     $vm redemarre : ssh -i `"$CleSsh`" $Utilisateur@$($m.Ip)"
}
