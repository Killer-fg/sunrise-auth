# Modulo de licenca. Nao altera configuracoes de desempenho do Windows.
# Configure a URL publica da sua Vercel, HTTPS, antes de distribuir.
$script:SunriseAuthUrl = 'https://sunrise-auth-alpha.vercel.app'

function Get-SunriseFingerprint {
    $machine = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Cryptography' -Name MachineGuid -ErrorAction Stop).MachineGuid
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes("Sunrise-v1|$machine|$sid")))).Replace('-','').ToLowerInvariant() }
    finally { $sha.Dispose() }
}
function Assert-SunriseLicense {
    $site = [uri]$script:SunriseAuthUrl
    if ($site.Scheme -ne 'https' -or $site.Host -eq 'SEU-SITE.vercel.app') { throw 'Configure a URL HTTPS real em Sunrise-License.ps1 antes de distribuir.' }
    Add-Type -AssemblyName System.Security
    $path = Join-Path $env:LOCALAPPDATA 'SunriseTweaks-Auth'
    $tokenFile = Join-Path $path 'license.dat'
    $fingerprint = Get-SunriseFingerprint
    $entropy = [Text.Encoding]::UTF8.GetBytes('SUNRISE-TWEAKS-AUTH-v1')
    if (Test-Path -LiteralPath $tokenFile) {
        try {
            $raw = [IO.File]::ReadAllBytes($tokenFile)
            $token = [Text.Encoding]::UTF8.GetString([Security.Cryptography.ProtectedData]::Unprotect($raw,$entropy,[Security.Cryptography.DataProtectionScope]::CurrentUser))
        } catch { throw 'Nao foi possivel ler a ativacao local. Procure o suporte; nao copie a licenca de outro usuario.' }
        try {
            $body = @{token=$token;fingerprint=$fingerprint} | ConvertTo-Json -Compress
            $response = Invoke-RestMethod -Uri ($site.AbsoluteUri.TrimEnd('/')+'/api/device/validate') -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 20 -ErrorAction Stop
            if ($response.valid -ne $true) { throw 'Licenca invalida.' }
            return
        } catch { throw 'Acesso nao validado. Confira a internet ou procure o suporte se a licenca estiver revogada/expirada. O otimizador nao sera iniciado.' }
    }
    Write-Host 'SUNRISE TWEAKS - ATIVACAO' -ForegroundColor Yellow
    Write-Host ('Entre em '+$site.AbsoluteUri.TrimEnd('/')+'/painel e gere um codigo para seu PC.')
    Write-Host 'O codigo vale por 5 minutos e pode ser usado uma vez.'
    $code = (Read-Host 'Cole o codigo de ativacao (Enter cancela)').Trim()
    if ($code -notmatch '^[a-f0-9]{48}$') { throw 'Codigo ausente ou em formato invalido.' }
    try {
        $body = @{code=$code;fingerprint=$fingerprint} | ConvertTo-Json -Compress
        $response = Invoke-RestMethod -Uri ($site.AbsoluteUri.TrimEnd('/')+'/api/device/activate') -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 20 -ErrorAction Stop
        if ($response.token -notmatch '^[a-f0-9]{48}$') { throw 'Resposta de ativacao invalida.' }
        if (-not (Test-Path -LiteralPath $path)) { [void](New-Item -ItemType Directory -Path $path) }
        if ((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Pasta de ativacao nao pode ser link.' }
        $protected = [Security.Cryptography.ProtectedData]::Protect([Text.Encoding]::UTF8.GetBytes($response.token),$entropy,[Security.Cryptography.DataProtectionScope]::CurrentUser)
        [IO.File]::WriteAllBytes($tokenFile,$protected)
        Write-Host 'PC ativado. Seu acesso foi confirmado.' -ForegroundColor Green
    } catch { throw 'Ativacao nao concluida. Se o codigo foi consumido, solicite liberar a troca de PC no suporte e gere outro codigo.' }
}
