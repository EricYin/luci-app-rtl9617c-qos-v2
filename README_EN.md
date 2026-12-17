<div align="center">

# 🚀 luci-app-rtl9617c-qos-v2

**Next-Generation Smart Hardware SQM v2 for Realtek RTL9617C (Taurus): First-Packet L7 DPI + 0% Steady-State CPU 8-VoQ ASIC Scheduling, POL2 App/Domain Rate Limiting & Hardware Behavior Audit**

[简体中文](README.md) | **English**

[![License: GPL-2.0](https://img.shields.io/badge/License-GPL--2.0-blue.svg)](LICENSE)
[![Target: RTL9617C](https://img.shields.io/badge/Target-RTL9617C%20(Taurus)-brightgreen.svg)](https://github.com/crysister/rtl9617c-packages/blob/main/README_EN.md)
[![Engine: kmod-rtl9617c-dpi + L3FE/L3TE](https://img.shields.io/badge/Engine-First--Packet%20DPI%20%2B%200%25%20CPU%20ASIC-blueviolet.svg)](#key-highlights)
[![i18n: EN / 中文](https://img.shields.io/badge/i18n-English%20%7C%20%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-orange.svg)](#live-screenshots)

*Best of both worlds: classify TLS SNI, QUIC v1/v2, HTTP Host, OpenAppFilter, and BitTorrent during the first-packet window, then immediately hand off to RTL9617C L3FE/L3TE hardware flow tables and 8-VoQ ASIC queues — saturating 2.5G broadband at 0% steady-state ARM CPU.*

</div>

---

## ✨ Key Highlights

- **🧠 `kmod-rtl9617c-dpi` First-Packet L7 DPI · 0% Steady-State CPU**:
  - Uses a **Delay Gate** before `fw4` `@ft` hardware flow offloading (uses upper `ct->mark` bits only, preserving all lower 24 bits for OpenClash / policy routing without conflict).
  - Extracts **TLS ClientHello SNI**, **QUIC v1/v2 HTTP/3 SNI**, **HTTP Host/URI**, native **OpenAppFilter (`custom_oaf.cfg`) byte-offset + port signatures**, and **BitTorrent / DHT / uTP** handshakes before handing the flow off to ASIC line-rate forwarding.
  - Built-in **Elephant Flow** automatic demotion and **Game Queue PPS Guard** burst protection prevent bulk downloads or abusive UDP floods from starving esports traffic.
- **🎛️ Live 8-VoQ Hardware Queue Telemetry & Zero-Reboot Weight Tuning**:
  - Directly drives RTL9617C's 8 hardware priority queues (`Q7` Control → `Q6` Gaming/Voice/Pure ACK → `Q4` Streaming → `Q1` Elephant Bulk → `Q0` BT/P2P) with one-click presets (`Smart Default`, `Esports Ultra-Low`, `Media Priority`, `Fair All-Queue`) and Strict Priority tuning.
  - Supports **Hardware Port Shaper (HW TBF) + 8-VoQ ETS Cascade Coexistence** (automatically detected via `/sys/kernel/debug/rtl9617c_te/shaper`, gracefully falling back with a clear notice on older kernels), paired with **Hardware WRED/ECN** and an **RTT Autorate** daemon.
- **🎯 Per-App & Per-Domain L3TE POL2 Hardware Token Buckets**:
  - Bind individual domains, domain lists, single apps, or multi-app combos directly to dedicated **L3TE POL2 hardware pools** (including one-click presets for video PCDN uplink capping, short video, cloud drives, and BT/P2P) — hot-rebinds existing long-lived flows without disconnecting and stacks orthogonally with per-device POL1 limits and Q0–Q7 priorities.
- **📊 Silicon-Level Hardware Behavior Audit Studio**:
  - Uses 64-slot L3TE POL2 hardware counters for **0% CPU true hardware byte/packet accounting**, featuring real-time throughput trends, hardware traffic breakdown donut, Host ↔ App Sankey flow, protocol timeline, and top SNI leaderboard. Auto-locks to RAM ring buffer on non-USB devices (zero flash wear) with optional USB retention on USB-equipped boards.
- **⚡ Unified Silicon Offload, VPN Crypto Engine & Security Center**:
  - Includes **Hardware Offload** (DMA LSO, `page_pool` zero-copy RX, 4-queue RSS/RFS, 802.3az EEE, IPTV hardware multicast, L3PE tunnels & NAT66), **VPN Hardware Offload & Crypto Engine** (L2TPv2/PPTP ASIC offload, `90500000.crypto` live 100–400 MHz frequency scaling, kTLS, NIST self-test & 1K–64K throughput benchmark), **Hardware DoS Protection**, and **Hardware Traffic Mirroring**.

---

## 🖼️ Live Screenshots

### 1. Smart Hardware SQM v2 Live Cockpit (First-Packet DPI + 8-VoQ Telemetry)
<div align="center">
  <img src="docs/images/en/qos-v2-cockpit.png" alt="Smart Hardware SQM v2 Live Cockpit" width="95%" />
</div>

### 2. Per-App & Domain Hardware Rate Limiting (L3TE POL2 · 0% Steady CPU)
<div align="center">
  <img src="docs/images/en/qos-v2-applimit.png" alt="Per-App & Domain Hardware Rate Limiting (L3TE POL2)" width="95%" />
</div>

### 3. Silicon-Level Hardware Behavior Audit (64-Slot L3TE POL2 Donut & Telemetry)
<div align="center">
  <img src="docs/images/en/qos-v2-audit.png" alt="Hardware Behavior Audit Visualization" width="95%" />
</div>

### 4. Hardware Offload & VPN Hardware Offload / Crypto Engine
<table>
  <tr>
    <td width="50%">
      <img src="docs/images/en/qos-offload.png" alt="Hardware Offload Dashboard" width="100%" />
      <p align="center"><sub>DMA LSO, page_pool zero-copy RX, 4-queue hardware RSS, IPTV multicast & L3PE tunnels</sub></p>
    </td>
    <td width="50%">
      <img src="docs/images/en/qos-vpn.png" alt="VPN Hardware Offload & Crypto Engine" width="100%" />
      <p align="center"><sub>L2TPv2/PPTP ASIC offload, 90500000.crypto 100–400 MHz scaling, kTLS & NIST self-test</sub></p>
    </td>
  </tr>
</table>

---

## 🏗️ Dataplane Pipeline

```mermaid
flowchart LR
    PKT["Initial Packet<br/>(Pre-Offload)"] --> DPI["kmod-rtl9617c-dpi<br/>TLS SNI / QUIC / HTTP / OAF / BT"]
    DPI -->|"Upper ct->mark Bits<br/>(Lower 24-bit Preserved)"| NFT["fw4 nftables Classification<br/>CoS Q0-Q7 + POL1/POL2 Group"]
    NFT -->|"Delay Gate Release<br/>flow add @ft"| ASIC["RTL9617C L3FE / L3TE ASIC<br/>0% Steady CPU Line-Rate Offload"]
    ASIC --> POL1["POL1 Per-Device MAC Limiter<br/>(32 Independent Host Buckets)"]
    ASIC --> POL2["POL2 App/Domain Limiter<br/>& 64-Slot Hardware Audit"]
    ASIC --> VOQ["8-VoQ ETS Scheduler +<br/>HW TBF Port Shaper + WRED/ECN"]
```

---

## 📦 Packages Included

| Package | Description |
| :--- | :--- |
| **`kmod-rtl9617c-dpi`** | Out-of-tree first-packet L7 DPI, elephant flow detector, game PPS guard, and audit ring module (`rtl9617c-dpi.ko`) |
| **`luci-app-rtl9617c-qos-v2`** | Smart Hardware SQM v2 LuCI app, UCI orchestrator, RTT Autorate daemon, and full Offload / VPN / DoS / Mirror / Audit suite (`CONFLICTS` with v1) |
| **`luci-i18n-rtl9617c-qos-v2-zh-cn`** | Complete Simplified Chinese translation package |

---

## 🚀 Installation & Build

> [!IMPORTANT]
> **Required Main Tree**: To build **OpenWrt**, you **must** use [**lyq1996/rtl9617c-openwrt**](https://github.com/lyq1996/rtl9617c-openwrt) (`refactor` branch). To build **ImmortalWrt**, use [**crysister/rtl9617c-immortalwrt**](https://github.com/crysister/rtl9617c-immortalwrt). Both trees include the RTL9617C SoC kernel drivers and pre-configure `rtl9617c-packages` (vanilla upstream OpenWrt does not yet include the `rtl9617c` target).

```text
src-git rtl9617c https://github.com/crysister/rtl9617c-packages.git
```

```sh
./scripts/feeds update rtl9617c
./scripts/feeds install -a -p rtl9617c
```

Select `LuCI → Applications → luci-app-rtl9617c-qos-v2` in `make menuconfig` (`PACKAGE_luci-app-rtl9617c-qos-v2_WITH_DPI=y` by default pulls `kmod-rtl9617c-dpi` and required `tc`/`kmod-sched-*` dependencies; set `WITH_DPI=n` to build **Pure Hardware QoS mode** with zero DPI kmod overhead and hidden DPI-only pages, replacing legacy [luci-app-rtl9617c-qos](https://github.com/crysister/luci-app-rtl9617c-qos/blob/main/README_EN.md) v1).

---

## 🗄️ Configurable RAM Buffer & Scheduled NAS Archival (WebDAV)

For long-term behavior audit retention **without flash wear or constant NAS HDD wakeups**, `v2.0.0-r23` adds a memory-adaptive compressed RAM spool and disk-sleep-friendly scheduled WebDAV archiver (zero extra kernel modules; uses built-in `curl` and `gzip`):

1. **Memory-Adaptive RAM Buffer Capacity (Beyond 4,096 Entries)**:
   - Reads `/proc/meminfo` to compute device-specific safe ceilings and presets (`4,096–524,288` entries; e.g., recommends `65,536` entries on 1 GiB boards).
   - `rtl9617c-audit-nas` drains new events every 15 seconds into `tmpfs` (`/tmp/rtl9617c-audit-spool/`) and gzips sealed 4,096-entry chunks in RAM (**~100 KiB per 4,096 real events**, zero NAND/NOR flash writes).
   - Both the LuCI **Behavior Audit Log** viewer (`audit_events`) and CSV export transparently merge the extended RAM spool.
2. **Disk-Sleep-Friendly Scheduled Batch Archival**:
   - Supports **daily fixed-time archival** (default `03:30` — wakes NAS disks at most once per day) or **periodic intervals** (`1 / 3 / 6 / 12 / 24h`) uploading a single consolidated archive via atomic `HTTP PUT`; skips NAS contact completely if no new events arrived.
   - **Optional High-Watermark Early Flush**: Enabled by default at `85%` RAM occupancy to prevent burst drops; uncheck to strictly wait for the schedule window (rolling oldest segments in RAM if full).
   - **Auto-Folder Archiving & Piggybacked Retention Pruning**: Auto-creates monthly (`YYYY-MM/`), daily (`YYYY-MM-DD/`), or flat WebDAV folders via `MKCOL`; supports `.jsonl.gz` (default), `.csv.gz`, `.jsonl`, and `.csv`. Remote retention pruning (`PROPFIND + DELETE`, strictly matching `audit-*.jsonl/csv(.gz)` filenames only) runs inside the same upload window so NAS drives never spin up twice.
3. **Configuration & Security Isolation**:
   - Configure under **Network → Hardware Behavior Audit → RAM Buffer & Scheduled NAS Archival (WebDAV)**, then use **Test NAS Connection** and **Archive to NAS Now** to verify write/prune behavior end to end.
   - Stored in `0600` `/etc/config/rtl9617c_audit_nas` with an isolated `procd` service (`/etc/init.d/rtl9617c-audit-nas`) so NAS edits never reload QoS; passwords are never echoed via RPC and are passed to `curl` strictly through ephemeral `0600` `-K` config files. Inspect state via `ubus call luci.rtl9617c-qos-v2 nas_status`.

---

## Remote audit logs over UDP Syslog

The exporter requires the DPI audit ring. Builds with `WITH_DPI` enabled pull in `ucode-mod-socket`. To add forwarding to a hardware-only build later, install both `kmod-rtl9617c-dpi` and `ucode-mod-socket`. Forwarding is off by default, with no resident exporter when disabled. It works alongside USB logging or on RAM-only devices, independently of system-wide forwarding.

1. Enable behavior auditing on the Hardware Behavior Audit page. For DNS events, enable DNS auditing as well.
2. Under **Remote audit logs · Syslog**, enter a unicast IPv4 or IPv6 address and UDP port (default 514), choose event sources and optional fields, enable forwarding and save. This release does not support DNS resolution for the collector, scoped IPv6 link-local destinations, TCP or TLS.
3. Send a test log and check the receiver for `rtl9617c-audit` and `syslog_test`. The test contains no client events. Generate matching LAN traffic to verify a new `dpi_audit` message.

The default is an RFC 5424 header with single-line JSON at `local5.info`. RFC 3164-style key/value text is also available. Each datagram carries one event, capped at 1024 bytes. Oversized messages omit optional fields and set `truncated`. Application names, IDs, ports, sequence numbers and group metadata are included. IP addresses, MAC, device name and domain are individually opt-in. Custom aliases take precedence over DHCP names, refreshed on demand every minute. Custom application names can also reveal sensitive information. Use plaintext UDP only on trusted networks or encrypted tunnels.

- **Collection** runs every second by default (0.5, 1, 3 or 5 seconds). First enable and configuration changes start at the current ring head. A restart with unchanged configuration resumes from the RAM checkpoint. Clearing the local audit log discards queued messages. Previously delivered logs remain on the collector.
- **Delivery** counts local UDP sends only. Receiver outages and network loss can be silent. Local failures retry after 1, 2, 5, 10, 30 and then 60 seconds. The volatile queue holds up to 1024 datagrams or 512 KiB of payload. Excess new messages are counted and dropped. Unsent data is lost on exit and a crash can cause gaps or repeats. Sequence gaps can result from ring overwrite (4096 events) or a manual clear.
- **Event fields** include `cos=-2` for a block decision, `cos=-1` for audit only, or `cos=0…7` for queue priority. The absence of a block decision does not prove a connection was allowed. `bytes_at_event` reflects bytes at classification time. Records do not establish final connection size or a full URL. Use the existing POL2 counters for hardware traffic totals.
- **Service isolation** keeps settings in `/etc/config/rtl9617c_audit_syslog`. The main service coordinates startup and shutdown. After manual UCI edits and commit, run `/etc/init.d/rtl9617c-audit-syslog reload` and check `ubus call luci.rtl9617c-qos-v2 syslog_status`. Check the audit switch, readable `/proc/rtl9617c_dpi/audit_log`, routing, firewall and receiver port if no messages arrive.

**Before installation**, extract the verified LuCI package and matching `ucode-mod-socket` package into the same empty directory on OpenWrt, for example `/tmp/extracted`. Run `sh tests/test_syslog_openwrt.sh /tmp/extracted`. The test uses private UCI files, a synthetic audit ring and UDP loopback. It checks the test datagram, 4096 ordered events, default privacy settings and counters, then reports memory usage and idle CPU ticks. It requires no package installation or service restart.

For hardware acceptance, compare offloaded flows, throughput, latency, CPU, RSS and sequence gaps at identical load with forwarding off and on. Exercise network recovery, simultaneous USB logging and audit disable/re-enable.

---

## 🔗 Related Repositories

- 📦 Unified Package Feed: [crysister/rtl9617c-packages](https://github.com/crysister/rtl9617c-packages/blob/main/README_EN.md)
- 🪶 Classic Lightweight QoS v1: [crysister/luci-app-rtl9617c-qos](https://github.com/crysister/luci-app-rtl9617c-qos/blob/main/README_EN.md)
- ⚙️ PE Coprocessor Dashboard: [crysister/luci-app-rtl9617c-pe](https://github.com/crysister/luci-app-rtl9617c-pe/blob/main/README_EN.md)
- 🌐 PON Management UI: [crysister/luci-app-rtl9617c-pon](https://github.com/crysister/luci-app-rtl9617c-pon/blob/main/README_EN.md)

---

## 📄 License

Licensed under the **GNU General Public License v2.0 (GPL-2.0)** — see [LICENSE](LICENSE) for full details.
