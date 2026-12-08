<div align="center">

# 🚀 luci-app-rtl9617c-qos-v2

**Realtek RTL9617C (Taurus) 下一代智能硬件流控 v2：首包七层 DPI + 稳态 0% CPU 芯片级 8 队列 SQM、POL2 应用限速与硬件行为审计**

**简体中文** | [English](README_EN.md)

[![License: GPL-2.0](https://img.shields.io/badge/License-GPL--2.0-blue.svg)](LICENSE)
[![Target: RTL9617C](https://img.shields.io/badge/Target-RTL9617C%20(Taurus)-brightgreen.svg)](https://github.com/crysister/rtl9617c-packages)
[![Engine: kmod-rtl9617c-dpi + L3FE/L3TE](https://img.shields.io/badge/Engine-First--Packet%20DPI%20%2B%200%25%20CPU%20ASIC-blueviolet.svg)](#核心卖点)
[![i18n: 中文 / EN](https://img.shields.io/badge/i18n-简体中文%20%7C%20English-orange.svg)](#界面展示)

*鱼与熊掌兼得：首包完成 TLS SNI / QUIC v1/v2 / HTTP Host / OpenAppFilter / 反 BT 识别，随后即刻移交 RTL9617C L3FE/L3TE 硬件流表与 8-VoQ 芯片队列，满速跑满 2.5G 宽带的同时 ARM CPU 稳态占用归零。*

</div>

---

## ✨ 核心卖点

- **🧠 `kmod-rtl9617c-dpi` 首包七层 DPI · 稳态 0% CPU 硬件卸载**：
  - 创新采用 **延迟硬件卸载门控（Delay Gate）** 机制（仅占用 `ct->mark` 高位，低 24 位完整保留给 OpenClash / 策略路由等业务零冲突）。
  - 在连接首包窗口内完成 **TLS ClientHello SNI**、**QUIC v1/v2 HTTP/3 SNI**、**HTTP Host/URI**、原生 **OpenAppFilter (`custom_oaf.cfg`) 字节偏移与端口特征**、以及 **BitTorrent / DHT / uTP** 握手识别，分类完毕立刻交由芯片 L3FE 线速硬件转发。
  - 内置 **大象流自动降级（Elephant Flow）** 与 **游戏队列包率护栏（Game PPS Guard）**，防止大文件下载或伪装 UDP 洪泛挤占电竞通道。
- **🎛️ 芯片级 8-VoQ 硬件队列遥测与权重热调**：
  - 直连 RTL9617C 8 级硬件优先队列（`Q7` 控制面 → `Q6` 游戏/语音/纯 ACK → `Q4` 视频快通道 → `Q1` 大象流 → `Q0` BT/P2P），提供「智能默认 / 电竞超低延迟 / 影音流畅优先 / 全队列公平」与 SP 严格优先档位 **零重启热调**。
  - 原生支持 **硬件端口整形（HW TBF）与 8-VoQ ETS 级联共存**（配合新版内核自动生效，旧版内核平滑回退并提示），结合 **硬件 WRED/ECN 抗缓冲膨胀** 与 **RTT 动态延迟调速（Autorate）**，满载打游戏不跳 Ping。
- **🎯 应用与域名级 L3TE POL2 硬件令牌桶限速**：
  - 针对单个域名、自定义域名组、单一应用或多应用组合（如一键预设「爱优腾 PCDN 上行 2M」「短视频限速」「网盘与迅雷限速」「BT/P2P 硬件限速」），直接绑定到芯片 **L3TE POL2 硬件池**，已建立的长连接也能无感重绑生效不掉线，与单设备限速（POL1）及 8 队列优先级（Q0–Q7）完全硬件正交叠加。
- **📊 芯片级硬件行为审计可视化中心**：
  - 利用 L3TE POL2 64 槽位硬件计数器实现 **0% CPU 真实硬件流量审计**，提供实时吞吐曲线、硬件流量构成环形图、终端 ↔ 应用行为流向桑基图、协议时间轴与高频 SNI 排行；无 USB 机型自动锁定纯内存环形缓冲（零闪存损耗），有 USB 可选持久化留存。
- **⚡ 一站式芯片底层加速、VPN 加密引擎与安全中心**：
  - 集成 **硬件加速与芯片卸载**（DMA LSO、`page_pool` 零拷贝、4 队列硬件 RSS/RFS、802.3az EEE、IPTV 硬件组播、L3PE 隧道与 NAT66）、**VPN 硬件加速与片上加密模块**（L2TPv2/PPTP ASIC 卸载、`90500000.crypto` 100–400 MHz 实时调频、kTLS、NIST 自检与 1K–64K 吞吐测速）、**硬件网络攻击防护（DoS）** 与 **硬件流量镜像抓包**。

---

## 🖼️ 实机界面展示

### 1. 智能硬件流控 v2 实时驾驶舱（首包 DPI + 8 队列硬件遥测与权重热调）
<div align="center">
  <img src="docs/images/qos-v2-cockpit.png" alt="智能硬件流控 v2 驾驶舱" width="95%" />
</div>

### 2. 应用与域名硬件限速（L3TE POL2 令牌桶 · 稳态 0% CPU）
<div align="center">
  <img src="docs/images/qos-v2-applimit.png" alt="应用与域名硬件限速 L3TE POL2" width="95%" />
</div>

### 3. 芯片级硬件行为审计（L3TE POL2 64 槽位硬件计数 + 实时环形图）
<div align="center">
  <img src="docs/images/qos-v2-audit.png" alt="硬件行为审计可视化" width="95%" />
</div>

### 4. 硬件加速与芯片卸载 & VPN 加密引擎调频测速
<table>
  <tr>
    <td width="50%">
      <img src="docs/images/qos-offload.png" alt="硬件加速与芯片卸载" width="100%" />
      <p align="center"><sub>DMA LSO、page_pool 零拷贝、硬件 4 队列 RSS、IPTV 组播与 L3PE 隧道</sub></p>
    </td>
    <td width="50%">
      <img src="docs/images/qos-vpn.png" alt="VPN 硬件加速与加密模块" width="100%" />
      <p align="center"><sub>L2TP/PPTP ASIC 卸载、90500000.crypto 100–400 MHz 调频、kTLS 与 NIST 自检</sub></p>
    </td>
  </tr>
</table>

---

## 🏗️ 数据面流水线

```mermaid
flowchart LR
    PKT["首包进入<br/>(未建立硬件流)"] --> DPI["kmod-rtl9617c-dpi<br/>TLS SNI / QUIC / HTTP / OAF / BT"]
    DPI -->|"写入 ct->mark 高位<br/>低 24 位保留给第三方"| NFT["fw4 nftables 分类<br/>CoS Q0-Q7 + POL1/POL2 组号"]
    NFT -->|"延迟门控放行<br/>flow add @ft"| ASIC["RTL9617C L3FE / L3TE ASIC<br/>稳态 0% CPU 线速硬件转发"]
    ASIC --> POL1["POL1 整机 MAC 限速<br/>(32 设备独立池)"]
    ASIC --> POL2["POL2 应用/域名限速<br/>& 64 槽位硬件审计"]
    ASIC --> VOQ["8-VoQ ETS 调度 +<br/>HW TBF 端口整形 + WRED/ECN"]
```

---

## 📦 包含软件包

| 软件包 | 说明 |
| :--- | :--- |
| **`kmod-rtl9617c-dpi`** | 树外首包七层 DPI、大象流检测、游戏 PPS 护栏与内存审计日志内核模块（`rtl9617c-dpi.ko`） |
| **`luci-app-rtl9617c-qos-v2`** | 下一代智能硬件流控 v2 LuCI 应用、UCI 编排、RTT Autorate 守护进程与完整硬件卸载/VPN/DoS/镜像/审计套件（与 v1 `luci-app-rtl9617c-qos` 声明互斥） |
| **`luci-i18n-rtl9617c-qos-v2-zh-cn`** | 完整简体中文翻译包 |

---

## 🚀 安装与编译

> [!IMPORTANT]
> **主仓库要求**：编译 **OpenWrt** 请务必使用 [**lyq1996/rtl9617c-openwrt**](https://github.com/lyq1996/rtl9617c-openwrt)（`refactor` 分支），编译 **ImmortalWrt** 请使用 [**crysister/rtl9617c-immortalwrt**](https://github.com/crysister/rtl9617c-immortalwrt)（两者均已内置 RTL9617C 内核驱动与 `rtl9617c-packages` 源；原版上游 OpenWrt 尚未包含 `rtl9617c` 平台）。

```text
src-git rtl9617c https://github.com/crysister/rtl9617c-packages.git
```

```sh
./scripts/feeds update rtl9617c
./scripts/feeds install -a -p rtl9617c
```

在 `make menuconfig` 中勾选 `LuCI → Applications → luci-app-rtl9617c-qos-v2`（默认勾选子选项 `PACKAGE_luci-app-rtl9617c-qos-v2_WITH_DPI=y`，自动拉取 `kmod-rtl9617c-dpi` 及所需 `tc` / `kmod-sched-*` 模块；取消勾选 `WITH_DPI` 即可编译**纯硬件流控模式**，零额外内核模块开销并自动隐藏 DPI/行为审计专属页面，直接替代经典 v1）。

> 与经典轻量版 [luci-app-rtl9617c-qos](https://github.com/crysister/luci-app-rtl9617c-qos)（v1）互斥，编译时二选一即可；推荐大多数玩家直接选用 **v2**。

---

## 🔗 关联仓库

- 📦 统一软件源集合：[crysister/rtl9617c-packages](https://github.com/crysister/rtl9617c-packages)
- 🪶 经典轻量版流控 v1：[crysister/luci-app-rtl9617c-qos](https://github.com/crysister/luci-app-rtl9617c-qos)
- ⚙️ PE 协处理器看板：[crysister/luci-app-rtl9617c-pe](https://github.com/crysister/luci-app-rtl9617c-pe)
- 🌐 PON 光猫管理界面：[crysister/luci-app-rtl9617c-pon](https://github.com/crysister/luci-app-rtl9617c-pon)

---

## 📄 开源协议

本项目基于 **GNU General Public License v2.0** 协议开源，详见 [LICENSE](LICENSE)。
