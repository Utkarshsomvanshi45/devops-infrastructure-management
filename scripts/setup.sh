#!/usr/bin/env bash
# setup.sh - reproduce the InfraMonitor server setup on a fresh Ubuntu VM.
# Usage: sudo ./scripts/setup.sh      (run from a full clone of the repository)
# Safe to re-run (idempotent).
# Optional env: SSH_USER=<login user to keep>  SKIP_SSH_HARDENING=1  SKIP_FIREWALL=1

set -Eeuo pipefail
trap 'echo "[setup] ERROR on line $LINENO (exit code $?)" >&2' ERR

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_USER="inframonitor"
APP_HOME="/opt/inframonitor"
CONF_DIR="/etc/inframonitor"
LOG_DIR="/var/log/inframonitor"

step() { echo; echo "[setup] ==> $*"; }
warn() { echo "[setup] WARNING: $*" >&2; }

[[ $EUID -eq 0 ]] || { echo "Run as root: sudo $0" >&2; exit 1; }
command -v apt-get >/dev/null || { echo "This script supports Debian/Ubuntu only" >&2; exit 1; }
for f in app/app.py requirements.txt config/inframonitor.service config/inframonitor-nginx.conf \
         config/inframonitor.env.example scripts/health_check.sh scripts/configure_firewall.sh; do
    [[ -e "$REPO_DIR/$f" ]] || { echo "Missing $REPO_DIR/$f - run from a full clone" >&2; exit 1; }
done
cd /tmp

step "1/9 Installing packages"
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y nginx python3-venv python3-pip ufw openssh-server cron \
    curl dnsutils iproute2 iputils-ping git rsync

step "2/9 Creating service user and directories"
if id "$APP_USER" &>/dev/null; then
    echo "User $APP_USER already exists"
else
    useradd --system --shell /usr/sbin/nologin --home-dir "$APP_HOME" --no-create-home "$APP_USER"
fi
install -d -o "$APP_USER" -g "$APP_USER" -m 750 "$APP_HOME" "$APP_HOME/app" "$LOG_DIR"
install -d -o root -g "$APP_USER" -m 750 "$CONF_DIR"

step "3/9 Deploying application code and dependencies"
rsync -a --delete --chown="$APP_USER:$APP_USER" "$REPO_DIR/app/" "$APP_HOME/app/"
install -o "$APP_USER" -g "$APP_USER" -m 640 "$REPO_DIR/requirements.txt" "$APP_HOME/requirements.txt"
[[ -d "$APP_HOME/venv" ]] || runuser -u "$APP_USER" -- python3 -m venv "$APP_HOME/venv"
runuser -u "$APP_USER" -- "$APP_HOME/venv/bin/pip" install -q -r "$APP_HOME/requirements.txt"

step "4/9 Installing configuration (existing env file is kept)"
if [[ -f "$CONF_DIR/inframonitor.env" ]]; then
    echo "Keeping existing $CONF_DIR/inframonitor.env"
else
    install -o root -g "$APP_USER" -m 640 "$REPO_DIR/config/inframonitor.env.example" "$CONF_DIR/inframonitor.env"
fi

step "5/9 Installing and starting the systemd service"
install -m 644 "$REPO_DIR/config/inframonitor.service" /etc/systemd/system/inframonitor.service
systemctl daemon-reload
systemctl enable inframonitor
systemctl restart inframonitor

step "6/9 Configuring nginx reverse proxy"
install -m 644 "$REPO_DIR/config/inframonitor-nginx.conf" /etc/nginx/sites-available/inframonitor
ln -sf /etc/nginx/sites-available/inframonitor /etc/nginx/sites-enabled/inframonitor
rm -f /etc/nginx/sites-enabled/default
nginx -t
systemctl enable nginx
systemctl restart nginx

step "7/9 Configuring firewall"
if [[ "${SKIP_FIREWALL:-0}" == "1" ]]; then
    warn "SKIP_FIREWALL=1, skipping firewall"
else
    bash "$REPO_DIR/scripts/configure_firewall.sh"
fi

step "8/9 SSH hardening"
SSH_USER="${SSH_USER:-${SUDO_USER:-}}"
if [[ "${SKIP_SSH_HARDENING:-0}" == "1" ]]; then
    warn "SKIP_SSH_HARDENING=1, skipping"
elif [[ -z "$SSH_USER" || "$SSH_USER" == "root" ]] || ! id "$SSH_USER" &>/dev/null; then
    warn "No non-root login user detected (set SSH_USER=...), skipping SSH hardening"
else
    SSH_HOME="$(getent passwd "$SSH_USER" | cut -d: -f6)"
    if [[ -s "$SSH_HOME/.ssh/authorized_keys" ]]; then
        sed "s/^AllowUsers.*/AllowUsers $SSH_USER/" "$REPO_DIR/config/sshd_hardening.conf" \
            > /etc/ssh/sshd_config.d/00-hardening.conf
        chmod 644 /etc/ssh/sshd_config.d/00-hardening.conf
        sshd -t
        systemctl enable ssh
        systemctl reload ssh
        echo "SSH hardened for user $SSH_USER (key-only login)"
    else
        warn "$SSH_USER has no authorized_keys; skipping SSH hardening to avoid a lockout"
    fi
fi

step "9/9 Installing health check and cron job (every 5 minutes)"
install -m 755 "$REPO_DIR/scripts/health_check.sh" /usr/local/bin/inframonitor-health-check
printf '*/5 * * * * root /usr/local/bin/inframonitor-health-check >/dev/null 2>&1\n' > /etc/cron.d/inframonitor-health
chmod 644 /etc/cron.d/inframonitor-health
systemctl enable --now cron

step "Verifying deployment"
ok=0
for _ in {1..10}; do
    if curl -fsS --max-time 3 http://localhost/health; then ok=1; echo; break; fi
    sleep 1
done
if (( ok )); then
    echo "[setup] SUCCESS: InfraMonitor is up at http://localhost/"
else
    echo "[setup] FAILED: /health did not respond. Check: systemctl status inframonitor nginx" >&2
    exit 1
fi
