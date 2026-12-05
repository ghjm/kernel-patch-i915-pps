#!/usr/bin/bash
set -euo pipefail

if (( $# != 3 )); then
    printf 'Usage: %s KERNEL-RELEASE MODULE|--restore EXISTING-INITRAMFS\n' "$0" >&2
    exit 2
fi
release=$1
module=$2
image=$3

die() { printf 'i915 PPS: %s\n' "$*" >&2; exit 1; }

[[ $release =~ ^[0-9]+\.[0-9]+\.[0-9]+-[0-9]+\.fc[0-9]+\.x86_64$ ]] ||
    die "unsupported kernel release: $release"
[[ $image == "/boot/initramfs-$release.img" && -f $image && ! -L $image ]] ||
    die "expected the existing Fedora initramfs for $release"

module_dir=/usr/lib/modules/$release
override=$module_dir/updates/i915-pps/i915.ko
if [[ $module == --restore ]]; then
    [[ -f $override && ! -L $override ]] || die "managed i915 override is missing"
else
    [[ -f $module && ! -L $module && ! -L $override ]] || die "expected regular module files"
    [[ $(modinfo -F name "$module") == i915 &&
       $(modinfo -F vermagic "$module" | cut -d' ' -f1) == "$release" ]] ||
        die "module does not match $release"
    [[ $(LC_ALL=C mokutil --sb-state) == 'SecureBoot disabled' ]] &&
        grep -qx '# CONFIG_MODULE_SIG_FORCE is not set' "/usr/src/kernels/$release/.config" ||
        die "this installer requires a kernel that accepts the unsigned module"
fi

install -d "$(dirname "$override")"
staged_module=$(mktemp "$(dirname "$override")/.i915-build.XXXXXXXX")
backup=$(mktemp "$(dirname "$override")/.i915-backup.XXXXXXXX")
staged_image=$(mktemp /boot/.i915-pps-initramfs.XXXXXXXX)
had_override=0
module_changed=0
image_changed=0
cleanup() {
    if (( module_changed && ! image_changed )); then
        if (( had_override )); then
            mv -fT -- "$backup" "$override" ||
                printf 'i915 PPS: failed to restore %s from %s\n' "$override" "$backup" >&2
        else
            rm -f -- "$override"
        fi
        depmod -a "$release" || printf 'i915 PPS: could not restore module index\n' >&2
    fi
    rm -f -- "$staged_module" "$staged_image"
    if (( ! had_override || image_changed || ! module_changed )); then
        rm -f -- "$backup"
    fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if [[ -f $override ]]; then
    cp --preserve=all -- "$override" "$backup"
    had_override=1
fi
if [[ $module == --restore ]]; then
    rm -- "$override"
else
    install -m 0644 -- "$module" "$staged_module"
    mv -fT -- "$staged_module" "$override"
fi
module_changed=1
if [[ $module != --restore ]]; then
    restorecon "$override"
fi
depmod -a "$release"

selected=$(readlink -f "$(modinfo -k "$release" -F filename i915)")
if [[ $module == --restore ]]; then
    [[ $selected == "$module_dir"/kernel/drivers/gpu/drm/i915/i915.ko* ]] ||
        die "expected Fedora's stock i915 after removing the override, got $selected"
else
    [[ $selected == "$override" ]] ||
        die "module index selected $selected instead of the managed override"
fi

dracut --force --kver "$release" --add-drivers i915 "$staged_image"
lsinitrd -f "${selected#/}" "$staged_image" | cmp - "$selected"
lsinitrd -f "${module_dir#/}/modules.dep" "$staged_image" |
    awk -v selected="${selected#"$module_dir"/}:" '$1 == selected { found = 1 } END { exit !found }'
chmod --reference="$image" "$staged_image"
chcon --reference="$image" "$staged_image"
mv -fT -- "$staged_image" "$image"
image_changed=1
printf 'Verified %s in %s\n' "$selected" "$image"
