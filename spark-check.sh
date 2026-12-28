#!/bin/bash
# spark-check.sh — read-only check of one DGX Spark against the settings in
# https://al-engr.com/dgx-spark-how-we-run-them.html  (machine-readable: dgx-spark-how-we-run-them.json)
# Changes nothing. Run it on the Spark. Some checks need root to read (firmware, firewall); without
# passwordless sudo they report "needs-root" instead of guessing.
# Output: one JSON object per line: {"id","what","expected","actual","status"}  status: ok | differs | needs-root | n/a
# Usage: bash spark-check.sh            (JSON lines)
#        bash spark-check.sh --table    (human-readable)
set -u
TABLE=0; [ "${1:-}" = "--table" ] && TABLE=1
SUDO=""; sudo -n true 2>/dev/null && SUDO="sudo -n"
esc() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g' | tr -d '\n'; }
emit() { # id what expected actual status
  if [ $TABLE = 1 ]; then printf '%-10s %-8s %-34s expected=%s actual=%s\n' "$5" "$1" "$2" "$3" "$4"
  else printf '{"id":"%s","what":"%s","expected":"%s","actual":"%s","status":"%s"}\n' "$1" "$(esc "$2")" "$(esc "$3")" "$(esc "$4")" "$5"; fi; }
cmp() { [ "$4" = "$3" ] && emit "$1" "$2" "$3" "$4" ok || emit "$1" "$2" "$3" "$4" differs; }
root() { [ -n "$SUDO" ]; }

# --- software baseline
k=$(uname -r); cmp SW-1 "kernel" "7.0.0-1028-nvidia" "$k"
fb=0; for v in /boot/vmlinuz-*; do o=${v#/boot/vmlinuz-}; [ "$o" = "$k" ] && continue; [ "$(modinfo -k "$o" -F version nvidia 2>/dev/null)" = "$(cat /sys/module/nvidia/version 2>/dev/null)" ] && fb=$((fb+1)); done
[ "$fb" -ge 1 ] && emit SW-1b "other installed kernels that have this driver's GPU module (a real fallback)" ">=1" "$fb" ok || emit SW-1b "other installed kernels that have this driver's GPU module (a real fallback)" ">=1" "$fb" differs
d=$(nvidia-smi --query-gpu=driver_version --format=csv,noheader 2>/dev/null | head -1); cmp SW-2 "GPU driver" "580.196.07" "${d:-none}"
m=$(modinfo -k "$k" -F version nvidia 2>/dev/null); cmp SW-3 "nvidia module for running kernel = driver" "$d" "${m:-missing}"
r=$(dpkg-query -W -f='${Version}' dgx-release 2>/dev/null); cmp SW-4 "DGX OS release package" "7.6.0" "${r:-none}"
h=$(apt-mark showhold 2>/dev/null | wc -l | tr -d ' '); cmp SW-5 "apt holds" "0" "$h"
u=$(apt list --upgradable 2>/dev/null | grep -vc '^Listing'); # a stale package list says 0 pending and means nothing, so the age of the list decides first
nl=$(find /var/lib/apt/lists -maxdepth 1 -type f -name '*Packages*' -printf '%T@\n' 2>/dev/null | sort -n | tail -1 | cut -d. -f1); [ -e /var/lib/apt/periodic/update-success-stamp ] && ps=$(stat -c %Y /var/lib/apt/periodic/update-success-stamp) || ps=0
[ "${nl:-0}" -gt "$ps" ] && ls_=$nl || ls_=$ps; age=$(( ( $(date +%s) - ls_ ) / 86400 ))
[ "$age" -le 7 ] && emit SW-6b "age of the apt package lists, days" "<=7" "$age" ok || emit SW-6b "age of the apt package lists, days" "<=7" "$age" differs
if [ "$age" -gt 7 ]; then emit SW-6 "pending apt updates" "0" "unknown: lists are $age days old (run sudo apt-get update)" differs; else cmp SW-6 "pending apt updates" "0" "$u"; fi
ac=$(apt-config dump 2>/dev/null); au=$(printf '%s\n' "$ac" | awk -F'"' '/^APT::Periodic::Update-Package-Lists /{l=$2} /^APT::Periodic::Unattended-Upgrade /{u=$2} END{print l"/"u}'); printf '%s\n' "$ac" | grep -q '^Unattended-Upgrade::Package-Blacklist:: "\^linux-"' && bl=yes || bl=no; command -v unattended-upgrade >/dev/null || au="not installed"
cmp SW-9 "automatic security updates (refresh/install); kernel excluded" "1/1; yes" "$au; $bl"
grep -qsE '^[^#]*override_rc.*containerd' /etc/needrestart/conf.d/*.conf && nr=yes || nr=no; cmp SW-9b "needrestart leaves containerd running" "yes" "$nr"
if root; then x=$($SUDO journalctl -b -k --no-pager 2>/dev/null | grep -cE 'NVRM: Xid|rpcRecvPoll|Oops'); cmp HW-1 "GPU fault lines in this boot's kernel log" "0" "$x"; else emit HW-1 "GPU fault lines in this boot's kernel log" "0" "" needs-root; fi
ib=$(grep -oE 'initcall_blacklist=[^ ]+' /proc/cmdline | cut -d= -f2); case "$ib" in *power_wrap_init*) emit SW-8 "power_wrap_init blacklisted (NVIDIA display-reset fix)" "tegra234_cbb_init,power_wrap_init" "$ib" ok;; *) emit SW-8 "power_wrap_init blacklisted (NVIDIA display-reset fix)" "tegra234_cbb_init,power_wrap_init" "${ib:-none}" differs;; esac
case "$k" in 7.0.0-1019*) grep -qw 'kho=off' /proc/cmdline && emit SW-7 "kho=off on 7.0.0-1019 (multi-Spark RDMA)" "kho=off" "present" ok || emit SW-7 "kho=off on 7.0.0-1019 (multi-Spark RDMA)" "kho=off" "missing" differs ;;
  *) emit SW-7 "kho=off (only needed on 7.0.0-1019)" "not needed" "$k" n/a ;; esac
# --- firmware
if root; then
  b=$($SUDO dmidecode -s bios-version 2>/dev/null); case "$b" in *0ACUM028*) emit FW-1 "UEFI (October 2026 release)" "0ACUM028" "$b" ok;; *) emit FW-1 "UEFI (October 2026 release)" "0ACUM028" "${b:-unknown}" differs;; esac
  c=$($SUDO mstflint -d 0000:01:00.0 q 2>/dev/null | awk '/^FW Version:/{print $3}'); cmp FW-2 "ConnectX-7 firmware" "28.50.1002" "${c:-unknown}"
else emit FW-1 "UEFI (October 2026 release)" "0ACUM028" "" needs-root; emit FW-2 "ConnectX-7 firmware" "28.50.1002" "" needs-root; fi
# --- memory
V=/sys/firmware/efi/efivars/NvidiaDispFrmStatus-284e19b9-235f-4aab-ae4c-190456d1bd76
if [ -e "$V" ]; then
  if root; then st=$($SUDO od -An -tx1 "$V" | tr -s ' '); case "$st" in *" 00 02 00 00"*) emit MEM-1 "Display Reserved Memory" "0.5 GB" "0.5 GB" ok;; *) emit MEM-1 "Display Reserved Memory" "0.5 GB" "status bytes:$st" differs;; esac
  else emit MEM-1 "Display Reserved Memory" "0.5 GB" "" needs-root; fi
else emit MEM-1 "Display Reserved Memory" "0.5 GB" "no NvidiaDispFrmStatus variable (firmware older than October 2026)" differs; fi
cmp MEM-2 "boot target (headless)" "multi-user.target" "$(systemctl get-default)"
ma=$(systemctl is-active dgx-dashboard dgx-dashboard-admin snapd snapd.socket fwupd-refresh.timer 2>/dev/null | sort -u | tr '\n' ' ' | sed 's/ $//'); cmp MEM-5 "Dashboard, snapd, fwupd refresh timer off" "inactive" "$ma"
cmp MEM-6 "vm.watermark_boost_factor" "0" "$(sysctl -n vm.watermark_boost_factor)"
mt=$(awk '/MemTotal/{print $2}' /proc/meminfo); [ "$mt" -ge 129000000 ] && emit MEM-3 "MemTotal kB (>=129,000,000 with 0.5 GB display memory)" ">=129000000" "$mt" ok || emit MEM-3 "MemTotal kB (>=129,000,000 with 0.5 GB display memory)" ">=129000000" "$mt" differs
# --- power
f=$(grep -lE 'nvidia-smi +-lgc' /etc/systemd/system/*.service 2>/dev/null | head -1)
if [ -n "$f" ]; then u=$(basename "$f"); a=$(systemctl is-active "$u"); l=$(grep -oE -- '-lgc +[0-9]+,[0-9]+' "$f" | head -1 | tr -s ' ')
  [ "$a" = active ] && emit PWR-1 "GPU clock cap unit at boot" "active, -lgc 0,2200" "$u $a, $l" ok || emit PWR-1 "GPU clock cap unit at boot" "active, -lgc 0,2200" "$u $a" differs
else emit PWR-1 "GPU clock cap unit at boot" "active, -lgc 0,2200" "no unit runs nvidia-smi -lgc" differs; fi
# --- security
cmp SEC-1 "user.max_user_namespaces" "0" "$(sysctl -n user.max_user_namespaces)"
cmp SEC-2 "net.mptcp.enabled (hardening)" "0" "$(sysctl -n net.mptcp.enabled 2>/dev/null)"
s=/opt/nvidia/dgx-dashboard/settings.json
if [ -r "$s" ]; then e=$(python3 -c "import json;print(str(json.load(open('$s')).get('update',{}).get('enabled')).lower())" 2>/dev/null); cmp SEC-5 "DGX Dashboard auto-update" "false" "${e:-unset}"
else emit SEC-5 "DGX Dashboard auto-update" "false" "no settings.json (default: on)" differs; fi
# --- network (interface names as on DGX Spark; one 200G cable = two interfaces)
for i in enp1s0f0np0 enP2p1s0f0np0; do
  if [ -e /sys/class/net/$i ]; then cmp NET-1:$i "MTU on fabric interface" "9000" "$(cat /sys/class/net/$i/mtu)"; cmp NET-2:$i "link state" "up" "$(cat /sys/class/net/$i/operstate)"
  else emit NET-1:$i "fabric interface" "present" "absent" n/a; fi; done
cmp NET-3 "arp_ignore / arp_announce / rp_filter (all)" "1/2/2" "$(sysctl -n net.ipv4.conf.all.arp_ignore)/$(sysctl -n net.ipv4.conf.all.arp_announce)/$(sysctl -n net.ipv4.conf.all.rp_filter)"
