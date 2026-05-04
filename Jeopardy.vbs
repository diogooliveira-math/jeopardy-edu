Set objShell = CreateObject("WScript.Shell")
Set objFSO = CreateObject("Scripting.FileSystemObject")

' Obter o diretorio onde este script esta
Dim ScriptDir, WslPath
ScriptDir = objFSO.GetParentFolderName(WScript.ScriptFullName)

' Converter para path WSL (assume Windows drive C:)
' Exemplo: C:\Users\username\jeopardy-edu -> /mnt/c/Users/username/jeopardy-edu
WslPath = Replace(ScriptDir, "\", "/")
WslPath = Replace(WslPath, "C:", "/mnt/c")
WslPath = Replace(WslPath, "D:", "/mnt/d")

' Verificar se jeopardy.bb existe
If Not objFSO.FileExists(ScriptDir & "\jeopardy.bb") Then
    MsgBox "jeopardy.bb nao encontrado em " & ScriptDir & vbCrLf & vbCrLf & "Este script deve estar na mesma pasta que jeopardy.bb", 16, "Jeopardy"
    WScript.Quit 1
End If

' Matar processo anterior na porta 7777
objShell.Run "cmd /c for /f ""tokens=5"" %p in ('netstat -ano ^| findstr "":7777 ""') do taskkill /PID %p /F", 0, True

' Arrancar servidor WSL usando o path descoberto automaticamente
Dim wslCmd
wslCmd = "wsl.exe bash -c ""cd '" & WslPath & "' && nohup bb jeopardy.bb --port 7777 > /tmp/jeopardy.log 2>&1 &"""
objShell.Run wslCmd, 0, True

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
