$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest

Write-Host "== vpn-anthropic-coexist detect v0.1.0 ==" -ForegroundColor Cyan

function Test-VpnAdapter {
  $adapters = Get-NetAdapter | Where-Object { $_.InterfaceDescription -like '*VPN*' -or $_.Name -like '*VPN*' -or $_.InterfaceDescription -like '*Fortinet*' -or $_.InterfaceDescription -like '*TAP*' }
  if(-not $adapters){ Write-Host "[vpn-adapter] No VPN adapter found (Fortinet/TAP/WireGuard)" -F Green; return }
  foreach($a in $adapters){
    $color = if($a.Status -eq 'Up'){ 'Yellow' } else { 'Gray' }
    Write-Host ("[vpn-adapter] {0} Status={1} Desc={2}" -f $a.Name,$a.Status,$a.InterfaceDescription) -F $color
    if($a.Status -eq 'Up'){
      Write-Host "  -> Reminder: Office VPN is UP, add split-exclude for anthropic.com (see route-add.ps1)" -F Yellow
    }
  }
}

function Test-DnsResolver {
  Write-Host "`n[dns-resolver]" -F Cyan
  $servers = Get-DnsClientServerAddress -AddressFamily IPv4 | Where-Object { $_.ServerAddresses.Count -gt 0 }
  foreach($s in $servers){
    Write-Host ("  {0}: {1}" -f $s.InterfaceAlias, ($s.ServerAddresses -join ", "))
  }
  $nrpt = Get-DnsClientNrptPolicy -ErrorAction SilentlyContinue
  if($nrpt){
    Write-Host "  NRPT policies:" -F Cyan
    $nrpt | Format-Table Namespace,NameServers,Comment -AutoSize | Out-String | Write-Host
  } else {
    Write-Host "  No NRPT (recommend .anthropic.com -> 1.1.1.1/8.8.8.8)" -F Yellow
  }
  try {
    $r = Resolve-DnsName api.anthropic.com -Type A -ErrorAction Stop | Select-Object -First 1
    $ip = $r.IPAddress
    Write-Host "  api.anthropic.com -> $ip" -F Cyan
    if($ip -like "198.18.*"){ Write-Host "  -> Clash fake-ip 198.18/16 (normal, proxied)" -F Green }
    elseif($ip -like "10.*"){ Write-Host "  -> Suspicious corporate DNS hijack (10.*)" -F Red }
  } catch { Write-Host "  DNS resolve failed: $($_.Exception.Message)" -F Yellow }
}

function Test-SystemProxy {
  Write-Host "`n[system-proxy]" -F Cyan
  $reg = Get-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings" -ErrorAction SilentlyContinue
  if($reg){
    $pe = $reg.PSObject.Properties['ProxyEnable']; $ps = $reg.PSObject.Properties['ProxyServer']; $ac = $reg.PSObject.Properties['AutoConfigURL']
    $peVal = if($null -ne $pe){ $pe.Value } else { "" }; $psVal = if($null -ne $ps){ $ps.Value } else { "" }; $acVal = if($null -ne $ac){ $ac.Value } else { "" }
    Write-Host ("  ProxyEnable={0} ProxyServer={1}" -f $peVal,$psVal)
    Write-Host ("  AutoConfigURL={0}" -f $acVal)
  }
  $envKeys = @("HTTP_PROXY","HTTPS_PROXY","ALL_PROXY") | Where-Object { Test-Path "env:$_" }
  if($envKeys){ Write-Host ("  env proxy: {0}" -f ($envKeys -join ', ')) -F Yellow } else { Write-Host "  env proxy not set (cc-fix proxy-env always low)" -F Gray }
  try { Invoke-WebRequest http://127.0.0.1:9090 -UseBasicParsing -TimeoutSec 2 | Out-Null; Write-Host "  Clash controller 127.0.0.1:9090 reachable" -F Green } catch { Write-Host "  Clash controller unreachable" -F Gray }
}

function Test-Route {
  Write-Host "`n[tun-conflict]" -F Cyan
  Get-NetRoute -AddressFamily IPv4 | Where-Object { $_.DestinationPrefix -eq '0.0.0.0/0' } | ForEach-Object {
    Write-Host ("  0.0.0.0/0 -> {0} metric {1} if {2}" -f $_.NextHop,$_.RouteMetric,$_.InterfaceAlias)
  }
  Get-NetIPInterface | Where-Object { $_.InterfaceAlias -like "*VPN*" -or $_.InterfaceAlias -like "*Clash*" } | Format-Table InterfaceAlias,InterfaceMetric,ConnectionState -AutoSize | Out-String | Write-Host
  Write-Host "  Suggest: Clash TUN metric < FortiClient (e.g. 5 < 35) so anthropic via personal proxy" -F Yellow
}

function Test-CcFix {
  Write-Host "`n[cc-fix bridge]" -F Cyan
  $payload = Join-Path $PSScriptRoot "..\..\release\payload"
  if(Test-Path $payload){ Write-Host "  cc-fix payload exists, suggest persist on --region us" -F Green }
  try {
    [Console]::OutputEncoding = [Text.Encoding]::UTF8
    $raw = & node "$PSScriptRoot/../../dist/index.js" check --json 2>$null
    $joined = $raw -join "`n"
    $json = $joined | ConvertFrom-Json
    Write-Host ("  cc-fix score={0} risk={1} ip={2} {3}" -f $json.score,$json.riskLevel,$json.ipIntelligence.country,$json.ipIntelligence.asn)
  } catch { Write-Host "  cc-fix check failed: $($_.Exception.Message)" -F Yellow }
}

Test-VpnAdapter
Test-DnsResolver
Test-SystemProxy
Test-Route
Test-CcFix

Write-Host "`nDone. See README for route-add.ps1 -Preview" -F Cyan
