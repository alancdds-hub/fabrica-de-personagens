# Instala o Blender 4.5 LTS portátil (sem administrador) e o add-on VRM.
# Uso:  powershell -ExecutionPolicy Bypass -File ferramentas\blender\instalar_blender.ps1
# Fica em %LOCALAPPDATA%\Programs\Blender\blender-<versão>-windows-x64\ (o separar.py acha sozinho).
$ErrorActionPreference = "Stop"
$versao = "4.5.18"
$pasta = Join-Path $env:LOCALAPPDATA "Programs\Blender"
$exe = Join-Path $pasta "blender-$versao-windows-x64\blender.exe"

if (-not (Test-Path $exe)) {
    New-Item -ItemType Directory -Force $pasta | Out-Null
    $zip = Join-Path $pasta "blender.zip"
    $url = "https://download.blender.org/release/Blender4.5/blender-$versao-windows-x64.zip"
    Write-Host "Baixando $url (~400 MB)..."
    Invoke-WebRequest $url -OutFile $zip
    $esperado = ((Invoke-WebRequest "https://download.blender.org/release/Blender4.5/blender-$versao.sha256").Content -split "`n" |
        Where-Object { $_ -match "windows-x64.zip" }) -split "\s+" | Select-Object -First 1
    $hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
    if ($hash -ne $esperado) { throw "Download corrompido (sha256 $hash, esperado $esperado)" }
    Expand-Archive $zip -DestinationPath $pasta
    Remove-Item $zip
}
Write-Host "Blender: $exe"
& $exe -b --online-mode --command extension sync
& $exe -b --online-mode --command extension install --enable vrm
& $exe -b --command extension list | Select-String "vrm \["
