# luci-app-rtl9617c-qos-v2

Next-generation Smart Hardware SQM & Live Cockpit for Realtek RTL9617C (Taurus), engineered as a mutually exclusive companion alternative to `luci-app-rtl9617c-qos` so users can evaluate both approaches cleanly.

## Highlights

- **`kmod-rtl9617c-dpi` First-Packet L7 DPI Engine**:
  - Zero steady-state CPU overhead: delays `fw4` `@ft` hardware flow offloading only until initial L7 classification completes (upper `ct->mark` bit `0x80000000`, lower 24 bits preserved for OpenClash/policy routing).
  - Inspects **TLS ClientHello SNI**, **HTTP Host/URI**, native **OpenAppFilter (`feature.cfg`) byte-offset + port signatures**, and strict **BitTorrent / DHT / uTP** handshakes.
  - Built-in **Elephant Flow** automatic demotion, **Game Queue PPS Guard** burst protection, and per-flow **Live Connection Reclassification** via `nf_flow_table_cleanup` + `ct->mark` override.
- **v2 Smart Hardware SQM Cockpit**:
  - **Queue Telemetry & Presets**: 8-VoQ live status, weight presets (`Smart Default`, `Esports Ultra-Low Latency`, `Media Priority`, `Fair All-Queue`), SP toggle, DPI/QoSmate hit counters, and per-app hit pills.
  - **Live Conntrack + Hardware Flow Inspection**: multi-token search, pause toggle, one-click console game UDP boost (`!=80,443`), inline `Q6 / Q2 / Q0` reclassify buttons, and quick per-device Host Policing modal.
  - **OAF Custom Signature Editor & Dynamic Autorate**: live `custom_oaf.cfg` hot reload, pure TCP ACK boost, web multi-queue `jhash` balancing, global DSCP scrubbing, IPv6 suffix masks (`::1234/::ffff:ffff:ffff:ffff`), port exclusions (`!=`), RTT autorate daemon, and full RTL9617C L2TE/L3TE/WRED/PE/VPN/DoS/Mirror management.
- **Full Theme Compatibility**: natively adapts to both `luci-theme-vantage` and `luci-theme-argon` (Light & Dark, Desktop & Mobile) with Simplified Chinese (`zh_Hans`) translations.
