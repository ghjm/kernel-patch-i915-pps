#!/usr/bin/bash
set -euo pipefail

usage() {
    printf 'Usage: %s KERNEL-RELEASE EMPTY-BUILD-DIRECTORY [FEDORA-SOURCE-RPM]\n' "$0" >&2
    exit 2
}

(( $# == 2 || $# == 3 )) || usage
release=$1
[[ $release =~ ^[0-9]+\.[0-9]+\.[0-9]+-[0-9]+\.fc[0-9]+\.x86_64$ ]] || usage
work=$(realpath -- "$2")
script_dir=$(dirname "$(realpath -- "$0")")
patches=$script_dir/patches
if [[ ${script_dir##*/} == scripts ]]; then
    patches=$script_dir/../patches
fi

die() { printf 'i915 PPS: %s\n' "$*" >&2; exit 1; }

devel=/usr/src/kernels/$release
[[ -r $devel/.config && -s $devel/Module.symvers ]] ||
    die "matching kernel-devel files are missing for $release"

package=$(rpm -qf --qf '%{NAME} %{VERSION} %{RELEASE} %{ARCH} %{SOURCERPM}\n' \
    "/usr/lib/modules/$release/vmlinuz")
read -r name version rpm_release arch source_rpm <<< "$package"
[[ $name == kernel-core && $version-$rpm_release.$arch == "$release" &&
   $source_rpm == "kernel-$version-$rpm_release.src.rpm" ]] ||
    die "could not identify the exact Fedora source RPM for $release"

mkdir -p -- "$work"
mkdir -- "$work/sources" "$work/build"
if (( $# == 3 )); then
    srpm=$(realpath -- "$3")
else
    srpm=$work/$source_rpm
    curl --fail --show-error --silent --location --proto '=https' \
        --proto-redir '=https' --retry 2 --connect-timeout 15 --max-time 300 \
        --output "$srpm" \
        "https://kojipkgs.fedoraproject.org/packages/kernel/$version/$rpm_release/src/$source_rpm"
fi

# Koji build artifacts may be unsigned. Verify their RPM digests and identity.
rpmkeys --checksig --nosignature "$srpm"
[[ $(rpm -qp --qf '%{NAME} %{VERSION} %{RELEASE}' "$srpm") == "kernel $version $rpm_release" ]] ||
    die "source RPM metadata does not match $release"

cd "$work/sources"
rpm2cpio "$srpm" | cpio --extract --make-directories --no-absolute-filenames --quiet
rpmspec -P kernel.spec > "$work/kernel.spec.expanded"
source_file() {
    awk -v tag="$1:" '$1 == tag {print $2; exit}' "$work/kernel.spec.expanded"
}

tarball=$(source_file Source0)
fedora_patch=$(source_file Patch1)
rhel_version_file=$(source_file Source1)
[[ $tarball == linux-*.tar.xz && $tarball != */* &&
   $fedora_patch == patch-*-redhat.patch && $fedora_patch != */* &&
   $rhel_version_file == Makefile.rhelver ]] || die "unsupported Fedora source layout"

tar -xf "$tarball" -C "$work"
source=$work/${tarball%.tar.xz}
[[ -f $source/Makefile ]] || die "kernel source directory is missing"
cp "$rhel_version_file" "$source/"
git -C "$source" apply "$work/sources/$fedora_patch"
if [[ -s linux-kernel-test.patch ]] && (( $(wc -l < linux-kernel-test.patch) > 9 )); then
    git -C "$source" apply "$work/sources/linux-kernel-test.patch"
fi

series=
while IFS= read -r -d '' candidate; do
    [[ -d $candidate && ${candidate##*/} =~ ^v[0-9]+$ ]] || continue
    pending=()
    present=()
    for patch in "$candidate"/*.patch; do
        [[ -f $patch ]] || continue
        if git -C "$source" apply --reverse --check "$patch" 2>/dev/null; then
            present+=("$patch")
        else
            pending+=("$patch")
        fi
    done
    (( ${#pending[@]} + ${#present[@]} > 0 )) || continue
    if (( ${#pending[@]} == 0 )) ||
       git -C "$source" apply --check "${pending[@]}" 2>/dev/null; then
        series=$candidate
        break
    fi
done < <(printf '%s\0' "$patches"/v[0-9]* | sort -zrV)
[[ -n $series ]] || die "no matching PPS patch series for the source layout in $release"

for patch in "${present[@]}"; do
    printf 'Already present: %s\n' "${patch#"$patches"/}"
done
if (( ${#pending[@]} )); then
    git -C "$source" apply "${pending[@]}"
    for patch in "${pending[@]}"; do
        printf 'Applied: %s\n' "${patch#"$patches"/}"
    done
fi

build=$work/build
cp "$devel/.config" "$build/.config"
# Use Fedora's exported dependency symbols for module-only modpost.
awk '$3 != "drivers/gpu/drm/i915/i915"' "$devel/Module.symvers" > "$build/fedora-dependency.symvers"
modpost=$source/scripts/Makefile.modpost
grep -qx 'missing-input := vmlinux.o' "$modpost" ||
    die "modpost layout changed; review the module-only build"
sed -i '/^missing-input := vmlinux.o$/c\modpost-args += -i fedora-dependency.symvers\nmodpost-deps += fedora-dependency.symvers' "$modpost"

export CCACHE_DISABLE=1
make -C "$source" O="$build" KERNELRELEASE="$release" olddefconfig
make -C "$source" O="$build" KERNELRELEASE="$release" KBUILD_BUILTIN= \
    -j"$(nproc)" drivers/gpu/drm/i915/i915.ko
objcopy --strip-debug "$build/drivers/gpu/drm/i915/i915.ko" "$work/i915.ko"

stock=/usr/lib/modules/$release/kernel/drivers/gpu/drm/i915/i915.ko
for candidate in "$stock" "$stock.xz" "$stock.zst"; do
    if [[ -f $candidate ]]; then
        stock=$candidate
        break
    fi
done
for field in name vermagic depends; do
    [[ $(modinfo -F "$field" "$work/i915.ko") == "$(modinfo -F "$field" "$stock")" ]] ||
        die "built module has different $field from Fedora's i915"
done
printf 'Built %s\n' "$work/i915.ko"
