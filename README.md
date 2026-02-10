Patch for dpkq-query on Debian 6 Squeeze
========================================

`dpkg-query` segfaults in docker environment when ioctl FIGETBSZ fails.
That prevents building binary packages, because shlibs use `dpkg -S` to
search for library packages to depend on.

Build
-----

Install `podman` and run `make`. (Alternatively run `make DOCKER=docker`
if you insist on using `docker` instead of `podman`.)

That should build patched dpkg inside container and produce `output.tar` with
addon package `dpkg-fsload-patch_1.15.11_amd64.deb` and `Packages` file for use
with local installations.
