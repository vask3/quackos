#!/bin/sh
set -eu

# 1. Identity & English locale/environment
echo "vasko-os" > /etc/hostname
mkdir -p /etc/vasko-os /root/.ssh /var/local/notes /var/log
chmod 700 /root/.ssh

cat <<'ENVFILE' > /etc/environment
LANG=C.UTF-8
LC_ALL=C.UTF-8
EDITOR=nano
PAGER=less
ENVFILE

# Lock root password until first-boot setup prompts for it
printf "root:vasko123\n" | chpasswd

# Enable serial console login
sed -i 's/^#ttyS0/ttyS0/' /etc/inittab 2>/dev/null || true

# Enable community repo if commented
if [ -f /etc/apk/repositories ]; then
  sed -i 's/^#\(.*community\)/\1/' /etc/apk/repositories
fi

# Keep /etc/motd clean (no raw ANSI codes)
cat <<'MOTD' > /etc/motd
VASKO-OS (Alpine Linux + OpenRC) - Type `guide` for a 10-minute command map.
MOTD

# 2. Duck banner (rendered cleanly only on interactive shells)
cat <<'MOTD_SCRIPT' > /etc/profile.d/00-vasko-banner.sh
#!/bin/sh
export LANG=C.UTF-8
export LC_ALL=C.UTF-8
export EDITOR=nano
export PAGER=less

case "$-" in
  *i*)
    printf '\033[1;33m       __\033[0m\n'
    printf '\033[1;33m     <(o )___   \033[1;36mVASKO-OS\033[0m  (Alpine + OpenRC)\n'
    printf '\033[1;33m      ( .__> /  \033[0m10-min guide: \033[1;32mguide\033[0m | \033[1;32mtour\033[0m | \033[1;32mdoctor\033[0m | \033[1;32msysinfo\033[0m\n'
    printf '\033[1;33m       `----'\''   \033[0mDaily tools:  \033[1;32mprocs\033[0m | \033[1;32msvc\033[0m   | \033[1;32mpkg\033[0m    | \033[1;32mssh-to\033[0m\n'
    ;;
esac
MOTD_SCRIPT
chmod +x /etc/profile.d/00-vasko-banner.sh

# 3. Prompt & aliases
cat <<'PROF' > /etc/profile.d/10-vasko-prompt.sh
__vasko_status() {
  rc=$?
  if [ "$rc" -eq 0 ]; then
    printf '\033[1;32mOK\033[0m'
  else
    printf '\033[1;31mERR:%s\033[0m' "$rc"
  fi
}
export PS1='[\033[1;36m\u@\033[1;33m\h\033[0m \033[1;34m\w\033[0m | $(__vasko_status)]\$ '
alias ll='ls -la --color=auto' 2>/dev/null || alias ll='ls -la'
alias la='ls -A --color=auto' 2>/dev/null || alias la='ls -A'
alias mem='free -h 2>/dev/null || head -n 4 /proc/meminfo'
alias disk='df -h'
alias ip4='ip -4 -br addr 2>/dev/null || ifconfig'
alias gs='git status -sb'
alias gl='git log --oneline -n 10'
PROF
chmod +x /etc/profile.d/10-vasko-prompt.sh

# 4. First-boot password setup service
mkdir -p /usr/local/sbin
cat <<'FIRSTBOOT_BIN' > /usr/local/sbin/vasko-firstboot
#!/bin/sh
set -u
FLAG="/etc/vasko-os/initialized"
[ -f "$FLAG" ] && exit 0

echo ""
echo "=================================================="
echo "  VASKO-OS FIRST BOOT SETUP"
echo "=================================================="
echo "Set a root password for this machine."

TTY_DEV="/dev/ttyS0"
[ -c /dev/tty0 ] && [ ! -c /dev/ttyS0 ] && TTY_DEV="/dev/tty0"

while true; do
  printf "New root password: " > "$TTY_DEV"
  stty -echo < "$TTY_DEV" 2>/dev/null || true
  IFS= read -r p1 < "$TTY_DEV"
  stty echo < "$TTY_DEV" 2>/dev/null || true
  echo "" > "$TTY_DEV"

  printf "Confirm root password: " > "$TTY_DEV"
  stty -echo < "$TTY_DEV" 2>/dev/null || true
  IFS= read -r p2 < "$TTY_DEV"
  stty echo < "$TTY_DEV" 2>/dev/null || true
  echo "" > "$TTY_DEV"

  if [ -z "$p1" ]; then
    echo "Password cannot be empty." > "$TTY_DEV"
  elif [ "$p1" != "$p2" ]; then
    echo "Passwords do not match. Try again." > "$TTY_DEV"
  else
    printf 'root:%s\n' "$p1" | chpasswd
    break
  fi
done

printf "Generate an ed25519 SSH key now? [Y/n]: " > "$TTY_DEV"
IFS= read -r gen_ssh < "$TTY_DEV" || gen_ssh="y"
case "$gen_ssh" in
  n|N) ;;
  *)
    if [ ! -f /root/.ssh/id_ed25519 ]; then
      ssh-keygen -t ed25519 -N "" -f /root/.ssh/id_ed25519 >/dev/null 2>&1 || true
      echo "SSH public key:" > "$TTY_DEV"
      cat /root/.ssh/id_ed25519.pub > "$TTY_DEV" 2>/dev/null || true
    fi
    ;;
esac

date -u '+%Y-%m-%dT%H:%M:%SZ' > "$FLAG"
echo "Setup complete. Run 'guide' to start." > "$TTY_DEV"
FIRSTBOOT_BIN
chmod +x /usr/local/sbin/vasko-firstboot

cat <<'FIRSTBOOT_SVC' > /etc/init.d/vasko-firstboot
#!/sbin/openrc-run
name="vasko-firstboot"
description="Interactive first-boot password & SSH setup"
depend() {
    need localmount
    after sysctl
}
start() {
    if [ -f /etc/vasko-os/initialized ]; then
        return 0
    fi
    ebegin "Running VASKO-OS first-boot setup"
    /usr/local/sbin/vasko-firstboot
    eend $?
}
FIRSTBOOT_SVC
chmod +x /etc/init.d/vasko-firstboot
rc-update del vasko-firstboot default 2>/dev/null || true || true

# 5. Educational background service (vasko-lab)
cat <<'SVC' > /etc/init.d/vasko-lab
#!/sbin/openrc-run
name="vasko-lab"
description="Educational 30s heartbeat logger"
command="/bin/sh"
command_args="-c 'while true; do printf \"%s beat\n\" \"\$(date -u +%H:%M:%S)\" >> /var/log/vasko-lab.log; sleep 30; done'"
command_background="yes"
pidfile="/run/${RC_SVCNAME}.pid"
depend() {
    need localmount
}
SVC
chmod +x /etc/init.d/vasko-lab
rc-update add vasko-lab default || true

# Enable sshd on boot if installed
if [ -x /etc/init.d/sshd ]; then
  rc-update add sshd default || true
fi

# 6. CLI commands (transparent wrappers showing real underlying tools)
cat <<'BIN' > /usr/local/bin/guide
#!/bin/sh
cat <<'TXT'
=== VASKO-OS 10-MINUTE COMMAND MAP ===
tour               -> full quick system check
doctor             -> health check (disk, RAM, DNS, services)
sysinfo            -> host, kernel, uptime, memory, disk
procs / top-mem    -> processes & heaviest memory users (ps)
kill-name <name>   -> safely find & stop processes by name
svc <cmd> [name]   -> OpenRC services (list|status|start|stop|restart|enable)
pkg <cmd> [args]   -> Alpine packages (update|search|add|info|del)
ports / myip       -> listening sockets & IP addresses
netcheck [host]    -> routing, DNS & outbound connectivity test
logs [n]           -> recent vasko-lab & system logs
findbig [path]     -> largest directories/files (du)
note <add|list|rm> -> quick notes in /var/local/notes
ssh-key / ssh-to   -> generate ed25519 key / connect via SSH
TXT
BIN
chmod +x /usr/local/bin/guide

cat <<'BIN' > /usr/local/bin/sysinfo
#!/bin/sh
echo "=== SYSTEM INFO ==="
echo "Hostname : $(hostname)"
echo "Kernel   : $(uname -srm)"
echo "Uptime   : $(uptime 2>/dev/null || cat /proc/uptime)"
echo "--- Memory ---"
free -h 2>/dev/null || head -n 4 /proc/meminfo
echo "--- Disk ---"
df -h / 2>/dev/null || df -h
BIN
chmod +x /usr/local/bin/sysinfo

cat <<'BIN' > /usr/local/bin/procs
#!/bin/sh
if ps -eo pid,ppid,vsz,rss,comm >/dev/null 2>&1; then
  ps -eo pid,ppid,vsz,rss,comm
else
  ps
fi
BIN
chmod +x /usr/local/bin/procs

cat <<'BIN' > /usr/local/bin/top-mem
#!/bin/sh
if ps -eo pid,rss,vsz,comm --sort=-rss >/dev/null 2>&1; then
  ps -eo pid,rss,vsz,comm --sort=-rss | head -n 15
else
  ps | head -n 15
fi
BIN
chmod +x /usr/local/bin/top-mem

cat <<'BIN' > /usr/local/bin/kill-name
#!/bin/sh
name="${1:?Usage: kill-name <process-name>}"
pids=$(pgrep -f "$name" 2>/dev/null || true)
if [ -z "$pids" ]; then
  echo "No matching process for: $name"
  exit 1
fi
echo "Matching PIDs: $pids"
printf "Send SIGTERM? [y/N]: "
read -r ans
case "$ans" in
  y|Y) kill $pids ;;
  *) echo "Cancelled." ;;
esac
BIN
chmod +x /usr/local/bin/kill-name

cat <<'BIN' > /usr/local/bin/svc
#!/bin/sh
cmd="${1:-list}"
case "$cmd" in
  list)    rc-status ;;
  status)  rc-service "${2:?Specify service}" status ;;
  start)   rc-service "${2:?Specify service}" start ;;
  stop)    rc-service "${2:?Specify service}" stop ;;
  restart) rc-service "${2:?Specify service}" restart ;;
  enable)  rc-update add "${2:?Specify service}" default ;;
  *) echo "Usage: svc [list|status|start|stop|restart|enable] [service]" ;;
esac
BIN
chmod +x /usr/local/bin/svc

cat <<'BIN' > /usr/local/bin/pkg
#!/bin/sh
cmd="${1:-help}"
shift || true
case "$cmd" in
  update) apk update ;;
  search) apk search "$@" ;;
  add)    apk add "$@" ;;
  info)   apk info "$@" ;;
  del)    apk del "$@" ;;
  *) echo "Usage: pkg [update|search|add|info|del] [args]" ;;
esac
BIN
chmod +x /usr/local/bin/pkg

cat <<'BIN' > /usr/local/bin/ports
#!/bin/sh
if command -v ss >/dev/null 2>&1; then
  ss -tulnp
elif command -v netstat >/dev/null 2>&1; then
  netstat -tulnp
else
  cat /proc/net/tcp /proc/net/tcp6 2>/dev/null | head -n 20
fi
BIN
chmod +x /usr/local/bin/ports

cat <<'BIN' > /usr/local/bin/myip
#!/bin/sh
ip -br addr 2>/dev/null || ifconfig
BIN
chmod +x /usr/local/bin/myip

cat <<'BIN' > /usr/local/bin/netcheck
#!/bin/sh
host="${1:-1.1.1.1}"
echo "--- Interfaces ---"
myip
echo "--- Default route ---"
ip route show default 2>/dev/null || true
echo "--- Ping $host ---"
ping -c 2 -W 2 "$host" 2>&1 || true
echo "--- DNS check (alpinelinux.org) ---"
getent hosts alpinelinux.org 2>&1 || nslookup alpinelinux.org 2>&1 || true
BIN
chmod +x /usr/local/bin/netcheck

cat <<'BIN' > /usr/local/bin/logs
#!/bin/sh
n="${1:-15}"
echo "--- /var/log/vasko-lab.log ---"
tail -n "$n" /var/log/vasko-lab.log 2>/dev/null || echo "(no entries)"
echo "--- /var/log/messages ---"
tail -n "$n" /var/log/messages 2>/dev/null || echo "(no entries)"
BIN
chmod +x /usr/local/bin/logs

cat <<'BIN' > /usr/local/bin/findbig
#!/bin/sh
target="${1:-/}"
du -xh "$target" 2>/dev/null | sort -hr | head -n 15
BIN
chmod +x /usr/local/bin/findbig

cat <<'BIN' > /usr/local/bin/note
#!/bin/sh
dir="/var/local/notes"
mkdir -p "$dir"
cmd="${1:-list}"
case "$cmd" in
  add)
    shift
    msg="$*"
    [ -z "$msg" ] && { echo "Usage: note add <text>"; exit 1; }
    printf '%s | %s\n' "$(date -u '+%Y-%m-%d %H:%M')" "$msg" >> "$dir/notes.txt"
    echo "Saved."
    ;;
  list)
    cat "$dir/notes.txt" 2>/dev/null || echo "(no notes yet)"
    ;;
  rm)
    rm -f "$dir/notes.txt"
    echo "Cleared."
    ;;
  *) echo "Usage: note [add <text>|list|rm]" ;;
esac
BIN
chmod +x /usr/local/bin/note

cat <<'BIN' > /usr/local/bin/ssh-key
#!/bin/sh
mkdir -p /root/.ssh && chmod 700 /root/.ssh
if [ ! -f /root/.ssh/id_ed25519 ]; then
  ssh-keygen -t ed25519 -N "" -f /root/.ssh/id_ed25519
fi
echo "Public key:"
cat /root/.ssh/id_ed25519.pub
BIN
chmod +x /usr/local/bin/ssh-key

cat <<'BIN' > /usr/local/bin/ssh-to
#!/bin/sh
target="${1:?Usage: ssh-to user@host}"
exec ssh -o StrictHostKeyChecking=accept-new "$target"
BIN
chmod +x /usr/local/bin/ssh-to

cat <<'BIN' > /usr/local/bin/tour
#!/bin/sh
echo "[1/4] Host & kernel: $(hostname) / $(uname -r)"
echo "[2/4] Memory & disk:"
free -h 2>/dev/null || head -n 3 /proc/meminfo
df -h / | tail -n 2
echo "[3/4] Network:"
myip
echo "[4/4] Services:"
rc-status -s 2>/dev/null || true
BIN
chmod +x /usr/local/bin/tour

cat <<'BIN' > /usr/local/bin/doctor
#!/bin/sh
echo "=== VASKO-OS DOCTOR ==="
echo "Root disk usage: $(df -h / | awk 'NR==2 {print $5 " (" $3 "/" $2 ")"}')"
echo "MemFree        : $(awk '/MemFree/ {print $2 " " $3}' /proc/meminfo)"
echo "vasko-lab      : $(rc-service vasko-lab status 2>&1 | head -n 1)"
echo "sshd           : $(rc-service sshd status 2>&1 | head -n 1)"
echo "DNS test       : $(getent hosts alpinelinux.org >/dev/null 2>&1 && echo OK || echo FAIL)"
BIN
chmod +x /usr/local/bin/doctor

# 7. SSH daemon drop-in config
mkdir -p /etc/ssh/sshd_config.d
cat <<'SSHD' > /etc/ssh/sshd_config.d/99-vasko.conf
PubkeyAuthentication yes
PasswordAuthentication yes
PermitRootLogin yes
SSHD
