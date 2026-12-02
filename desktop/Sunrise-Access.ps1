# Acesso direto no painel. A senha nao e gravada em disco nem no log do Sunrise.
. (Join-Path $PSScriptRoot 'Sunrise-License.ps1')
$script:SunriseAuthUrl = 'https://sunrise-auth-alpha.vercel.app'
function Get-SunriseAuthPath { return (Join-Path $env:LOCALAPPDATA 'SunriseTweaks-Auth\license.dat') }
function Save-SunriseAccessToken([string]$Token) {
    if ($Token -notmatch '^[a-f0-9]{48}$') { throw 'Resposta de autenticacao invalida.' }
    Add-Type -AssemblyName System.Security
    $file = Get-SunriseAuthPath
    $dir = Split-Path $file
    if (-not (Test-Path -LiteralPath $dir)) { [void](New-Item -ItemType Directory -Path $dir) }
    if ((Get-Item -LiteralPath $dir).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Pasta de autenticacao nao pode ser um link.' }
    $entropy = [Text.Encoding]::UTF8.GetBytes('SUNRISE-TWEAKS-AUTH-v1')
    $bytes = [Security.Cryptography.ProtectedData]::Protect([Text.Encoding]::UTF8.GetBytes($Token),$entropy,[Security.Cryptography.DataProtectionScope]::CurrentUser)
    [IO.File]::WriteAllBytes($file,$bytes)
}
function Read-SunriseAccessToken {
    Add-Type -AssemblyName System.Security
    $entropy = [Text.Encoding]::UTF8.GetBytes('SUNRISE-TWEAKS-AUTH-v1')
    return [Text.Encoding]::UTF8.GetString([Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes((Get-SunriseAuthPath)),$entropy,[Security.Cryptography.DataProtectionScope]::CurrentUser))
}
function Invoke-SunriseAccountRequest([string]$Action) {
    $login = (Read-Host $(if($Action -eq 'register'){'Seu e-mail'}else{'E-mail ou usuario'})).Trim()
    $secure = Read-Host 'Senha (oculta)' -AsSecureString
    $pointer = [IntPtr]::Zero
    $plain = $null; $json = $null
    try {
        $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
        $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
        $json = @{login=$login;password=$plain;fingerprint=(Get-SunriseFingerprint)} | ConvertTo-Json -Compress
        try { return Invoke-RestMethod -Uri ($script:SunriseAuthUrl+'/api/desktop/'+$Action) -Method Post -ContentType 'application/json' -Body $json -TimeoutSec 25 -ErrorAction Stop }
        catch {
            $message = 'Nao foi possivel acessar. Confira sua conexao e a configuracao do servidor.'
            if ($_.ErrorDetails -and $_.ErrorDetails.Message) {
                try { $details=$_.ErrorDetails.Message|ConvertFrom-Json; if($details.error){$message=[string]$details.error} } catch { }
            }
            throw $message
        }
    } finally {
        if ($pointer -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer) }
        $plain=$null; $json=$null; $secure.Dispose()
    }
}
function Assert-SunriseAccess {
    if (Test-Path -LiteralPath (Get-SunriseAuthPath)) {
        try { Assert-SunriseLicense; return } catch { Write-Host 'A sessao salva nao foi validada. Entre novamente ou procure o suporte.' -ForegroundColor Yellow }
    }
    while ($true) {
        Clear-Host
        Write-Host '  SUNRISE TWEAKS / ACESSO' -ForegroundColor Yellow
        Write-Host '  [1] Entrar com minha conta'
        Write-Host '  [2] Criar uma conta'
        Write-Host '  [3] Abrir minha conta / resgatar key no site'
        Write-Host '  [4] Discord / suporte'
        Write-Host '  [0] Sair'
        Write-Host '  Uma licenca ativa e necessaria para abrir os ajustes.'
        try {
            switch (Read-Host 'Opcao') {
                '1' { $r=Invoke-SunriseAccountRequest 'login'; Save-SunriseAccessToken $r.token; Assert-SunriseLicense; return }
                '2' { $r=Invoke-SunriseAccountRequest 'register'; Write-Host $r.message -ForegroundColor Green }
                '3' { Start-Process ($script:SunriseAuthUrl+'/painel') }
                '4' { Start-Process 'https://discord.gg/e62xhmZXgk' }
                '0' { exit 0 }
                default { Write-Host 'Opcao invalida.' }
            }
        } catch { Write-Host $_.Exception.Message -ForegroundColor Red }
        [void](Read-Host 'Enter para continuar')
    }
}
function Show-SunriseAnnouncements {
    try {
        $json=@{token=(Read-SunriseAccessToken);fingerprint=(Get-SunriseFingerprint)}|ConvertTo-Json -Compress
        $r=Invoke-RestMethod -Uri ($script:SunriseAuthUrl+'/api/device/announcements') -Method Post -ContentType 'application/json' -Body $json -TimeoutSec 20 -ErrorAction Stop
        if (@($r.announcements).Count -eq 0) { Write-Host 'Nenhum comunicado publicado.';return }
        foreach ($item in $r.announcements) {
            # Remove controles do terminal; texto publicado nunca vira comando.
            $title=([string]$item.title)-replace '[\x00-\x1F\x7F-\x9F]',' '
            $body=([string]$item.body)-replace '[\x00-\x08\x0B-\x1F\x7F-\x9F]',' '
            Write-Host "`n$title" -ForegroundColor Yellow
            Write-Host $body
        }
    } catch { Write-Host 'Mural indisponivel. Confira a conexao e as configuracoes do servidor.' -ForegroundColor Yellow }
}
function Show-SunriseAccount {
    Write-Host '[1] Abrir minha conta / keys no site'
    Write-Host '[2] Sair da conta e fechar o Sunrise'
    Write-Host '[0] Voltar'
    switch (Read-Host 'Opcao') {
        '1' { Start-Process ($script:SunriseAuthUrl+'/painel') }
        '2' {
            if ((Read-Host 'Digite SAIR para invalidar esta sessao e fechar') -cne 'SAIR') { return }
            $json=@{token=(Read-SunriseAccessToken);fingerprint=(Get-SunriseFingerprint)}|ConvertTo-Json -Compress
            $r=Invoke-RestMethod -Uri ($script:SunriseAuthUrl+'/api/device/disconnect') -Method Post -ContentType 'application/json' -Body $json -TimeoutSec 20 -ErrorAction Stop
            if (-not $r.ok) { throw 'Nao foi possivel encerrar a sessao.' }
            Remove-Item -LiteralPath (Get-SunriseAuthPath) -Force
            exit 0
        }
    }
}
