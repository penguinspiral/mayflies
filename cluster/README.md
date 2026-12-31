## About

Certain host "targets" have a '-cluster' suffix to indicate they are to be used
in combination with two (or more) hosts managed by Mayflies.


### Environment variables

The Mayflies project Makefile sources a cluster "layer" specific environment
variable file. This additional layer results in the following sourcing
precedence in ascending order:

1. Host: `host/$HOST/host.env`

2. Cluster: `cluster/$CLUSTER/cluster.env`

3. Target: `host/$HOST/$TARGET/target.env`

> [!NOTE]
> **All** environment variable files are optional, including the 'cluster.env'
> file.


### Overlay configuration

The host's target's 'lb_config(1)' auto helper configuration script,
'$HOST/$TARGET/auto/config', manages the final configuration for the given
target. The additional layer results in the following configuration import
ordering in ascending order:

1. (Optional) Base: `host/$HOST/_base/auto/config.d`

2. Cluster: `cluster/$TARGET/auto/config.d`

3. Target: `host/$HOST/$TARGET/auto/config.d`

Similarly to the [Environment variables][#environment-variables], overrides, by
means of file name and path matching, are performed wholesale. For example a
file specified in the "Cluster" layer can be overridden by the exact same path
in the "Target" layer.

The "Cluster" layer adopts the same SHA pinning approach the "Base" layer does
to facilitate per-host variations if desired.

> [!WARNING]
> Unlike the "Base" layer the "Cluster" layer configuration is required in the
> presence of a '-cluster' suffix.
