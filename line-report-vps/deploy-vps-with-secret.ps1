param(
    [string]$Server = $env:DMX_VPS_SERVER,
    [string]$Port = $(if ($env:DMX_VPS_PORT) { $env:DMX_VPS_PORT } else { '22' }),
    [string]$SshKey = $(if ($env:DMX_VPS_SSH_KEY) { $env:DMX_VPS_SSH_KEY } else { (Join-Path $env:USERPROFILE '.ssh\linebot_bkns_ed25519_v3') })
)

$ErrorActionPreference = 'Stop'

if (-not $Server) {
    $Server = Read-Host 'Nhap dia chi SSH VPS (VD: root@1.2.3.4)'
}
if (-not (Test-Path -LiteralPath $SshKey -PathType Leaf)) {
    throw "SSH key missing: $SshKey"
}

$apiFile = Join-Path $PSScriptRoot 'src\api.mjs'
$schedulerFile = Join-Path $PSScriptRoot 'src\scheduler.mjs'
$serviceFile = Join-Path $PSScriptRoot 'systemd\dmx-line-report.service'

& node --check $apiFile
if ($LASTEXITCODE -ne 0) { throw 'api.mjs syntax check failed.' }
& node --check $schedulerFile
if ($LASTEXITCODE -ne 0) { throw 'scheduler.mjs syntax check failed.' }

$secureKey = Read-Host 'Dan khoa Supabase SECRET key (bat dau bang sb_secret_...) cho VPS (an ky tu)' -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureKey)
try {
    $plainKey = [Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr).Trim()
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
}

if (-not $plainKey -or $plainKey.Length -lt 20) {
    throw 'Khoa SUPABASE_SECRET_KEY khong hop le (qua ngan hoac trong).'
}
if ($plainKey.StartsWith('sb_publishable_')) {
    throw 'NHAM LOAI KHOA! Ban vua dan khoa cong khai (sb_publishable_...). Hay keo xuong muc "Secret keys" tren Supabase va copy khoa bat dau bang "sb_secret_..."!'
}
if (-not ($plainKey.StartsWith('sb_secret_') -or $plainKey.StartsWith('eyJ'))) {
    throw 'Khoa khong dung dinh dang Supabase Secret (phai bat dau bang sb_secret_...).'
}

$sshOptions = @('-o', 'BatchMode=yes', '-o', 'ConnectTimeout=10', '-o', 'StrictHostKeyChecking=yes', '-i', $SshKey, '-p', $Port)
$scpOptions = @('-o', 'BatchMode=yes', '-o', 'ConnectTimeout=10', '-o', 'StrictHostKeyChecking=yes', '-i', $SshKey, '-P', $Port)

Write-Output '1/3 Dang tai api.mjs, scheduler.mjs va systemd service len VPS...'
& scp @scpOptions $apiFile "$($Server):/tmp/dmx-api.mjs"
if ($LASTEXITCODE -ne 0) { throw 'Upload api.mjs that bai.' }
& scp @scpOptions $schedulerFile "$($Server):/tmp/dmx-scheduler.mjs"
if ($LASTEXITCODE -ne 0) { throw 'Upload scheduler.mjs that bai.' }
& scp @scpOptions $serviceFile "$($Server):/tmp/dmx-line-report.service"
if ($LASTEXITCODE -ne 0) { throw 'Upload service file that bai.' }

Write-Output '2/3 Dang luu SUPABASE_SECRET_KEY vao /etc/dmx-line-report.env (chmod 600) va cai dat ma moi...'
$envBody = "SUPABASE_URL=https://isxrxeaxytyiydxiwvuc.supabase.co`nSUPABASE_SECRET_KEY=$plainKey`n"
$remoteScript = @'
set -e
umask 077
cat | tr -d '\r' > /etc/dmx-line-report.env
chmod 600 /etc/dmx-line-report.env
node --check /tmp/dmx-api.mjs
node --check /tmp/dmx-scheduler.mjs
mkdir -p /opt/dmx-line-report/backup-security
cp -p /opt/dmx-line-report/src/api.mjs /opt/dmx-line-report/backup-security/api.mjs.bak || true
cp -p /opt/dmx-line-report/src/scheduler.mjs /opt/dmx-line-report/backup-security/scheduler.mjs.bak || true
install -m 600 /tmp/dmx-api.mjs /opt/dmx-line-report/src/api.mjs
install -m 644 /tmp/dmx-scheduler.mjs /opt/dmx-line-report/src/scheduler.mjs
install -m 644 /tmp/dmx-line-report.service /etc/systemd/system/dmx-line-report.service
rm -f /tmp/dmx-api.mjs /tmp/dmx-scheduler.mjs /tmp/dmx-line-report.service
systemctl daemon-reload
systemctl restart dmx-line-report.timer
systemctl is-active dmx-line-report.timer
set -a
. /etc/dmx-line-report.env
set +a
node --input-type=module <<'NODE_EOF'
import { sbRest } from '/opt/dmx-line-report/src/api.mjs';
const rows = await sbRest('dmx_line_nhom', { query: { select: 'line_group_id', limit: '1' } });
console.log('SUPABASE_SMOKE_OK rows=' + (Array.isArray(rows) ? rows.length : 0));
NODE_EOF
'@
$remoteScript = $remoteScript -replace "`r`n", "`n"
$envBody | & ssh @sshOptions $Server $remoteScript
if ($LASTEXITCODE -ne 0) { throw 'Cap nhat VPS hoac smoke-test Supabase that bai.' }

Write-Output '3/3 HOAN TAT! VPS da chuyen sang SUPABASE_SECRET_KEY moi trong /etc/dmx-line-report.env va ket noi Supabase OK.'
