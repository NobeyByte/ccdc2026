Set-NetFirewallProfile -Profile Domain,Public,Private -Enabled True

New-NetFirewallRule -DisplayName "Allow Kerberos Inbound (UDP)" -Direction Inbound -Protocol UDP -RemotePort 88 -Action Allow

New-NetFirewallRule -DisplayName "Allow Kerberos Inbound (TCP)" -Direction Inbound -Protocol TCP -RemotePort 88 -Action Allow

New-NetFirewallRule -DisplayName "DNS Queries + Zone Transfers (UDP)" -Direction Inbound -Protocol UDP -RemotePort 53 -Action Allow

New-NetFirewallRule -DisplayName "DNS Queries + Zone Transfers (TCP)" -Direction Inbound -Protocol TCP -RemotePort 53 -Action Allow

New-NetFirewallRule -DisplayName "DNSSEC" -Direction Inbound -Protocol TCP -RemotePort 853 -Action Allow

New-NetFirewallRule -DisplayName "Global Catalog" -Direction Inbound -Protocol TCP -RemotePort 3268 -Action Allow

New-NetFirewallRule -DisplayName "Global Catalog over SSL" -Direction Inbound -Protocol TCP -RemotePort 3269 -Action Allow

New-NetFirewallRule -DisplayName "LDAP (TCP)" -Direction Inbound -Protocol TCP -RemotePort 389 -Action Allow

New-NetFirewallRule -DisplayName "LDAP (UDP)" -Direction Inbound -Protocol UDP -RemotePort 389 -Action Allow

New-NetFirewallRule -DisplayName "LDAP over ssl" -Direction Inbound -Protocol TCP -RemotePort 636 -Action Allow

#New-NetFirewallRule -DisplayName "NTP" -Direction Inbound -Protocol UDP -RemotePort 123 -Action Allow

New-NetFirewallRule -DisplayName "RPC Dynamic Ports" -Direction Inbound -Protocol TCP -RemotePort 49152-65535 -Action Allow

New-NetFirewallRule -DisplayName "RPC Endpoint Mapper" -Direction Inbound -Protocol TCP -RemotePort 135 -Action Allow

New-NetFirewallRule -DisplayName "SMB / SYSVOl / NetLOGON" -Direction Inbound -Protocol tcp -RemotePort 445 -Action Allow

#New-NetFirewallRule -DisplayName "" -Direction Inbound -Protocol UDP -RemotePort 88 -Action Allow

