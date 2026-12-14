# Fedora i915 PPS fix

Source: [ghjm/kernel-patch-i915-pps](https://github.com/ghjm/kernel-patch-i915-pps).

This package rebuilds Fedora's i915 module for the default kernel at package
installation and for later kernel additions. The patches skip unusable
fallback panel power sequencers and give a cold eDP panel the spec's 210 ms
power-up allowance when panel-specific timing is unavailable.

## Install from COPR

Once the project is published, substitute its owner and project name:

```bash
sudo dnf copr enable OWNER/PROJECT
sudo dnf install kernel-patch-i915-pps
```

If migrating from the manual setup, remove
`/etc/kernel/install.d/96-i915-pps.install` and the manually installed
`updates/i915.ko` overrides first, and run `depmod` for those kernel releases.
The RPM will install its own hook and use `updates/i915-pps/i915.ko`.

The installer requires Fedora x86-64, Secure Boot disabled, an existing Fedora
initramfs in `/boot`, and the exact `kernel-devel` package for the target.
It downloads the matching Fedora source RPM from Koji. Builds run as the
`akmods` user and logs remain in `/var/log/i915-pps-<release>.*`.
A failed build or image check leaves the previous boot image usable.

On final package removal, the installer removes all package-managed overrides
and verifies their stock initramfs replacements before RPM uninstalls the hook.
The driver currently loaded in memory changes on the next boot. Package upgrades
preserve the overrides until the new build passes verification.

## Build the package

For COPR, configure a Git SCM package with
`https://github.com/ghjm/kernel-patch-i915-pps.git` as the clone URL, leave the
subdirectory empty, specify `kernel-patch-i915-pps.spec` as the spec file,
and choose the Make SRPM method.
COPR uses `.copr/Makefile` to archive the checkout and produce the source RPM.
The spec sets the package version, and `rpmautospec` calculates the RPM release
from Git history. To run the same step locally, install `rpmautospec` and run:

```bash
make -f .copr/Makefile srpm outdir=/path/to/output
```

Keep generated RPMs, source archives, and kernel build workspaces out of Git.

## Build just the module

Run from this directory with an empty workspace:

```bash
./scripts/build-i915.sh 7.2.11-300.fc45.x86_64 /path/to/empty-workspace
```

An optional third argument supplies a local Fedora source RPM. The result is
`i915.ko` in the workspace. This command does not install it.
