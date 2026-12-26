# QuackOS

QuackOS is a lightweight, transparent, developer-friendly Linux distribution built on Alpine Linux and OpenRC (~135 MB QCOW2 / ~82 MB raw.gz). It ships with a clean duck-themed CLI and human-readable wrapper commands for learning Linux and daily server work.

## Highlights
- Tiny and fast: Alpine Linux + linux-virt + OpenRC
- Transparent build from a single customize.sh script via alpine-make-vm-image
- Built-in CLI map: guide, tour, doctor, sysinfo, svc, pkg, netcheck, and more
- Cloud & VM ready: QEMU (.qcow2) and DigitalOcean (.raw.gz) artifacts

## Downloads (v0.5)
- quackos-v0.5-x86_64.qcow2 (~135 MB) — QEMU / KVM / libvirt
- quackos-v0.5-digitalocean.raw.gz (~82 MB) — DigitalOcean Custom Images
- SHA256SUMS.txt — SHA-256 verification checksums

Verify with:
  sha256sum -c SHA256SUMS.txt

## Quick Start (QEMU)
  qemu-system-x86_64 -m 256M -nographic -serial mon:stdio -drive file=quackos-v0.5-x86_64.qcow2,if=virtio

Default login: root / vasko123 (change immediately with `passwd`).
Exit QEMU safely with `poweroff` inside the VM (or Ctrl+A, then x).

## Deploy on DigitalOcean
1. Upload quackos-v0.5-digitalocean.raw.gz to a public URL (GitHub Releases or Spaces).
2. Open Backups & Snapshots -> Custom Images -> Import via URL.
3. Choose Linux, select your region, and name it quackos-v0-5.
4. Create a Droplet from the imported image.

## Built-in CLI Toolkit
- guide        : 10-minute QuackOS command map
- tour         : quick overview of host, disk, network, and services
- doctor       : health check (disk, RAM, vasko-lab, sshd, DNS)
- sysinfo      : hostname, kernel, uptime, memory, disk
- procs        : list running processes
- top-mem      : heaviest memory users
- kill-name    : safely find and stop processes by name
- svc          : OpenRC helper (list|status|start|stop|restart|enable)
- pkg          : apk wrapper (update|search|add|info|del)
- ports / myip : listening sockets and IP addresses
- netcheck     : routing, DNS, and outbound connectivity check
- logs         : recent vasko-lab and system logs
- findbig      : largest directories and files
- note         : quick notes in /var/local/notes
- ssh-key      : generate an ed25519 SSH key
- ssh-to       : connect via SSH

## Pre-installed Packages
alpine-base, openssh-client, openssh-server, git, curl, ca-certificates, htop, tmux, nano, less, jq, tar, unzip, zip, procps, iproute2, bind-tools

## Default Services (OpenRC)
- sshd (configured via /etc/ssh/sshd_config.d/99-vasko.conf)
- vasko-lab (educational heartbeat service)

## License
MIT License. See Alpine Linux and upstream licenses for bundled packages.
