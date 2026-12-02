# syntax=docker/dockerfile:1
#
# Avian Core (aviand and avian-cli) from a signed release, for linux/amd64 and linux/arm64.
# The release's SHA256SUMS must carry a valid signature by AVIAN_SIGNER_FPR, and the tarball
# must match its line in that file; the build stops otherwise.
#
#   docker buildx build --platform linux/amd64,linux/arm64 --build-arg AVIAN_VERSION=5.0.7 .

ARG DEBIAN_IMAGE=debian:bookworm-slim

FROM ${DEBIAN_IMAGE} AS fetch
ARG AVIAN_VERSION
ARG TARGETARCH
ARG AVIAN_RELEASE_BASE=https://github.com/AvianNetwork/Avian/releases/download
ARG AVIAN_SIGNER_FPR=7C85CF594F3192DA84CE002BD664BE51E3EF02BD

RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl gnupg \
 && rm -rf /var/lib/apt/lists/*

COPY keys/ /keys/
WORKDIR /fetch
RUN set -eu; \
    test -n "${AVIAN_VERSION:-}" || { echo "Set --build-arg AVIAN_VERSION" >&2; exit 1; }; \
    case "${TARGETARCH}" in \
        amd64) host=x86_64-linux-gnu ;; \
        arm64) host=aarch64-linux-gnu ;; \
        *) echo "No Avian release for ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    tarball="avian-${AVIAN_VERSION}-${host}.tar.gz"; \
    base="${AVIAN_RELEASE_BASE}/v${AVIAN_VERSION}"; \
    curl -fsSL -O "${base}/${tarball}" -O "${base}/SHA256SUMS" -O "${base}/SHA256SUMS.asc"; \
    export GNUPGHOME="$(mktemp -d)"; \
    gpg --batch --quiet --import /keys/*.asc; \
    gpg --batch --status-fd 1 --verify SHA256SUMS.asc SHA256SUMS 2>/dev/null \
        | grep -q "^\[GNUPG:\] VALIDSIG ${AVIAN_SIGNER_FPR} " \
        || { echo "SHA256SUMS is not signed by ${AVIAN_SIGNER_FPR}" >&2; exit 1; }; \
    awk -v f="${tarball}" '$2 == f' SHA256SUMS > expected; \
    test -s expected || { echo "${tarball} is not in SHA256SUMS" >&2; exit 1; }; \
    sha256sum -c expected; \
    tar -xzf "${tarball}"; \
    bin="$(dirname "$(find . -path '*/bin/aviand' -type f | head -n1)")"; \
    install -D -m 0755 "${bin}/aviand" /out/usr/local/bin/aviand; \
    install -D -m 0755 "${bin}/avian-cli" /out/usr/local/bin/avian-cli

FROM ${DEBIAN_IMAGE}
ARG AVIAN_VERSION
LABEL org.opencontainers.image.title="Avian Core" \
      org.opencontainers.image.version="${AVIAN_VERSION}" \
      org.opencontainers.image.source="https://github.com/AvianNetwork/avian-core-docker" \
      org.opencontainers.image.licenses="MIT"

RUN apt-get update \
 && apt-get install -y --no-install-recommends tini \
 && rm -rf /var/lib/apt/lists/*

COPY --from=fetch /out/ /
COPY --chmod=0755 entrypoint.sh /usr/local/bin/entrypoint.sh

ENV AVIAN_DATA=/data/avian \
    HOME=/data
# P2P, RPC, Web UI
EXPOSE 7895 7896 7897
USER 1000:1000
ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/entrypoint.sh"]
