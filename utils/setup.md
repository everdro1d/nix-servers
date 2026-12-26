# Setup Guide
Everything needed to setup this server config.
- Sanitized secrets flake will be pushed to another branch in a while.
- Client dotfiles: [nixos](https://everdro1d.github.io/dotfiles/)

## Ensure Exists
- `/etc/nixos/nix-secrets` (chown by main/admin user and chmod 700 or 770)
- `/dev/shm/backup.txt` (or master.txt - ensure update identityPaths)
- `/var/lib/nix-secrets/identities.txt` (should autogen on first rebuild)

---

## Setup nix-secrets
- add host key to recipient aliases
- update the input to update recipient lists
- rekey (ensure backup/master key exists when setting up a new host)
- `sudo nix-secrets rekey -a -F $FLAKE` (shouldn't need this but: `-i /dev/shm/master.txt`)
- rm the master key (/dev/shm/ is stored in memory not disk)
- commit & update input in dotfiles

---

## Rebuild
This should use the backup/master key to decrypt everything and rebuild properly
the first time. Then the host key should be generated and you can update the
recipients.

---

## Login to
- Tailscale

---
