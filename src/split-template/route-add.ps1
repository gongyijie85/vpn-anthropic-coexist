param(
  [switch]$Preview,
  [switch]$Apply,
  [switch]$Revert
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest

# 需管理员的项：NRPT + 静态路由；非管理员仅预览
function Test-Admin { return ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) }

$anthropicHosts = @("api.anthropic.com","api.claude.ai","claude.ai")
$corporateNs = "10.0.0.1" # 占位，按需改公司DNS

if($Revert){
  if(-not (Test-Admin)){ throw "Revert 需要管理员" }
  Get-DnsClientNrptPolicy | Where-Object { $_.Comment -like "ccfix-*" } | ForEach-Object {
    Write-Host "移除 NRPT $($_.Namespace)" -F Yellow
    Remove-DnsClientNrptPolicy -Namespace $_.Namespace -Force
  }
  foreach($h in $anthropicHosts){
    try { route delete $h | Out-Null; Write-Host "route delete $h" } catch {}
  }
  Write-Host "已回滚" -F Green
  return
}

$actions = @()
$actions += "Add-DnsClientNrptPolicy -Namespace '.anthropic.com' -NameServers '1.1.1.1','8.8.8.8' -Comment 'ccfix-anthropic' # 公共域名走公网DNS"
$actions += "Add-DnsClientNrptPolicy -Namespace '.claude.ai' -NameServers '1.1.1.1','8.8.8.8' -Comment 'ccfix-anthropic'"
$actions += "route add -p api.anthropic.com MASK 255.255.255.255 192.168.50.1 METRIC 5 # 经 MerlinClash 网关"
$actions += "Set-NetIPInterface -InterfaceAlias '以太网 2' -InterfaceMetric 20; Set-NetIPInterface -InterfaceAlias 'Fortinet SSL VPN' -InterfaceMetric 35 # Clash < Forti"
$actions += "Clash/MerlinClash: 导入 clash-anthropic.yaml，🤖 Anthropic → 纽约住宅"

Write-Host "== Preview ==" -F Cyan
$actions | ForEach-Object { Write-Host "  $_" }

if($Preview){ return }

if($Apply){
  if(-not (Test-Admin)){ throw "Apply 需要以管理员运行 PowerShell" }
  Write-Host "Applying..." -F Yellow
  Add-DnsClientNrptPolicy -Namespace ".anthropic.com" -NameServers @("1.1.1.1","8.8.8.8") -Comment "ccfix-anthropic" -ErrorAction SilentlyContinue
  Add-DnsClientNrptPolicy -Namespace ".claude.ai" -NameServers @("1.1.1.1","8.8.8.8") -Comment "ccfix-anthropic" -ErrorAction SilentlyContinue
  # 网关分流：由 MerlinClash 接管，无需本机 route；保留示例
  Write-Host "NRPT 已写入，Get-DnsClientNrptPolicy 验证" -F Green
  Get-DnsClientNrptPolicy | Where-Object Comment -like "ccfix-*" | Format-Table Namespace,NameServers,Comment -AutoSize | Out-String | Write-Host
}
