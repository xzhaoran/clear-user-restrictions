#!/system/bin/sh
# Clear user restrictions that block app cloning / private space.
# These are default-on (true) on devices with a Device Owner (Android 13+ clone
# profile, Android 15+ private profile), and can also be set by a DPC.
#
# Usage:
#   service.sh            boot path: wait for system_server, clear, verify, update status
#   service.sh --once     clear + verify + update status immediately
#   service.sh --check    alias of --once

MODDIR=${0%/*}
RESTRICTIONS="no_add_user no_add_clone_profile no_add_private_profile no_add_managed_profile"

# Rewrite the description line of module.prop so the manager's module detail
# page shows the last result. Also keep a copy in status.txt.
set_status() {
    tmp="$MODDIR/module.prop.tmp"
    [ -f "$MODDIR/module.prop" ] || return 0
    grep -v '^description=' "$MODDIR/module.prop" > "$tmp" 2>/dev/null
    echo "description=$1" >> "$tmp"
    mv "$tmp" "$MODDIR/module.prop"
    echo "$1" > "$MODDIR/status.txt" 2>/dev/null
}

# Returns 0 when none of the four restrictions is true, 1 otherwise.
verify_ok() {
    out=$(pm get-user-restriction --user 0 --all 2>/dev/null)
    for key in $RESTRICTIONS; do
        case "$out" in
            *"$key=true"*) return 1 ;;
        esac
    done
    return 0
}

clear_and_report() {
    for key in $RESTRICTIONS; do
        pm set-user-restriction --user 0 "$key" 0 >/dev/null 2>&1
    done
    sleep 1
    if verify_ok; then
        set_status "开机清除成功：4 条 user restriction 已解除（$(date '+%m-%d %H:%M')）"
        return 0
    else
        set_status "开机清除失败：仍有 restriction 生效，请查看日志（$(date '+%m-%d %H:%M')）"
        return 1
    fi
}

if [ "$1" = "--once" ] || [ "$1" = "--check" ]; then
    clear_and_report
    exit $?
fi

# Wait until package manager (system_server) is reachable.
i=0
while [ $i -lt 120 ]; do
    pm list users >/dev/null 2>&1 && break
    sleep 1
    i=$((i+1))
done

# Wait for boot complete.
i=0
while [ $i -lt 120 ]; do
    [ "$(getprop sys.boot_completed)" = "1" ] && break
    sleep 1
    i=$((i+1))
done

clear_and_report

# Guard the first few minutes: a Device Owner may re-apply the default.
i=0
while [ $i -lt 16 ]; do
    sleep 15
    for key in $RESTRICTIONS; do
        val=$(pm get-user-restriction --user 0 "$key" 2>/dev/null)
        case "$val" in
            *true*) pm set-user-restriction --user 0 "$key" 0 >/dev/null 2>&1 ;;
        esac
    done
    i=$((i+1))
done

# Final status after the guard window.
if verify_ok; then
    set_status "开机清除成功：4 条 user restriction 已解除（$(date '+%m-%d %H:%M')）"
else
    set_status "开机清除失败：仍有 restriction 生效，请查看日志（$(date '+%m-%d %H:%M')）"
fi
