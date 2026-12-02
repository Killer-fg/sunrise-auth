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

function Assert-SunriseLicense {
    $json=@{token=(Read-SunriseAccessToken);fingerprint=(Get-SunriseFingerprint)}|ConvertTo-Json -Compress
    try { $r=Invoke-RestMethod -Uri ($script:SunriseAuthUrl+'/api/device/validate') -Method Post -ContentType 'application/json' -Body $json -TimeoutSec 20 -ErrorAction Stop; if($r.valid -ne $true){throw 'Acesso invalido.'} }
    catch { throw 'Licenca nao validada. Confira a internet, a validade da key ou fale com o suporte.' }
}
function Assert-SunriseAccess {
    if(Test-Path -LiteralPath (Get-SunriseAuthPath)){try{Assert-SunriseLicense;return}catch{Write-Host 'A ativacao salva nao foi validada.' -ForegroundColor Yellow}}
    while($true){
        Clear-Host
        Write-Host '  S U N R I S E / ATIVACAO' -ForegroundColor Yellow
        Write-Host '  [1] Ativar com minha key'
        Write-Host '  [2] Discord / obter key / suporte'
        Write-Host '  [0] Sair'
        Write-Host '  Sem cadastro. Sua key fica vinculada a este PC e usuario Windows.'
        switch(Read-Host 'Opcao'){
            '1' {
                $key=(Read-Host 'Cole sua key Sunrise').Trim().ToUpperInvariant()
                if($key -notmatch '^SUNRISE-(?:[A-F0-9]{8}-){4}[A-F0-9]{8}$'){Write-Host 'Formato da key invalido.' -ForegroundColor Red;[void](Read-Host 'Enter');continue}
                try{
                    $json=@{key=$key;fingerprint=(Get-SunriseFingerprint)}|ConvertTo-Json -Compress
                    $r=Invoke-RestMethod -Uri ($script:SunriseAuthUrl+'/api/device/key') -Method Post -ContentType 'application/json' -Body $json -TimeoutSec 25 -ErrorAction Stop
                    Save-SunriseAccessToken $r.token
                    Assert-SunriseLicense
                    return
                }catch{
                    $message='Ativacao nao concluida. Confira a key, a conexao e a configuracao do servidor.'
                    if($_.ErrorDetails -and $_.ErrorDetails.Message){try{$details=$_.ErrorDetails.Message|ConvertFrom-Json;if($details.error){$message=[string]$details.error}}catch{}}
                    Write-Host $message -ForegroundColor Red
                    [void](Read-Host 'Enter para continuar')
                }finally{$key=$null;$json=$null}
            }
            '2' {Start-Process 'https://discord.gg/e62xhmZXgk'}
            '0' {exit 0}
        }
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
    Write-Host '  MINHA LICENCA' -ForegroundColor Yellow
    try{
        $json=@{token=(Read-SunriseAccessToken);fingerprint=(Get-SunriseFingerprint)}|ConvertTo-Json -Compress
        $r=Invoke-RestMethod -Uri ($script:SunriseAuthUrl+'/api/device/validate') -Method Post -ContentType 'application/json' -Body $json -TimeoutSec 20 -ErrorAction Stop
        if($r.valid){Write-Host '  Licenca ativa neste PC.' -ForegroundColor Green;if($r.expires_at){Write-Host ('  Expira em: '+$r.expires_at)}else{Write-Host '  Sem expiracao.'}}else{Write-Host '  Licenca indisponivel.'}
    }catch{Write-Host '  Nao foi possivel consultar a licenca.' -ForegroundColor Yellow}
    Write-Host '  Para trocar de PC, procure o administrador no Discord.'
}
