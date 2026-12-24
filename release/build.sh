#!/bin/sh
# Build, login-test and package doas inside a disposable Debian container.
# usage: release/build.sh VERSION OUTPUT_DIR   (run as root, from the repo root)
set -eu

version=$1
output_dir=$2

export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq --no-install-recommends \
	gcc libc6-dev make bison libpam0g-dev expect >/tmp/apt.log 2>&1 ||
	{ cat /tmp/apt.log; exit 1; }

package=opendoas-$version-linux-$(uname -m)
build_dir=$(mktemp -d)
cp -R . "$build_dir/src"
cd "$build_dir/src"

rm -f config.mk config.h
./configure --prefix=/usr/local --with-pam --with-timestamp
make clean
make CFLAGS="-fstack-protector-strong -D_FORTIFY_SOURCE=2 -fPIE" \
	LDFLAGS="-pie -Wl,-z,relro,-z,now"

sh release/test-login.sh ./doas

mkdir "$build_dir/$package"
cp doas doas.1 doas.conf.5 LICENSE "$build_dir/$package"
cp release/INSTALL.md "$build_dir/$package"
mkdir -p "$output_dir"
tar -C "$build_dir" --owner=0 --group=0 --numeric-owner \
	-czf "$output_dir/$package.tar.gz" "$package"
echo "built $package.tar.gz"
