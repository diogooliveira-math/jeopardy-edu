# Jeopardy-Start.ps1
# Arranca o servidor Jeopardy em WSL e tenta configurar port forwarding.
# Se não tiver permissão de admin, usa o IP WSL directamente.

param([string]$Port = "7777")

# Matar processo WSL anterior na porta
$killCmd = "bash -c ""fuser -k ${Port}/tcp 2>/dev/null; sleep 1"""
Start-Process -FilePath "wsl.exe" -ArgumentList $killCmd -WindowStyle Hidden -Wait

# Obter IP actual do WSL
$wslIp = (wsl.exe bash -c "ip addr show eth0 | grep 'inet ' | awk '{print `$2}' | cut -d/ -f1").Trim()

# Tentar configurar port forwarding (requer admin — falha silenciosamente se não tiver)
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]"Administrator")
if ($isAdmin) {
    netsh interface portproxy delete v4tov4 listenport=$Port listenaddress=127.0.0.1 2>$null | Out-Null
    netsh interface portproxy add v4tov4 listenport=$Port listenaddress=127.0.0.1 connectport=$Port connectaddress=$wslIp | Out-Null
    $accessUrl = "http://localhost:$Port"
    Write-Host "Port forwarding OK: localhost:$Port -> ${wslIp}:$Port"
} else {
    $accessUrl = "http://${wslIp}:$Port"
    Write-Host "Sem admin — a usar IP WSL directamente: $accessUrl"
}

# Arrancar servidor
$wslCmd = "bash -c ""cd /mnt/c/Users/diogo/knowledge-graph && bb jeopardy.bb --port $Port > /tmp/jeopardy.log 2>&1"""
$p = Start-Process -FilePath "wsl.exe" -ArgumentList $wslCmd -WindowStyle Hidden -PassThru

# Escrever o URL de acesso para o .bat ler
$accessUrl | Out-File -FilePath "$env:TEMP\jeopardy_url.txt" -Encoding ascii

Write-Host "Servidor iniciado (PID: $($p.Id)) — $accessUrl"
