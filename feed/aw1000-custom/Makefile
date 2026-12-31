include $(TOPDIR)/rules.mk

PKG_NAME:=aw1000-custom
PKG_VERSION:=0.1.0
PKG_RELEASE:=1
PKG_LICENSE:=GPL-2.0-only

include $(INCLUDE_DIR)/package.mk

define Package/aw1000-custom
  SECTION:=base
  CATEGORY:=Base system
  TITLE:=AW1000 Custom firmware defaults
  DEPENDS:=@TARGET_qualcommax_ipq807x_DEVICE_arcadyan_aw1000
  PKGARCH:=all
endef

define Package/aw1000-custom/description
  First-boot defaults and identity for the AW1000 Custom firmware.
endef

define Build/Compile
endef

define Package/aw1000-custom/install
	$(INSTALL_DIR) $(1)/etc/uci-defaults
	$(INSTALL_DATA) ./files/etc/uci-defaults/99-aw1000-custom $(1)/etc/uci-defaults/
endef

$(eval $(call BuildPackage,aw1000-custom))
