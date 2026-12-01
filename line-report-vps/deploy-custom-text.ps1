param(
    [string]$Server = $env:DMX_VPS_SERVER,
    [string]$Port = $(if ($env:DMX_VPS_PORT) { $env:DMX_VPS_PORT } else { '22' }),
    [string]$SshKey = $(if ($env:DMX_VPS_SSH_KEY) { $env:DMX_VPS_SSH_KEY } else { (Join-Path $env:USERPROFILE '.ssh\linebot_bkns_ed25519_v3') })
)

$ErrorActionPreference = 'Stop'

if (-not $Server) {
    $Server = Read-Host 'Nhap dia chi SSH VPS (VD: root@1.2.3.4)'
}

$scheduler = Join-Path $PSScriptRoot 'src\scheduler.mjs'
$staged = '/tmp/dmx-scheduler-custom-text.mjs'

if (-not (Test-Path -LiteralPath $scheduler -PathType Leaf)) {
    throw "Scheduler file missing: $scheduler"
}
if (-not (Test-Path -LiteralPath $SshKey -PathType Leaf)) {
    throw "SSH key missing: $SshKey"
}

& node --check $scheduler
if ($LASTEXITCODE -ne 0) { throw 'Scheduler syntax check failed.' }

$sshOptions = @('-o', 'BatchMode=yes', '-o', 'ConnectTimeout=8', '-o', 'StrictHostKeyChecking=yes', '-i', $SshKey, '-p', $Port)
$scpOptions = @('-o', 'BatchMode=yes', '-o', 'ConnectTimeout=8', '-o', 'StrictHostKeyChecking=yes', '-i', $SshKey, '-P', $Port)
& scp @scpOptions $scheduler "$($Server):$staged"
if ($LASTEXITCODE -ne 0) { throw 'Cannot upload scheduler to VPS; live timer was not changed.' }

$deploy = 'node --check /tmp/dmx-scheduler-custom-text.mjs && mkdir -p /opt/dmx-line-report/backup-20261126 && cp -p /opt/dmx-line-report/src/scheduler.mjs /opt/dmx-line-report/backup-20261126/scheduler.mjs && install -m 644 /tmp/dmx-scheduler-custom-text.mjs /opt/dmx-line-report/src/scheduler.mjs.new && mv -f /opt/dmx-line-report/src/scheduler.mjs.new /opt/dmx-line-report/src/scheduler.mjs && systemctl restart dmx-line-report.timer && systemctl is-active dmx-line-report.timer'
& ssh @sshOptions $Server $deploy
if ($LASTEXITCODE -ne 0) { throw 'VPS deployment failed; inspect service and backup before retrying.' }

Write-Output 'Scheduler deployed and VPS timer is active.'
