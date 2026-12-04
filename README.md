# Avian Core Docker image

`aviand` and `avian-cli` from a signed Avian Core release, for `linux/amd64` and `linux/arm64`. Used by the [Avian Core app for umbrelOS](https://github.com/AvianNetwork/umbrel-app-store), and usable on its own.

## How the binaries are checked

The build downloads `avian-<version>-<host>.tar.gz`, `SHA256SUMS` and `SHA256SUMS.asc` from the GitHub release of [AvianNetwork/Avian](https://github.com/AvianNetwork/Avian). It stops unless:

- `SHA256SUMS` carries a valid signature by the release key in `keys/avian-release.asc` (fingerprint `7C85CF594F3192DA84CE002BD664BE51E3EF02BD`), and
- the tarball matches its line in `SHA256SUMS`.

## Building

```sh
docker buildx build --platform linux/amd64,linux/arm64 --build-arg AVIAN_VERSION=5.0.7 -t avian-core:5.0.7 .
```

Releases are published to `ghcr.io/aviannetwork/avian-core:<version>` by the `Publish image` workflow (Actions > Publish image > version). A change to the image alone, on the same release, is published with a revision as `<version>-<revision>`. It prints the digest of the multi-arch index, which the Umbrel app pins.

## Running

```sh
docker run -d --name avian -v avian-data:/data/avian -p 7895:7895 \
  -e RPC_USER=avian -e RPC_PASS=change-me ghcr.io/aviannetwork/avian-core:5.0.7
docker exec avian avian-cli -datadir=/data/avian getblockchaininfo
```

The container runs as user 1000:1000 and keeps everything in `/data/avian`.

| Variable | Default | Meaning |
|---|---|---|
| `RPC_USER`, `RPC_PASS` | required | RPC credentials |
| `RPC_ALLOW` | none | Extra `rpcallowip`, for example a Docker network such as `172.16.0.0/12` |
| `AVIAN_NETWORK` | `main` | `main`, `test` or `regtest` |
| `P2P_PORT`, `RPC_PORT` | `7895`, `7896` | Ports |
| `WEBUI_PASSWORD` | none | Switches on the Avian Core Web UI on `WEBUI_PORT` (`7897`), for a release that has it |
| `WEBUI_ALLOW_HOST` | none | Extra Host header the Web UI accepts, for use behind a proxy |

| `SV2_ALLOW` | none | Switches on the Stratum v2 Template Provider for these addresses, for example a Docker network |
| `SV2_PORT` | the network's default (`8442` on mainnet) | Template Provider port |
| `SV2_ALGOS` | `x16rt minotaurx` | Algorithms it builds templates for |
| `SETTINGS_FILE` | `/data/settings/settings.conf` | Settings written by a settings page, if the file exists |

`entrypoint.sh` writes `avian.conf` from these at every start. Put your own settings in `user.conf` in the data directory; it is created once with `dbcache=1000` and then left alone.

`SETTINGS_FILE` is for the Settings page of the [dashboard](https://github.com/AvianNetwork/avian-core-ui). Only `listen`, `maxconnections`, `maxuploadtarget`, `blocksonly`, `dbcache`, `maxmempool` and `txindex` with whole-number values are taken from it, and they take precedence over the same settings in `user.conf`.

The Template Provider serves block templates to a Stratum v2 pool such as [avian-sv2](https://github.com/AvianNetwork/avian-sv2). Its handshake proves the node to the pool, not the pool to the node, so anyone who can reach the port can use it, as with RPC without a password. Never publish the port, and keep `SV2_ALLOW` to the network the pool is on.

When `aviand` is stopped over RPC (`avian-cli stop`), the container starts it again with the current settings; that is how the settings page applies a change. To stop the node, stop the container.

## Licence

MIT, see [LICENSE](LICENSE).
