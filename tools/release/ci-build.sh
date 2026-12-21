#!/bin/bash
# Builds an unsigned release in a fresh Debian 13 system: what the release
# workflow (.github/workflows/release.yml) runs, as root, in a privileged
# debian:trixie container with the repository and its runtime submodule
# checked out in the current folder:
#
#   tools/release/ci-build.sh VERSION
#
# It installs the build's tools and Rust, builds the runtime and the image
# (os/build.sh) and leaves out/paritas-VERSION/ for os/pack.sh to sign.
set -euo pipefail
version=${1:?usage: $0 VERSION}
[ "$(id -u)" = 0 ] || { echo "run as root" >&2; exit 1; }
# A release must trust the release key only (docs/os.md, "Test builds").
[ -z "${PARITAS_TEST_RELEASE_KEY:-}" ] || { echo "PARITAS_TEST_RELEASE_KEY is set: not for a release" >&2; exit 1; }
export DEBIAN_FRONTEND=noninteractive
echo "== tools"
apt-get update -q
apt-get install -y -q --no-install-recommends \
  ca-certificates curl build-essential clang cmake pkg-config git \
  mmdebstrap squashfs-tools dosfstools mtools fdisk zip kmod
if ! command -v cargo > /dev/null; then
  apt-get install -y -q --no-install-recommends rustup
  rustup toolchain install stable --profile minimal
  rustup default stable
fi
cargo --version
echo "== runtime"
(cd runtime && cargo build --release --locked)
os/build.sh "$version"
