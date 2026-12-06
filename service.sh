#!/system/bin/sh
# Clear user restrictions that block app cloning / private space.
# These are default-on (true) on devices with a Device Owner (Android 13+ clone
# profile, Android 15+ private profile), and can also be set by a DPC.
#
# Manual test (does not wait for boot / guard loop):
#   sh /data/adb/modules/clear_user_restrictions/service.sh --once

MODDIR=${0%/*}
RESTRICTIONS="no_add_user no_add_clone_profile no_add_private_profile no_add_managed_profile"

clear_all() {
    for key in $RESTRICTIONS; do
        pm set-user-restriction --user 0 "$key" 0 >/dev/null 2>&1
    done
}

if [ "$1" = "--once" ]; then
    clear_all
    exit 0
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

clear_all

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
