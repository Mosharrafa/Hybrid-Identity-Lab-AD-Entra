# Lab only. Run on DC01 after creating OU=Corp. Review the domain-wide policy changes.
$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory
Import-Module GroupPolicy

Set-ADDefaultDomainPasswordPolicy -Identity "iamlab.local" -MinPasswordLength 12 `
  -PasswordHistoryCount 10 -MaxPasswordAge (New-TimeSpan -Days 90) `
  -LockoutThreshold 5 -LockoutDuration (New-TimeSpan -Minutes 15) `
  -LockoutObservationWindow (New-TimeSpan -Minutes 15) -ComplexityEnabled $true

$gpo = "GPO-Corp-Workstation-Security"
New-GPO -Name $gpo | New-GPLink -Target "OU=Corp,DC=iamlab,DC=local"
$key = "HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System"
Set-GPRegistryValue -Name $gpo -Key $key -ValueName legalnoticecaption -Type String -Value "AUTHORIZED ACCESS ONLY"
Set-GPRegistryValue -Name $gpo -Key $key -ValueName legalnoticetext -Type String -Value "This system is for the use of authorized users only. Activities may be monitored."
Set-GPRegistryValue -Name $gpo -Key $key -ValueName InactivityTimeoutSecs -Type DWord -Value 900

"Logon","Credential Validation","User Account Management","Security Group Management" | ForEach-Object {
    auditpol /set /subcategory:"$_" /success:enable /failure:enable
    if ($LASTEXITCODE -ne 0) {
        throw "auditpol failed for '$_' (exit code $LASTEXITCODE)."
    }
}

# To verify events 4728 and 4729, add a dedicated test account to a lab global
# security group it does not already belong to, then remove that membership.
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4728,4729} -MaxEvents 5 |
    Select-Object TimeCreated, Id, Message
