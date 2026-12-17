param(
    [string]$Server = $(if ($env:DMX_VPS_SERVER) { $env:DMX_VPS_SERVER } else { 'root@42.96.13.127' }),
    [string]$Port = $(if ($env:DMX_VPS_PORT) { $env:DMX_VPS_PORT } else { '26266' }),
    [string]$SshKey = $(if ($env:DMX_VPS_SSH_KEY) { $env:DMX_VPS_SSH_KEY } else { (Join-Path $env:USERPROFILE '.ssh\linebot_bkns_ed25519_v3') })
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $SshKey -PathType Leaf)) {
    throw "SSH key missing: $SshKey"
}

$apiFile = Join-Path $PSScriptRoot 'src\api.mjs'
$mentionsFile = Join-Path $PSScriptRoot 'src\mentions.mjs'
$stateFile = Join-Path $PSScriptRoot 'src\state-store.mjs'
$staffCommandsFile = Join-Path $PSScriptRoot 'src\staff-commands.mjs'
$rendererFile = Join-Path $PSScriptRoot 'src\renderer.mjs'
$schedulerFile = Join-Path $PSScriptRoot 'src\scheduler.mjs'
$geminiScannerFile = Join-Path $PSScriptRoot 'src\gemini-scanner.mjs'
$packageFile = Join-Path $PSScriptRoot 'package.json'
$serviceFile = Join-Path $PSScriptRoot 'systemd\dmx-line-report.service'

foreach ($f in @($apiFile, $mentionsFile, $stateFile, $staffCommandsFile, $rendererFile, $schedulerFile, $geminiScannerFile)) {
    & node --check $f
    if ($LASTEXITCODE -ne 0) { throw "Syntax check failed: $f" }
}

$sshOptions = @('-o', 'BatchMode=yes', '-o', 'ConnectTimeout=10', '-o', 'StrictHostKeyChecking=yes', '-i', $SshKey, '-p', $Port)
$scpOptions = @('-o', 'BatchMode=yes', '-o', 'ConnectTimeout=10', '-o', 'StrictHostKeyChecking=yes', '-i', $SshKey, '-P', $Port)

Write-Output "1/3 Dang tai ma nguon moi len VPS (${Server}:${Port})..."
& scp @scpOptions $apiFile "$($Server):/tmp/dmx-api.mjs"
if ($LASTEXITCODE -ne 0) { throw 'Upload api.mjs that bai.' }
& scp @scpOptions $mentionsFile "$($Server):/tmp/dmx-mentions.mjs"
if ($LASTEXITCODE -ne 0) { throw 'Upload mentions.mjs that bai.' }
& scp @scpOptions $stateFile "$($Server):/tmp/dmx-state-store.mjs"
if ($LASTEXITCODE -ne 0) { throw 'Upload state-store.mjs that bai.' }
& scp @scpOptions $staffCommandsFile "$($Server):/tmp/dmx-staff-commands.mjs"
if ($LASTEXITCODE -ne 0) { throw 'Upload staff-commands.mjs that bai.' }
& scp @scpOptions $rendererFile "$($Server):/tmp/dmx-renderer.mjs"
if ($LASTEXITCODE -ne 0) { throw 'Upload renderer.mjs that bai.' }
& scp @scpOptions $schedulerFile "$($Server):/tmp/dmx-scheduler.mjs"
if ($LASTEXITCODE -ne 0) { throw 'Upload scheduler.mjs that bai.' }
& scp @scpOptions $geminiScannerFile "$($Server):/tmp/dmx-gemini-scanner.mjs"
if ($LASTEXITCODE -ne 0) { throw 'Upload gemini-scanner.mjs that bai.' }
& scp @scpOptions $packageFile "$($Server):/tmp/dmx-package.json"
if ($LASTEXITCODE -ne 0) { throw 'Upload package.json that bai.' }
& scp @scpOptions $serviceFile "$($Server):/tmp/dmx-line-report.service"
if ($LASTEXITCODE -ne 0) { throw 'Upload service file that bai.' }

Write-Output '2/3 Dang cai dat code moi, cai goi render anh (neu thieu) va khoi chay daemon 10 giay...'
$remoteScript = @'
set -e
node --check /tmp/dmx-api.mjs
node --check /tmp/dmx-mentions.mjs
node --check /tmp/dmx-state-store.mjs
node --check /tmp/dmx-staff-commands.mjs
node --check /tmp/dmx-renderer.mjs
node --check /tmp/dmx-scheduler.mjs
node --check /tmp/dmx-gemini-scanner.mjs
mkdir -p /opt/dmx-line-report/backup-security /var/lib/dmx-line-report
chmod 700 /var/lib/dmx-line-report
cp -p /opt/dmx-line-report/src/api.mjs /opt/dmx-line-report/backup-security/api.mjs.bak || true
cp -p /opt/dmx-line-report/src/scheduler.mjs /opt/dmx-line-report/backup-security/scheduler.mjs.bak || true
cp -p /opt/dmx-line-report/src/staff-commands.mjs /opt/dmx-line-report/backup-security/staff-commands.mjs.bak || true
install -m 600 /tmp/dmx-api.mjs /opt/dmx-line-report/src/api.mjs
install -m 644 /tmp/dmx-mentions.mjs /opt/dmx-line-report/src/mentions.mjs
install -m 644 /tmp/dmx-state-store.mjs /opt/dmx-line-report/src/state-store.mjs
install -m 644 /tmp/dmx-staff-commands.mjs /opt/dmx-line-report/src/staff-commands.mjs
install -m 644 /tmp/dmx-renderer.mjs /opt/dmx-line-report/src/renderer.mjs
install -m 644 /tmp/dmx-scheduler.mjs /opt/dmx-line-report/src/scheduler.mjs
install -m 644 /tmp/dmx-gemini-scanner.mjs /opt/dmx-line-report/src/gemini-scanner.mjs
install -m 644 /tmp/dmx-package.json /opt/dmx-line-report/package.json
install -m 644 /tmp/dmx-line-report.service /etc/systemd/system/dmx-line-report.service
rm -f /tmp/dmx-api.mjs /tmp/dmx-mentions.mjs /tmp/dmx-state-store.mjs /tmp/dmx-staff-commands.mjs /tmp/dmx-renderer.mjs /tmp/dmx-scheduler.mjs /tmp/dmx-gemini-scanner.mjs /tmp/dmx-package.json /tmp/dmx-line-report.service
if [ ! -d /opt/dmx-line-report/node_modules/@resvg/resvg-js ] || [ ! -d /opt/dmx-line-report/node_modules/sharp ]; then
  cd /opt/dmx-line-report && npm install --omit=dev --no-audit --no-fund
fi
systemctl daemon-reload
systemctl disable --now dmx-line-report.timer 2>/dev/null || true
systemctl enable dmx-line-report.service
systemctl restart dmx-line-report.service
sleep 2
systemctl is-active dmx-line-report.service
journalctl -u dmx-line-report.service -n 8 --no-pager
'@
$remoteScript = $remoteScript -replace "`r`n", "`n"
$remoteScript | & ssh @sshOptions $Server "tr -d '\r' | bash -s"
if ($LASTEXITCODE -ne 0) { throw 'Cap nhat VPS that bai.' }

Write-Output '3/3 HOAN TAT! Bot VPS dang chay daemon 10 giay.'
