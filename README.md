# Domain Zero Directory -- Reception

![banner](banner.jpeg)

**Difficulty: Noob tier.** The first box of **Domain Zero Directory**,
a new 8-tier red-team game -- a separate ladder from
[The Halcyon Protocol](https://github.com/A3lxq?tab=repositories&q=synnefo-)
series, telling one escalating on-prem corporate red-team engagement
against the fictional "Meridian Systems" enterprise, climbing toward a
full Active Directory compromise in later tiers.

This box: anonymous SMB share enumeration, discovering an unlisted
share by name, a leaked config-backup credential, SSH foothold via
password reuse, and a sudo/GTFOBins (`less`) privilege escalation.
10 real flags, no decoys.

> "GHOST-0 was never closed. Whoever opened that ticket thought it was
> one account. It wasn't." — see [`STORY.md`](STORY.md) for the full
> case file.

## Running it

This box is built and provisioned per-team by
[ctf-orchestrator](https://github.com/A3lxq/CTF-orchestrator) (Docker
or Kubernetes backend) -- this repo holds the box's own source
(`docker/Dockerfile`, `docker/entrypoint.sh`, the per-team
`CTF_SECRET`/HMAC flag scheme) which the orchestrator pulls in as a git
submodule under its own `boxes-src/domainzero-noob-reception/`.

To build and run it standalone for testing:
```bash
cd docker
docker build -t ctf-boxes/domainzero-noob-reception:latest .
docker run -d -e CTF_SECRET=<any-string> -p 445:445 -p 139:139 -p 22:22 \
    ctf-boxes/domainzero-noob-reception:latest
```

## More

- [`STORY.md`](STORY.md) — the in-universe case file
