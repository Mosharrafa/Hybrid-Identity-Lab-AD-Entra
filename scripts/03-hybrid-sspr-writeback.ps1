# Read-only checks for the iamlab.local lab. Run in Windows PowerShell on DC01.
param(
    [string]$PilotSamAccountName = 'arahman'
)

Import-Module ActiveDirectory -ErrorAction Stop

Get-ADOptionalFeature -Identity 'Recycle Bin Feature' |
    Select-Object Name, EnabledScopes

Get-ADDefaultDomainPasswordPolicy -Identity 'iamlab.local' |
    Select-Object MinPasswordAge

Get-WinEvent -FilterHashtable @{
    LogName   = 'Application'
    Id        = 31004, 31005, 31015
    StartTime = (Get-Date).AddHours(-1)
} -MaxEvents 8 -ErrorAction SilentlyContinue |
    Select-Object TimeCreated, Id

Get-ADUser -Identity $PilotSamAccountName -Properties PasswordLastSet |
    Select-Object Name, PasswordLastSet

<#
Lab configuration reference

Run these commands individually after reviewing them. Enabling Recycle Bin
is a forest-wide change that cannot be reversed. The connector permission
change is scoped to the lab users OU. Adjust the module path if necessary.

Enable-ADOptionalFeature -Identity 'Recycle Bin Feature' -Scope ForestOrConfigurationSet -Target 'iamlab.local'

Import-Module 'C:\Program Files\Microsoft Azure Active Directory Connect\AdSyncConfig\AdSyncConfig.psm1'
$writebackParameters = @{
    ADConnectorAccountName   = '<your AD connector account name>'
    ADConnectorAccountDomain = 'iamlab.local'
    ADobjectDN               = 'OU=Users,OU=Corp,DC=iamlab,DC=local'
}

Set-ADSyncPasswordWritebackPermissions @writebackParameters -WhatIf
Set-ADSyncPasswordWritebackPermissions @writebackParameters

Restart-Service ADSync
Start-ADSyncSyncCycle -PolicyType Delta

If troubleshooting minimum password age, capture the original value first
and restore it in the same PowerShell session after the lab test.

$originalMinPasswordAge = (Get-ADDefaultDomainPasswordPolicy -Identity 'iamlab.local').MinPasswordAge
Set-ADDefaultDomainPasswordPolicy -Identity 'iamlab.local' -MinPasswordAge ([TimeSpan]::Zero)
# Run the pilot reset and check PasswordLastSet here.
Set-ADDefaultDomainPasswordPolicy -Identity 'iamlab.local' -MinPasswordAge $originalMinPasswordAge
#>
