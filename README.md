# Actions-OpenWrt-RTL9617C — main 分支（lyq1996 底座）

用 GitHub Actions 编译 **Realtek RTL9617C（Taurus）** 10G-PON 光猫的 OpenWrt 固件（Linux 6.18），定制版。

> **这是 `main` 分支**：底层 [lyq1996/rtl9617c-openwrt](https://github.com/lyq1996/rtl9617c-openwrt) `refactor`（OpenWrt 系），
> PON/IPTV 等插件包来自 crysister 的 packages feed。Release 标签形如 `rtl9617c-27.01.02-12.39`。
> 另一分支 `immortalwrt` 是 crysister 的 ImmortalWrt 底座，配置与本分支一致、只换底层，标签带 `-immortalwrt-`。
> 选哪个：无线新特性 lyq1996 先行、crysister 同步跟进；IPTV 插件本体是 crysister 写的、其底座略占先。两版都可刷，保留配置互刷前先备份。

源码来自上游 [`lyq1996/rtl9617c-openwrt`](https://github.com/lyq1996/rtl9617c-openwrt)（`refactor` 分支，内置 `crysister/rtl9617c-packages` 硬件卸载全栈），仓库骨架参考 [`dhxdltx/Actions-OpenWrt-RTL9617C`](https://github.com/dhxdltx/Actions-OpenWrt-RTL9617C)，文件架构改成和 AX1800Pro 那个项目（`huxuesen/OpenWRT-CI-ipq6000`）差不多：

```
.github/workflows/
  RTL9617C.yml      入口：机型选择 + WRT_* 默认值（主题/主机名/Wi-Fi/LAN）
  WRT-CORE.yml      公用编译核心（被入口 workflow 调用）
  Auto-Clean.yml    手动清理旧 Release / 运行记录
  Cache-Clean.yml   手动清理 Actions 缓存
Config/
  RTL9617C.txt      平台配置（目标机型 + PON/PE/QoS/FXS/FTTR 等原生套件）
  GENERAL.txt       通用配置（OpenClash/honk 依赖环境、Tailscale）
Scripts/
  Feeds.sh          feeds update 前接入额外 feed（daeuniverse/FTTR/IPK安装器/小游戏）
  Packages.sh       feeds install 后拉插件（zerotier/gecoosac/MaoFan/epg-sync）
  Handles.sh        拉完包后的修复（rust ci-llvm、musl-fts libtool）
  Settings.sh       默认值定制（LAN/主机名/时区/Wi-Fi/主题）
  function.sh       generate_config 合成 .config + eBPF/BTF 配置
  Validate.sh       defconfig 后硬校验必选包与关键开关
  init_build_environment.sh   编译环境准备
  toolchain-fingerprint.sh    工具链缓存指纹
```

和 ipq6000 项目的差异只有两处，都是 RTL9617C 上游的硬要求：多了 `Feeds.sh`（几个包只能以 feed 形式接入，必须在 feeds update 前写好）和 `Validate.sh`（defconfig 静默剔除包时提前报错）；工具链缓存保留上游的指纹算法，命中可跳过工具链编译。

## 默认值

| 项目 | 值 |
|---|---|
| LAN 地址 | `10.0.0.1/24`（TYFCA1 专属预置为 `192.168.0.1/24`） |
| 主机名 | `RTL9617C` |
| Wi-Fi 2.4G | `WiFi-4G`（WPA2/WPA3 Mixed，密码走 Secret） |
| Wi-Fi 5G | `WiFi-5G`（WPA2/WPA3 Mixed，密码同上） |
| 主题 | MaoFan |
| 时区 | Asia/Shanghai |
| 登录密码 | 无（首次登录自己设） |

无 Wi-Fi 的机型（PT1500 系列）忽略 Wi-Fi 默认值。

## 内置插件（在上游组合基础上加的）

- **OpenClash**：不内置、不随 Release 附带，刷完装官方 apk；依赖（dnsmasq-full、ruby、curl、kmod-tun 等）已全部内置，dnsmasq-full 的 DHCPv6 已关（DHCPv6/RA 由 odhcpd 管）。
- **honk**：不内置、不随 Release 附带，刷完装独立库 [huxuesen/honk-openwrt](https://github.com/huxuesen/honk-openwrt) 的 apk（内核 BTF 和 kmod 依赖已内置）。装好默认不启动，写好 `/etc/honk/config.dae` 后启用，面板在 native API 的 `/ui`。
- **Tailscale**（本体 + 社区 LuCI 界面）：刷完自己 `tailscale up` 登录，默认不加入任何 tailnet。

上游原有的 PON/PE/QoS-v2/FXS+H.248/FTTR/IPTV v2、zerotier、frpc、gecoosac、filebrowser、IPK 安装器等都保留。

## 怎么编

Actions 页面选 **RTL9617C** → Run workflow：

- **PROFILE**：默认 TYFZA1+TYFCA1 双机型一起编；`all` 为全部机型，也可以只选自己那台。
- **PACKAGE**：临时增减插件包的配置行（可选）。
- **TEST**：只输出配置文件不编译（检查配置用）。

编完在 Releases 下载对应机型的 `*-squashfs-sysupgrade.itb`（升级）或 `*-initramfs-recovery.itb`（救砖）。**按机型选文件，不要刷错。**

支持机型：友华 PT1500-H10 / PT1500-H01 / PT1570-H10-CU / PT1570-H10-CT / PT1570-R10，天邑 TYFZA1（2.5G/4GE 及 ASIC 版）、TYFCA1。

## 说明

- Wi-Fi 密码走仓库 Secret `WRT_WORD`，不写进仓库；fork 后自己在 Settings → Secrets 里设。
- OpenClash / honk 不要同时启用，选一个开。homeproxy 不内置，需要时自行安装 luci-app-homeproxy，包管理器会自动拉完整版 sing-box。
- 工具链和下载有缓存，第一次冷编译约 2~4 小时，后续会快一些。
