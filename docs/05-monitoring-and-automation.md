# Monitoring and automation
## scripts/health_check.sh
- Checks disk (/), memory (used vs available) and CPU (1-second /proc/stat sample), plus an HTTP check of /health through nginx
- Every line is timestamped and written to /var/log/inframonitor/health_check.log (falls back to ~/inframonitor_health.log if not writable)
- Thresholds default to 80% and can be overridden: `DISK_THRESHOLD=90 ./scripts/health_check.sh`
- Exit codes: 0 OK, 1 WARNING (threshold exceeded), 2 CRITICAL (app not healthy), 3 script error
- Error handling: validates thresholds, checks curl exists, 5s request timeout, handles unreadable metrics
- Installed by setup.sh to /usr/local/bin/inframonitor-health-check and run by cron every 5 minutes

## scripts/setup.sh
- Rebuilds the full server on a fresh Ubuntu VM: packages, service user, directories and permissions, app + virtualenv, env file, systemd service, nginx, firewall, SSH hardening, health check cron job
- Idempotent (safe to re-run); keeps an existing env file; stops on any error (`set -Eeuo pipefail` with an error trap)
- SSH hardening is skipped if the login user has no authorized_keys, to prevent lockout
- Usage: `git clone <repo> && cd devops-infrastructure-management && sudo ./scripts/setup.sh`
