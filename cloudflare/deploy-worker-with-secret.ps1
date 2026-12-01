$ErrorActionPreference = 'Stop'

$workerDir = $PSScriptRoot
$workerFile = Join-Path $workerDir 'dmx-line-bot.js'
$npxCmd = 'C:\Program Files\nodejs\npx.cmd'
if (-not (Test-Path -LiteralPath $npxCmd)) { $npxCmd = 'npx.cmd' }

& node --check $workerFile
if ($LASTEXITCODE -ne 0) { throw 'dmx-line-bot.js syntax check failed.' }

Write-Output '1/3 Kiem tra dang nhap Cloudflare Wrangler...'
$whoamiOut = (& $npxCmd --yes wrangler whoami 2>&1) | Out-String
if ($LASTEXITCODE -ne 0 -or $whoamiOut -match 'not authenticated|Please run') {
    Write-Output 'Chua dang nhap Cloudflare CLI -> dang mo trinh duyet dang nhap Cloudflare (hay bam Allow)...'
    & $npxCmd --yes wrangler login
    if ($LASTEXITCODE -ne 0) { throw 'Dang nhap Cloudflare that bai.' }
    $whoamiAfter = (& $npxCmd --yes wrangler whoami 2>&1) | Out-String
    if ($whoamiAfter -match 'not authenticated') {
        throw 'Van chua xac thuc duoc Cloudflare Wrangler. Hay thu chay lai: npx.cmd wrangler login'
    }
}

$secureKey = Read-Host 'Dan khoa Supabase SECRET key (bat dau bang sb_secret_...) cho Cloudflare Worker (an ky tu)' -AsSecureString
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

Push-Location $workerDir
try {
    Write-Output '2/3 Dang nap secret SUPABASE_SECRET_KEY len Cloudflare Worker dmx-line-bot...'
    $plainKey | & $npxCmd --yes wrangler secret put SUPABASE_SECRET_KEY
    if ($LASTEXITCODE -ne 0) { throw 'Nap secret SUPABASE_SECRET_KEY that bai.' }

    Write-Output '3/3 Dang deploy dmx-line-bot.js len Cloudflare Workers...'
    & $npxCmd --yes wrangler deploy
    if ($LASTEXITCODE -ne 0) { throw 'Deploy Cloudflare Worker that bai.' }
} finally {
    Pop-Location
}

Write-Output 'HOAN TAT! Kiem tra /health:'
$health = Invoke-RestMethod -Uri 'https://dmx-line-bot.thanhduongnmc24.workers.dev/health' -Method Get
$health | ConvertTo-Json -Compress
