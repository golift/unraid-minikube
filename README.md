# unraid-minikube

unRAID plugin that installs [minikube](https://minikube.sigs.k8s.io/) and kubectl, and keeps a kvm2 cluster on a pool so it survives a reboot.

The cluster node is a libvirt VM. Kubernetes inside that VM manages containers. unRAID already runs libvirt for its VM Manager, and this plugin uses that same service.

## Install

1. In **Settings → VM Manager**, set **Enable VMs** to **Yes**.
2. In **Plugins → Install Plugin**, paste:

   ```
   https://raw.githubusercontent.com/golift/unraid-minikube/main/minikube.plg
   ```

3. From the unRAID terminal:

   ```bash
   minikube start
   kubectl get nodes
   ```

The first start downloads a VM image and a Kubernetes preload. The plugin pins the minikube and kubectl versions and checks their SHA256 sums.

A **minikube** page under **Settings → User Utilities** shows `minikube status`.

## What you get

| | |
| --- | --- |
| minikube | current pin in [`versions.env`](versions.env) |
| kubectl | the Kubernetes release minikube uses by default |
| driver | kvm2 |
| VM name | `minikube` |
| default size | 2 CPUs and 20 GB disk. Memory is a quarter of system RAM, at least 3 GB and at most 6 GB. |

`minikube start` with no flags uses those minikube defaults. Pass `--cpus`, `--memory`, or `--disk-size` to change them.

unRAID's shell is root. The `minikube` command adds `--force` on `start`, which is what current minikube requires before it will create a kvm2 VM as root.

## Where the cluster lives

A new install stores the cluster at `/mnt/<pool>/minikube`. `<pool>` is the pool named by the appdata share (`shareCachePool`), or `cache` when that pool is mounted. The directory is not a user share, so the mover does not relocate the VM disk.

An install that already has a cluster is left where it is. The plugin ignores `/mnt/user`, because that path is the shfs view of the same files.

To pick a directory yourself, create `/boot/config/plugins/minikube/minikube.cfg`:

```
STATE_DIR="/mnt/cache/minikube"
```

`STATE_DIR` is the parent. minikube stores its files in `STATE_DIR/.minikube`, and kubectl uses `STATE_DIR/kubeconfig`.

## Reboot

unRAID rebuilds `/usr/local/bin` and `/etc/group` on every boot. The plugin installs the binaries again and recreates a `libvirt` group with root as a member. minikube will not start kvm2 without a group whose name begins with `libvirt`, and unRAID does not ship one.

The VM is not set to autostart. After the array is up:

```bash
minikube start
```

`minikube stop` shuts the VM down. `minikube delete` removes it.

## VM Manager

The domain shows up on the **VMs** page next to any other guests. Start, stop, and edit it with `minikube`. Saving the form in the VM Manager rewrites the domain and can detach the disk.

## Remove

Run `minikube delete` first, then remove the plugin. Removing the plugin deletes the binaries and leaves the cluster files in place. The remove message prints that path.

## Updates

Plugin Manager compares `pluginURL` with this repository. A newer plugin version is offered as an update. Versions are dates (`2026.11.30.2`) because unRAID orders them with `strcmp`.

Dependabot updates the SHA-pinned GitHub Actions. A weekly workflow runs the tests and opens a pull request when a newer minikube release exists. It pins kubectl to the newest patch of the Kubernetes minor version that minikube defaults to, verifies both checksums, and bumps the plugin version.

## Development

`src/` is the source. `minikube.plg` is generated and committed so the install file stays in review.

```bash
make check
```

That runs shellcheck and the tests. The tests fail when the committed `minikube.plg` does not match the sources. `./hack/bump-versions.sh` prints available upstream updates. `./hack/bump-versions.sh --apply` writes them.

## License

MIT. Copyright (c) 2026 Go Lift Technologies, LLC.

This project is not part of minikube or unRAID.
