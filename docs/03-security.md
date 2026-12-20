# Security and networking
## SSH
- Key-based login (ed25519); PasswordAuthentication disabled, root login disabled, MaxAuthTries 3, AllowUsers utkarsh45
- Config: config/sshd_hardening.conf -> /etc/ssh/sshd_config.d/00-hardening.conf (00- prefix so it wins over other drop-ins)
- Verified: `ssh -o PubkeyAuthentication=no -o PreferredAuthentications=password localhost` -> Permission denied (publickey)
## Firewall (ufw)
- Default deny incoming, allow outgoing; allowed: 22/tcp, 80/tcp, 443/tcp
- Script: scripts/configure_firewall.sh
- The app port 5000 is bound to 127.0.0.1 and is not reachable from outside; only nginx is public
