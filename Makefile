BB      := busybox-1.36.1
CROSS   := x86_64-linux-gnu-
APPLETS := sh ls cat echo mount umount mkdir rm ln cp mv ps grep \
           ifconfig route ping uname date kill setsid cttyhack

.PHONY: build run clean download

# `make build`: build busybox x86-64 (neu can) -> rootfs -> initramfs -> boot QEMU
build:
	@echo ">> [1/4] Build busybox tinh x86-64 (chi build khi thieu hoac sai kien truc)"
	@if [ ! -x $(BB)/busybox ] || ! file $(BB)/busybox | grep -q x86-64; then \
	  cd $(BB) && make ARCH=x86_64 CROSS_COMPILE=$(CROSS) clean && \
	  make ARCH=x86_64 CROSS_COMPILE=$(CROSS) defconfig && \
	  sed -i 's/# CONFIG_STATIC is not set/CONFIG_STATIC=y/' .config && \
	  sed -i 's/^CONFIG_TC=y/# CONFIG_TC is not set/' .config && \
	  make ARCH=x86_64 CROSS_COMPILE=$(CROSS) -j$$(nproc); \
	else echo "   da co busybox x86-64, bo qua buoc build"; fi
	@echo ">> [2/4] Copy busybox + tao symlink applet vao rootfs"
	cp $(BB)/busybox rootfs/bin/busybox
	cd rootfs && for c in $(APPLETS); do ln -sf /bin/busybox bin/$$c; done
	@echo ">> [3/4] Dong goi initramfs"
	cd rootfs && find . | cpio -H newc -o 2>/dev/null | gzip > ../initramfs.cpio.gz
	@echo ">> [4/4] Boot QEMU  (thoat: Ctrl-A roi X)"
	qemu-system-x86_64 -kernel vmlinuz64 -initrd initramfs.cpio.gz \
	  -append "console=ttyS0" -nographic -m 128

# Chi boot lai, khong build gi
run:
	qemu-system-x86_64 -kernel vmlinuz64 -initrd initramfs.cpio.gz \
	  -append "console=ttyS0" -nographic -m 128

# Tai kernel 64-bit + ma nguon busybox
download:
	wget http://tinycorelinux.net/16.x/x86_64/release/distribution_files/vmlinuz64
	wget https://busybox.net/downloads/busybox-1.36.1.tar.bz2

clean:
	rm -f initramfs.cpio.gz
	-cd $(BB) && make clean
