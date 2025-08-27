# sanitize external variables
EMPTY :=
SPACE := $(EMPTY) $(EMPTY)
ISO_SOURCE := $(subst $(SPACE),\ ,$(ISO_SOURCE))
ISO_TARGET := $(subst $(SPACE),\ ,$(ISO_TARGET))


# variables

ISO_ROOT := iso-root
ISO_ROOT_LOWER := $(ISO_ROOT).lower
ISO_ROOT_UPPER := $(ISO_ROOT).upper
ISO_ROOT_WORK := $(ISO_ROOT).work

ISO_ROOTFS := /casper/filesystem.squashfs
ROOTFS_CALAMARES_CONF := /etc/calamares
ISO_CALAMARES_CONF := /calamares
CALAMARES_CONF := $(ISO_ROOT)$(ISO_CALAMARES_CONF)

CALAMARES_CONF_SETTINGS := $(CALAMARES_CONF)/settings.conf
CALAMARES_CONF_MODULES := $(CALAMARES_CONF)/modules
CUSTOM_CALAMARES_CONF := calamares-custom
CUSTOM_CALAMARES_CONF_SETTINGS := $(CUSTOM_CALAMARES_CONF)/settings.conf
CUSTOM_CALAMARES_CONF_MODULES := $(CUSTOM_CALAMARES_CONF)/modules


# ISO overlay mount

$(ISO_ROOT_UPPER) $(ISO_ROOT_WORK):
	mkdir -p "$@"

$(ISO_ROOT_LOWER):
	mkdir -p "$@"
	fuseiso $(ISO_SOURCE) "$@"

$(ISO_ROOT): $(ISO_ROOT_LOWER) $(ISO_ROOT_UPPER) $(ISO_ROOT_WORK)
	mkdir -p "$@"
	fuse-overlayfs -o lowerdir=$(ISO_ROOT_LOWER),upperdir=$(ISO_ROOT_UPPER),workdir=$(ISO_ROOT_WORK) "$@"
	touch "$@"

.PHONY: umount-$(ISO_ROOT_LOWER) umount-$(ISO_ROOT) umount

umount-$(ISO_ROOT_LOWER) umount-$(ISO_ROOT): umount-%:
	fusermount -u "$*" || true
	rm -rf "$*"

umount: umount-$(ISO_ROOT) umount-$(ISO_ROOT_LOWER)


# ISO rebuild

$(ISO_TARGET): $(ISO_ROOT_UPPER)
	xorriso \
	-indev $(ISO_SOURCE) -outdev "$@" \
	-compliance full_ascii -boot_image any replay \
	-map $(ISO_ROOT_UPPER) / \
	-find / -type c -or -name '.wh.*' -exec rm


# Calamares config extraction

$(CALAMARES_CONF): $(ISO_ROOT)
	mkdir -p "$@".temp
	unsquashfs -d "$@".temp $(ISO_ROOT)/$(ISO_ROOTFS) $(ROOTFS_CALAMARES_CONF)
	mv -T "$@".temp/$(ROOTFS_CALAMARES_CONF) "$@"
	rm -rf "$@".temp
	touch "$@"


# Calamares config update

# a function to update file with overrides
define update_yaml
	yq eval-all 'select(fileIndex == 0) * select(fileIndex == 1)' -i "$@" "$<"
endef

$(CALAMARES_CONF_SETTINGS): $(CUSTOM_CALAMARES_CONF_SETTINGS) $(CALAMARES_CONF)
# remove show sections from the installer sequence
	yq -i '.sequence |= map(select(has("show") | not))' "$@"
# update with overrides
	$(update_yaml)

$(CALAMARES_CONF_MODULES)/%.conf: $(CUSTOM_CALAMARES_CONF_MODULES)/%.conf $(CALAMARES_CONF)
# update with overrides
	$(update_yaml)


# cleanup

.PHONY: clean

clean: umount
	rm -rf $(ISO_ROOT_UPPER)
	rm -rf $(ISO_ROOT_WORK)
	rm -f $(ISO_TARGET)
