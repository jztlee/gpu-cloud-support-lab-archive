# CoreWeave assessment review: checked answers

These are the questions you recalled from last week's assessment. I checked every answer, and the **⚠️ rows were wrong or incomplete** in your notes.
Each item ends with a 30-second hands-on check you can run in the Linux drill container (`./lab linux`).

| # | Topic | Your recalled answer | Checked answer |
|---|---|---|---|
| 1 | `sudo vim` risk | "can source a different file" | ⚠️ **Incomplete.** Vim running as root lets the user **escape to a root shell** (`:!bash` or `:shell`) and **open or write any file** (`:e /etc/shadow`, `:w`). So "edit one file" really grants **full root**. Safe alternative: **`sudoedit`** (`sudo -e`). It copies the file, opens your editor as *you*, then writes the copy back as root. |
| 2 | Invalid `/etc/hosts` entry | `192.168.0.0/24` | ✅ Correct. `/etc/hosts` maps **one IP address** to names. CIDR ranges aren't allowed. Format: `IP  hostname  [aliases]`. |
| 3 | `ip route show` outage | default route missing | ✅ Correct. Without a `default via <gateway>` line, only local subnets are reachable. Fix: `ip route add default via <gw> dev <if>`. |
| 4 | awk fields 1 and 3 | `{print $1,$3}` | ✅ Correct. Use `-F:` for other delimiters: `awk -F: '{print $1,$3}' /etc/passwd`. |
| 5 | systemd logs | `journalctl` | ✅ Correct. `journalctl -u kubelet`, `-b` (this boot), `-f` (follow), `-p err`, `--since "10 min ago"`. |
| 6 | Back up a disk without mounting | `dd` | ✅ Correct. `dd if=/dev/sdb of=/backup/sdb.img bs=4M status=progress`. It copies raw blocks, so no filesystem mount is needed. |
| 7 | Not in Bash 5.0 | lambda functions | ✅ Correct. Bash has functions, indexed arrays, associative arrays (4.0+) and namerefs, but **no lambdas**. |
| 8 | Read-only fs in `mount` output | `tmpfs` | ⚠️ **Can't confirm without the output. Learn the method:** look for **`ro`** in the options in parentheses, e.g. `tmpfs on /sys/fs/cgroup type tmpfs (ro,nosuid,nodev,noexec,mode=755)`. That line is a classic read-only tmpfs on older systemd systems, so `tmpfs` is *plausible*. Other usual suspects: `squashfs` (snaps, ISOs) and `iso9660`. Most tmpfs mounts are `rw`. |
| 9 | `sed -i 's/l+/z/g' foo` does nothing | needs `-E` | ✅ Correct. In basic regex, `+` is a literal plus sign. Use `sed -E 's/l+/z/g'`, or GNU `sed 's/l\+/z/g'`. |
| 10 | Where GRUB's `boot.img` is read from | MBR and PBR | ✅ Correct. `boot.img` (446 bytes) is written to the **MBR** or to a **partition boot record (PBR/VBR)**. On UEFI it isn't used: the firmware loads `grubx64.efi` from the EFI System Partition. |
| 11 | `chmod 755` | rwx / r-x / r-x | ✅ Correct. r=4, w=2, x=1: 7=rwx, 5=r-x. |
| 12 | Remove a directory | `rm -r` | ⚠️ **Incomplete.** The dedicated command is **`rmdir`**, which removes **empty** directories only. **`rm -r`** removes a directory **and its contents**. On a single-answer question about "remove a directory," pick `rmdir`. On multi-select, pick both. |
| 13 | Where logs live | `/var/log/journal`, `dmesg`, `/var/log/messages` | ✅ Correct. Also `/var/log/syslog` on Debian/Ubuntu (`/var/log/messages` is RHEL-family). |
| 14 | Search text in files | `grep` | ✅ Correct. `grep -rn "error" /var/log/`, `-i` (ignore case), `-E` (extended regex), `-v` (invert). |
| 15 | Real-time kernel preemption model | Fully Preemptible | ✅ Correct (`CONFIG_PREEMPT_RT`). The others: No Forced Preemption (servers), Voluntary (desktop default), Preemptible (low-latency desktop). |
| 16 | Not in FHS | `/data` | ✅ Correct. FHS includes `/bin /boot /dev /etc /home /lib /media /mnt /opt /proc /root /run /sbin /srv /tmp /usr /var`. |
| 17 | Regex matching | unknown | Can't answer without the regex. Use the drill `regex` set to practice `^ $ . * + ? [] () {n,m} \|`. |
| K1 | Running kernel config | `/proc/config.gz` | ✅ Correct, **if** the kernel was built with `CONFIG_IKCONFIG_PROC`. Read it with `zcat /proc/config.gz`. The usual fallback is `/boot/config-$(uname -r)`. |
| K2 | Not part of FreeIPA | PaX | ✅ Correct. PaX is a kernel hardening patch (grsecurity). FreeIPA bundles 389 Directory Server, MIT Kerberos, Dogtag certificates, BIND DNS (optional) and SSSD on clients. (Strictly, OpenLDAP isn't in it either, but PaX is the intended answer.) |
| K3 | Xen VM with write-heavy MySQL | dedicated block device | ✅ Correct. Write-heavy databases are **disk-I/O bound**, so a dedicated block device beats more RAM, CPU or NIC. |
| K4 | Max container memory (K8s) | LimitRange | ✅ Correct. A **LimitRange** enforces per-namespace `max`, `min` and `default` for container CPU/memory. (A pod's own `resources.limits.memory` caps that one container. LimitRange is the namespace-wide policy.) |
| K5 | Vim "save and quit" | `:wq`, `:x`, `ZZ` | ✅ Correct. `:x` and `ZZ` only write if the file changed. `:q!` quits without saving. |
| K6 | Update Firefox with DNF | — | `sudo dnf upgrade firefox` (`dnf update firefox` is the same thing). |

## The 3 things to fix in your head
1. **`sudo vim` = full root** (shell escape and any file). The answer is **`sudoedit`**.
2. **Read-only mount:** scan for **`ro`** in the options.
3. **`rmdir`** removes empty directories. **`rm -r`** removes directories with their contents.
