#!/bin/sh
set -e

is_root=false
[ "$(id -u)" -eq 0 ] && is_root=true

if $is_root; then
    echo "$0: Started as 'root'"
else
    echo "$0: Started as non-root - UID/GID environment variables will not have effect and permissions are supposed to be managed externally"
fi

# Change UID if requested
changed_uid=false
if $is_root && [ -n "${UID+x}" ] && [ "${UID}" != "0" ]; then
    current_uid=$(id -u bitcoin)
    if [ "$current_uid" != "${UID}" ]; then
        echo "$0: Setting 'bitcoin' user's ID to $UID"
        usermod -u "${UID}" bitcoin
        changed_uid=true
    fi
fi

# Change primary group if requested
changed_gid=false
if $is_root && [ -n "${GID+x}" ] && [ "${GID}" != "0" ]; then
    current_gid=$(id -g bitcoin)
    if [ "$current_gid" != "${GID}" ]; then
        existing_group=$(getent group "${GID}" | cut -d: -f1)
        if [ -n "$existing_group" ]; then
            # Reuse the existing group
            echo "$0: Adding 'bitcoin' user to '$existing_group' group"
            usermod -g "$existing_group" bitcoin
            changed_gid=true
        else
            current_gid=$(getent group bitcoin | cut -d: -f3)
            if [ "$current_gid" != "${GID}" ]; then
                echo "$0: Setting 'bitcoin' user's group ID to $GID"
                groupmod -g "${GID}" bitcoin
                changed_gid=true
            fi
        fi
    fi
fi

echo "$0: Assuming UID:GID for bitcoin:bitcoin are $(id -u bitcoin):$(id -g bitcoin)"

# Next condition supposes $changed_uid/$changed_gid can be set only when running as root
if $changed_uid || $changed_gid; then
    home_dir=$(getent passwd bitcoin | cut -d: -f6)
    echo "$0: Fixing '$home_dir' ownership"
    chown -R bitcoin:bitcoin "${home_dir}"
fi

# If we got something like [entrypoint.sh -someargument]
# then change it to [bitcoind -someargument]
if [ $(echo "$1" | cut -c1) = "-" ]; then
	echo "$0: Assuming arguments for bitcoind [$@]"
	set -- bitcoind "$@"
fi

if [ "$1" = "bitcoind" ] && [ -n "$BITCOIN_DATA" ]; then
    if [ ! -d "$BITCOIN_DATA" ]; then
        echo "$0: Creating '$BITCOIN_DATA' path"
        mkdir -p "$BITCOIN_DATA"
    else
        echo "$0: Path '$BITCOIN_DATA' already exist"
    fi

    if $is_root && ($changed_uid || $changed_gid); then
        echo "$0: Fixing '$BITCOIN_DATA' ownership and permissions"
        chmod 700 "$BITCOIN_DATA"
        chown -R bitcoin:bitcoin "$BITCOIN_DATA"
    fi

    echo "$0: Overriding data directory (setting it to '$BITCOIN_DATA')"
    set -- "$@" -datadir="$BITCOIN_DATA"
fi

if $is_root && {
    [ "$1" = "bitcoin" ] ||
    [ "$1" = "bitcoind" ] ||
    [ "$1" = "bitcoin-cli" ] ||
    [ "$1" = "bitcoin-tx" ] ||
    [ "$1" = "bitcoin-wallet" ]
}; then
    echo "$0: Running exec on behalf of 'bitcoin' user"
    exec gosu bitcoin "$@"
    exit $?
fi

echo "$0: Running exec on behalf of user $(id -u)"
exec "$@"
