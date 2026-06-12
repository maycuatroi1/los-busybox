# los-busybox — a minimal BusyBox initramfs booted with QEMU

Teaching lab for **LOS201 — Chapter 11 (BusyBox + runit / PID 1)**.

It builds the smallest possible Linux user space — a single static **BusyBox**
binary plus an `/init` script — packs it into an **initramfs**, and boots it
under **QEMU** with a TinyCore kernel. The whole user space is one file and a
handful of symlinks, which makes the "one binary, many commands" idea (the
multicall binary) easy to see live.

```
QEMU  →  vmlinuz64 (kernel)  →  unpacks initramfs.cpio.gz  →  runs /init (PID 1)  →  /bin/sh
```

## Repository layout

| Path | Purpose | In git? |
|------|---------|---------|
| `Makefile` | build busybox → rootfs → initramfs → boot | yes |
| `rootfs/init` | the first program the kernel runs (PID 1) | yes |
| `rootfs/bin/` | busybox + applet symlinks | no — rebuilt by `make build` |
| `rootfs/{dev,proc,sys,etc,home,sbin}/` | mount points / empty dirs | kept via `.gitkeep` |
| `busybox-1.36.1/`, `*.tar.bz2`, `vmlinuz*` | downloaded artifacts | no — fetch with `make download` |
| `initramfs.cpio.gz` | the packed root filesystem | no — built by `make build` |

## Prerequisites

This lab targets **x86-64** and is meant to run on a Linux host (or a Linux
Docker container). You need:

```sh
sudo apt install -y qemu-system-x86 build-essential libncurses-dev \
                    bzip2 cpio file wget
```

If you build on an **ARM64 host** (e.g. an Apple Silicon Mac inside an
`aarch64` container), a plain `make` would compile BusyBox for ARM, which the
x86-64 kernel cannot run. Install the cross compiler — the `Makefile` already
uses it:

```sh
sudo apt install -y gcc-x86-64-linux-gnu
```

## Quick start

```sh
make download     # fetch the 64-bit TinyCore kernel + BusyBox source (run once)
tar xf busybox-1.36.1.tar.bz2
make build        # cross-compile busybox (if needed) → pack initramfs → boot QEMU
```

Exit QEMU with **`Ctrl-A` then `X`**.

Expected boot output:

```
Start BUILD ROOTFS, Hello Cac thanh Nien
-rwxr-xr-x  1 0 0  2.3M  /bin/busybox
lrwxrwxrwx  1 0 0    12  /bin/ls  -> /bin/busybox
lrwxrwxrwx  1 0 0    12  /bin/cat -> /bin/busybox
Boot Xong roi
~ #                       ← interactive BusyBox shell
```

## Makefile targets

| Target | What it does |
|--------|--------------|
| `make build` | build BusyBox (only if missing or wrong arch) → copy + symlink applets → pack `initramfs.cpio.gz` → boot QEMU |
| `make run` | boot QEMU on the existing `initramfs.cpio.gz` (no rebuild) |
| `make download` | download the 64-bit kernel and the BusyBox tarball |
| `make clean` | remove `initramfs.cpio.gz` and clean the BusyBox tree |

BusyBox is built **statically** (`CONFIG_STATIC=y`) so it needs no shared
libraries — essential because the initramfs ships no `/lib`. The `tc` applet is
disabled (`CONFIG_TC`), because BusyBox 1.36.1's `tc.c` fails to compile against
modern kernel headers (the CBQ structures were removed).

## How `/init` works

The kernel unpacks the initramfs and executes `/init` as **PID 1**:

```sh
#!/bin/sh
mount -t proc     none /proc
mount -t sysfs    none /sys
mount -t devtmpfs none /dev      # populate /dev so a console device exists
ls -lh /bin/busybox /bin/ls /bin/cat
exec setsid cttyhack /bin/sh     # hand over to an interactive shell, stay PID 1
```

`exec` replaces PID 1 with the shell so the kernel never sees init exit (exiting
PID 1 triggers a panic). Every command (`ls`, `cat`, `mount`, `sh`, …) is a
symlink to the same `/bin/busybox`; BusyBox dispatches on `argv[0]`.

## Troubleshooting

These are the exact failures you hit while building this lab, and why:

| Symptom | Cause | Fix |
|---------|-------|-----|
| `Failed to execute /init (error -2)` | `-2` = `ENOENT`: `/init`'s `#!/bin/sh` interpreter is missing — no `/bin/sh` symlink | create the applet symlinks (`make build` does this) |
| `/bin/sh exists but couldn't execute it (error -8)` | `-8` = `ENOEXEC`: wrong architecture — e.g. an ARM busybox on an x86-64 kernel, or a **32-bit** kernel (`/x86/`) with a 64-bit busybox | use the 64-bit kernel `vmlinuz64` (`/x86_64/`) **and** an x86-64 busybox |
| `Attempted to kill init! exitcode=0x00007f00` | `0x7f` = exit **127** = "command not found": `/init` ran a program that has no symlink (e.g. `setsid`, `cttyhack`) | add the missing applet symlinks |
| `Kernel panic: No working init found` | `/init` not at the archive root, or not executable | pack from **inside** `rootfs/` (`cd rootfs && find . | cpio …`), `chmod +x rootfs/init` |
| `can't access tty; job control turned off` | harmless: a serial console (`-nographic`) is not a full controlling terminal | ignore — the shell still works |
| edits to `rootfs/init` have no effect | the `initramfs.cpio.gz` that QEMU boots was never repacked (e.g. a `cd` that didn't persist, or output written to the wrong path) | repack after every edit — `make build` does it |

> **`intel_powerclamp: CPU does not support MWAIT`** is just a kernel warning,
> not an error. Ignore it.

## License

Teaching material. BusyBox and the Linux kernel are under their own licenses
(GPLv2). This repository only adds the `Makefile`, `rootfs/init`, and docs.
