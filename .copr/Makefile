spec ?= kernel-patch-i915-pps.spec
outdir ?= .

.PHONY: srpm
srpm:
	mkdir -p "$(outdir)"
	@if ! command -v rpmautospec >/dev/null; then \
	    if [ -n "$$(rpm --eval '%{?copr_projectname}')" ]; then \
	        dnf -y install rpmautospec; \
	    else \
	        printf '%s\n' 'Install rpmautospec to build the source RPM.' >&2; exit 1; \
	    fi; \
	fi
	set -e; \
	spec_dir=$$(mktemp -d "$(outdir)/.rpmautospec.XXXXXXXX"); \
	processed_spec="$$spec_dir/$(notdir $(spec))"; \
	trap 'rm -f -- "$$processed_spec"; rmdir -- "$$spec_dir"' EXIT; \
	rpmautospec process-distgit "$(spec)" "$$processed_spec"; \
	name_version=$$(rpmspec -q --srpm --qf '%{name}-%{version}' "$$processed_spec"); \
	tar -czf "$(outdir)/$$name_version.tar.gz" \
	    --transform="s,^,$$name_version/," \
	    LICENSE README.md 96-i915-pps.install build-i915 install-i915 maintain-i915 patches; \
	rpmbuild -bs --define "_topdir $(abspath $(outdir))" \
	    --define "_sourcedir $(abspath $(outdir))" \
	    --define "_srcrpmdir $(abspath $(outdir))" \
	    --define "_tmppath $(abspath $(outdir))" "$$processed_spec"
