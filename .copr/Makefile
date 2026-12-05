spec ?= kernel-patch-i915-pps.spec
outdir ?= .
name_version := $(shell rpmspec -q --srpm --qf '%{name}-%{version}' "$(spec)")

.PHONY: srpm
srpm:
	test -n "$(name_version)"
	mkdir -p "$(outdir)"
	tar -czf "$(outdir)/$(name_version).tar.gz" \
	    --transform='s,^,$(name_version)/,' \
	    LICENSE README.md 96-i915-pps.install build-i915 install-i915 maintain-i915 patches
	rpmbuild -bs --define "_topdir $(abspath $(outdir))" \
	    --define "_sourcedir $(abspath $(outdir))" \
	    --define "_srcrpmdir $(abspath $(outdir))" \
	    --define "_tmppath $(abspath $(outdir))" "$(spec)"
