DOCKER=podman
CONTAINER=$(DOCKER) container
CIMAGE=isrv.cz/base/squeeze64
CNAME=squeeze-dpkg-patch-builder
CEXEC=$(CONTAINER) exec -i $(CNAME)

DPKG_VERSION=1.15.12
SRC_DIR=dpkg-$(DPKG_VERSION)/build-tree/src
DST_DIR=$(DESTDIR)/usr/bin

ifeq ($(DEB_BUILD_ARCH),)
all: output.tar
else
all:
	[ -x $(SRC_DIR)/dpkg-query ] || $(MAKE) build
endif

output.tar:
	rm -f output.tar
	$(CONTAINER) run --rm -d --name $(CNAME) $(CIMAGE) sleep 1h
	tar -c . | $(CEXEC) tar -C /usr/src -x
	$(CEXEC) bash -c 'apt-get update && apt-get -y install debhelper build-essential dpkg-dev'
	$(CEXEC) $(MAKE) -C /usr/src/ install-and-build
	$(CEXEC) $(MAKE) -C /usr/src/ prepare-copy-out
	$(CEXEC) tar -C /usr/src/output -c . | gzip > output.tar.tmp
	mv output.tar.tmp output.tar
	$(CONTAINER) kill squeeze-dpkg-patch-builder

container-clean:
	$(CONTAINER) kill squeeze-dpkg-patch-builder 2>/dev/null || true
	$(CONTAINER) rm squeeze-dpkg-patch-builder 2>/dev/null || true
	if $(CONTAINER) inspect squeeze-dpkg-patch-builder > /dev/null 2>/dev/null; then false; else true; fi

install-and-build:
	$(MAKE) build
	$(MAKE) install
	head -n1 dpkg-$(DPKG_VERSION)/debian/changelog | sed 's/dpkg/dpkg-fsload-patch/' > debian/changelog.new
	echo >> debian/changelog.new
	echo "  * Fake changelog entry to match version" >> debian/changelog.new
	echo >> debian/changelog.new
	echo " -- Buildscript <>  `date -R`" >> debian/changelog.new
	echo >> debian/changelog.new
	cat debian/changelog >> debian/changelog.new
	mv debian/changelog.new debian/changelog
	cat debian/changelog
	dpkg-buildpackage -b -uc -tc

prepare-copy-out:
	mkdir output
	cp ../dpkg-fsload-patch_*.* output/
	cd output && dpkg-scanpackages . > Packages

build:
	echo 'Acquire::Check-Valid-Until "false";' >/etc/apt/apt.conf.d/90ignore-release-date
	echo 'deb-src [trusted=yes] http://archive.debian.org/debian/ squeeze-lts main' >> /etc/apt/sources.list
	apt-get update
	# Provide own Release file, as original are no longer securely signed.
	cp archive/archive.debian.org_debian_dists_squeeze-lts_Release* /var/lib/apt/lists/
	cp archive/fake-archive-public.gpg /etc/apt/trusted.gpg.d/
	apt-get build-dep -y --force-yes dpkg=$(DPKG_VERSION)
	apt-get source -y --force-yes dpkg=$(DPKG_VERSION)
	cd dpkg-$(DPKG_VERSION) && patch -p1 <../fsload.patch && debian/rules build

install:
	#Enable shlibdeps by overwriting dpkg-query on (broken) builder
	install -m 0755 $(SRC_DIR)/dpkg-query /usr/bin/dpkg-query
	#Verify that we have dpkg-query actually works (subsequent shlibdeps won't fail)
	dpkg -S /bin/true
	#Install
	install -D -m 0755 $(SRC_DIR)/dpkg-query $(DST_DIR)/dpkg-query
	install -D -m 0755 $(SRC_DIR)/dpkg       $(DST_DIR)/dpkg
