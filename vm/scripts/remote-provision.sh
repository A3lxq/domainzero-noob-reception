#!/usr/bin/env bash
# remote-provision.sh — runs INSIDE the guest (invoked by provision.sh
# over SSH as ctfbuilder, with sudo). Native build: real samba +
# openssh-server, no Docker anywhere -- a direct translation of this
# same box's own docker/entrypoint.sh (see
# ctf-orchestrator/boxes-src/domainzero-noob-reception/docker/). Idempotent.
#
# Flags are STATIC (same convention as every other Halcyon-series VM):
# derived once from a fixed release secret at provisioning time, baked
# into this image -- not per-deployment-secret like the Docker build.
# Unlike earlier Halcyon boxes (which reimplemented the HMAC formula
# inline via a python3 -c one-liner), this reuses the box's own real
# flags/generate_flags.py verbatim (scp'd in by provision.sh), so
# there's exactly one place the HMAC formula lives, not two.
set -euo pipefail

: "${RELEASE_SECRET:?RELEASE_SECRET must be passed in (never hardcode it here -- this script is public)}"
export CTF_SECRET="$RELEASE_SECRET"
SVC_PASSWORD="Reception2024!"  # fixed/narrative -- discoverable via the leaked config backup, same for every team by design (matches the Docker build exactly)

flag() { python3 /tmp/generate_flags.py "$1"; }

echo "[*] Initializing Meridian Systems Reception Server..."

echo "== Samba configuration =="
sudo tee /etc/samba/smb.conf >/dev/null <<'EOF'
[global]
    workgroup = MERIDIAN
    server string = Meridian Systems Reception File Server
    security = user
    map to guest = Bad User
    guest account = nobody
    log level = 0

[reception]
    path = /srv/shares/reception
    guest ok = yes
    browseable = yes
    read only = yes

[ops-archive]
    path = /srv/shares/ops-archive
    guest ok = yes
    browseable = no
    read only = yes

[secure-ops]
    path = /srv/shares/secure-ops
    guest ok = no
    browseable = yes
    read only = yes
    valid users = svc_helpdesk
EOF

echo "== svc_helpdesk account (also the SMB account, and the SSH foothold) =="
sudo id -u svc_helpdesk >/dev/null 2>&1 || sudo useradd -m -s /bin/bash svc_helpdesk
echo "svc_helpdesk:${SVC_PASSWORD}" | sudo chpasswd
sudo mkdir -p /var/lib/samba/private
printf '%s\n%s\n' "${SVC_PASSWORD}" "${SVC_PASSWORD}" | sudo smbpasswd -s -a svc_helpdesk

echo "== Share content, flags substituted in place =="
sudo mkdir -p /srv/shares/reception /srv/shares/ops-archive /srv/shares/secure-ops

sudo tee /srv/shares/reception/welcome.txt >/dev/null <<EOF
====================================================================
MERIDIAN SYSTEMS -- Reception File Server
====================================================================
Welcome, contractor. This share is open to anyone on the engagement
network -- front-desk visitor info, building maps, and general
onboarding material live here.

Recon flag: $(flag 1)

If you're here for the red-team assessment: start by looking around.
Not everything useful is advertised on this share.
====================================================================
EOF

sudo tee /srv/shares/reception/staff_directory.txt >/dev/null <<EOF
MERIDIAN SYSTEMS -- Staff Directory (uncontrolled copy)
========================================================
Name                Username
--------------------------------------------------------
Jordan Alvarez       j.alvarez
Priya Natarajan      p.natarajan
Marcus Webb          m.webb
Helpdesk (shared)    svc_helpdesk
Dana Kowalski        d.kowalski
IT Operations        svc_ops

Directory flag: $(flag 2)

Note from IT: config backups are kept on the "ops-archive" share, not
on this one. It's not listed when you browse the server -- connect to
it directly by name.
EOF

sudo tee /srv/shares/ops-archive/readme.txt >/dev/null <<EOF
IT Operations -- Config Archive
================================
Unlisted on purpose -- this share holds old configuration backups
that were never cleaned up after the helpdesk tooling migration.

Archive flag: $(flag 3)

See backup_svc_config.xml.bak if you need the old helpdesk service
account details (it was never rotated after the backup was taken).
EOF

sudo tee /srv/shares/ops-archive/backup_svc_config.xml.bak >/dev/null <<EOF
<!-- helpdesk-tooling-config.xml -- last known-good backup before migration -->
<!-- $(flag 4) -->
<config>
  <service name="svc_helpdesk">
    <account>svc_helpdesk</account>
    <!-- TODO: rotate before go-live. Nobody ever did. -->
    <password>Reception2024!</password>
    <notes>Also used for the helpdesk mailbox and, against policy,
    the account's own interactive login on the file server itself.</notes>
  </service>
</config>
EOF

sudo tee /srv/shares/secure-ops/internal_memo.txt >/dev/null <<EOF
Internal memo -- Ops team only
===============================
If you can read this, you've authenticated as svc_helpdesk. Good.

Restricted flag: $(flag 5)

Reminder: svc_helpdesk's password also works over SSH on this same
server (port 22) -- same account, same bad habit of reusing it
everywhere. Use it to get an actual shell if you need one.
EOF

sudo chmod -R a+rX /srv/shares

echo "== svc_helpdesk's home: SSH foothold (flag 6) + privesc hint (flag 7) =="
HOME_DIR="/home/svc_helpdesk"
flag 6 | sudo tee "$HOME_DIR/user.txt" >/dev/null

sudo tee "$HOME_DIR/notes.txt" >/dev/null <<EOF
To-do:
- Stop reusing the helpdesk password everywhere (yeah, right).
- IT gave me passwordless sudo on 'less' ages ago so I can review
  logs without bugging ops for root. Never got around to asking for
  anything narrower.

Flag 7: $(flag 7)
EOF
sudo chown -R svc_helpdesk:svc_helpdesk "$HOME_DIR"
sudo chmod 600 "$HOME_DIR/user.txt"
sudo chmod 644 "$HOME_DIR/notes.txt"

echo "== A root-only log, reachable via the 'less' GTFOBins trick (flag 8) =="
sudo mkdir -p /var/log
sudo tee /var/log/secure_ops.log >/dev/null <<EOF
[ops] rotation reminder dispatched again, still ignored
[ops] svc_helpdesk password unchanged since onboarding

Flag 8: $(flag 8)
EOF
sudo chown root:root /var/log/secure_ops.log
sudo chmod 600 /var/log/secure_ops.log

echo "== sudoers: svc_helpdesk may run 'less' as root, no password =="
echo "svc_helpdesk ALL=(ALL) NOPASSWD: /usr/bin/less" | sudo tee /etc/sudoers.d/svc_helpdesk >/dev/null
sudo chmod 440 /etc/sudoers.d/svc_helpdesk

echo "== Post-escalation checkpoint (flag 9) + final root flag (flag 10) =="
sudo mkdir -p /root
sudo tee /root/decommission_notes.txt >/dev/null <<EOF
This box is slated for decommission once the helpdesk tooling
migration finishes. Nobody's touched it in months -- which is
probably how you got this far.

Flag 9: $(flag 9)
EOF
sudo chmod 600 /root/decommission_notes.txt

flag 10 | sudo tee /root/root.txt >/dev/null
sudo chmod 600 /root/root.txt

echo "== Enabling SSH password auth for svc_helpdesk only (everyone else stays key-only) =="
sudo tee /etc/ssh/sshd_config.d/90-svc-helpdesk-password-auth.conf >/dev/null <<'EOF'
Match User svc_helpdesk
    PasswordAuthentication yes
EOF
sudo chmod 644 /etc/ssh/sshd_config.d/90-svc-helpdesk-password-auth.conf
sudo sshd -t

echo "== Restarting services =="
sudo systemctl restart smbd nmbd
sudo systemctl enable smbd nmbd

# Same sshd socket-activation gotcha confirmed on noob-orientation-server:
# kill any stray listener before restarting, or roughly half of new
# connections can be served by a stale process running an old sshd_config.
sudo pkill -9 -f 'sshd: /usr/sbin/sshd -D \[listener\]' 2>/dev/null || true
sleep 1
sudo systemctl restart ssh
sudo systemctl enable ssh

echo "Done."
