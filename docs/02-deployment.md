# Deployment
- App served by gunicorn (2 workers) bound to 127.0.0.1:5000, managed by systemd (`inframonitor.service`) as user `inframonitor`
- nginx listens on port 80 and reverse-proxies to the app
- Settings come from /etc/inframonitor/inframonitor.env (root:inframonitor, 640), not hard-coded
- systemd hardening: NoNewPrivileges, PrivateTmp, ProtectSystem=full
