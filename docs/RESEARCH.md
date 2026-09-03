# VPN 办公与 Anthropic 检测共存研究

## 本机勘查 2026-09-03

- 网关：192.168.50.1 ASUS RT-BE86U (Merlin httpd/3.0) + 上游 192.168.1.1 sdngw
- 代理：MerlinClash 网关级 fake-ip 198.18.0.1/16，`api.anthropic.com → 198.18.6.130` 已接管，`dns.ts` 判 low
- 节点：zion 订阅 71 节点，当前出口 SG AS16509 Amazon datacenter，导致 `ip-datacenter 13 + multi-source 15 + consistency 15 = 43` 高分
- VPN：Fortinet SSL VPN (Disconnected)，Realtek 2.5GbE metric 20，待接通后需分流
- CC-Fix：`score 68 high`, `timezone Asia/Shanghai 25 + locale zh-CN 6 + win-region zh-CN 4 + utc 4 + browser 3` 可 `persist on --region us` 修复，网络侧需换 US residential

## Anthropic 实际风控 vs CC-Fix 覆盖

已覆盖：IP Geo/ASN/住宅、时区/语言/区域/UTC、WebRTC 策略、DNS泄露、BASE_URL、字体
缺失：VPN适配器感知、企业ASN白名单、系统PAC/TUN代理、WebRTC真实IP、NRPT分流建议（本方案补齐，仍保持 reminder-only）

## 方案对比

| 维度 | 通用开源 | 本机专属 |
|---|---|---|
| Clash | `Anthropic` 组 → US residential，固定单节点 | 已写入 `D:/new project/clash_config.yaml` 2.8k 行，`Anthropic` 组含 纽约住宅01/02r/AI专用 |
| 路由 | `route-add.ps1 -Preview` 生成带 ccfix- 前缀的 NRPT/路由 | RT-BE86U MerlinClash 网关级已生效，无需本机 TUN |
| DNS | `Add-DnsClientNrptPolicy .anthropic.com → 1.1.1.1` | 已验证 NRPT cmdlet 在 Home 版缺失，改由 Merlin DNS `geosite:cn → 119.29/223.5` + Anthropic → Cloudflare |
| CC-Fix | `allowlist.json` 企业 CIDR/ASN 豁免 | 已部署 `%APPDATA%\cc-fix\corporate-allowlist.json` + `src/detection/corporate-allowlist.ts` |
