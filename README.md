# vpn-anthropic-coexist

> **VPN 办公与 Anthropic/Claude 访问共存的通用方案** — 检测 → 解释 → 提醒，不自动改 VPN。
> 适配：FortiClient / Cisco AnyConnect / WireGuard + Clash(Mihomo)/Surge + Windows 10/11 + ASUS Merlin / OpenWrt。
> 与 [cc-fix](https://github.com/gongyijie85/cc-fix) 互补：`cc-fix` 管系统时区/语言/浏览器策略，本仓库管 **网络出口的分流**。

## Why

Anthropic 风控 = `IP Geo + ASN住宅判定 + 时区/语言一致性 + DNS泄露 + WebRTC`。办公VPN若为**全隧道**或**未排除 anthropic 域名**，会导致：
- `IP SG datacenter 13分 + 多源不一致 15分 + 一致性 15分`（实测 68 high）
- `DNS 私网 6分` / `WebRTC 10.x 泄露`
- `proxy-env` 盲区（系统PAC/TUN未被检测）

本仓库零侵入：只检测、生成**分流配置**，由用户/IT确认后应用。

## Quick Start (Windows)

```powershell
# 1. 检测
.\src\detect.ps1
# 输出：vpn-adapter / dns-resolver / system-proxy / tun-conflict

# 2. 生成本机分流脚本（预览）
.\src\split-template\route-add.ps1 -Preview

# 3. 应用（需管理员，仅写 NRPT + 静态路由，不改 VPN 本体）
.\src\split-template\route-add.ps1 -Apply

# 4. Clash/MerlinClash 补丁
# 将 src/split-template/clash-anthropic.yaml 的 rules/proxies 合并到现有订阅
```

## ASUS Merlin RT-BE86U (本机已验证)

```bash
# SSH 到路由器
jffs/merlinclash_patch.sh
# 自动在 proxy-groups 增加 🤖 Anthropic → 纽约住宅，rules 首位插入 anthropic 域名
```

## CC-Fix 白名单

`src/ccfix-bridge/allowlist.json` 定义公司内网 `CIDR/ASN`，`cc-fix` 读取后对 `consistency` 与 `ip-datacenter` 降权，避免“必须挂VPN”被误判。

```json
{
  "allowCidrs": ["10.0.0.0/8"],
  "allowAsns": ["AS4134"]
}
```

## Design

- **检测分离**：`detect.ps1` 复用 `Get-NetAdapter/Route/DnsClientNrptPolicy`，不依赖管理员
- **模板化**：`clash-anthropic.yaml` 仅含 `DOMAIN-SUFFIX,anthropic.com` 等 8 条最小规则，可合并
- **可回滚**：所有 `route add -p` / `Add-DnsClientNrptPolicy` 生成的项带 `ccfix-` 前缀，`--Revert` 一键清理

## License

[MIT License](LICENSE)

The MIT license covers original scripts, configuration templates and documentation authored for this project. Third-party products, trademarks, software and external documentation remain subject to their own terms.
