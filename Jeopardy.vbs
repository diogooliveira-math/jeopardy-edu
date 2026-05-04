Set objShell = CreateObject("WScript.Shell")
Set objFSO = CreateObject("Scripting.FileSystemObject")

' Matar processo anterior na porta 7777
objShell.Run "cmd /c for /f ""tokens=5"" %p in ('netstat -ano ^| findstr "":7777 ""') do taskkill /PID %p /F", 0, True

' Arrancar servidor WSL completamente desacoplado (janela oculta, não bloqueia)
objShell.Run "wsl.exe bash -c ""cd /mnt/c/Users/diogo/knowledge-graph && nohup bb jeopardy.bb --port 7777 > /tmp/jeopardy.log 2>&1 &""", 0, True

' Esperar o servidor ficar pronto (máx 20s)
Dim tries, ready
tries = 0
ready = False
Do While tries < 20 And Not ready
    WScript.Sleep 1000
    tries = tries + 1
    Dim result
    result = objShell.Run("powershell -Command ""try { Invoke-WebRequest -Uri http://localhost:7777 -TimeoutSec 1 -UseBasicParsing -ErrorAction Stop; exit 0 } catch { exit 1 }""", 0, True)
    If result = 0 Then ready = True
Loop

If Not ready Then
    MsgBox "Servidor demorou a arrancar. Verifica /tmp/jeopardy.log no WSL.", 48, "Jeopardy"
End If

' Abrir browser
objShell.Run "http://localhost:7777"
