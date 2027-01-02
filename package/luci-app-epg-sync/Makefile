include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-epg-sync
PKG_VERSION:=0.1.0
PKG_RELEASE:=1
PKG_LICENSE:=MIT

LUCI_TITLE:=LuCI support for epg-sync
LUCI_DEPENDS:=+epg-sync
LUCI_PKGARCH:=all

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature
$(eval $(call BuildPackage,luci-app-epg-sync))
