%global debug_package %{nil}

Name:           kernel-patch-i915-pps
Version:        0.1.0
Release:        %autorelease -b 3
Summary:        Rebuild Fedora's i915 module with eDP panel power fixes
License:        MIT
Source0:        %{name}-%{version}.tar.gz
ExclusiveArch:  x86_64

Requires:       akmods
Requires:       bash
Requires:       binutils
Requires:       bison
Requires:       coreutils
Requires:       cpio
Requires:       curl
Requires:       diffutils
Requires:       dracut
Requires:       dwarves
Requires:       elfutils-libelf-devel
Requires:       flex
Requires:       gawk
Requires:       gcc
Requires:       git-core
Requires:       grep
Requires:       grubby
Requires:       kernel-devel-matched
Requires:       kmod
Requires:       make
Requires:       mokutil
Requires:       openssl-devel
Requires:       policycoreutils
Requires:       rpm-build
Requires:       sed
Requires:       tar
Requires:       util-linux
Requires:       xz

%description
Build and install a replacement i915 module for the default Fedora kernel
and for subsequent kernel installations. The local build uses the matching
Fedora kernel source RPM, configuration, and exported symbols.

%prep
%autosetup

%build
# The installed helpers build i915 against each target kernel.

%install
install -D -m 0755 96-i915-pps.install %{buildroot}%{_prefix}/lib/kernel/install.d/96-i915-pps.install
for tool in build-i915 install-i915 maintain-i915; do
    install -D -m 0755 "$tool" "%{buildroot}%{_libexecdir}/i915-pps/$tool"
done
for patch in patches/v1/*.patch patches/v2/*.patch; do
    install -D -m 0644 "$patch" "%{buildroot}%{_libexecdir}/i915-pps/$patch"
done

%pre
if [ "$1" -eq 1 ]; then
    if [ -e /etc/kernel/install.d/96-i915-pps.install ]; then
        echo "Remove the manually installed i915 PPS hook before installing this package." >&2
        exit 1
    fi
    for override in /usr/lib/modules/*/updates/i915.ko; do
        if [ -e "$override" ]; then
            echo "Remove the manually installed i915 override at $override before installing this package." >&2
            exit 1
        fi
    done
fi

%posttrans
%{_libexecdir}/i915-pps/maintain-i915 install-default

%preun
if [ "$1" -eq 0 ]; then
    %{_libexecdir}/i915-pps/maintain-i915 remove-all || exit 1
fi

%files
%license LICENSE
%doc README.md
%{_prefix}/lib/kernel/install.d/96-i915-pps.install
%{_libexecdir}/i915-pps/

%changelog
* Sat Dec 12 2026 kernel-patch-i915-pps contributors - 0.1.0-2
- Support i915 sources that check sequencer ownership during fallback.

* Sat Dec 05 2026 kernel-patch-i915-pps contributors - 0.1.0-1
- Package the i915 PPS kernel-install automation.
