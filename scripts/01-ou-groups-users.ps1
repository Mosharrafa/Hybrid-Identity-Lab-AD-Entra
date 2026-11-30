# Phase 4 - OU structure, RBAC groups, test users
# Run once in a fresh iamlab.local lab with the ActiveDirectory module available.
# Review before running. This creates and enables test accounts.
$ErrorActionPreference = "Stop"
Import-Module ActiveDirectory

New-ADOrganizationalUnit -Name "Corp" -Path "DC=iamlab,DC=local" -ProtectedFromAccidentalDeletion $true
"Users","Groups","ServiceAccounts","Workstations" | ForEach-Object {
    New-ADOrganizationalUnit -Name $_ -Path "OU=Corp,DC=iamlab,DC=local" -ProtectedFromAccidentalDeletion $true
}

$GroupPath = "OU=Groups,OU=Corp,DC=iamlab,DC=local"
"SG-IT-Admins","SG-HR-Team","SG-Finance-Team" | ForEach-Object {
    New-ADGroup -Name $_ -GroupScope Global -GroupCategory Security -Path $GroupPath
}

$UserPath = "OU=Users,OU=Corp,DC=iamlab,DC=local"
$users = @(
  @{Given="Amina"; Sur="Rahman"; Sam="arahman"; Dept="IT";      Group="SG-IT-Admins"},
  @{Given="Tariq"; Sur="Hasan";  Sam="thasan";  Dept="IT";      Group="SG-IT-Admins"},
  @{Given="Nadia"; Sur="Islam";  Sam="nislam";  Dept="HR";      Group="SG-HR-Team"},
  @{Given="Sadia"; Sur="Karim";  Sam="skarim";  Dept="HR";      Group="SG-HR-Team"},
  @{Given="Rafiq"; Sur="Ahmed";  Sam="rahmed";  Dept="Finance"; Group="SG-Finance-Team"},
  @{Given="Zayed"; Sur="Khan";   Sam="zkhan";   Dept="Finance"; Group="SG-Finance-Team"}
)
foreach ($u in $users) {
    $Password = Read-Host "Initial password for $($u.Sam)" -AsSecureString
    New-ADUser -Name "$($u.Given) $($u.Sur)" -GivenName $u.Given -Surname $u.Sur `
        -SamAccountName $u.Sam -UserPrincipalName "$($u.Sam)@iamlab.local" `
        -Path $UserPath -AccountPassword $Password -Enabled $true -Department $u.Dept
    Add-ADGroupMember -Identity $u.Group -Members $u.Sam
}
