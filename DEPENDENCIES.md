# Dependencies

Everything the Paritas OS image is built from, for tracking
vulnerabilities: check the packages and versions below against Debian's
security tracker (<https://security-tracker.debian.org/>, by source
package) and the crates against [RustSec](https://rustsec.org/).

**Generated** by `tools/deps/update-deps.py`: do not edit by hand. Run it
after building an image (`--packages out/packages-<version>.tsv`), after
any change to a `Cargo.toml` or `Cargo.lock`, and after moving the
`runtime` submodule, and commit the result with the change; `--check`
fails when this file is out of date.

## The runtime

The `paritas` program (array, server, command line, web interface) is the
`runtime` submodule ([ParitasStorage/Paritas](https://github.com/ParitasStorage/Paritas)),
at commit `d2c9e69b70837844f381e929b878b533e70b5dbb`. Its crates are listed in
[`runtime/DEPENDENCIES.md`](runtime/DEPENDENCIES.md); its web interface
uses no JavaScript or CSS libraries.

## Rust crates (paritas-usb)

57 packages from `Cargo.lock`. *Shipped*: *yes* if it is built
into the program that ships (x86_64-unknown-linux-gnu); *build* if it only
runs while building it (build scripts, code generators); *no* if it
is for tests or other platforms only.

| Crate | Version | Source | License | Used by | Kind | Platforms | Shipped |
|---|---|---|---|---|---|---|---|
| anstream | 1.0.1 | crates.io | MIT OR Apache-2.0 | clap_builder | normal | all | yes |
| anstyle | 1.0.15 | crates.io | MIT OR Apache-2.0 | anstream, anstyle-wincon, clap_builder | normal | all | yes |
| anstyle-parse | 1.0.1 | crates.io | MIT OR Apache-2.0 | anstream | normal | all | yes |
| anstyle-query | 1.1.6 | crates.io | MIT OR Apache-2.0 | anstream | normal | all | yes |
| anstyle-wincon | 3.0.12 | crates.io | MIT OR Apache-2.0 | anstream | normal | Windows | no |
| bitflags | 2.13.2 | crates.io | MIT OR Apache-2.0 | nix | normal | all | yes |
| bumpalo | 3.20.4 | crates.io | MIT OR Apache-2.0 | wasm-bindgen-macro-support, zopfli | normal | all | yes |
| cfg-if | 1.0.5 | crates.io | MIT OR Apache-2.0 | crc32fast, getrandom, js-sys, nix, wasm-bindgen | normal | all | yes |
| cfg_aliases | 0.2.2 | crates.io | MIT | nix | build | all | build |
| clap | 4.6.10 | crates.io | MIT OR Apache-2.0 | paritas-usb | normal | all | yes |
| clap_builder | 4.6.10 | crates.io | MIT OR Apache-2.0 | clap | normal | all | yes |
| clap_derive | 4.6.9 | crates.io | MIT OR Apache-2.0 | clap | normal | all | yes |
| clap_lex | 1.1.2 | crates.io | MIT OR Apache-2.0 | clap_builder | normal | all | yes |
| colorchoice | 1.0.6 | crates.io | MIT OR Apache-2.0 | anstream | normal | all | yes |
| constant_time_eq | 0.6.2 | crates.io | CC0-1.0 OR MIT-0 OR Apache-2.0 | zip | normal | all | yes |
| crc32fast | 1.5.6 | crates.io | MIT OR Apache-2.0 | zip, zopfli | normal | all | yes |
| equivalent | 1.0.3 | crates.io | Apache-2.0 OR MIT | indexmap | normal | all | yes |
| flate2 | 1.1.11 | crates.io | MIT OR Apache-2.0 | zip | normal | all | yes |
| getrandom | 0.4.4 | crates.io | MIT OR Apache-2.0 | zip | normal | cfg(not(target_arch = "wasm32")), cfg(target_arch = "wasm32") | yes |
| hashbrown | 0.17.2 | crates.io | MIT OR Apache-2.0 | indexmap | normal | all | yes |
| heck | 0.5.0 | crates.io | MIT OR Apache-2.0 | clap_derive | normal | all | yes |
| indexmap | 2.15.0 | crates.io | Apache-2.0 OR MIT | zip | normal | all | yes |
| is_terminal_polyfill | 1.70.2 | crates.io | MIT OR Apache-2.0 | anstream | normal | all | yes |
| itoa | 1.0.19 | crates.io | MIT OR Apache-2.0 | serde_json | normal | all | yes |
| js-sys | 0.3.107 | crates.io | MIT OR Apache-2.0 | getrandom | normal | cfg(all(target_family = "wasm", any(target_os = "unknown", target_os = "none"), target_feature = "atomics")) | yes |
| libc | 0.2.192 | crates.io | MIT OR Apache-2.0 | getrandom, nix, zip | normal | Unix, all, cfg(all(any(target_os = "linux", target_os = "android"), not(any(all(target_os = "linux", target_env = ""), getrandom_backend = "custom", getrandom_backend = "linux_raw", getrandom_backend = "rdrand", getrandom_backend = "rndr")))), cfg(any(target_os = "dragonfly", target_os = "freebsd", target_os = "hurd", target_os = "illumos", target_os = "cygwin", target_os = "nuttx", all(target_os = "horizon", target_arch = "arm"))), cfg(any(target_os = "haiku", target_os = "nto", target_os = "aix", target_os = "qnx")), cfg(any(target_os = "macos", target_os = "ios", target_os = "visionos", target_os = "watchos", target_os = "tvos")), cfg(any(target_os = "openbsd", target_os = "vita", target_os = "emscripten")), cfg(target_os = "netbsd"), cfg(target_os = "redox"), cfg(target_os = "solaris"), cfg(target_os = "vxworks") | yes |
| log | 0.4.35 | crates.io | MIT OR Apache-2.0 | zopfli | normal | all | yes |
| memchr | 2.8.4 | crates.io | Unlicense OR MIT | serde_json, zip | normal | all | yes |
| nix | 0.32.0 | crates.io | MIT | zip | normal | cfg(any(target_os = "macos", target_os = "freebsd", target_os = "openbsd", target_os = "netbsd", target_os = "dragonfly")) | yes |
| once_cell_polyfill | 1.70.2 | crates.io | MIT OR Apache-2.0 | anstyle-wincon | normal | Windows | no |
| proc-macro2 | 1.0.107 | crates.io | MIT OR Apache-2.0 | clap_derive, quote, serde_derive, syn, wasm-bindgen-macro-support, zeroize_derive | normal | all | yes |
| quote | 1.0.47 | crates.io | MIT OR Apache-2.0 | clap_derive, serde_derive, syn, wasm-bindgen-macro, wasm-bindgen-macro-support, zeroize_derive | normal | all | yes |
| r-efi | 7.2.0 | crates.io | MIT OR Apache-2.0 OR LGPL-2.1-or-later | getrandom | normal | cfg(all(target_os = "uefi", getrandom_backend = "efi_rng")) | yes |
| rustversion | 1.0.23 | crates.io | MIT OR Apache-2.0 | constant_time_eq, wasm-bindgen | build | all | build |
| serde | 1.0.230 | crates.io | MIT OR Apache-2.0 | serde_json | normal | cfg(any()) | yes |
| serde_core | 1.0.230 | crates.io | MIT OR Apache-2.0 | serde, serde_json | normal | all | yes |
| serde_derive | 1.0.230 | crates.io | MIT OR Apache-2.0 | serde_core | normal | cfg(any()) | yes |
| serde_json | 1.0.157 | crates.io | MIT OR Apache-2.0 | paritas-usb | normal | all | yes |
| simd-adler32 | 0.3.10 | crates.io | MIT | zopfli | normal | all | yes |
| strsim | 0.11.1 | crates.io | MIT | clap_builder | normal | all | yes |
| syn | 2.0.119 | crates.io | MIT OR Apache-2.0 | zeroize_derive | normal | all | yes |
| syn | 3.0.10 | crates.io | MIT OR Apache-2.0 | clap_derive, serde_derive, wasm-bindgen-macro-support | normal | all | yes |
| typed-path | 0.13.0 | crates.io | MIT OR Apache-2.0 | zip | normal | all | yes |
| unicode-ident | 1.0.27 | crates.io | (MIT OR Apache-2.0) AND Unicode-3.0 | proc-macro2, syn, wasm-bindgen-shared | normal | all | yes |
| utf8parse | 0.2.2 | crates.io | Apache-2.0 OR MIT | anstream, anstyle-parse | normal | all | yes |
| wasm-bindgen | 0.2.130 | crates.io | MIT OR Apache-2.0 | getrandom, js-sys | normal | all, cfg(all(target_family = "wasm", any(target_os = "unknown", target_os = "none"))) | yes |
| wasm-bindgen-macro | 0.2.130 | crates.io | MIT OR Apache-2.0 | wasm-bindgen | normal | all | yes |
| wasm-bindgen-macro-support | 0.2.130 | crates.io | MIT OR Apache-2.0 | wasm-bindgen-macro | normal | all | yes |
| wasm-bindgen-shared | 0.2.130 | crates.io | MIT OR Apache-2.0 | wasm-bindgen, wasm-bindgen-macro-support | normal | all | yes |
| windows-link | 0.101.0 | crates.io | MIT OR Apache-2.0 | windows-sys | normal | all | no |
| windows-sys | 0.101.0 | crates.io | MIT OR Apache-2.0 | anstyle-query, anstyle-wincon, zip | normal | Windows | no |
| zeroize | 1.9.2 | crates.io | Apache-2.0 OR MIT | zip | normal | all | yes |
| zeroize_derive | 1.5.0 | crates.io | Apache-2.0 OR MIT | zeroize | normal | all | yes |
| zip | 9.10.1 | crates.io | MIT | paritas-usb | normal | all | yes |
| zlib-rs | 0.6.10 | crates.io | Zlib | flate2 | normal | all | yes |
| zmij | 1.0.23 | crates.io | MIT | serde_json | normal | all | yes |
| zopfli | 0.8.3 | crates.io | Apache-2.0 | zip | normal | all | yes |

### Tree as shipped (x86_64-unknown-linux-gnu)

`(*)` marks a crate whose own dependencies are shown above already.

```text
paritas-usb v0.1.0
|-- clap v4.6.10
|   |-- clap_builder v4.6.10
|   |   |-- anstream v1.0.1
|   |   |   |-- anstyle v1.0.15
|   |   |   |-- anstyle-parse v1.0.1
|   |   |   |   `-- utf8parse v0.2.2
|   |   |   |-- anstyle-query v1.1.6
|   |   |   |-- colorchoice v1.0.6
|   |   |   |-- is_terminal_polyfill v1.70.2
|   |   |   `-- utf8parse v0.2.2
|   |   |-- anstyle v1.0.15
|   |   |-- clap_lex v1.1.2
|   |   `-- strsim v0.11.1
|   `-- clap_derive v4.6.9 (proc-macro)
|       |-- heck v0.5.0
|       |-- proc-macro2 v1.0.107
|       |   `-- unicode-ident v1.0.27
|       |-- quote v1.0.47
|       |   `-- proc-macro2 v1.0.107 (*)
|       `-- syn v3.0.10
|           |-- proc-macro2 v1.0.107 (*)
|           |-- quote v1.0.47 (*)
|           `-- unicode-ident v1.0.27
|-- serde_json v1.0.157
|   |-- itoa v1.0.19
|   |-- memchr v2.8.4
|   |-- serde_core v1.0.230
|   `-- zmij v1.0.23
`-- zip v9.10.1
    |-- constant_time_eq v0.6.2
    |   [build-dependencies]
    |   `-- rustversion v1.0.23 (proc-macro)
    |-- crc32fast v1.5.6
    |   `-- cfg-if v1.0.5
    |-- flate2 v1.1.11
    |   `-- zlib-rs v0.6.10
    |-- getrandom v0.4.4
    |   |-- cfg-if v1.0.5
    |   `-- libc v0.2.192
    |-- indexmap v2.15.0
    |   |-- equivalent v1.0.3
    |   `-- hashbrown v0.17.2
    |-- libc v0.2.192
    |-- memchr v2.8.4
    |-- typed-path v0.13.0
    |-- zeroize v1.9.2
    |   `-- zeroize_derive v1.5.0 (proc-macro)
    |       |-- proc-macro2 v1.0.107 (*)
    |       |-- quote v1.0.47 (*)
    |       `-- syn v2.0.119
    |           |-- proc-macro2 v1.0.107 (*)
    |           |-- quote v1.0.47 (*)
    |           `-- unicode-ident v1.0.27
    `-- zopfli v0.8.3
        |-- bumpalo v3.20.4
        |-- crc32fast v1.5.6 (*)
        |-- log v0.4.35
        `-- simd-adler32 v0.3.10
```

<!-- debian packages: start -->
## Debian packages (trixie, main and non-free-firmware)

From the image built as 0.1.0: 347 packages from
220 source packages. **Asked for** marks those named in
`os/packages.txt`; the rest come with them. Debian's advisories name
the source package.

| Package | Version | Source | Source version | Asked for |
|---|---|---|---|---|
| adduser | 3.152 | adduser | 3.152 |  |
| amd64-microcode | 3.20250311.1 | amd64-microcode | 3.20250311.1 | yes |
| apt | 3.0.4 | apt | 3.0.4 |  |
| avahi-daemon | 0.8-16 | avahi | 0.8-16 | yes |
| base-files | 13.8+deb13u8 | base-files | 13.8+deb13u8 |  |
| base-passwd | 3.6.7 | base-passwd | 3.6.7 |  |
| bash | 5.2.37-2+b10 | bash | 5.2.37-2 |  |
| bsdutils | 1:2.41.5-0+deb13u1 | util-linux | 2.41.5-0+deb13u1 |  |
| btrfs-progs | 6.14-1 | btrfs-progs | 6.14-1 | yes |
| busybox | 1:1.37.0-6+b9 | busybox | 1:1.37.0-6 |  |
| ca-certificates | 20250419+deb13u1 | ca-certificates | 20250419+deb13u1 | yes |
| cifs-utils | 2:7.4-1+deb13u2 | cifs-utils | 2:7.4-1+deb13u2 | yes |
| containerd | 1.7.24~ds1-6+deb13u2 | containerd | 1.7.24~ds1-6+deb13u2 |  |
| coreutils | 9.7-3 | coreutils | 9.7-3 |  |
| cpio | 2.15+dfsg-2 | cpio | 2.15+dfsg-2 |  |
| cryptsetup-bin | 2:2.7.5-2 | cryptsetup | 2:2.7.5-2 | yes |
| dash | 0.5.12-12 | dash | 0.5.12-12 |  |
| dbus | 1.16.6-0+deb13u1 | dbus | 1.16.6-0+deb13u1 | yes |
| dbus-bin | 1.16.6-0+deb13u1 | dbus | 1.16.6-0+deb13u1 |  |
| dbus-daemon | 1.16.6-0+deb13u1 | dbus | 1.16.6-0+deb13u1 |  |
| dbus-session-bus-common | 1.16.6-0+deb13u1 | dbus | 1.16.6-0+deb13u1 |  |
| dbus-system-bus-common | 1.16.6-0+deb13u1 | dbus | 1.16.6-0+deb13u1 |  |
| debconf | 1.5.91 | debconf | 1.5.91 |  |
| debian-archive-keyring | 2025.1 | debian-archive-keyring | 2025.1 |  |
| debianutils | 5.23.2 | debianutils | 5.23.2 |  |
| diffutils | 1:3.10-4 | diffutils | 1:3.10-4 |  |
| dmsetup | 2:1.02.205-2 | lvm2 | 2.03.31-2 |  |
| docker-cli | 26.1.5+dfsg1-9+deb13u1+b1 | docker.io | 26.1.5+dfsg1-9+deb13u1 | yes |
| docker-compose | 2.26.1-4 | docker-compose | 2.26.1-4 | yes |
| docker.io | 26.1.5+dfsg1-9+deb13u1+b1 | docker.io | 26.1.5+dfsg1-9+deb13u1 | yes |
| dosfstools | 4.2-1.2 | dosfstools | 4.2-1.2 | yes |
| dpkg | 1.22.22 | dpkg | 1.22.22 |  |
| dracut-install | 106-6 | dracut | 106-6 |  |
| e2fsprogs | 1.47.2-3+b12 | e2fsprogs | 1.47.2-3 | yes |
| ethtool | 1:6.14.2-1 | ethtool | 1:6.14.2-1 | yes |
| fdisk | 2.41.5-0+deb13u1 | util-linux | 2.41.5-0+deb13u1 | yes |
| findutils | 4.10.0-3 | findutils | 4.10.0-3 |  |
| fio | 3.39-1 | fio | 3.39-1 |  |
| firmware-amd-graphics | 20250410-2 | firmware-nonfree | 20250410-2 | yes |
| firmware-atheros | 20250410-2 | firmware-nonfree | 20250410-2 | yes |
| firmware-bnx2x | 20250410-2 | firmware-nonfree | 20250410-2 | yes |
| firmware-brcm80211 | 20250410-2 | firmware-nonfree | 20250410-2 | yes |
| firmware-intel-graphics | 20250410-2 | firmware-nonfree | 20250410-2 | yes |
| firmware-intel-misc | 20250410-2 | firmware-nonfree | 20250410-2 | yes |
| firmware-iwlwifi | 20250410-2 | firmware-nonfree | 20250410-2 | yes |
| firmware-linux-free | 20241210-2 | firmware-free | 20241210-2 | yes |
| firmware-mediatek | 20250410-2 | firmware-nonfree | 20250410-2 | yes |
| firmware-misc-nonfree | 20250410-2 | firmware-nonfree | 20250410-2 | yes |
| firmware-nvidia-graphics | 20250410-2 | firmware-nonfree | 20250410-2 | yes |
| firmware-qlogic | 20250410-2 | firmware-nonfree | 20250410-2 | yes |
| firmware-realtek | 20250410-2 | firmware-nonfree | 20250410-2 | yes |
| fuse3 | 3.17.2-3 | fuse3 | 3.17.2-3 |  |
| gcc-14-base | 14.2.0-19 | gcc-14 | 14.2.0-19 |  |
| gddrescue | 1.29-1 | gddrescue | 1.29-1 |  |
| gettext-base | 0.23.1-2 | gettext | 0.23.1-2 |  |
| grep | 3.11-4 | grep | 3.11-4 |  |
| grub2-common | 2.12-9+deb13u4 | grub2 | 2.12-9+deb13u4 |  |
| grub-common | 2.12-9+deb13u4 | grub2 | 2.12-9+deb13u4 |  |
| grub-efi-amd64-bin | 2.12-9+deb13u4 | grub2 | 2.12-9+deb13u4 |  |
| grub-efi-amd64-signed | 1+2.12+9+deb13u4 | grub-efi-amd64-signed | 1+2.12+9+deb13u4 | yes |
| grub-efi-amd64-unsigned | 2.12-9+deb13u4 | grub2 | 2.12-9+deb13u4 |  |
| gzip | 1.13-1+deb13u1 | gzip | 1.13-1+deb13u1 |  |
| hdparm | 9.65+ds-1.1 | hdparm | 9.65+ds-1.1 | yes |
| hostname | 3.25 | hostname | 3.25 |  |
| initramfs-tools | 0.148.4 | initramfs-tools | 0.148.4 |  |
| initramfs-tools-bin | 0.148.4 | initramfs-tools | 0.148.4 |  |
| initramfs-tools-core | 0.148.4 | initramfs-tools | 0.148.4 |  |
| init-system-helpers | 1.69~deb13u1 | init-system-helpers | 1.69~deb13u1 |  |
| intel-microcode | 3.20260925.1~deb13u1 | intel-microcode | 3.20260925.1~deb13u1 | yes |
| iperf3 | 3.18-2+deb13u2 | iperf3 | 3.18-2+deb13u2 |  |
| iproute2 | 6.15.0-1 | iproute2 | 6.15.0-1 | yes |
| iptables | 1.8.11-2 | iptables | 1.8.11-2 |  |
| iputils-ping | 3:20240905-3 | iputils | 3:20240905-3 | yes |
| ipxe-qemu | 1.21.1+git20250501.dad20602+dfsg-1 | ipxe | 1.21.1+git20250501.dad20602+dfsg-1 | yes |
| iucode-tool | 2.3.1-3 | iucode-tool | 2.3.1-3 |  |
| iw | 6.9-1 | iw | 6.9-1 | yes |
| keyutils | 1.6.3-6 | keyutils | 1.6.3-6 |  |
| klibc-utils | 2.0.14-1 | klibc | 2.0.14-1 |  |
| kmod | 34.2-2 | kmod | 34.2-2 | yes |
| lego | 4.9.1-2 | golang-github-xenolf-lego | 4.9.1-2 |  |
| less | 668-1 | less | 668-1 | yes |
| libacl1 | 2.3.2-2+b1 | acl | 2.3.2-2 |  |
| libaio1t64 | 0.3.113-8+b1 | libaio | 0.3.113-8 |  |
| libapparmor1 | 4.1.0-1 | apparmor | 4.1.0-1 |  |
| libapt-pkg7.0 | 3.0.4 | apt | 3.0.4 |  |
| libasound2-data | 1.2.14-1+deb13u1 | alsa-lib | 1.2.14-1+deb13u1 |  |
| libasound2t64 | 1.2.14-1+deb13u1 | alsa-lib | 1.2.14-1+deb13u1 |  |
| libatomic1 | 14.2.0-19 | gcc-14 | 14.2.0-19 |  |
| libattr1 | 1:2.5.2-3 | attr | 1:2.5.2-3 |  |
| libaudit1 | 1:4.0.2-2+deb13u1 | audit | 1:4.0.2-2+deb13u1 |  |
| libaudit-common | 1:4.0.2-2+deb13u1 | audit | 1:4.0.2-2+deb13u1 |  |
| libavahi-client3 | 0.8-16 | avahi | 0.8-16 |  |
| libavahi-common3 | 0.8-16 | avahi | 0.8-16 |  |
| libavahi-common-data | 0.8-16 | avahi | 0.8-16 |  |
| libavahi-core7 | 0.8-16 | avahi | 0.8-16 |  |
| libblkid1 | 2.41.5-0+deb13u1 | util-linux | 2.41.5-0+deb13u1 |  |
| libboost-iostreams1.83.0 | 1.83.0-4.2 | boost1.83 | 1.83.0-4.2 |  |
| libboost-thread1.83.0 | 1.83.0-4.2 | boost1.83 | 1.83.0-4.2 |  |
| libbpf1 | 1:1.5.0-3 | libbpf | 1.5.0-3 |  |
| libbrlapi0.8 | 6.7-3.1+deb13u5 | brltty | 6.7-3.1+deb13u5 |  |
| libbrotli1 | 1.1.0-2+deb13u1 | brotli | 1.1.0-2+deb13u1 |  |
| libbsd0 | 0.12.2-2 | libbsd | 0.12.2-2 |  |
| libbz2-1.0 | 1.0.8-6 | bzip2 | 1.0.8-6 |  |
| libc6 | 2.41-12+deb13u6 | glibc | 2.41-12+deb13u6 |  |
| libcacard0 | 1:2.8.0-3+b2 | libcacard | 1:2.8.0-3 |  |
| libcap2 | 1:2.75-10+deb13u1+b3 | libcap2 | 1:2.75-10+deb13u1 |  |
| libcap2-bin | 1:2.75-10+deb13u1+b3 | libcap2 | 1:2.75-10+deb13u1 |  |
| libcap-ng0 | 0.8.5-4+b1 | libcap-ng | 0.8.5-4 |  |
| libcapstone5 | 5.0.7-1~deb13u1 | capstone | 5.0.7-1~deb13u1 |  |
| libc-bin | 2.41-12+deb13u6 | glibc | 2.41-12+deb13u6 |  |
| libcbor0.10 | 0.10.2-2 | libcbor | 0.10.2-2 |  |
| libcom-err2 | 1.47.2-3+b12 | e2fsprogs | 1.47.2-3 |  |
| libcrypt1 | 1:4.4.38-1 | libxcrypt | 1:4.4.38-1 |  |
| libcryptsetup12 | 2:2.7.5-2 | cryptsetup | 2:2.7.5-2 |  |
| libcups2t64 | 2.4.10-3+deb13u2 | cups | 2.4.10-3+deb13u2 |  |
| libdaemon0 | 0.14-7.1+b3 | libdaemon | 0.14-7.1 |  |
| libdaxctl1 | 81-1 | ndctl | 81-1 |  |
| libdb5.3t64 | 5.3.28+dfsg2-9 | db5.3 | 5.3.28+dfsg2-9 |  |
| libdbus-1-3 | 1.16.6-0+deb13u1 | dbus | 1.16.6-0+deb13u1 |  |
| libdebconfclient0 | 0.280 | cdebconf | 0.280 |  |
| libdevmapper1.02.1 | 2:1.02.205-2 | lvm2 | 2.03.31-2 |  |
| libedit2 | 3.1-20250104-1 | libedit | 3.1-20250104-1 |  |
| libefiboot1t64 | 38-3.1+deb13u1 | efivar | 38-3.1+deb13u1 |  |
| libefivar1t64 | 38-3.1+deb13u1 | efivar | 38-3.1+deb13u1 |  |
| libelf1t64 | 0.192-4 | elfutils | 0.192-4 |  |
| libevent-core-2.1-7t64 | 2.1.13-stable-1~deb13u1 | libevent | 2.1.13-stable-1~deb13u1 |  |
| libexecs1 | 1.4-2+b2 | libexecs | 1.4-2 |  |
| libexpat1 | 2.9.0-1~deb13u1 | expat | 2.9.0-1~deb13u1 |  |
| libext2fs2t64 | 1.47.2-3+b12 | e2fsprogs | 1.47.2-3 |  |
| libfdisk1 | 2.41.5-0+deb13u1 | util-linux | 2.41.5-0+deb13u1 |  |
| libfdt1 | 1.7.2-2+b1 | device-tree-compiler | 1.7.2-2 |  |
| libffi8 | 3.4.8-2 | libffi | 3.4.8-2 |  |
| libfido2-1 | 1.15.0-1+b1 | libfido2 | 1.15.0-1 |  |
| libfmt10 | 10.1.1+ds1-4 | fmtlib | 10.1.1+ds1-4 |  |
| libfreetype6 | 2.13.3+dfsg-1+deb13u2 | freetype | 2.13.3+dfsg-1+deb13u2 |  |
| libfuse3-4 | 3.17.2-3 | fuse3 | 3.17.2-3 |  |
| libgcc-s1 | 14.2.0-19 | gcc-14 | 14.2.0-19 |  |
| libgcrypt20 | 1.11.0-7+deb13u1 | libgcrypt20 | 1.11.0-7+deb13u1 |  |
| libgfapi0 | 11.1-6 | glusterfs | 11.1-6 |  |
| libgfrpc0 | 11.1-6 | glusterfs | 11.1-6 |  |
| libgfxdr0 | 11.1-6 | glusterfs | 11.1-6 |  |
| libglib2.0-0t64 | 2.84.4-3~deb13u5 | glib2.0 | 2.84.4-3~deb13u5 |  |
| libglusterfs0 | 11.1-6 | glusterfs | 11.1-6 |  |
| libgmp10 | 2:6.3.0+dfsg-3 | gmp | 2:6.3.0+dfsg-3 |  |
| libgnutls30t64 | 3.8.9-3+deb13u4 | gnutls28 | 3.8.9-3+deb13u4 |  |
| libgpg-error0 | 1.51-4 | libgpg-error | 1.51-4 |  |
| libgssapi-krb5-2 | 1.21.3-5+deb13u2 | krb5 | 1.21.3-5+deb13u2 |  |
| libhogweed6t64 | 3.10.1-1 | nettle | 3.10.1-1 |  |
| libibverbs1 | 56.1-1 | rdma-core | 56.1-1 |  |
| libicu76 | 76.1-4 | icu | 76.1-4 |  |
| libidn2-0 | 2.3.8-2 | libidn2 | 2.3.8-2 |  |
| libinih1 | 59-1 | libinih | 59-1 |  |
| libip4tc2 | 1.8.11-2 | iptables | 1.8.11-2 |  |
| libip6tc2 | 1.8.11-2 | iptables | 1.8.11-2 |  |
| libiperf0 | 3.18-2+deb13u2 | iperf3 | 3.18-2+deb13u2 |  |
| libjansson4 | 2.14-2+b3 | jansson | 2.14-2 |  |
| libjemalloc2 | 5.3.0-3 | jemalloc | 5.3.0-3 |  |
| libjpeg62-turbo | 1:2.1.5-4 | libjpeg-turbo | 1:2.1.5-4 |  |
| libjson-c5 | 0.18+ds-1 | json-c | 0.18+ds-1 |  |
| libk5crypto3 | 1.21.3-5+deb13u2 | krb5 | 1.21.3-5+deb13u2 |  |
| libkeyutils1 | 1.6.3-6 | keyutils | 1.6.3-6 |  |
| libklibc | 2.0.14-1 | klibc | 2.0.14-1 |  |
| libkmod2 | 34.2-2 | kmod | 34.2-2 |  |
| libkrb5-3 | 1.21.3-5+deb13u2 | krb5 | 1.21.3-5+deb13u2 |  |
| libkrb5support0 | 1.21.3-5+deb13u2 | krb5 | 1.21.3-5+deb13u2 |  |
| liblastlog2-2 | 2.41.5-0+deb13u1 | util-linux | 2.41.5-0+deb13u1 |  |
| libldap2 | 2.6.10+dfsg-1 | openldap | 2.6.10+dfsg-1 |  |
| libldb2 | 2:2.11.0+samba4.22.11+dfsg-0+deb13u3 | samba | 2:4.22.11+dfsg-0+deb13u3 |  |
| liblmdb0 | 0.9.31-1+b2 | lmdb | 0.9.31-1 |  |
| libltdl7 | 2.5.4-4 | libtool | 2.5.4-4 |  |
| liblz4-1 | 1.10.0-4 | lz4 | 1.10.0-4 |  |
| liblzma5 | 5.8.1-1+deb13u2 | xz-utils | 5.8.1-1+deb13u2 |  |
| liblzo2-2 | 2.10-3+b1 | lzo2 | 2.10-3 |  |
| libmd0 | 1.1.0-2+b1 | libmd | 1.1.0-2 |  |
| libmnl0 | 1.0.5-3 | libmnl | 1.0.5-3 |  |
| libmount1 | 2.41.5-0+deb13u1 | util-linux | 2.41.5-0+deb13u1 |  |
| libnbd0 | 1.22.2-1+b1 | libnbd | 1.22.2-1 |  |
| libncurses6 | 6.5+20250216-2 | ncurses | 6.5+20250216-2 |  |
| libncursesw6 | 6.5+20250216-2 | ncurses | 6.5+20250216-2 |  |
| libndctl6 | 81-1 | ndctl | 81-1 |  |
| libnetfilter-conntrack3 | 1.1.0-1 | libnetfilter-conntrack | 1.1.0-1 |  |
| libnettle8t64 | 3.10.1-1 | nettle | 3.10.1-1 |  |
| libnfnetlink0 | 1.0.2-3 | libnfnetlink | 1.0.2-3 |  |
| libnfs14 | 5.0.2-1+deb13u1 | libnfs | 5.0.2-1+deb13u1 |  |
| libnfsidmap1 | 1:2.8.3-1 | nfs-utils | 1:2.8.3-1 |  |
| libnftnl11 | 1.2.9-1 | libnftnl | 1.2.9-1 |  |
| libnl-3-200 | 3.7.0-2 | libnl3 | 3.7.0-2 |  |
| libnl-genl-3-200 | 3.7.0-2 | libnl3 | 3.7.0-2 |  |
| libnl-route-3-200 | 3.7.0-2 | libnl3 | 3.7.0-2 |  |
| libnspr4 | 2:4.36-1 | nspr | 2:4.36-1 |  |
| libnss3 | 2:3.110-1+deb13u5 | nss | 2:3.110-1+deb13u5 |  |
| libnss-resolve | 257.13-1~deb13u1 | systemd | 257.13-1~deb13u1 | yes |
| libntfs-3g89t64 | 1:2022.10.3-5+deb13u3 | ntfs-3g | 1:2022.10.3-5+deb13u3 |  |
| libnuma1 | 2.0.19-1 | numactl | 2.0.19-1 |  |
| libnutscan2 | 2.8.1-5+deb13u1 | nut | 2.8.1-5+deb13u1 |  |
| libnvme1t64 | 1.13-2 | libnvme | 1.13-2 |  |
| libp11-kit0 | 0.25.5-3 | p11-kit | 0.25.5-3 |  |
| libpam0g | 1.7.0-5 | pam | 1.7.0-5 |  |
| libpam-modules | 1.7.0-5 | pam | 1.7.0-5 |  |
| libpam-modules-bin | 1.7.0-5 | pam | 1.7.0-5 |  |
| libpam-runtime | 1.7.0-5 | pam | 1.7.0-5 |  |
| libpci3 | 1:3.13.0-2 | pciutils | 1:3.13.0-2 |  |
| libpcre2-8-0 | 10.46-1~deb13u3 | pcre2 | 10.46-1~deb13u3 |  |
| libpcsclite1 | 2.3.3-1 | pcsc-lite | 2.3.3-1 |  |
| libpixman-1-0 | 0.44.0-3 | pixman | 0.44.0-3 |  |
| libpmem1 | 1.13.1-1.1+b1 | pmdk | 1.13.1-1.1 |  |
| libpng16-16t64 | 1.6.48-1+deb13u6 | libpng1.6 | 1.6.48-1+deb13u6 |  |
| libpopt0 | 1.19+dfsg-2 | popt | 1.19+dfsg-2 |  |
| libproc2-0 | 2:4.0.4-9 | procps | 2:4.0.4-9 |  |
| libpython3.13-minimal | 3.13.5-2+deb13u5 | python3.13 | 3.13.5-2+deb13u5 |  |
| libpython3.13-stdlib | 3.13.5-2+deb13u5 | python3.13 | 3.13.5-2+deb13u5 |  |
| libpython3-stdlib | 3.13.5-1 | python3-defaults | 3.13.5-1 |  |
| librados2 | 18.2.7+ds-1+deb13u1 | ceph | 18.2.7+ds-1+deb13u1 |  |
| librbd1 | 18.2.7+ds-1+deb13u1 | ceph | 18.2.7+ds-1+deb13u1 |  |
| librdmacm1t64 | 56.1-1 | rdma-core | 56.1-1 |  |
| libreadline8t64 | 8.2-6 | readline | 8.2-6 |  |
| libreiserfscore0t64 | 1:3.6.27-9 | reiserfsprogs | 1:3.6.27-9 |  |
| libsasl2-2 | 2.1.28+dfsg1-9 | cyrus-sasl2 | 2.1.28+dfsg1-9 |  |
| libsasl2-modules-db | 2.1.28+dfsg1-9 | cyrus-sasl2 | 2.1.28+dfsg1-9 |  |
| libsctp1 | 1.0.21+dfsg-1 | lksctp-tools | 1.0.21+dfsg-1 |  |
| libseccomp2 | 2.6.0-2 | libseccomp | 2.6.0-2 |  |
| libselinux1 | 3.8.1-1 | libselinux | 3.8.1-1 |  |
| libsemanage2 | 3.8.1-1 | libsemanage | 3.8.1-1 |  |
| libsemanage-common | 3.8.1-1 | libsemanage | 3.8.1-1 |  |
| libsepol2 | 3.8.1-1 | libsepol | 3.8.1-1 |  |
| libslirp0 | 4.8.0-1+deb13u1 | libslirp | 4.8.0-1+deb13u1 |  |
| libsmartcols1 | 2.41.5-0+deb13u1 | util-linux | 2.41.5-0+deb13u1 |  |
| libsqlite3-0 | 3.46.1-7+deb13u2 | sqlite3 | 3.46.1-7+deb13u2 |  |
| libss2 | 1.47.2-3+b12 | e2fsprogs | 1.47.2-3 |  |
| libssl3t64 | 3.5.10-1~deb13u1 | openssl | 3.5.10-1~deb13u1 |  |
| libstdc++6 | 14.2.0-19 | gcc-14 | 14.2.0-19 |  |
| libsystemd0 | 257.13-1~deb13u1 | systemd | 257.13-1~deb13u1 |  |
| libsystemd-shared | 257.13-1~deb13u1 | systemd | 257.13-1~deb13u1 |  |
| libtalloc2 | 2:2.6.0+samba4.22.11+dfsg-0+deb13u3 | samba | 2:4.22.11+dfsg-0+deb13u3 |  |
| libtasn1-6 | 4.20.0-2+deb13u1 | libtasn1-6 | 4.20.0-2+deb13u1 |  |
| libtdb1 | 2:1.4.13+samba4.22.11+dfsg-0+deb13u3 | samba | 2:4.22.11+dfsg-0+deb13u3 |  |
| libtevent0t64 | 2:0.16.2+samba4.22.11+dfsg-0+deb13u3 | samba | 2:4.22.11+dfsg-0+deb13u3 |  |
| libtext-charwidth-perl | 0.04-11+b4 | libtext-charwidth-perl | 0.04-11 |  |
| libtext-wrapi18n-perl | 0.06-10 | libtext-wrapi18n-perl | 0.06-10 |  |
| libtinfo6 | 6.5+20250216-2 | ncurses | 6.5+20250216-2 |  |
| libtirpc3t64 | 1.3.6+ds-1 | libtirpc | 1.3.6+ds-1 |  |
| libtirpc-common | 1.3.6+ds-1 | libtirpc | 1.3.6+ds-1 |  |
| libtpms0 | 0.9.2-3.2 | libtpms | 0.9.2-3.2 |  |
| libudev1 | 257.13-1~deb13u1 | systemd | 257.13-1~deb13u1 |  |
| libunistring5 | 1.3-2 | libunistring | 1.3-2 |  |
| libupsclient6t64 | 2.8.1-5+deb13u1 | nut | 2.8.1-5+deb13u1 |  |
| liburcu8t64 | 0.15.2-2 | liburcu | 0.15.2-2 |  |
| liburing2 | 2.9-1 | liburing | 2.9-1 |  |
| libusb-1.0-0 | 2:1.0.28-1 | libusb-1.0 | 2:1.0.28-1 |  |
| libusbredirparser1t64 | 0.15.0-1 | usbredir | 0.15.0-1 |  |
| libuuid1 | 2.41.5-0+deb13u1 | util-linux | 2.41.5-0+deb13u1 |  |
| libvdeplug2t64 | 4.0.1-5.1+b1 | vdeplug4 | 4.0.1-5.1 |  |
| libwbclient0 | 2:4.22.11+dfsg-0+deb13u3 | samba | 2:4.22.11+dfsg-0+deb13u3 |  |
| libwrap0 | 7.6.q-36 | tcp-wrappers | 7.6.q-36 |  |
| libwtmpdb0 | 0.73.0-3+deb13u1 | wtmpdb | 0.73.0-3+deb13u1 |  |
| libxml2 | 2.12.7+dfsg+really2.9.14-2.1+deb13u3 | libxml2 | 2.12.7+dfsg+really2.9.14-2.1+deb13u3 |  |
| libxtables12 | 1.8.11-2 | iptables | 1.8.11-2 |  |
| libxxhash0 | 0.8.3-2 | xxhash | 0.8.3-2 |  |
| libzstd1 | 1.5.7+dfsg-1+deb13u1 | libzstd | 1.5.7+dfsg-1+deb13u1 |  |
| linux-base | 4.12.1 | linux-base | 4.12.1 |  |
| linux-image-6.12.124+deb13-amd64 | 6.12.124-1 | linux-signed-amd64 | 6.12.124+1 |  |
| linux-image-amd64 | 6.12.124-1 | linux-signed-amd64 | 6.12.124+1 | yes |
| live-boot | 1:20250815~deb13u1 | live-boot | 1:20250815~deb13u1 | yes |
| live-boot-initramfs-tools | 1:20250815~deb13u1 | live-boot | 1:20250815~deb13u1 |  |
| login | 1:4.16.0-2+really2.41.5-0+deb13u1 | util-linux | 2.41.5-0+deb13u1 |  |
| login.defs | 1:4.17.5-0+deb13u1 | shadow | 1:4.17.5-0+deb13u1 |  |
| logsave | 1.47.2-3+b12 | e2fsprogs | 1.47.2-3 |  |
| mawk | 1.3.4.20250131-1 | mawk | 1.3.4.20250131-1 |  |
| media-types | 13.0.0 | media-types | 13.0.0 |  |
| mergerfs | 2.40.2-5 | mergerfs | 2.40.2-5 | yes |
| mokutil | 0.7.2-1 | mokutil | 0.7.2-1 |  |
| mount | 2.41.5-0+deb13u1 | util-linux | 2.41.5-0+deb13u1 |  |
| nano | 8.4-1+deb13u1 | nano | 8.4-1+deb13u1 | yes |
| ncdu | 1.22-1 | ncdu | 1.22-1 |  |
| ncurses-base | 6.5+20250216-2 | ncurses | 6.5+20250216-2 |  |
| ncurses-bin | 6.5+20250216-2 | ncurses | 6.5+20250216-2 |  |
| netbase | 6.5 | netbase | 6.5 |  |
| nfs-common | 1:2.8.3-1 | nfs-utils | 1:2.8.3-1 |  |
| nfs-kernel-server | 1:2.8.3-1 | nfs-utils | 1:2.8.3-1 | yes |
| ntfs-3g | 1:2022.10.3-5+deb13u3 | ntfs-3g | 1:2022.10.3-5+deb13u3 |  |
| nut-client | 2.8.1-5+deb13u1 | nut | 2.8.1-5+deb13u1 |  |
| nut-server | 2.8.1-5+deb13u1 | nut | 2.8.1-5+deb13u1 |  |
| nvme-cli | 2.13-2 | nvme-cli | 2.13-2 |  |
| openssh-client | 1:10.0p1-7+deb13u4 | openssh | 1:10.0p1-7+deb13u4 |  |
| openssh-server | 1:10.0p1-7+deb13u4 | openssh | 1:10.0p1-7+deb13u4 | yes |
| openssh-sftp-server | 1:10.0p1-7+deb13u4 | openssh | 1:10.0p1-7+deb13u4 |  |
| openssl | 3.5.10-1~deb13u1 | openssl | 3.5.10-1~deb13u1 |  |
| openssl-provider-legacy | 3.5.10-1~deb13u1 | openssl | 3.5.10-1~deb13u1 |  |
| ovmf | 2025.02-8+deb13u1 | edk2 | 2025.02-8+deb13u1 | yes |
| passwd | 1:4.17.5-0+deb13u1 | shadow | 1:4.17.5-0+deb13u1 |  |
| pci.ids | 0.0~2025.06.09-1 | pci.ids | 0.0~2025.06.09-1 |  |
| pciutils | 1:3.13.0-2 | pciutils | 1:3.13.0-2 | yes |
| perl-base | 5.40.1-6+deb13u1 | perl | 5.40.1-6+deb13u1 |  |
| procps | 2:4.0.4-9 | procps | 2:4.0.4-9 | yes |
| python3.13 | 3.13.5-2+deb13u5 | python3.13 | 3.13.5-2+deb13u5 |  |
| python3.13-minimal | 3.13.5-2+deb13u5 | python3.13 | 3.13.5-2+deb13u5 |  |
| python3 | 3.13.5-1 | python3-defaults | 3.13.5-1 |  |
| python3-dbus | 1.4.0-1 | dbus-python | 1.4.0-1 |  |
| python3-minimal | 3.13.5-1 | python3-defaults | 3.13.5-1 |  |
| qemu-system-common | 1:10.0.13+ds-0+deb13u1 | qemu | 1:10.0.13+ds-0+deb13u1 |  |
| qemu-system-data | 1:10.0.13+ds-0+deb13u1 | qemu | 1:10.0.13+ds-0+deb13u1 |  |
| qemu-system-x86 | 1:10.0.13+ds-0+deb13u1 | qemu | 1:10.0.13+ds-0+deb13u1 | yes |
| qemu-utils | 1:10.0.13+ds-0+deb13u1 | qemu | 1:10.0.13+ds-0+deb13u1 | yes |
| rclone | 1.60.1+dfsg-4 | rclone | 1.60.1+dfsg-4 |  |
| readline-common | 8.2-6 | readline | 8.2-6 |  |
| restic | 0.18.0-1+b4 | restic | 0.18.0-1 |  |
| restic-rest-server | 0.13.0-2 | restic-rest-server | 0.13.0-2 |  |
| rpcbind | 1.2.7-1 | rpcbind | 1.2.7-1 |  |
| runc | 1.1.15+ds1-2+deb13u1 | runc | 1.1.15+ds1-2+deb13u1 |  |
| runit-helper | 2.16.4 | dh-runit | 2.16.4 |  |
| samba | 2:4.22.11+dfsg-0+deb13u3 | samba | 2:4.22.11+dfsg-0+deb13u3 | yes |
| samba-common | 2:4.22.11+dfsg-0+deb13u3 | samba | 2:4.22.11+dfsg-0+deb13u3 |  |
| samba-common-bin | 2:4.22.11+dfsg-0+deb13u3 | samba | 2:4.22.11+dfsg-0+deb13u3 |  |
| samba-libs | 2:4.22.11+dfsg-0+deb13u3 | samba | 2:4.22.11+dfsg-0+deb13u3 |  |
| seabios | 1.16.3-2 | seabios | 1.16.3-2 | yes |
| sed | 4.9-2+deb13u1 | sed | 4.9-2+deb13u1 |  |
| sensible-utils | 0.0.25 | sensible-utils | 0.0.25 |  |
| shim-helpers-amd64-signed | 1+16.1+2~deb13u1 | shim-helpers-amd64-signed | 1+16.1+2~deb13u1 |  |
| shim-signed | 1.51~1+deb13u1+16.1-2~deb13u1 | shim-signed | 1.51~1+deb13u1 | yes |
| shim-signed-common | 1.51~1+deb13u1+16.1-2~deb13u1 | shim-signed | 1.51~1+deb13u1 |  |
| shim-unsigned | 16.1-2~deb13u1 | shim | 16.1-2~deb13u1 |  |
| smartmontools | 7.4-3 | smartmontools | 7.4-3 | yes |
| sqv | 1.3.0-3+b2 | rust-sequoia-sqv | 1.3.0-3 |  |
| swtpm | 0.7.1-1.5 | swtpm | 0.7.1-1.5 | yes |
| swtpm-libs | 0.7.1-1.5 | swtpm | 0.7.1-1.5 |  |
| systemd | 257.13-1~deb13u1 | systemd | 257.13-1~deb13u1 |  |
| systemd-resolved | 257.13-1~deb13u1 | systemd | 257.13-1~deb13u1 | yes |
| systemd-sysv | 257.13-1~deb13u1 | systemd | 257.13-1~deb13u1 | yes |
| systemd-timesyncd | 257.13-1~deb13u1 | systemd | 257.13-1~deb13u1 | yes |
| sysvinit-utils | 3.14-4 | sysvinit | 3.14-4 |  |
| tar | 1.35+dfsg-3.1 | tar | 1.35+dfsg-3.1 |  |
| testdisk | 7.2-0.1 | testdisk | 7.2-0.1 |  |
| tini | 0.19.0-3+b8 | tini | 0.19.0-3 |  |
| tmux | 3.5a-3 | tmux | 3.5a-3 |  |
| tzdata | 2026f-0+deb13u1 | tzdata | 2026f-0+deb13u1 | yes |
| ucf | 3.0052 | ucf | 3.0052 |  |
| udev | 257.13-1~deb13u1 | systemd | 257.13-1~deb13u1 | yes |
| usbutils | 1:018-2 | usbutils | 1:018-2 | yes |
| util-linux | 2.41.5-0+deb13u1 | util-linux | 2.41.5-0+deb13u1 | yes |
| uuid-runtime | 2.41.5-0+deb13u1 | util-linux | 2.41.5-0+deb13u1 |  |
| wireless-regdb | 2026.09.03-1~deb13u1 | wireless-regdb | 2026.09.03-1~deb13u1 | yes |
| wpasupplicant | 2:2.10-24+deb13u2 | wpa | 2:2.10-24+deb13u2 | yes |
| xfsprogs | 6.13.0-2+deb13u1 | xfsprogs | 6.13.0-2+deb13u1 | yes |
| zlib1g | 1:1.3.dfsg+really1.3.1-1+deb13u1 | zlib | 1:1.3.dfsg+really1.3.1-1+deb13u1 |  |
| zsh | 5.9-8+b25 | zsh | 5.9-8 | yes |
| zsh-common | 5.9-8 | zsh | 5.9-8 |  |
| zstd | 1.5.7+dfsg-1+deb13u1 | libzstd | 1.5.7+dfsg-1+deb13u1 | yes |
<!-- debian packages: end -->

## Optional packages that are not Debian's

Named in `os/packages/`, fetched by the image's build and used only with
the SHA-256 below. Debian's advisories do not cover them.

| Package | Version | From | SHA-256 | Advisories |
|---|---|---|---|---|
| tailscale | 1.106.6 | <https://pkgs.tailscale.com/stable/debian/pool/tailscale_1.106.6_amd64.deb> | `b6be8819e3c19ce4eaa9abb0e65a7bf4bd795087232f03499fb1320b09492603` | <https://tailscale.com/security-bulletins> |

## Build tools (not in the image)

The image is built on Debian 13 (trixie) with `mmdebstrap`,
`squashfs-tools`, `dosfstools`, `mtools`, `fdisk` and `zip`, and signed
with `minisign`; the programs with Rust (`rustup`, the toolchain named by
`rust-version` in each `Cargo.toml` or newer). The boot test runs QEMU
with OVMF. None of these is in the image.
