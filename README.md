# Hybrid Identity Lab: Active Directory and Microsoft Entra ID

I built an Active Directory forest on an Azure VM, synchronized its lab users and groups to Microsoft Entra ID, and tested self-service password reset (SSPR) with writeback to AD. I also evaluated two Conditional Access policies in report-only mode and checked AD group membership events in the Windows Security log.

![Architecture: on-premises AD, Entra Connect Sync V2, Microsoft Entra ID](images/00-architecture.png)

The sync service runs on DC01 in this lab. Entra ID is the cloud sign-in and password reset endpoint. AD remains the source for synchronized identities, and writeback sends password resets back to AD.

## Environment

| Component | Lab configuration |
|---|---|
| Domain controller | `DC01`, Windows Server 2025 Datacenter on Azure |
| VM | Standard D2als v7, static private IP `172.16.0.4` configured on the Azure NIC |
| Directory | `iamlab.local` forest, DNS and Global Catalog |
| Cloud identity | Microsoft Entra ID P2 trial |
| Sync | Entra Connect Sync V2, Password Hash Synchronization, `mS-DS-ConsistencyGuid` source anchor |

![Azure VM overview with public identifiers redacted](images/01a-vm-overview-redacted.png)

## 1. Active Directory and auditing

1. Promoted DC01 to the first domain controller in the forest. The first promotion attempt failed a pending-reboot prerequisite check. I rebooted and reran the wizard.
2. Created `OU=Corp` with `Users`, `Groups`, `ServiceAccounts` and `Workstations` child OUs. Created six test users and organized them into three department security groups.
3. Configured the domain password and lockout policy with a 12-character minimum, complexity, 10-password history, 90-day maximum age, and a 15-minute lockout after five failed attempts. Linked a workstation GPO with a sign-in notice and 15-minute inactivity lock. Client-side application of the GPO is still to be tested.
4. Enabled AD Recycle Bin and configured audit subcategories for logon, credential validation, user account management and security group management. I added and removed a test user from a global security group and checked Security events **4728** and **4729** on DC01.
5. Configured daily Azure VM auto-shutdown for the lab.

| Evidence | What it shows |
|---|---|
| [Lab users](images/04-aduc-ou-users.png), [security groups](images/05-aduc-security-groups.png), [HR membership](images/06-sg-hr-members.png) | OU layout, department groups and an example membership |
| [AD Recycle Bin](images/15-ad-recycle-bin.png) | Recycle Bin enabled in the forest |

## 2. Directory synchronization and hybrid sign-in

I first tried the Microsoft Entra Cloud Sync provisioning agent. During setup I checked the managed service account and hit a connector registration error referencing the Azure AD Application Proxy service. Registration did not complete. I continued with Connect Sync V2, which completed setup. The exact cause of the registration failure was unconfirmed.

I used the Connect Sync custom configuration, selected Password Hash Synchronization and set the intended sync scope to `OU=Corp`. I updated the lab users to use a UPN suffix recognized by Entra. I observed six lab users and three department groups in Entra, and the synced pilot user signed in to Microsoft My Account. The setup screenshots below show the sync method, source anchor and configuration completion. The final OU selection (`Corp` and its four child OUs only) is shown in the first evidence link below.

| Evidence | What it shows |
|---|---|
| [Sync method](images/07-entra-connect-phs.png), [connected directory](images/08-entra-connect-directories.png) | Password Hash Synchronization and the AD forest |
| [Final OU selection](images/09-entra-connect-ou-filtering.png) | Only `Corp` and its four child OUs selected |
| [Source anchor](images/10-entra-connect-source-anchor.png), [configuration complete](images/11-entra-connect-complete.png) | Source anchor setup and successful configuration |
| [Synced users in Entra](images/12-entra-synced-users.png), [My Account sign-in](images/14-myaccount-hybrid-signin.png) | Six lab users with on-premises sync enabled, and the pilot user signed in (account identifiers redacted) |
| [gMSA check](images/27-troubleshoot-kds-gmsa.png), [registration error](images/28-troubleshoot-connector-registration.png) | Cloud Sync agent troubleshooting before switching to Connect Sync |

## 3. Conditional Access in report-only mode

| Policy | Last verified result |
|---|---|
| `Require MFA - Amina Pilot` | Started as `Require MFA - All Users`, then narrowed to the pilot user. The renamed policy appeared in that user's sign-in event under **Report only**. |
| `Block Legacy Auth` | Created as a report-only policy for testing legacy client conditions. The pilot's browser sign-in showed the policy as **Not applicable**. A legacy client block remains unverified. |

The [saved policy list](images/20-ca-policy-list.png) captures both policies in **Report-only** before the MFA policy was renamed. The [P2 license screen](images/16-entra-p2-license.png) confirms the pilot user's license assignment.

## 4. Self-service password reset and writeback

1. Enabled SSPR for `SSPR-Pilot` and added the synced test user. The reset threshold was one authentication method.
2. Scoped the Connect Sync connector's password writeback permissions to `OU=Users,OU=Corp,DC=iamlab,DC=local`. I previewed the permission operation with `-WhatIf` before applying it.
3. Enabled password writeback in Connect Sync. The portal initially reported that it could not detect a writeback client. After checking the Windows Application log, restarting `ADSync` and requesting a delta sync, the portal showed that the client was running.
4. The first reset attempt returned a generic AD password policy error. After I lowered the lab's minimum password age, a retry returned **Your password has been reset**. I checked the user's `PasswordLastSet` on DC01 and observed the new timestamp. The Windows domain sign-in test with the new password is still outstanding.

| Evidence | What it shows |
|---|---|
| [SSPR settings](images/21-sspr-properties.png), [writeback status](images/23-writeback-running.png) | Selected pilot group and running Connect Sync writeback client |
| [Password policy error](images/24-sspr-minpwdage-error.png), [successful reset](images/25-sspr-success.png) | Initial failure and successful retry |
| [Writeback service events](images/22-writeback-event-ids.png), [PasswordLastSet on DC01](images/26-passwordlastset-proof.png) | Writeback onboarding events and the updated password timestamp (identifiers redacted) |

## PowerShell references

These are lab references for Windows PowerShell on the lab VM. They assume the AD and Group Policy modules or Connect Sync tools for the relevant task. Review each section before running it. The first two scripts make changes to the lab directory or DC. The writeback script runs read-only checks by default and keeps example configuration commands commented.

| Script | Purpose |
|---|---|
| [01-ou-groups-users.ps1](scripts/01-ou-groups-users.ps1) | Create the lab OUs, groups and test users |
| [02-policy-gpo-audit.ps1](scripts/02-policy-gpo-audit.ps1) | Configure lab password policy, workstation GPO and local audit policy |
| [03-hybrid-sspr-writeback.ps1](scripts/03-hybrid-sspr-writeback.ps1) | Check Recycle Bin, writeback events and the pilot's AD password timestamp |

## Production considerations

- Put Connect Sync on a dedicated, hardened member server. This lab runs it on DC01.
- Replace public RDP with private administration or Azure Bastion. The lab used a public IP for access.
- Use dedicated cloud-only emergency access accounts with phishing-resistant authentication and sign-in monitoring. The lab used an admin account for sync setup.
- Review report-only impact and coordinate the Security Defaults transition before enforcing Conditional Access.
- Apply DC audit settings through a domain controller GPO. The lab applied them locally with `auditpol`.
- The minimum password age change was lab troubleshooting. Restoration of the original value remains to be verified.

## Next labs

- [x] [Privileged Identity Management: approval-based just-in-time access (Lab 2)](https://github.com/Mosharrafa/Entra-PIM-JIT-Access-Lab)
- [ ] SAML single sign-on for a test enterprise application
- [ ] Identity Protection with user-risk and sign-in-risk pilot policies
- [ ] n8n workflow triggered by creation of a lab AD user
- [ ] DC02 deployment and AD replication verification
- [ ] Windows client sign-in after SSPR and workstation GPO validation
- [ ] Sentinel ingestion of DC security events and Entra logs
