# Troubleshooting: backend service stopped (502 Bad Gateway)

## Scenario
The application service was stopped deliberately: `sudo systemctl stop inframonitor`.

## Symptom
`curl -i http://localhost/health` returned `HTTP/1.1 502 Bad Gateway` (served by nginx/1.24.0).

## Diagnosis (outside-in)
| Step | Command | Finding |
|------|---------|---------|
| 1. Is the app service running? | `systemctl is-active inframonitor` | `inactive` |
| 2. What is listening? | `ss -tlnp \| grep -E ':80\|:5000'` | Port 80 (nginx) present, port 5000 (app) missing |
| 3. What does nginx say? | `tail /var/log/nginx/inframonitor_error.log` | `connect() failed (111: Connection refused) while connecting to upstream ... http://127.0.0.1:5000/health` |
| 4. What does systemd say? | `journalctl -u inframonitor -n 5` | `Deactivated successfully` / `Stopped inframonitor.service` |

## Root cause
nginx was healthy, but nothing was listening on the upstream port 5000 because the gunicorn service was stopped.

## Fix
`sudo systemctl start inframonitor`

## Verification
- `systemctl is-active inframonitor` -> `active`
- `ss -tlnp` shows 127.0.0.1:5000 listening again
- `curl -i http://localhost/health` -> `200 OK` with `{"application":"InfraMonitor","status":"healthy","version":"1.0"}`

## Lessons learned
- 502 = reverse proxy is up but the backend is not answering. "Connection refused" = nothing listening on that port. A timeout would instead point to a firewall.
- Debug layer by layer: HTTP response -> service state -> listening ports -> logs.
- `Restart=on-failure` does not restart a service that was stopped manually; the health check script (next phase) will detect this.
- ufw always allows loopback traffic, so a blocked port cannot be tested with `curl localhost`; it must be tested from another machine.
