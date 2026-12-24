$ErrorActionPreference = "Stop"
$env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"
$env:ANDROID_HOME = "$env:LOCALAPPDATA\Android\Sdk"
$gradle = Get-ChildItem "$env:USERPROFILE\.gradle\wrapper\dists" -Recurse -Filter "gradle.bat" | Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
if (-not $gradle) { throw "Khong tim thay gradle.bat trong $env:USERPROFILE\.gradle\wrapper\dists" }

Set-Location $PSScriptRoot
& $gradle testDebugUnitTest assembleRelease
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

New-Item -ItemType Directory -Force -Path "$PSScriptRoot\release" | Out-Null
$src = "$PSScriptRoot\app\build\outputs\apk\release\app-release.apk"
$dst = "$PSScriptRoot\release\DMXHub-v4.1.0.apk"
Copy-Item -Path $src -Destination $dst -Force
$mb = (Get-Item $dst).Length / 1MB
Write-Host ("`n✅ Xuat APK thanh cong: {0} ({1:N2} MB)" -f $dst, $mb) -ForegroundColor Green
