#!/usr/bin/env bash
# provision.sh — runs ON THE HOST. Copies the site content, Flask app
# source, man-privesc helper, and remote-provision.sh into the VM and
# runs it there.
set -euo pipefail
cd "$(dirname "$0")/.."

KEY="keys/ctfbuilder_ed25519"
PORT=2219
HOST="ctfbuilder@127.0.0.1"
SSH_OPTS=(-i "$KEY" -p "$PORT" -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10)

echo "== Waiting for SSH =="
for i in $(seq 1 60); do
  if ssh "${SSH_OPTS[@]}" "$HOST" 'echo ok' >/dev/null 2>&1; then
    echo "SSH is up."
    break
  fi
  sleep 5
  [ "$i" -eq 60 ] && { echo "VM never came up over SSH after 5 minutes." >&2; exit 1; }
done

echo "== Waiting for cloud-init to fully finish =="
ssh "${SSH_OPTS[@]}" "$HOST" 'sudo cloud-init status --wait'

RELEASE_SECRET=$(cat ../organizer/release-secret.txt)

echo "== Copying site content, the Flask app source, and remote-provision.sh =="
ssh "${SSH_OPTS[@]}" "$HOST" 'mkdir -p /tmp/seed/web /tmp/seed/templates /tmp/app'
scp -i "$KEY" -P "$PORT" -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=/dev/null \
  ../docker/web/index.html ../docker/web/status.html ../docker/web/robots.txt "$HOST:/tmp/seed/web/"
scp -i "$KEY" -P "$PORT" -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=/dev/null \
  ../docker/templates/secrets.yml "$HOST:/tmp/seed/templates/"
scp -i "$KEY" -P "$PORT" -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=/dev/null \
  ../docker/app.py ../docker/vault.py ../flags/generate_flags.py ../docker/requirements.txt "$HOST:/tmp/app/"
scp -i "$KEY" -P "$PORT" -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=/dev/null -r \
  ../docker/app-templates ../docker/app-static "$HOST:/tmp/app/"
scp -i "$KEY" -P "$PORT" -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=/dev/null \
  scripts/remote-provision.sh ../docker/nginx-default.conf "$HOST:/tmp/"

echo "== Running remote-provision.sh =="
# RELEASE_SECRET is passed over the SSH session's environment only --
# never written into remote-provision.sh itself (that file is public).
ssh "${SSH_OPTS[@]}" "$HOST" "RELEASE_SECRET='$RELEASE_SECRET' bash /tmp/remote-provision.sh"

echo "Done. Next: ./scripts/verify.sh"
