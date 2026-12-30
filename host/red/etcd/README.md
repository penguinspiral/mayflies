# etcd Target

## Objective

This "target" extends the '_base' target with an [etcd](https://etcd.io/)
installation sourced directly from the upstream GitHub release archive rather
than the Debian package repositories.

A chroot hook downloads the release tarball pinned by `MAYFLIES_ETCD_VERSION`
and `MAYFLIES_ETCD_SHA256` in 'target.env', verifies its checksum, and
extracts the `etcd`, `etcdctl` and `etcdutl` binaries to '/usr/bin'.
Upstream documentation can be located online at: [etcd.io](https://etcd.io/)

The derived download URI and archive name are computed in 'auto/config' and
exposed to the hook via live-build(7)'s 'config/environment.chroot'.


## Functionality

The `etcd(1)` daemon is configured exclusively via `ETCD_` prefixed environment
variables in '/etc/default/etcd', sourced by the systemd service drop-in
'etcd.service.d/mayflies.conf'. Every CLI flag has an equivalent environment
variable per: [configuration](https://etcd.io/docs/v3.7/op-guide/configuration/)

### Member

* Snapshot to disk every 10,000 applied transactions (`ETCD_SNAPSHOT_COUNT`)
* Backend database pages locked in RAM via mlock(2) (`ETCD_MEMORY_MLOCK`)
  * Paired with a systemd `LimitMEMLOCK` of 16G (~2x the backend quota)
* Backend database quota set to the 8GiB maximum (`ETCD_QUOTA_BACKEND_BYTES`)
* Client traffic bound exclusively to the loopback interface:
  * gRPC (and HTTP) client traffic: `https://127.0.0.1:2379`
  * HTTP *only* client traffic: `https://127.0.0.1:2378`

### Cluster

* Single node "cluster" advertising the loopback client URL only
* Periodic auto compaction retaining 5 minutes of key revision history

### Security

* TLS for all client traffic, restricted to a minimum of TLS 1.3
* Mutual TLS: clients must present a certificate signed by a trusted CA
* Trusted CA: Mayflies Root CA ('/etc/ssl/certs/Mayflies_Root_CA.pem')
* Server private key TPM 2.0 encrypted via systemd-creds(1)
  * Private key shared between client & server for simplicity

### Logging

* Verbose `debug` log level

### Features

* Defragmentation on startup when at least 1MB is reclaimable
  * Paired with a systemd `TimeoutStartSec` of 5 minutes for large databases
* Periodic cluster data corruption (full K/V keyspace) check every 4 hours
* Periodic compaction hash check every 1 minute

### Feature gates

* `InitialCorruptCheck`: corruption check before serving client traffic
* `CompactHashCheck`: enables the periodic compaction hash check
* `StopGRPCServiceOnDefrag`: reports "not serving" health during defragmentation

### Profiling & monitoring

* Go runtime profiling endpoints enabled (`ETCD_ENABLE_PPROF`)
* `extensive` metrics, including per gRPC request latency histograms
* Dedicated metrics listener bound to loopback: `https://127.0.0.1:2381`

### Distributed tracing

* OpenTelemetry tracing enabled with the instance ID `red`
* 10% of requests sampled (100,000 per million)
* Requires a locally reachable OpenTelemetry collector to export traces (not
  configured)


## Usage

### etcdctl

The 'etcdctl(1)' binary sources hardcoded 'ETCDCTL_*' environment variables
from the live user's ('debian') shell session. 'etcdctl(1)' is intended to run
as the 'etcd' user via 'sudo(8)' given its consumption of the OpenSSL private
key exposed by 'systemd-creds(1)' for the 'etcd(1)' user.
A dedicated BASH alias, 'etcdctl', is used to "transparently" invoke the
'etcdctl(8)' binary via sudo as the unprivileged 'etcd' user for simplicity.

See Jotty Page notes: `https://jotty.internal.fractalroot.dev/note/46da7524-4065-40d2-b073-0006e277a102`

### etcd

Settings may be overridden by editing '/etc/default/etcd' and restarting the
service: `systemctl restart etcd.service`.
