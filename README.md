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

![InfraMonitor architecture](docs/architecture.png)

**How to read it:**

1. A client (browser or `curl`) sends an HTTP request to port 80. The firewall (ufw) only lets ports 22, 80 and 443 through.
2. **nginx** (reverse proxy, `0.0.0.0:80`) accepts the request and forwards it with `proxy_pass` to `127.0.0.1:5000`.
3. **gunicorn** runs the **Flask** app as the unprivileged user `inframonitor`. It listens on the loopback address only, so it is not reachable from outside.
4. **systemd** starts the service on boot and restarts it on failure. Its settings come from `/etc/inframonitor/inframonitor.env`.
5. **sshd** is the other entry point (port 22), with key-only login and root login disabled.
6. **health_check.sh** runs from cron every 5 minutes. It checks disk, memory, CPU and `GET /health`, and writes a timestamped log.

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
