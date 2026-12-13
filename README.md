# Cloudbreak Pipeline -- Fullstack

![banner](banner.jpeg)

**Difficulty: Legendary tier.** The seventh box of **Cloudbreak
Pipeline**, a new 8-tier red-team game -- a separate ladder from
[The Halcyon Protocol](https://github.com/A3lxq?tab=repositories&q=synnefo-)
series, synthesizing the whole game's cloud-native arc into one final
engagement against the fictional "Nimbus Freight" logistics startup.

This box: a real exposed `.git` directory on a decommissioned legacy
static site (the same mechanic as `cloudbreak-beginner-gitleak`) leaks
a cloud-style access key -- committed, then removed, recoverable only
via the exposed directory's own commit history. That key unlocks a
small internal "vault" service bound to `127.0.0.1:8700`, reachable
only through the main platform app's own SSRF-vulnerable `/fetch`
endpoint (the same weak `"localhost"`-substring filter every other box
in this game uses -- `127.0.0.1` sails straight through). The vault
hands back a real SSH credential for a foothold with passwordless
`sudo` on `/usr/bin/man` -- a genuine GTFOBins pager escape (`sudo man
man`, then `!/bin/sh`) to a full root shell. 10 real flags, no decoys,
built entirely from mechanics already proven elsewhere in this game.

A real finding from building this box: `man`-db only ever invokes its
configured pager when stdout is a genuine terminal. A plain
non-interactive `ssh host 'sudo man man'` just dumps the formatted page
straight to stdout and never touches the pager at all -- the escape
genuinely needs an interactive pty (`ssh -tt`), not just a piped
command. Also: `debian:12-slim`'s own image excludes man pages at
install time by default (`/etc/dpkg/dpkg.cfg.d/docker`), so that
exclusion has to be removed before installing `man-db`/`manpages` or
there's nothing for the exploit to open at all.

> "I didn't find four new bugs here. I found the same three bugs,
> still unfixed, stitched to a fourth system nobody remembered
> existed." — Dana Okafor's note on Ticket 6; see
> [`STORY.md`](STORY.md) for the full case file.

## Running it

This box is built and provisioned per-team by
[ctf-orchestrator](https://github.com/A3lxq/CTF-orchestrator) (Docker
or Kubernetes backend) -- this repo holds the box's own source
(`docker/Dockerfile`, `docker/entrypoint.sh`, the per-team
`CTF_SECRET`/HMAC flag scheme) which the orchestrator pulls in as a
git submodule under its own
`boxes-src/cloudbreak-legendary-fullstack/`.

To build and run it standalone for testing:
```bash
cd docker
docker build -t ctf-boxes/cloudbreak-legendary-fullstack:latest .
docker run -d \
    -e CTF_SECRET=<any-string> \
    -p 22:22 -p 80:80 -p 5000:5000 \
    ctf-boxes/cloudbreak-legendary-fullstack:latest
```

## More

- [`STORY.md`](STORY.md) — the in-universe case file
