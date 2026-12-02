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
