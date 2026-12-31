include $(TOPDIR)/rules.mk

PKG_NAME:=aw1000-custom
PKG_VERSION:=0.2.0
PKG_RELEASE:=1
PKG_LICENSE:=GPL-2.0-only

include $(INCLUDE_DIR)/package.mk

define Package/aw1000-custom
  SECTION:=base
  CATEGORY:=Base system
  TITLE:=AW1000 Custom firmware layer
  DEPENDS:=@TARGET_qualcommax_ipq807x_DEVICE_arcadyan_aw1000 \
	+luci-base +ucode +luci-app-aw1000-modem
  PKGARCH:=all
endef

define Package/aw1000-custom/description
  AW1000 Custom defaults, aw1000ctl backend and custom LuCI dashboard/theme.
endef

define Package/aw1000-custom/conffiles
/etc/config/aw1000_custom
endef

define Build/Compile
endef

define Package/aw1000-custom/install
	$(INSTALL_DIR) $(1)/etc/config $(1)/etc/uci-defaults
	$(INSTALL_CONF) ./files/etc/config/aw1000_custom $(1)/etc/config/
	$(INSTALL_BIN) ./files/etc/uci-defaults/999-zz-aw1000-custom $(1)/etc/uci-defaults/
	$(INSTALL_DIR) $(1)/usr/bin
	$(INSTALL_BIN) ./files/usr/bin/aw1000ctl $(1)/usr/bin/
	$(INSTALL_DIR) $(1)/usr/share/luci/menu.d $(1)/usr/share/rpcd/acl.d
	$(INSTALL_DATA) ./files/usr/share/luci/menu.d/luci-app-aw1000-custom.json $(1)/usr/share/luci/menu.d/
	$(INSTALL_DATA) ./files/usr/share/rpcd/acl.d/luci-app-aw1000-custom.json $(1)/usr/share/rpcd/acl.d/
	$(INSTALL_DIR) $(1)/www/luci-static/resources/view/aw1000-custom $(1)/www/luci-static/resources/aw1000-custom
	$(INSTALL_DATA) ./files/www/luci-static/resources/view/aw1000-custom/overview.js $(1)/www/luci-static/resources/view/aw1000-custom/
	$(INSTALL_DATA) ./files/www/luci-static/resources/aw1000-custom/overview.css ./files/www/luci-static/resources/aw1000-custom/logo.svg $(1)/www/luci-static/resources/aw1000-custom/
endef

$(eval $(call BuildPackage,aw1000-custom))
