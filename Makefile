# sanitize external variables
EMPTY :=
SPACE := $(EMPTY) $(EMPTY)
ISO_SOURCE := $(subst $(SPACE),\ ,$(ISO_SOURCE))
ISO_TARGET := $(subst $(SPACE),\ ,$(ISO_TARGET))


# variables

ROOTFS_MIRROR ?= http://archive.ubuntu.com/ubuntu
ROOTFS_VERSION ?= noble
ROOTFS_COMPONENTS ?= main,universe,multiverse,restricted
ROOTFS_PACKAGES ?= kubuntu-desktop,cloud-init,netplan.io,sudo,systemd

ISO_ROOT := iso-root
ISO_OVERRIDE := iso-override
ISO_RM_LIST := iso-rm.txt
KUBUNTU_ROOTFS := kubuntu.tar
ISO_KUBUNTU_ROOTFS := /casper/kubuntu.tar


# ISO mount

$(ISO_ROOT): $(ISO_SOURCE)
	mkdir -p "$@"
	fuseiso "$<" "$@"

.PHONY: umount-$(ISO_ROOT) umount

umount-$(ISO_ROOT): umount-%:
	fusermount -u "$*" || true
	rm -rf "$*"

umount: umount-$(ISO_ROOT)


# Create Kubuntu rootfs

$(KUBUNTU_ROOTFS):
	mmdebstrap \
	--variant=buildd \
	--components=$(ROOTFS_COMPONENTS) \
	--include=$(ROOTFS_PACKAGES) \
	$(ROOTFS_VERSION) $(KUBUNTU_ROOTFS) $(ROOTFS_MIRROR)


# ISO rebuild

$(ISO_TARGET): $(KUBUNTU_ROOTFS)
	xorriso \
	-indev $(ISO_SOURCE) -outdev "$@" \
	-compliance full_ascii -boot_image any replay \
	-map $(ISO_OVERRIDE) / \
	-map $(KUBUNTU_ROOTFS) $(ISO_KUBUNTU_ROOTFS)


# cleanup

.PHONY: clean

clean: umount
	rm -f $(ISO_TARGET)
	rm -rf $(KUBUNTU_ROOTFS)
	rm -f $(KUBUNTU_SQUASHFS)
