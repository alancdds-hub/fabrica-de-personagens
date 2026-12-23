# Testa o registro de queda com execuções de verdade do Godot (fecha limpo, cai, duas ao mesmo tempo).
#   powershell -ExecutionPolicy Bypass -File testes\testar_log.ps1 -Godot "C:\...\Godot_v4.7.2-stable_win64_console.exe"
param([Parameter(Mandatory = $true)][string]$Godot)
$Raiz = Split-Path -Parent $PSScriptRoot
$Pasta = Join-Path $env:TEMP ("fabrica_log_" + [guid]::NewGuid().ToString("N"))
$script:Falhas = 0

function Get-Comando([string]$Modo) { "--headless --path `"$Raiz`" --script testes/testar_log.gd -- `"$Pasta`" $Modo" }
function Invoke-Modo([string]$Modo) {
    $Saida = Join-Path $env:TEMP "fabrica_log_saida.txt"
    Start-Process -FilePath $Godot -ArgumentList (Get-Comando $Modo) -Wait -NoNewWindow -RedirectStandardOutput $Saida -RedirectStandardError "$Saida.err"
    Get-Content $Saida -Raw
}
function Test-Caso([bool]$Certo, [string]$Texto) {
    if ($Certo) { Write-Host "ok      $Texto" } else { Write-Host "FALHOU  $Texto"; $script:Falhas++ }
}
function Get-Relatorios { @(Get-ChildItem (Join-Path $Pasta "relatorios") -ErrorAction SilentlyContinue) }

try {
    Test-Caso ((Invoke-Modo "limpo") -match "NOVOS=0") "primeira execucao sem relatorio"
    Test-Caso ((Invoke-Modo "limpo") -match "NOVOS=0") "depois de fechar limpo, sem relatorio"
    Invoke-Modo "cair" | Out-Null
    Test-Caso ((Get-Relatorios).Count -eq 0) "a queda so vira relatorio na abertura seguinte"
    Test-Caso ((Invoke-Modo "limpo") -match "NOVOS=1") "depois da queda, um relatorio"
    $R = Get-Relatorios
    Test-Caso ($R.Count -eq 1 -and (Get-Content $R[0].FullName -Raw) -match "ultima linha antes da queda") "o relatorio tem a ultima linha"
    Test-Caso ((Invoke-Modo "limpo") -match "NOVOS=0") "a mesma queda nao e relatada duas vezes"
    $Outro = Start-Process -FilePath $Godot -ArgumentList (Get-Comando "esperar") -PassThru -WindowStyle Hidden
    Start-Sleep -Seconds 3
    Test-Caso ((Invoke-Modo "limpo") -match "NOVOS=0") "outra execucao ainda aberta nao conta como queda"
    $Outro.WaitForExit()
    Test-Caso ((Invoke-Modo "limpo") -match "NOVOS=0") "e ela tambem fechou limpo"
    if ((Invoke-Modo "medir") -match "US_POR_LINHA=([\d.]+)") { Write-Host "custo   $($Matches[1]) microssegundos por linha impressa" }
} finally {
    if (Test-Path $Pasta) { Remove-Item -Recurse -Force $Pasta }
}
Write-Host "RESULTADO: $script:Falhas falhas"
exit $script:Falhas
