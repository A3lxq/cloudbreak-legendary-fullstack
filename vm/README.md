# VM / OVA -- Fullstack

Guest OS: **Ubuntu Server 24.04 LTS** (official cloud image), via
QEMU/KVM + cloud-init (NoCloud). Native build -- real nginx, a real git
repo (same mechanic as `cloudbreak-beginner-gitleak`), and the box's
two real Flask services (`app.py`, `vault.py`) as systemd services, no
Docker anywhere, matching this box's own Dockerfile's package list
exactly. Unlike `debian:12-slim` (the Docker build's base, which
excludes man pages/docs at install time by default), the official
Ubuntu cloud image does *not* exclude them, so there's no equivalent
of the Docker build's `rm /etc/dpkg/dpkg.cfg.d/docker` step needed here
-- `man-db`/`manpages` just install normally.

Flags are **static**, baked in once at provisioning time from a fixed
release secret (not a per-deployment secret like the Docker build
uses) -- every copy of the exported OVA has the same flags. The
release secret itself is never committed; `organizer/release-secret.txt`
(gitignored) holds it, and `organizer/verify.py` uses it to check
submissions.

This box is the game's own finale, synthesizing two earlier mechanics
into one chain: a real exposed `.git` directory (same as
`cloudbreak-beginner-gitleak`) leaks a cloud-style access key, which
then unlocks an internal vault service reachable only through the main
app's own SSRF-vulnerable `/fetch` endpoint (same as
`cloudbreak-intermediate-metadata`). The final privesc is genuinely
novel in this project: `man`-db only ever invokes its configured pager
when stdout is a real terminal, so `sudo man man` followed by `!<cmd>`
(the classic GTFOBins pager escape) needs an actual interactive pty
(`ssh -tt`) -- a plain non-interactive `ssh host 'sudo man man'` just
dumps the formatted page straight to stdout and never touches the
pager at all (confirmed directly while building this box's original
Docker image). `verify.sh` drives this with `man_privesc.py`, a small
pty-driving helper (`select`/`os.read`, stdlib only) adapted
near-verbatim from `ctf-orchestrator`'s own test for the real
Docker/Kubernetes box, written to the guest over the SSH session's own
stdin and run there against `vault-ops@localhost`.

## Layout

```
vm/
    images/            base cloud image (downloaded, gitignored, large)
    cloud-init/        user-data.yaml, meta-data.yaml, network-config.yaml
                       (committed -- this IS the reproducible setup)
    seed/              generated cloud-init seed.img (gitignored)
    disks/             the VM's writable qcow2 disk (gitignored, large)
    keys/              build-only SSH keypair (gitignored -- never shared
                       with players; regenerate your own if rebuilding)
    scripts/
        box.sh                full build in one command (create -> boot
                               -> provision -> verify -> export -> OVA)
        create-disk.sh         build the disk + seed from the base image
        boot-vm.sh             start the VM (host-only networking)
        stop-vm.sh             clean shutdown
        provision.sh           (host) deploy the challenge via SSH
        remote-provision.sh    (runs inside the VM) actual setup logic --
                               a direct translation of this box's own
                               docker/entrypoint.sh, no Docker involved
        man_privesc.py          drives the real interactive-pty 'man'
                               GTFOBins escape, run inside the guest
        verify.sh               proves all 10 flags work, over SSH
        export-vm.sh            snapshot + flatten to a standalone qcow2
        export-ova.sh            package that into a standard OVA
```

## Build from source

```
cd vm
# put ubuntu-24.04-server-cloudimg-amd64.img in images/ first
# put your own ed25519 keypair in keys/ctfbuilder_ed25519[.pub],
# and reference the .pub in cloud-init/user-data.yaml
# generate a release secret: openssl rand -hex 32 > ../organizer/release-secret.txt
./scripts/box.sh
```

Or run the individual steps by hand (same sequence `box.sh` runs):
`create-disk.sh` -> `boot-vm.sh` -> `provision.sh` -> `verify.sh` ->
`export-vm.sh` -> `export-ova.sh`.

Before committing or uploading, run `../scripts/check-flag-leak.sh`
from the repo root to confirm no real flag value ever landed in the
tracked source tree.

## Using the pre-built OVA

Download the `.ova` from this repo's Releases page, then File > Import
Appliance in VirtualBox (or Open in VMware Workstation/Fusion). Power
it on and wait for boot (a minute or so) -- everything is already set
up, nothing to configure. Find its IP (depends on your chosen
networking mode) and browse to HTTP (80, the legacy static site),
HTTP (5000, the platform app), or SSH (22).

**This is an intentionally vulnerable machine. Import it only on an
isolated network.**
