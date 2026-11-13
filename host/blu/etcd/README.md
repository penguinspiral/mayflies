# About

This "target" extends the '_base' target with an [etcd](https://etcd.io/)
installation sourced directly from the upstream GitHub release archive rather
than the Debian package repositories.

A chroot hook downloads the release tarball pinned by `MAYFLIES_ETCD_VERSION`
and `MAYFLIES_ETCD_SHA256` in 'target.env', verifies its checksum, and
extracts the `etcd`, `etcdctl` and `etcdutl` binaries to '/usr/bin' with the
bundled documentation placed under '/usr/share/doc/etcd'.

The derived download URI and archive name are computed in 'auto/config' and
exposed to the hook via live-build(7)'s 'config/environment.chroot'.
