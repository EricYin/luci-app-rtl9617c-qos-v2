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

## 🗄️ 可调 RAM 缓冲池与低功耗 NAS 定时归档（WebDAV）

针对希望长期留存审计日志、同时希望 **保护内置闪存并避免频繁唤醒 NAS 机械硬盘** 的用户，`v2.0.0-r23` 新增了内存自适应扩展缓冲池与 WebDAV 定时压缩归档服务（零额外内核模块，直接复用系统自带 `curl` 与 `gzip`）：

1. **内存自适应 RAM 缓冲容量（不再定死 4096 条）**：
   - 自动读取 `/proc/meminfo` 计算设备总内存与当前可用内存，给出安全上限与快捷档位（支持 `4,096 ～ 524,288` 条自由调整，实机 1 GiB 机型默认推荐 65,536 条）。
   - 后台守护进程 `rtl9617c-audit-nas` 每 15 秒将内核环缓冲增量拉取至 `tmpfs`（`/tmp/rtl9617c-audit-spool/`），满 4,096 条即自动 Gzip 压缩为冷分段（**实测 4,096 条仅占 ~100 KiB 内存**，全程零闪存写入）。
   - 「硬件行为审计」页面的日志检索、分页与 CSV 导出均自动无缝合并 RAM 缓冲池，支持直接浏览超过 4096 条的历史记录。
2. **低功耗定时批量归档（保护 NAS 硬盘休眠）**：
   - 支持 **每天定点归档**（默认 `03:30`，每天至多唤醒 NAS 一次）或 **按固定小时间隔**（`1 / 3 / 6 / 12 / 24h`）单次原子 `HTTP PUT` 上传一个归档包；若当前窗口无新日志则**完全不访问 NAS**。
   - **高水位防溢出开关可选**：默认在 RAM 缓冲达 `85%` 时提前落盘防止突发大流量丢日志；若追求严格不提前唤醒 NAS，可取消勾选，超出容量时自动在内存中滚动覆盖最旧分段。
   - **NAS 自动目录归档与顺带过期清理**：支持按月 `YYYY-MM/`、按日 `YYYY-MM-DD/` 或平铺目录自动 `MKCOL` 归档，格式可选 `.jsonl.gz`（推荐）、`.csv.gz`（Excel 友好）、`.jsonl` 或 `.csv`。设置保留天数（默认 90 天，`0` 为永久）后，仅在同一上传窗口内顺带执行 WebDAV `PROPFIND + DELETE` 清理过期归档（严格只匹配 `audit-*.jsonl/csv(.gz)`，绝不触碰 NAS 上其他文件）。
3. **快速配置与排查**：
   - 进入 **网络 → 硬件行为审计** 页面下方的 **「可调 RAM 缓冲池与 NAS 定时归档（WebDAV）」** 卡片，填写 NAS 的 WebDAV 地址（如 `http://192.168.2.104:5005/audit`）及账号密码（支持勾选忽略自签名 HTTPS 证书），先点 **「保存并应用 RAM / NAS 设置」**，再依次点 **「测试 NAS 连接与写入」** 和 **「立即归档到 NAS」** 即可完成验收。
   - 配置文件独立存于 `0600` 权限 `/etc/config/rtl9617c_audit_nas`（修改不会重载 QoS 规则），密码不经 RPC 回显，通过 `0600` 临时 `curl -K` 文件安全传递。CLI 可通过 `ubus call luci.rtl9617c-qos-v2 nas_status` 与 `/etc/init.d/rtl9617c-audit-nas reload` 查看与管理。

---

## 远程审计日志（UDP Syslog）

外发需要 `kmod-rtl9617c-dpi` 提供审计事件。启用 `WITH_DPI` 的构建会自动依赖 `ucode-mod-socket`。纯硬件版如需后装 DPI 并开启外发，请同时安装这两个包。外发默认关闭，关闭时没有常驻外发进程，无需 USB，也无需开启 OpenWrt 的全局日志转发。

1. 在「硬件行为审计」页启用行为审计。需要 DNS 查询时，同时启用 DNS 审计并保存。
2. 在「远程审计日志 · Syslog」中输入接收机的单播 IPv4 或 IPv6 地址和 UDP 端口（默认 514），选择事件和字段，开启并保存。暂不支持主机名解析、需要接口作用域的 IPv6 链路本地地址、TCP 或 TLS。
3. 点击「发送测试日志」，在接收端查找标签 `rtl9617c-audit` 和事件 `syslog_test`。测试报文不包含终端记录。再通过 LAN 设备发起一次符合筛选条件的新访问，确认收到 `dpi_audit`。

默认采用 RFC 5424 消息头和单行 JSON 正文，优先级为 `local5.info`。也可选择 RFC 3164 风格的键值文本。每条事件一个数据报，最长 1024 字节。过长时依次省略可选字段并标记 `truncated`。默认保留应用名、应用 ID、端口、事件序号、识别方式和固定分组等元数据。完整 IP、MAC、设备名和域名需分别启用。设备名优先使用自定义别名，其次使用 DHCP 信息，按需每分钟刷新。自定义应用名也可能含敏感信息。UDP 明文传输，请仅在可信网络或加密隧道内使用。

- **采集与存储**　默认每秒按序列号读取新增记录，可选 0.5、1、3、5 秒。首次启用或更改外发配置时从当前最新事件开始，之前的记录不会发给新目标。相同配置下进程重启可从 RAM 检查点继续。清空本地审计日志会丢弃待发缓存，无法删除接收端已存日志。
- **可靠性**　“本机已发送”只统计本机 UDP 发送调用成功的次数。远端宕机或网络丢包可能无法察觉。可检测的本机发送错误按 1、2、5、10、30、60 秒退避重试。内存重试队列最多容纳 1024 条、512 KiB 报文，满时丢弃新增报文并计数。进程退出后队列不保留，异常退出可能造成少量重复或遗漏。内核环形缓冲区只有 4096 条，序号缺口也可能来自手动清空。
- **统计口径**　内核上报的事件中，`cos=-2` 表示阻断，`cos=-1` 表示仅审计，`cos=0…7` 表示队列优先级。没有阻断标记也不能证明连接最终获准放行。`bytes_at_event` 仅表示识别时的字节数。事件不包含整条连接的最终流量或完整 URL。硬件流量请查看原有 POL2 统计。
- **服务隔离**　配置独立保存在 `/etc/config/rtl9617c_audit_syslog`。主服务负责联动启停。手动修改外发 UCI 配置并提交后，只需执行 `/etc/init.d/rtl9617c-audit-syslog reload`。用 `ubus call luci.rtl9617c-qos-v2 syslog_status` 检查状态。异常时先确认审计已启用且 `/proc/rtl9617c_dpi/audit_log` 可读，再核对接收端口、路由和防火墙。

**安装前自测**　在目标 OpenWrt 设备上，将已验签的 LuCI 主包与对应架构和 ucode 版本的 `ucode-mod-socket` 解包到同一个空目录，例如 `/tmp/extracted`。运行 `sh tests/test_syslog_openwrt.sh /tmp/extracted`。脚本使用临时 UCI、模拟审计文件和回环 UDP，检查测试报文、4096 条事件的顺序、默认隐私字段和计数，输出进程内存及空闲 CPU 时钟滴答数。无需安装软件包或重启服务。

实机验收建议在同一流量负载下分别关闭和开启外发，比较硬件卸载流数量、吞吐、延迟、CPU、内存及序号缺口。再验证断网恢复、USB 同时记录、关闭审计和重新启用时的行为。高峰期先查看序号缺口，再考虑缩短轮询间隔。

---

## 🔗 关联仓库

- 📦 统一软件源集合：[crysister/rtl9617c-packages](https://github.com/crysister/rtl9617c-packages)
- 🪶 经典轻量版流控 v1：[crysister/luci-app-rtl9617c-qos](https://github.com/crysister/luci-app-rtl9617c-qos)
- ⚙️ PE 协处理器看板：[crysister/luci-app-rtl9617c-pe](https://github.com/crysister/luci-app-rtl9617c-pe)
- 🌐 PON 光猫管理界面：[crysister/luci-app-rtl9617c-pon](https://github.com/crysister/luci-app-rtl9617c-pon)

---

## 📄 开源协议

本项目基于 **GNU General Public License v2.0** 协议开源，详见 [LICENSE](LICENSE)。
