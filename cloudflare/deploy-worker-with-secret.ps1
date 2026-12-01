$ErrorActionPreference = 'Stop'

$workerDir = $PSScriptRoot
$workerFile = Join-Path $workerDir 'dmx-line-bot.js'
$npxCmd = 'C:\Program Files\nodejs\npx.cmd'
if (-not (Test-Path -LiteralPath $npxCmd)) { $npxCmd = 'npx.cmd' }

& node --check $workerFile
if ($LASTEXITCODE -ne 0) { throw 'dmx-line-bot.js syntax check failed.' }

Write-Output '1/3 Kiem tra dang nhap Cloudflare Wrangler...'
& $npxCmd wrangler whoami 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Output 'Chua dang nhap Cloudflare CLI -> mo trinh duyet dang nhap Cloudflare...'
    & $npxCmd wrangler login
    if ($LASTEXITCODE -ne 0) { throw 'Dang nhap Cloudflare that bai.' }
}

$secureKey = Read-Host 'Dan khoa Supabase Secret moi (sb_secret_...) cho Cloudflare Worker (an ky tu)' -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureKey)
try {
    $plainKey = [Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr).Trim()
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
}

if (-not $plainKey -or $plainKey.Length -lt 20) {
    throw 'Khoa SUPABASE_SECRET_KEY khong hop le.'
}

Push-Location $workerDir
try {
    Write-Output '2/3 Dang nap secret SUPABASE_SECRET_KEY len Cloudflare Worker dmx-line-bot...'
    $plainKey | & $npxCmd wrangler secret put SUPABASE_SECRET_KEY
    if ($LASTEXITCODE -ne 0) { throw 'Nap secret SUPABASE_SECRET_KEY that bai.' }

    Write-Output '3/3 Dang deploy dmx-line-bot.js len Cloudflare Workers...'
    & $npxCmd wrangler deploy
    if ($LASTEXITCODE -ne 0) { throw 'Deploy Cloudflare Worker that bai.' }
} finally {
    Pop-Location
}

Write-Output 'HOAN TAT! Kiem tra /health:'
$health = Invoke-RestMethod -Uri 'https://dmx-line-bot.thanhduongnmc24.workers.dev/health' -Method Get
$health | ConvertTo-Json -Compress
