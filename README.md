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

Releases are published to `ghcr.io/aviannetwork/avian-core:<version>` by the `Publish image` workflow (Actions > Publish image > version). It prints the digest of the multi-arch index, which the Umbrel app pins.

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

`entrypoint.sh` writes `avian.conf` from these at every start. Put your own settings in `user.conf` in the data directory; it is created once with `dbcache=1000` and then left alone.

## Licence

MIT, see [LICENSE](LICENSE).
