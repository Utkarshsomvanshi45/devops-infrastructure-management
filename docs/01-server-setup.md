# Server preparation
- Service user: `inframonitor` (system account, nologin shell, home /opt/inframonitor)
- App dir: /opt/inframonitor (750), config: /etc/inframonitor (750, root:inframonitor), logs: /var/log/inframonitor (750)
- Packages: nginx, python3-venv, ufw, openssh-server, dnsutils, iproute2, curl, rsync
