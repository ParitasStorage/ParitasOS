# For Developers

| Repository | Holds | Built from |
| --- | --- | --- |
| [Paritas](https://github.com/ParitasStorage/Paritas) | The runtime: parity engine, server, `paritas` command, web interface | Rust |
| [ParitasOS](https://github.com/ParitasStorage/ParitasOS) | The Debian image around it, packages, releases, this wiki | Shell, Rust |
| [Paritas-Installer](https://github.com/ParitasStorage/Paritas-Installer) | The program that makes the USB drive | Rust |

ParitasOS has the runtime as a submodule in `runtime/`, so each release says exactly which
version it contains.

- How the array works on the disks:
  [parity-array.md](https://github.com/ParitasStorage/Paritas/blob/main/docs/design/parity-array.md).
- Building an image, releases and hardware:
  [os.md](https://github.com/ParitasStorage/ParitasOS/blob/main/docs/os.md).
- What is to be done:
  [the runtime's list](https://github.com/ParitasStorage/Paritas/blob/main/docs/improvements.md) and
  [the image's](https://github.com/ParitasStorage/ParitasOS/blob/main/docs/improvements.md).
- Try the web page with a made-up array, no disks needed: `paritas web --demo`.

This wiki is kept in `docs/wiki/` of ParitasOS, and is changed there, by pull request.
