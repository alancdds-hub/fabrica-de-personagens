# Instala o importador V-Sekai godot-vrm (licença MIT) em addons\ deste projeto.
# Versão presa a um commit testado no Godot 4.7.2. addons\vrm e addons\Godot-MToon-Shader ficam fora do git.
#   powershell -ExecutionPolicy Bypass -File ferramentas\godot\instalar_importador.ps1
#   -Destino "D:\OutroProjeto"   instala em outro projeto do Godot
param([string]$Destino = "")

$ErrorActionPreference = "Stop"
$Commit = "e15199f980064028bfa4fbee5e70dddb82dd55c3"
$Raiz = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if ($Destino -eq "") { $Destino = $Raiz }

$Temp = Join-Path $env:TEMP ("godot-vrm-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $Temp | Out-Null
try {
    $Zip = Join-Path $Temp "godot-vrm.zip"
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -UseBasicParsing -Uri "https://github.com/V-Sekai/godot-vrm/archive/$Commit.zip" -OutFile $Zip
    Expand-Archive -Path $Zip -DestinationPath $Temp
    $Origem = Join-Path $Temp "godot-vrm-$Commit\addons"
    New-Item -ItemType Directory -Force -Path (Join-Path $Destino "addons") | Out-Null
    foreach ($Pasta in @("vrm", "Godot-MToon-Shader")) {
        $Alvo = Join-Path $Destino "addons\$Pasta"
        if (Test-Path $Alvo) {
            Write-Host "Ja existe, nao mexi: $Alvo (apague a pasta para reinstalar)"
        } else {
            Copy-Item -Recurse -Path (Join-Path $Origem $Pasta) -Destination $Alvo
            Write-Host "Instalado: $Alvo"
        }
    }
} finally {
    Remove-Item -Recurse -Force $Temp
}

# A pasta de arte fica fora do git: o Godot nao pode importar os .vrm dela.
if ($Destino -eq $Raiz -and (Test-Path (Join-Path $Raiz "personagens"))) {
    $Marca = Join-Path $Raiz "personagens\.gdignore"
    if (-not (Test-Path $Marca)) { New-Item -ItemType File -Path $Marca | Out-Null }
}
Write-Host "Pronto."
