#!/usr/bin/bash
set -euo pipefail

case "${1:-}" in
    install-default)
        kernel=$(grubby --default-kernel)
        case "$kernel" in
            /boot/vmlinuz-*) release=${kernel#/boot/vmlinuz-} ;;
            *) printf 'i915 PPS: unrecognized default kernel path: %s\n' "$kernel" >&2; exit 1 ;;
        esac
        [[ $release =~ ^[0-9]+\.[0-9]+\.[0-9]+-[0-9]+\.fc[0-9]+\.x86_64$ &&
           -f /boot/initramfs-$release.img ]] || {
            printf 'i915 PPS: the default kernel has no supported Fedora boot entry: %s\n' "$kernel" >&2
            exit 1
        }
        exec /usr/lib/kernel/install.d/96-i915-pps.install add "$release"
        ;;
    remove-all)
        shopt -s nullglob
        for override in /usr/lib/modules/*/updates/i915-pps/i915.ko; do
            release=${override#/usr/lib/modules/}
            release=${release%%/*}
            [[ $release =~ ^[0-9]+\.[0-9]+\.[0-9]+-[0-9]+\.fc[0-9]+\.x86_64$ ]] || continue
            (
                exec 9>"/run/lock/i915-pps-$release.lock"
                flock 9
                if [[ ! -e /usr/lib/modules/$release/vmlinuz &&
                      ! -e /boot/vmlinuz-$release && ! -e /boot/initramfs-$release.img ]]; then
                    rm -- "$override"
                else
                    /usr/libexec/i915-pps/install-i915.sh "$release" --restore \
                        "/boot/initramfs-$release.img"
                fi
                rmdir -- "$(dirname "$override")" 2>/dev/null || :
            )
        done
        ;;
    *)
        printf 'Usage: %s install-default|remove-all\n' "$0" >&2
        exit 2
        ;;
esac
