#!/usr/bin/env bash
# =============================================================================
# cachyos-1080p.sh
#
# Force 1920x1080 on an "EDID-less VGA->HDMI" display path.
# Target: MSI MD241PW monitor, Intel iGPU -> on-board DP->VGA bridge ->
#         external VGA->HDMI converter. Linux names the connector DP-1.
#
# WHY
#   The converter path gives Linux a 0-byte EDID, so only 4:3 fallbacks
#   (640x480 / 800x600 / 1024x768) are offered -> black side bars.
#   Windows gets 1080p through the same converter, so the hardware can do
#   it; the problem is the missing EDID and the timing chosen at boot.
#
# WHAT
#   * Installs a 128-byte EDID as firmware, with:
#       - PREFERRED (boot) mode = 800x600@60  -> boot can never black out
#       - 1920x1080@60 standard CEA timing     -> the real target
#       - 1600x900 / 1280x720 / 1360x768 + 4:3 fallbacks
#   * Loads it via:  drm.edid_firmware=<CONN>:edid/<file>
#   * Puts it into the initramfs (i915 is a module).
#   * Points the Plasma Login Manager greeter and your KWin session at
#     1920x1080@60 (applied after boot, once the converter is synced).
#
# USAGE (normal = two runs, one reboot in between; by design)
#   sudo ./cachyos-1080p.sh     # 1) installs EDID + boot config
#   reboot
#   sudo ./cachyos-1080p.sh     # 2) applies 1080p to greeter + session
#
#   sudo ./cachyos-1080p.sh --rollback
#
# Two phases are required because the EDID only becomes active after a
# reboot, and KWin matches its display config to the EDID by MD5, so the
# greeter/session config can only be matched correctly once it is live.
# =============================================================================
set -euo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

DEFAULT_EDID_NAME="md241pw-1080p.bin"
EDID_DIR="/usr/lib/firmware/edid"
DROPIN="/etc/mkinitcpio.conf.d/90-edid.conf"
LIMINE_CONF="/etc/default/limine";   LIMINE_BACKUP="/etc/default/limine.bak-1080p"
GRUB_CONF="/etc/default/grub";       GRUB_BACKUP="/etc/default/grub.bak-1080p"
KCMDLINE="/etc/kernel/cmdline";       KCMDLINE_BACKUP="/etc/kernel/cmdline.bak-1080p"

# 128-byte EDID: 800x600@60 preferred + CEA 1920x1080@60.
# MD5 = b575e1616c44340d1dc73ddc0224031d
EDID_B64="AP///////wA2aRIkMUlTTQEkAQOANR54Bu6Ro1RMmSYPUFQjDgCpwIHAi8ABAQEBAQEBAQEBoA8gADFYHCAogBQADyghAAAeAjqAGHE4LUBYLEUADyghAAAeAAAA/ABNRDI0MVBXCiAgICAgAAAA/QAwSx5aEQAKICAgICAgAAo="

say()  { printf '%s\n' "$*"; }
warn() { printf '\033[33mWARN:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then sed -n '2,44p' "$0"; exit 0; fi
ROLLBACK=0; [[ "${1:-}" == "--rollback" ]] && ROLLBACK=1

# --- elevate -----------------------------------------------------------------
if (( EUID != 0 )); then
    if command -v sudo   >/dev/null 2>&1; then exec sudo -E bash "$0" "$@"; fi
    if command -v pkexec >/dev/null 2>&1; then exec pkexec  bash "$0" "$@"; fi
    die "please run as root"
fi
REAL_UID="${SUDO_UID:-${PKEXEC_UID:-}}"
REAL_USER=""; [[ -n "$REAL_UID" ]] && REAL_USER="$(getent passwd "$REAL_UID" | cut -d: -f1 || true)"

# --- connector ---------------------------------------------------------------
detect_conn() {
    local p st
    for p in /sys/class/drm/card*-*; do
        [[ -e "$p/status" ]] || continue
        st="$(cat "$p/status" 2>/dev/null || true)"
        [[ "$st" == connected ]] || continue
        case "$(basename "$p")" in *riteback*) continue;; esac
        basename "$p" | sed 's/^card[0-9]*-//'
        return 0
    done
    return 1
}
CONN="$(detect_conn || true)"
[[ -n "$CONN" ]] || die "no connected DRM output found"

detect_bootloader() {
    if   [[ -f "$LIMINE_CONF" ]]; then echo limine
    elif [[ -f "$GRUB_CONF"   ]]; then echo grub
    elif [[ -f "$KCMDLINE"    ]]; then echo kernelcmdline
    else echo unknown; fi
}
BL="$(detect_bootloader)"

# --- resolve which EDID filename is already in use (if any) ------------------
boot_conf_file() {
    case "$1" in
      limine) echo "$LIMINE_CONF" ;;
      grub)   echo "$GRUB_CONF" ;;
      kernelcmdline) echo "$KCMDLINE" ;;
      *) echo "" ;;
    esac
}
resolve_edid_name() {
    local name="" tok f
    for tok in $(cat /proc/cmdline); do
        case "$tok" in "drm.edid_firmware=${CONN}:edid/"*) name="${tok#*:edid/}" ;; esac
    done
    if [[ -z "$name" ]]; then
        f="$(boot_conf_file "$BL")"
        if [[ -n "$f" && -f "$f" ]]; then
            while IFS= read -r tok; do
                case "$tok" in *"${CONN}:edid/"*) name="${tok#*:edid/}" ;; esac
            done < <(grep -oE "drm\.edid_firmware=${CONN}:edid/[^\"' ]+" "$f" 2>/dev/null || true)
        fi
    fi
    printf '%s' "${name:-$DEFAULT_EDID_NAME}"
}
EDID_NAME="$(resolve_edid_name)"
EDID_PATH="$EDID_DIR/$EDID_NAME"
EDID_PARAM="drm.edid_firmware=${CONN}:edid/${EDID_NAME}"

edid_active() {
    grep -qF "$EDID_PARAM" /proc/cmdline 2>/dev/null || return 1
    # NOTE: sysfs attributes report st_size==0, so [[ -s ]] is useless here.
    # Read the file and check the number of bytes actually returned.
    local f n
    for f in /sys/class/drm/card*-"$CONN"/edid; do
        [[ -e "$f" ]] || continue
        n="$(wc -c < "$f" 2>/dev/null || echo 0)"
        [[ "$n" -gt 0 ]] && return 0
    done
    return 1
}
param_in_proc_any() { grep -qF "drm.edid_firmware=${CONN}:edid/" /proc/cmdline 2>/dev/null; }

# --- operations --------------------------------------------------------------
install_edid_file() {
    install -d -m 0755 "$EDID_DIR"
    printf '%s' "$EDID_B64" | base64 -d > "$EDID_PATH"
    chmod 0644 "$EDID_PATH"
    [[ "$(wc -c < "$EDID_PATH")" -eq 128 ]] || die "EDID write failed (wrong size)"
    say "EDID installed : $EDID_PATH ($(md5sum "$EDID_PATH" | cut -d' ' -f1))"
}
write_dropin() {
    install -d -m 0755 /etc/mkinitcpio.conf.d
    printf 'FILES+=(%s)\n' "$EDID_PATH" > "$DROPIN"
    say "Initramfs file : $DROPIN"
}
ensure_param_limine() {
    if grep -qF "$EDID_PARAM" "$LIMINE_CONF"; then
        say "Kernel param   : $LIMINE_CONF already set"; return 0
    fi
    [[ -f "$LIMINE_BACKUP" ]] || cp -a "$LIMINE_CONF" "$LIMINE_BACKUP"
    sed -i -E "s#drm\.edid_firmware=${CONN}:edid/[^\"' ]+#${EDID_PARAM}#g" "$LIMINE_CONF"
    if ! grep -qF "$EDID_PARAM" "$LIMINE_CONF"; then
        printf 'KERNEL_CMDLINE[default]+="%s"\n' "$EDID_PARAM" >> "$LIMINE_CONF"
    fi
    say "Kernel param   : $LIMINE_CONF -> $EDID_PARAM"
}
ensure_param_grub() {
    if grep -qF "$EDID_PARAM" "$GRUB_CONF"; then
        say "Kernel param   : $GRUB_CONF already set"; return 0
    fi
    [[ -f "$GRUB_BACKUP" ]] || cp -a "$GRUB_CONF" "$GRUB_BACKUP"
    sed -i -E "s#drm\.edid_firmware=${CONN}:edid/[^\"' ]+#${EDID_PARAM}#g" "$GRUB_CONF"
    if ! grep -qF "$EDID_PARAM" "$GRUB_CONF"; then
        GRUB_PARAM="$EDID_PARAM" python3 - "$GRUB_CONF" <<'PY'
import os, re, sys
p = sys.argv[1]; param = os.environ["GRUB_PARAM"]
s = open(p).read()
m = re.search(r'^GRUB_CMDLINE_LINUX_DEFAULT=(.*)$', s, re.M)
if m:
    val = m.group(1).strip()
    q = val[0] if len(val) >= 2 and val[0] == val[-1] and val[0] in "\"'" else ''
    inner = val[1:-1] if q else val
    inner = (inner + ' ' + param).strip()
    s = s[:m.start()] + 'GRUB_CMDLINE_LINUX_DEFAULT=' + q + inner + q + s[m.end():]
else:
    s = s.rstrip('\n') + '\nGRUB_CMDLINE_LINUX_DEFAULT="' + param + '"\n'
open(p, 'w').write(s)
PY
    fi
    say "Kernel param   : $GRUB_CONF -> $EDID_PARAM"
}
ensure_param_kernelcmdline() {
    if grep -qF "$EDID_PARAM" "$KCMDLINE"; then
        say "Kernel param   : $KCMDLINE already set"; return 0
    fi
    [[ -f "$KCMDLINE_BACKUP" ]] || cp -a "$KCMDLINE" "$KCMDLINE_BACKUP"
    sed -i -E "s#drm\.edid_firmware=${CONN}:edid/[^\"' ]+#${EDID_PARAM}#g" "$KCMDLINE"
    grep -qF "$EDID_PARAM" "$KCMDLINE" || printf ' %s\n' "$EDID_PARAM" >> "$KCMDLINE"
    say "Kernel param   : $KCMDLINE -> $EDID_PARAM"
}
add_kernel_param() {
    case "$1" in
      limine)        ensure_param_limine ;;
      grub)          ensure_param_grub ;;
      kernelcmdline) ensure_param_kernelcmdline ;;
      *) die "unknown bootloader; add '$EDID_PARAM' to your kernel cmdline manually" ;;
    esac
}
rebuild_boot() {
    say "Rebuilding initramfs ..."
    mkinitcpio -P
    case "$1" in
      limine) command -v limine-update >/dev/null && limine-update ;;
      grub)   command -v grub-mkconfig >/dev/null && grub-mkconfig -o /boot/grub/grub.cfg ;;
    esac
}

# --- KWin config patching ----------------------------------------------------
patch_kwin() { # path connector label owner
    local path="$1" conn="$2" label="$3" owner="${4:-}"
    [[ -f "$path" ]] || { warn "$label: $path not found"; return 1; }
    [[ -f "${path}.bak-1080p" ]] || cp -a "$path" "${path}.bak-1080p"
    python3 - "$path" "$conn" <<'PY'
import json, sys
path, conn = sys.argv[1], sys.argv[2]
mode = {"cvt": {"clock":148500,"flags":5,"hdisplay":1920,"hskew":0,
                "hsyncEnd":2052,"hsyncStart":2008,"htotal":2200,
                "vdisplay":1080,"vscan":0,"vsyncEnd":1089,"vsyncStart":1084,
                "vtotal":1125}, "flags":0}
with open(path) as f:
    data = json.load(f)
updated = created = 0
for block in data:
    if block.get("name") != "outputs":
        continue
    entries = block.setdefault("data", [])
    matched = [o for o in entries if o.get("connectorName") == conn]
    if not matched:
        entries.append({"connectorName": conn, "enabled": True, "overscan": 0,
                        "scale": 1, "mode": json.loads(json.dumps(mode))})
        created += 1
    else:
        for o in matched:
            o["mode"] = json.loads(json.dumps(mode))
            updated += 1
with open(path, "w") as f:
    json.dump(data, f, indent=4); f.write("\n")
print(f"  {updated} updated, {created} created")
PY
    [[ -n "$owner" ]] && chown "$owner" "$path" 2>/dev/null || true
    chmod 0644 "$path" 2>/dev/null || true
    say "$label patched to 1920x1080: $path"
}
patch_greeter() {
    local c owner
    for c in /var/lib/plasmalogin/.config/kwinoutputconfig.json \
             /var/lib/sddm/.config/kwinoutputconfig.json; do
        [[ -f "$c" ]] || continue
        owner="$(stat -c '%U:%G' "$c" 2>/dev/null || echo '')"
        patch_kwin "$c" "$CONN" "greeter" "$owner" && return 0
    done
    warn "greeter config not found yet; log out once, then run this again"
    return 1
}
patch_user() {
    [[ -n "$REAL_USER" ]] || { warn "unknown invoking user; skipping session config"; return 1; }
    local home owner
    home="$(getent passwd "$REAL_USER" | cut -d: -f6)"
    owner="$(stat -c '%U:%G' "$home" 2>/dev/null || echo "$REAL_USER")"
    patch_kwin "$home/.config/kwinoutputconfig.json" "$CONN" "session($REAL_USER)" "$owner"
}
live_apply() {
    [[ -n "$REAL_UID" && -n "$REAL_USER" ]] || return 1
    local rt="/run/user/$REAL_UID" wl
    [[ -d "$rt" ]] || return 1
    wl="$(ls "$rt"/wayland-* 2>/dev/null | head -1 || true)"
    [[ -n "$wl" ]] || return 1
    wl="$(basename "$wl")"
    command -v runuser >/dev/null || return 1
    runuser -u "$REAL_USER" -- env XDG_RUNTIME_DIR="$rt" WAYLAND_DISPLAY="$wl" \
        kscreen-doctor "output.${CONN}.mode.1920x1080@60" >/dev/null 2>&1 || return 1
    say "Applied 1920x1080 live on ${CONN}"
}

# --- rollback ----------------------------------------------------------------
do_rollback() {
    say "Rolling back 1080p EDID setup ..."
    rm -f "$DROPIN" "$EDID_PATH"
    case "$BL" in
      limine)
        if [[ -f "$LIMINE_BACKUP" ]]; then mv -f "$LIMINE_BACKUP" "$LIMINE_CONF"; say "Restored $LIMINE_CONF"
        else sed -i -E "/drm\.edid_firmware=${CONN}:edid\//d" "$LIMINE_CONF" 2>/dev/null || true; fi ;;
      grub)
        [[ -f "$GRUB_BACKUP" ]] && { mv -f "$GRUB_BACKUP" "$GRUB_CONF"; say "Restored $GRUB_CONF"; } ;;
      kernelcmdline)
        [[ -f "$KCMDLINE_BACKUP" ]] && { mv -f "$KCMDLINE_BACKUP" "$KCMDLINE"; say "Restored $KCMDLINE"; } ;;
    esac
    local c
    for c in /var/lib/plasmalogin/.config/kwinoutputconfig.json \
             /var/lib/sddm/.config/kwinoutputconfig.json; do
        [[ -f "${c}.bak-1080p" ]] && { cp -a "${c}.bak-1080p" "$c"; say "Restored $c"; }
    done
    if [[ -n "$REAL_USER" ]]; then
        local home; home="$(getent passwd "$REAL_USER" | cut -d: -f6)"
        local uc="$home/.config/kwinoutputconfig.json"
        [[ -f "${uc}.bak-1080p" ]] && { cp -a "${uc}.bak-1080p" "$uc"; say "Restored $uc"; }
    fi
    rebuild_boot "$BL"
    say "Rollback complete. Reboot to return to the original behaviour."
}

# --- main --------------------------------------------------------------------
if (( ROLLBACK )); then do_rollback; exit 0; fi

say "Connector      : $CONN"
say "Bootloader     : $BL"
say "EDID filename  : $EDID_NAME"
say "Kernel param   : $EDID_PARAM"
say

if edid_active; then
    say "EDID is ACTIVE on this boot -> finishing (phase 2)."
    install_edid_file
    write_dropin
    add_kernel_param "$BL"
    patch_greeter || true
    patch_user    || true
    live_apply    || warn "live apply skipped; 1080p applies at next login"
    say
    say "=================================================================="
    say " DONE. Log out (or reboot) to see 1080p on the login screen."
    say "=================================================================="
elif param_in_proc_any; then
    warn "Kernel parameter present but EDID not loaded (missing from initramfs?)."
    say  "Repairing and rebuilding; reboot afterwards."
    install_edid_file; write_dropin; add_kernel_param "$BL"; rebuild_boot "$BL"
    say; say "Reboot, then run this script again."
else
    say "Installing EDID and boot configuration (phase 1) ..."
    install_edid_file; write_dropin; add_kernel_param "$BL"; rebuild_boot "$BL"
    say
    say "=================================================================="
    say " PHASE 1 COMPLETE."
    say " 1) Reboot now."
    say " 2) Run this exact script again to finish (login screen + session)."
    say "=================================================================="
fi
