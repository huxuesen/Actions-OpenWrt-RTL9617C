include $(TOPDIR)/rules.mk

PKG_NAME:=epg-sync
PKG_VERSION:=0.1.0
PKG_RELEASE:=1
PKG_LICENSE:=MIT

include $(INCLUDE_DIR)/package.mk

define Package/epg-sync
  SECTION:=net
  CATEGORY:=Network
  TITLE:=Shandong Unicom IPTV EPG sync (XMLTV + playlist)
  DEPENDS:=+curl +ca-bundle
endef

define Package/epg-sync/description
  山东联通 IPTV（中兴平台）节目单与直播清单同步：鉴权抓取全部频道
  多日 EPG 生成 XMLTV，并生成带 FCC/catchup 的直播 m3u，可选推送
  GitHub。源码在私有研究仓维护，固件仓只带预编译静态二进制
  （aarch64 musl，零运行时依赖，HTTP 调系统 curl）。
  默认不启用，填好 /etc/config/epg-sync 参数后启用。
endef

# 预编译二进制方案：研究仓私有，公开固件 CI 无法拉取源码；
# 二进制由研究仓构建后同步到本目录并校验 sha256。
define Build/Compile
	sha256sum -c $(CURDIR)/epg-sync.sha256
endef

define Package/epg-sync/conffiles
/etc/config/epg-sync
endef

define Package/epg-sync/install
	$(INSTALL_DIR) $(1)/usr/bin
	$(INSTALL_BIN) $(CURDIR)/epg-sync.bin $(1)/usr/bin/epg-sync
	$(INSTALL_DIR) $(1)/etc/config
	$(INSTALL_CONF) $(CURDIR)/files/etc/config/epg-sync $(1)/etc/config/epg-sync
	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) $(CURDIR)/files/etc/init.d/epg-sync $(1)/etc/init.d/epg-sync
	$(INSTALL_DIR) $(1)/lib/upgrade/keep.d
	$(INSTALL_DATA) $(CURDIR)/files/lib/upgrade/keep.d/epg-sync $(1)/lib/upgrade/keep.d/epg-sync
endef

$(eval $(call BuildPackage,epg-sync))
