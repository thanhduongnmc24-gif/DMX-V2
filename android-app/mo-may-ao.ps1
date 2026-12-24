$ErrorActionPreference = "Stop"
$emu = "$env:LOCALAPPDATA\Android\Sdk\emulator\emulator.exe"
$ini = "$env:USERPROFILE\.android\avd\Pixel_9_Pro_API35.avd\emulator-user.ini"
[System.IO.File]::WriteAllText($ini, "window.x = 120`nwindow.y = 40`nposture = 0`n", (New-Object System.Text.UTF8Encoding($false)))
Start-Process -FilePath $emu -ArgumentList @("-avd", "Pixel_9_Pro_API35", "-gpu", "auto", "-no-boot-anim", "-no-snapshot-load")
