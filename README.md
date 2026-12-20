# InfraMonitor: DevOps Infrastructure Management

A small Flask web application deployed the DevOps way: a hardened Linux server, a managed service behind an nginx reverse proxy, a firewall, automated monitoring, and everything kept in Git so it can be reviewed and reproduced.

**Student:** Utkarsh Somvanshi | **University:** Vijaybhoomi University | **Course:** DevOps 1 (STDE202), End Term Project

## Project Status

Status: Deployed behind nginx and managed by systemd, secured with SSH keys and a ufw firewall.

## Purpose

Take a simple web app live as a DevOps engineer would:

1. Prepare the server (service user, directories, permissions, packages)
2. Deploy the app as a managed background service behind nginx
3. Secure and network it (SSH keys, firewall, verification, troubleshooting)
4. Monitor and automate (health check script, `setup.sh`)
5. Manage everything with Git (branches, pull requests, conflict resolution, release tag)

## Architecture

```
  Client (browser / curl)
          |  HTTP :80
          v
  +------------------------------+
  |  ufw firewall                |   allows only 22 (SSH), 80 (HTTP), 443 (HTTPS)
  +------------------------------+
          |
          v
  +------------------------------+
  |  nginx  (0.0.0.0:80)         |   reverse proxy
  +------------------------------+
          |  proxy_pass http://127.0.0.1:5000
          v
  +------------------------------+
  |  gunicorn + Flask app        |   bound to 127.0.0.1:5000 (not public)
  |  user: inframonitor          |   managed by systemd (inframonitor.service)
  +------------------------------+
          ^
          |  GET /health every 5 min (cron)
  +------------------------------+
  |  health_check.sh             |   disk / memory / CPU / app check -> timestamped log
  +------------------------------+
```

| Component | Location |
|-----------|----------|
| Application code | `/opt/inframonitor/app` |
| Virtualenv | `/opt/inframonitor/venv` |
| Settings (env vars) | `/etc/inframonitor/inframonitor.env` (root:inframonitor, 640) |
| systemd unit | `/etc/systemd/system/inframonitor.service` |
| nginx site | `/etc/nginx/sites-available/inframonitor` |
| App log | `journalctl -u inframonitor` |
| Health check log | `/var/log/inframonitor/health_check.log` |

## Repository structure

```
app/        Flask application (app.py, templates/, static/)
config/     systemd unit, nginx site, env template, sshd hardening
scripts/    setup.sh, health_check.sh, configure_firewall.sh
docs/       step-by-step documentation, troubleshooting, merge conflict write-up
```

## Setup (fresh Ubuntu 22.04/24.04 VM, run as a sudo user with an SSH key)

```bash
git clone https://github.com/Utkarshsomvanshi45/devops-infrastructure-management.git
cd devops-infrastructure-management
sudo ./scripts/setup.sh
```

`setup.sh` is idempotent and performs: package install, service user and directories, app deploy and virtualenv, env file, systemd service, nginx reverse proxy, ufw firewall, SSH hardening (only if you have an authorized key, to avoid lockout), and the health check cron job.

Options: `SSH_USER=<name>`, `SKIP_SSH_HARDENING=1`, `SKIP_FIREWALL=1`.

Note for WSL: systemd must be enabled (`[boot] systemd=true` in `/etc/wsl.conf`).

## Verify

```bash
curl -i http://localhost/health        # 200 and {"status":"healthy",...}
systemctl status inframonitor nginx
ss -tlnp                               # 80 public, 5000 on 127.0.0.1 only
sudo ufw status verbose
sudo ./scripts/health_check.sh         # exit code 0 = OK, 1 = WARNING, 2 = CRITICAL
```

## Configuration

Settings are not hard-coded. `config/inframonitor.env.example` is installed to `/etc/inframonitor/inframonitor.env`:

| Variable | Default | Meaning |
|----------|---------|---------|
| `APP_NAME` | InfraMonitor | Name returned by `/health` |
| `APP_VERSION` | 1.0 | Version returned by `/health` |
| `APP_HOST` | 127.0.0.1 | Address gunicorn binds to |
| `APP_PORT` | 5000 | Port gunicorn binds to |

## Security

- Dedicated non-login service user `inframonitor`; directories mode 750; env file readable only by root and the service group
- SSH: key-only login, root login disabled, `MaxAuthTries 3`, `AllowUsers` restricted
- Firewall: default deny incoming, allow only 22, 80, 443; the app port is never exposed
- systemd hardening: `NoNewPrivileges`, `PrivateTmp`, `ProtectSystem=full`

## Monitoring

`scripts/health_check.sh` checks disk, memory, CPU and the `/health` endpoint, writes timestamped lines to the log and warns when a threshold (default 80%) is reached. Override with `DISK_THRESHOLD`, `MEM_THRESHOLD`, `CPU_THRESHOLD`, `HEALTH_URL`, `LOG_FILE`.

## Documentation

| File | Contents |
|------|----------|
| `docs/01-server-setup.md` | Server preparation, user, permissions |
| `docs/02-deployment.md` | gunicorn, systemd, nginx |
| `docs/03-security.md` | SSH hardening and firewall |
| `docs/04-troubleshooting.md` | Break and fix: stopped service (502) |
| `docs/05-monitoring-and-automation.md` | health_check.sh and setup.sh |
| `docs/06-merge-conflict.md` | Planned merge conflict and resolution |

## Git workflow

Feature branches merged through pull requests: `feature/flask-application`, `feature/deployment`, `feature/security-hardening`, `feature/monitoring`, `docs/status-deployed`, `docs/status-secured` (with a resolved merge conflict). Release: tag `v1.0`.
