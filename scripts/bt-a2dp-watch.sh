#!/usr/bin/env bash
# ~/dotfiles/scripts/bt-a2dp-watch.sh [bt-address...]
#
# Reconnect a headset whenever it sets up A2DP itself.
#
# When the headset opens the A2DP stream on its own (power-on auto-connect),
# bluetoothd exposes the transport at .../dev_XX/fdN and the stream never
# starts: Acquire times out, then fails with NotAuthorized forever. When the
# host opens it, the transport sits at .../dev_XX/sepN/fdN and works. So a
# transport with no sepN in its path means "drop the link and connect from
# this side".
#
# With addresses, only those devices are handled; without, every device.

addrs=("${@^^}")
declare -A last tries

# $1 = address with underscores, as it appears in the object path
still_bad() {
    busctl --system tree org.bluez --list 2>/dev/null | grep -qE "/dev_$1/fd[0-9]+$"
}

reconnect() {
    local addr=${1//_/:} a
    if ((${#addrs[@]})); then
        for a in "${addrs[@]}"; do [[ $a == "$addr" ]] && break; done
        [[ $a == "$addr" ]] || return
    fi
    # Events queue up while we sleep below; skip the ones already dealt with.
    still_bad "$1" || return
    # Just after power-on the headset reconnects by itself faster than we can,
    # so one pass is often not enough. Never loop, though: 3 tries a minute.
    ((SECONDS - ${last[$addr]:--61} > 60)) && tries[$addr]=0
    ((tries[$addr]++ < 3)) || return
    last[$addr]=$SECONDS

    logger -t bt-a2dp-watch "$addr configured A2DP itself, reconnecting (try ${tries[$addr]})"
    sleep 2
    bluetoothctl disconnect "$addr" >/dev/null 2>&1
    sleep 4
    bluetoothctl connect "$addr" >/dev/null 2>&1
}

path_re="/org/bluez/hci[0-9]+/dev_([0-9A-F_]{17})/fd[0-9]+"

# Already broken when we start.
while read -r path; do
    [[ $path =~ ^${path_re}$ ]] && reconnect "${BASH_REMATCH[1]}"
done < <(busctl --system tree org.bluez --list 2>/dev/null)

while read -r line; do
    [[ $line == *InterfacesAdded*org.bluez.MediaTransport1* ]] || continue
    [[ $line =~ objectpath\ \'${path_re}\' ]] && reconnect "${BASH_REMATCH[1]}"
done < <(stdbuf -oL gdbus monitor --system --dest org.bluez --object-path /)
