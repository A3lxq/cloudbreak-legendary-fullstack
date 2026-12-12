#!/usr/bin/env bash
# remote-provision.sh — runs INSIDE the guest (invoked by provision.sh
# over SSH as ctfbuilder, with sudo). Native build: real nginx + a real
# git repo (same mechanic as cloudbreak-beginner-gitleak) + the box's
# own two Flask services (app.py, vault.py), no Docker anywhere -- a
# direct translation of this same box's own docker/entrypoint.sh (see
# ctf-orchestrator/boxes-src/cloudbreak-legendary-fullstack/docker/).
# Idempotent (rebuilds the git repo from scratch each run).
#
# Flags are STATIC (same convention as every other Halcyon-series VM):
# derived once from a fixed release secret at provisioning time, baked
# into this image -- not per-deployment-secret like the Docker build.
# Reuses the box's own real flags/generate_flags.py verbatim (scp'd in
# by provision.sh), so there's exactly one place the HMAC formula lives.
set -euo pipefail

: "${RELEASE_SECRET:?RELEASE_SECRET must be passed in (never hardcode it here -- this script is public)}"
export CTF_SECRET="$RELEASE_SECRET"
VAULT_SSH_PASSWORD="Fullstack-Vault-Rotate-77!"  # fixed/narrative -- discoverable only via the stolen vault secret

echo "[*] Initializing Nimbus Freight fullstack deployment..."

echo "== nginx site config (no dotfile-deny block, same convention as gitleak) =="
sudo cp /tmp/nginx-default.conf /etc/nginx/sites-available/default

echo "== Python venv + the app's real pip dependencies =="
sudo python3 -m venv /opt/venv
sudo /opt/venv/bin/pip install -q --no-cache-dir -r /tmp/app/requirements.txt

echo "== Deploying the app source =="
sudo mkdir -p /opt/app
sudo cp /tmp/app/app.py /tmp/app/vault.py /tmp/app/generate_flags.py /opt/app/
sudo cp -r /tmp/app/app-templates /opt/app/templates
sudo cp -r /tmp/app/app-static /opt/app/static

flag() { /opt/venv/bin/python3 /opt/app/generate_flags.py "$1"; }

echo "== Flag substitution, before anything gets committed to git =="
rm -rf /tmp/site
mkdir -p /tmp/site
cp /tmp/seed/web/index.html /tmp/seed/web/status.html /tmp/seed/web/robots.txt /tmp/site/
cp /tmp/seed/templates/secrets.yml /tmp/site/secrets.yml.staged

sed -i "s/FLAG3_PLACEHOLDER/$(flag 3)/" /tmp/site/robots.txt
sed -i "s/FLAG4_PLACEHOLDER/$(flag 4)/" /tmp/site/secrets.yml.staged

echo "== The legacy static site's own git repo -- a real secret committed, =="
echo "== then removed, recoverable only from history via the exposed .git =="
export GIT_AUTHOR_NAME="deploy-bot" GIT_AUTHOR_EMAIL="deploy@nimbusfreight.internal"
export GIT_COMMITTER_NAME="deploy-bot" GIT_COMMITTER_EMAIL="deploy@nimbusfreight.internal"
export GIT_AUTHOR_DATE="2026-09-01T09:00:00" GIT_COMMITTER_DATE="2026-09-01T09:00:00"

sudo rm -rf /var/www/legacy
sudo mkdir -p /var/www/legacy
sudo chown "$(whoami):$(whoami)" /var/www/legacy
cd /var/www/legacy
git init -q -b main
cp /tmp/site/index.html /tmp/site/status.html /tmp/site/robots.txt .
cp /tmp/site/secrets.yml.staged secrets.yml
git add -A
git commit -q -m "Initial legacy static site + deploy secrets"

export GIT_AUTHOR_DATE="2026-11-01T10:15:00" GIT_COMMITTER_DATE="2026-11-01T10:15:00"
git rm -q secrets.yml
git commit -q -m "Decommission: move to the new platform, drop secrets.yml"

git update-server-info

sudo chown -R www-data:www-data /var/www/legacy
cd /tmp

echo "== vault-ops account (the SSH foothold -- password only ever recoverable via the vault secret) =="
sudo id -u vault-ops >/dev/null 2>&1 || sudo useradd -m -s /bin/bash vault-ops
echo "vault-ops:${VAULT_SSH_PASSWORD}" | sudo chpasswd

HOME_DIR="/home/vault-ops"
flag 7 | sudo tee "$HOME_DIR/user.txt" >/dev/null
sudo tee "$HOME_DIR/notes.txt" >/dev/null <<'EOF'
Ops gave me passwordless sudo on 'man' ages ago, for looking up flags
on deploy scripts without having to ask someone with real access.
Never got around to asking for anything narrower.
EOF
sudo chown -R vault-ops:vault-ops "$HOME_DIR"
sudo chmod 600 "$HOME_DIR/user.txt"
sudo chmod 644 "$HOME_DIR/notes.txt"

echo "== A root-only file, reachable via the 'man' GTFOBins pager escape (flag 8) =="
sudo tee /var/log/deploy-audit.log >/dev/null <<EOF
[audit] secrets.yml removal didn't scrub it from git history
[audit] vault-ops still has an unscoped sudo grant on 'man'

Flag 8: $(flag 8)
EOF
sudo chown root:root /var/log/deploy-audit.log
sudo chmod 600 /var/log/deploy-audit.log

echo "== sudoers: vault-ops may run 'man' as root, no password =="
echo "vault-ops ALL=(ALL) NOPASSWD: /usr/bin/man" | sudo tee /etc/sudoers.d/vault-ops >/dev/null
sudo chmod 440 /etc/sudoers.d/vault-ops

echo "== Post-escalation checkpoint (flag 9) + final root flag (flag 10) =="
sudo mkdir -p /root
sudo tee /root/decommission_notes.txt >/dev/null <<EOF
This whole chain traces back to one thing: an access key that outlived
the static site it was issued for, plus an internal service that
trusted it forever. Everything after that was just connecting the dots.

Flag 9: $(flag 9)
EOF
sudo chmod 600 /root/decommission_notes.txt

flag 10 | sudo tee /root/root.txt >/dev/null
sudo chmod 600 /root/root.txt

echo "== systemd services for the two Flask apps (replaces backgrounding in entrypoint.sh) =="
sudo tee /etc/systemd/system/cb-fullstack-app.service >/dev/null <<EOF
[Unit]
Description=cloudbreak-legendary-fullstack -- Nimbus Freight platform app
After=network.target

[Service]
ExecStart=/opt/venv/bin/python3 /opt/app/app.py
WorkingDirectory=/opt/app
Environment=CTF_SECRET=${CTF_SECRET}
Restart=always
User=root

[Install]
WantedBy=multi-user.target
EOF
sudo tee /etc/systemd/system/cb-fullstack-vault.service >/dev/null <<EOF
[Unit]
Description=cloudbreak-legendary-fullstack -- internal vault service
After=network.target

[Service]
ExecStart=/opt/venv/bin/python3 /opt/app/vault.py
WorkingDirectory=/opt/app
Environment=CTF_SECRET=${CTF_SECRET}
Restart=always
User=root

[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now cb-fullstack-app cb-fullstack-vault

echo "== Enabling SSH password auth for vault-ops only (everyone else stays key-only) =="
sudo tee /etc/ssh/sshd_config.d/90-vault-ops-password-auth.conf >/dev/null <<'EOF'
Match User vault-ops
    PasswordAuthentication yes
EOF
sudo chmod 644 /etc/ssh/sshd_config.d/90-vault-ops-password-auth.conf
sudo sshd -t

echo "== Restarting services =="
sudo systemctl restart nginx
sudo systemctl enable nginx

# Same sshd socket-activation gotcha confirmed on earlier boxes: kill
# any stray listener before restarting, or roughly half of new
# connections can be served by a stale process running an old sshd_config.
sudo pkill -9 -f 'sshd: /usr/sbin/sshd -D \[listener\]' 2>/dev/null || true
sleep 1
sudo systemctl restart ssh
sudo systemctl enable ssh

echo "Done."
