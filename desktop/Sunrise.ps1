#requires -Version 5.1
# SUNRISE TWEAKS 1.4 -- Windows 10/11. Script interativo: nao importe como modulo.
# Inicie pelo CMD incluido. Alteracoes exigem selecao e confirmacao no menu.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
. (Join-Path $PSScriptRoot 'Sunrise-Access.ps1')
Assert-SunriseAccess
$script:Root = $PSScriptRoot
$script:Data = Join-Path $script:Root 'dados'
$script:StatePath = Join-Path $script:Data 'configuracoes.json'
$script:LogPath = Join-Path $script:Data 'sunrise.log'
$script:PowerExe = Join-Path $env:SystemRoot 'System32\powercfg.exe'
$script:Discord = 'https://discord.gg/e62xhmZXgk'
$script:LogoRows = @()
$script:Catalog = @{
    Transparency = @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name='EnableTransparency'; Value=0; Kind='DWord' }
    Capture = @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name='AppCaptureEnabled'; Value=0; Kind='DWord' }
    DVR = @{ Path='HKCU:\System\GameConfigStore'; Name='GameDVR_Enabled'; Value=0; Kind='DWord' }
    MouseSpeed = @{ Path='HKCU:\Control Panel\Mouse'; Name='MouseSpeed'; Value='0'; Kind='String' }
    MouseThreshold1 = @{ Path='HKCU:\Control Panel\Mouse'; Name='MouseThreshold1'; Value='0'; Kind='String' }
    MouseThreshold2 = @{ Path='HKCU:\Control Panel\Mouse'; Name='MouseThreshold2'; Value='0'; Kind='String' }
    Extensions = @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name='HideFileExt'; Value=0; Kind='DWord' }
    Suggestions = @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SubscribedContent-338388Enabled'; Value=0; Kind='DWord' }
    SilentApps = @{ Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name='SilentInstalledAppsEnabled'; Value=0; Kind='DWord' }
    GameMode = @{ Path='HKCU:\Software\Microsoft\GameBar'; Name='AutoGameModeEnabled'; Value=1; Kind='DWord' }
}

function Say([string]$Message) { Write-Host "  $Message" -ForegroundColor Gray }
function Good([string]$Message) { Write-Host "  $Message" -ForegroundColor Green }
function Warn([string]$Message) { Write-Host "  $Message" -ForegroundColor Yellow }
function Wait-Menu { Write-Host ''; [void](Read-Host '  Enter para voltar') }
function Confirm-Action([string]$Message, [string]$RestartNotice = 'Reinicio: nao previsto para esta operacao.') {
    Write-Host ''; Warn $Message
    Say $RestartNotice
    Say 'Protecao obrigatoria: um ponto NOVO e verificado antes desta operacao.'
    Say 'Se o Windows nao criar o ponto, a operacao sera bloqueada.'
    Say 'Ponto de restauracao nao substitui backup pessoal nem garante reversao de tudo.'
    if ((Read-Host '  Digite SIM para proteger e executar, ou Enter para cancelar') -cne 'SIM') { return $false }
    Assert-SunriseLicense
    New-VerifiedRestorePoint $Message
    return $true
}
function New-VerifiedRestorePoint([string]$Context) {
    if (-not (Require-Admin)) { throw 'Acao bloqueada: abra como administrador para criar o ponto obrigatorio.' }
    $description = 'SUNRISE TWEAKS - ' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,8)
    Say 'Criando ponto de restauracao... Aguarde; nenhum ajuste foi iniciado.'
    try {
        $before = @(Get-ComputerRestorePoint -ErrorAction Stop | ForEach-Object { [long]$_.SequenceNumber })
        Checkpoint-Computer -Description $description -RestorePointType MODIFY_SETTINGS -ErrorAction Stop -WarningAction Stop
        $created = @(Get-ComputerRestorePoint -ErrorAction Stop | Where-Object {
            $_.Description -eq $description -and [long]$_.SequenceNumber -notin $before
        })
        if ($created.Count -ne 1) { throw 'Nao foi encontrado exatamente um ponto novo com a identificacao desta operacao.' }
        $record = [pscustomobject]@{ Description=$description; SequenceNumber=$created[0].SequenceNumber; Operation=$Context; Date=(Get-Date).ToString('o') }
        Save-Json $record (Join-Path $script:Data ('ponto-' + [guid]::NewGuid().ToString('N') + '.json'))
        Log "PONTO VERIFICADO $($record.SequenceNumber) | $Context"
        Good "Ponto confirmado: $($record.SequenceNumber). Operacao liberada."
    } catch {
        Warn 'ALTERACAO BLOQUEADA: nao foi possivel confirmar um ponto de restauracao novo.'
        Warn 'Confira Protecao do Sistema em R > 2. O Windows pode limitar criacoes em 24 horas.'
        Warn 'Nenhum ajuste desta operacao foi iniciado. Nenhum limite do Windows foi alterado.'
        throw
    }
}
function Log([string]$Message) {
    Add-Content -LiteralPath $script:LogPath -Value ('{0:yyyy-MM-dd HH:mm:ss} {1}' -f (Get-Date), $Message) -Encoding UTF8
}
function Save-Json($Object, [string]$Path) {
    $temporary = $Path + '.new'
    $Object | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $temporary -Encoding UTF8
    Move-Item -LiteralPath $temporary -Destination $Path -Force
}
function Load-State {
    if (Test-Path -LiteralPath $script:StatePath) {
        $s = Get-Content -LiteralPath $script:StatePath -Raw | ConvertFrom-Json
        if ($s.Version -ne 1) { throw 'Formato de backup desconhecido. Preserve a pasta dados.' }
        if ($s.UserSid -ne $script:Sid) { throw 'Este backup pertence a outro usuario do Windows.' }
        return $s
    }
    return [pscustomobject]@{ Version=1; UserSid=$script:Sid; Registry=@(); Power=$null }
}
function Save-State { Save-Json $script:State $script:StatePath }
function Is-Admin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    return ([Security.Principal.WindowsPrincipal]::new($identity)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Require-Admin {
    if (-not (Is-Admin)) {
        Warn 'Esta operacao exige administrador. Feche e abra Iniciar Sunrise.cmd como administrador.'
        Warn 'Use a mesma conta do Windows para preservar o backup do usuario.'
        return $false
    }
    return $true
}
function Native([string]$Exe, [string[]]$Arguments) {
    $result = @(& $Exe @Arguments 2>&1)
    $code = $LASTEXITCODE
    foreach ($line in $result) { Say ([string]$line) }
    Log ("COMANDO $Exe $($Arguments -join ' ') | codigo=$code")
    if ($code -eq 3010) { Warn 'O Windows informou que e necessario reiniciar. Salve seus arquivos e reinicie manualmente.'; return }
    if ($code -ne 0) { throw "O comando retornou codigo $code. Veja o resultado acima." }
}
function Power-Text([string[]]$Arguments) {
    $result = @(& $script:PowerExe @Arguments 2>&1)
    if ($LASTEXITCODE -ne 0) { throw ($result -join [Environment]::NewLine) }
    return ($result -join [Environment]::NewLine)
}
function Active-Plan {
    $result = Power-Text @('/getactivescheme')
    $m = [regex]::Match($result, '[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}')
    if (-not $m.Success) { throw 'Nao foi possivel identificar o plano de energia.' }
    return $m.Value
}
function Valid-Guid([string]$Value) { return ($Value -match '^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$') }
function Ensure-Plan {
    if ($null -eq $script:State.Power) {
        $original = Active-Plan
        $created = [guid]::NewGuid().ToString()
        $script:State.Power = [pscustomobject]@{ Original=$original; Created=$created }
        Save-State # O GUID e salvo antes de criar/ativar o plano.
    }
    $p = $script:State.Power
    if (-not (Valid-Guid $p.Original) -or -not (Valid-Guid $p.Created)) { throw 'Backup de energia invalido.' }
    $plans = Power-Text @('/list')
    if ($plans -notmatch [regex]::Escape($p.Created)) {
        Native $script:PowerExe @('/duplicatescheme', $p.Original, $p.Created)
        Native $script:PowerExe @('/changename', $p.Created, 'SUNRISE TWEAKS', 'Perfil personalizado - Sunrise Tweaks')
    }
    return $p.Created
}
function Registry-Changes([string[]]$Ids, [string]$Explanation, [string]$RestartNotice = 'Aplicacao: saia/entre na conta para interface e mouse; para Modo de Jogo/captura, feche e reabra o jogo.') {
    Say $Explanation
    $pending = @()
    foreach ($id in $Ids) {
        $item = $script:Catalog[$id]
        if ($null -eq $item) { throw 'Ajuste desconhecido.' }
        $same = $false
        if (Test-Path -LiteralPath $item.Path) {
            $key = Get-Item -LiteralPath $item.Path
            if ($key.GetValueNames() -contains $item.Name) {
                $same = ($key.GetValueKind($item.Name).ToString() -eq $item.Kind -and [string]$key.GetValue($item.Name) -eq [string]$item.Value)
            }
        }
        if ($same) { Say "$id ja tem o valor solicitado; nenhuma nova alteracao necessaria." }
        else { $pending += $id }
    }
    if ($pending.Count -eq 0) { Good 'Tudo ja configurado. Nenhum ponto ou ajuste foi necessario.'; return }
    $Ids = $pending
    Say 'O valor anterior de cada configuracao sera salvo antes da alteracao.'
    if (-not (Confirm-Action 'Aplicar somente os ajustes descritos acima?' $RestartNotice)) { return }
    foreach ($id in $Ids) {
        $item = $script:Catalog[$id]
        if ($null -eq $item) { throw 'Ajuste desconhecido.' }
        if (@($script:State.Registry | Where-Object { $_.Id -eq $id }).Count -eq 0) {
            $exists = $false; $value = $null; $kind = $item.Kind
            if (Test-Path -LiteralPath $item.Path) {
                $key = Get-Item -LiteralPath $item.Path
                if ($key.GetValueNames() -contains $item.Name) {
                    $exists = $true
                    $kind = $key.GetValueKind($item.Name).ToString()
                    if ($kind -notin @('String','DWord')) { throw "Tipo original inesperado em $id. Nada alterado neste valor." }
                    $value = $key.GetValue($item.Name)
                }
            }
            $entry = [pscustomobject]@{ Id=$id; Exists=$exists; Value=$value; Kind=$kind }
            $script:State.Registry = @($script:State.Registry) + $entry
            Save-State
        }
        if (-not (Test-Path -LiteralPath $item.Path)) { [void](New-Item -Path $item.Path -Force) }
        [void](New-ItemProperty -LiteralPath $item.Path -Name $item.Name -Value $item.Value -PropertyType $item.Kind -Force)
        Log "AJUSTE $id aplicado"
        Good "$id aplicado."
    }
    Warn 'Alguns ajustes so passam a valer ao sair e entrar na conta. O Sunrise nao reinicia o PC.'
}
function Restore-Settings {
    if (@($script:State.Registry).Count -eq 0 -and $null -eq $script:State.Power) { Say 'Nenhuma configuracao salva para restaurar.'; return }
    Say 'Restaura os valores originais registrados pelo Sunrise e o plano de energia anterior.'
    Say 'Apps removidos e manutencao de disco nao sao desfeitos aqui. Temporarios: menu 6.'
    if (-not (Confirm-Action 'Restaurar as configuracoes salvas?' 'Aplicacao: pode exigir sair/entrar na conta; feche e reabra os jogos.')) { return }
    foreach ($entry in @($script:State.Registry)) {
        try {
            $item = $script:Catalog[$entry.Id]
            if ($null -eq $item -or $entry.Kind -notin @('String','DWord')) { throw 'Entrada de backup invalida.' }
            if ($entry.Exists) {
                if (-not (Test-Path -LiteralPath $item.Path)) { [void](New-Item -Path $item.Path -Force) }
                $value = $entry.Value
                if ($entry.Kind -eq 'DWord') { $value = [int]$value }
                [void](New-ItemProperty -LiteralPath $item.Path -Name $item.Name -Value $value -PropertyType $entry.Kind -Force)
            } elseif (Test-Path -LiteralPath $item.Path) {
                Remove-ItemProperty -LiteralPath $item.Path -Name $item.Name -ErrorAction SilentlyContinue
                $key = Get-Item -LiteralPath $item.Path
                if ($key.GetValueNames() -contains $item.Name) { throw 'Nao foi possivel remover o valor criado.' }
            }
            $script:State.Registry = @($script:State.Registry | Where-Object { $_.Id -ne $entry.Id })
            Save-State
            Log "RESTAURADO $($entry.Id)"
            Good "$($entry.Id) restaurado."
        } catch { Warn "Falha ao restaurar $($entry.Id): $($_.Exception.Message). Backup mantido." }
    }
    if ($null -ne $script:State.Power) {
        $p = $script:State.Power
        if (-not (Valid-Guid $p.Original) -or -not (Valid-Guid $p.Created)) { throw 'Backup de energia invalido.' }
        Native $script:PowerExe @('/setactive', $p.Original)
        $plans = Power-Text @('/list')
        if ($plans -match [regex]::Escape($p.Created)) { Native $script:PowerExe @('/delete', $p.Created) }
        $script:State.Power = $null
        Save-State
        Good 'Plano original restaurado; copia Sunrise removida.'
    }
    Warn 'Saia e entre na conta para atualizar os ajustes de interface e mouse.'
}
function Open-Setting([string]$Uri) {
    if (-not (Confirm-Action 'Criar protecao antes de abrir configuracoes para alteracao manual?' 'Reinicio: depende da opcao escolhida no Windows; graficos exigem reabrir o jogo e agendamento de GPU pode exigir reiniciar o PC.')) { return }
    Start-Process $Uri
    Say 'Configuracoes abertas apos ponto verificado. A escolha dentro da janela e manual.'
    Say 'O Sunrise nao monitora alteracoes externas nem cria outro ponto a cada clique nessa janela.'
}
function Open-ProtectedTool([string]$File, [string[]]$ToolArguments = @()) {
    if (-not (Confirm-Action 'Criar protecao antes de abrir esta ferramenta do Windows?' 'Reinicio/login: depende da alteracao manual. Restauracao do Sistema reinicia o PC; mouse/efeitos podem exigir novo login.')) { return }
    if ($ToolArguments.Count -gt 0) { Start-Process $File -ArgumentList $ToolArguments }
    else { Start-Process $File }
}
function Initialize-Logo {
    # Apenas exibe a imagem fornecida. Sem geracao, download ou alteracao do PNG.
    if ([string]::IsNullOrEmpty($env:WT_SESSION)) { return }
    $logoPath = Join-Path $script:Root 'logo-sunrise.png'
    if (-not (Test-Path -LiteralPath $logoPath)) { return }
    $bitmap = $null
    try {
        Add-Type -AssemblyName System.Drawing
        $bitmap = [Drawing.Bitmap]::new($logoPath)
        $esc = [char]27
        for ($y=0; $y -lt 36; $y+=2) {
            $line = [Text.StringBuilder]::new()
            for ($x=0; $x -lt 36; $x++) {
                $pixelX = [math]::Min($bitmap.Width-1, [int][math]::Floor($x*$bitmap.Width/36))
                $a = $bitmap.GetPixel($pixelX, [int][math]::Floor($y*$bitmap.Height/36))
                $b = $bitmap.GetPixel($pixelX, [math]::Min($bitmap.Height-1, [int][math]::Floor(($y+1)*$bitmap.Height/36)))
                [void]$line.Append(('{0}[38;2;{1};{2};{3}m{0}[48;2;{4};{5};{6}m{7}' -f $esc,$a.R,$a.G,$a.B,$b.R,$b.G,$b.B,[char]0x2580))
            }
            [void]$line.Append(("{0}[0m" -f $esc))
            $script:LogoRows += $line.ToString()
        }
    } catch { $script:LogoRows = @() }
    finally { if ($null -ne $bitmap) { $bitmap.Dispose() } }
}
function Header([string]$Title) {
    Clear-Host
    Write-Host ''
    Write-Host '       \  |  /    SUNRISE TWEAKS' -ForegroundColor Yellow
    Write-Host '     --- /_\ ---  PERFORMANCE / CONTROL / RECOVERY' -ForegroundColor DarkYellow
    Write-Host '  ------------------------------------------------------------------------------' -ForegroundColor DarkYellow
    Write-Host "  $Title" -ForegroundColor White
    Write-Host '  ------------------------------------------------------------------------------' -ForegroundColor DarkYellow
    Write-Host ''
}
function Home {
    Header 'PAINEL PRINCIPAL                                                  v1.4'
    $items = @(
        'SUNRISE TWEAKS',
        'Ajustes com controle. Protecao antes de alterar.',
        '',
        '[01] Sistema          [02] Energia',
        '[03] Teclado / mouse  [04] GPU',
        '[05] CPU              [06] Limpeza',
        '[07] Debloat          [08] Armazenamento',
        '[09] Memoria          [10] Extras / QOL',
        '[11] Aplicativos      [12] Rede',
        '',
        '[O] OTIMIZAR JOGOS     [G] Ajustes individuais',
        '[F] Reparar / reverter [R] Restauracao',
        '[D] Discord Sunrise   [L] Abrir logo',
        '[P] Novidades         [E] Guia',
        '[C] Minha licenca       [X] Sair',
        '',
        '[M] Mural de anuncios do time',
        'Ponto novo obrigatorio em cada alteracao.'
    )
    $wide = $false
    try { $wide = ($Host.UI.RawUI.WindowSize.Width -ge 94) } catch { }
    if ($wide -and $script:LogoRows.Count -eq 18) {
        for ($row=0; $row -lt 18; $row++) {
            Write-Host ('  ' + $script:LogoRows[$row] + '    ') -NoNewline
            $color = 'Gray'
            if ($row -in @(0,10,12)) { $color = 'Yellow' }
            Write-Host $items[$row] -ForegroundColor $color
        }
    } else {
        Write-Host '   ____  _   _ _   _ ____  ___ ____  _____' -ForegroundColor Yellow
        Write-Host '  / ___|| | | | \ | |  _ \|_ _/ ___|| ____|' -ForegroundColor Yellow
        Write-Host '  \___ \| | | |  \| | |_) || |\___ \|  _|' -ForegroundColor DarkYellow
        Write-Host '   ___) | |_| | |\  |  _ < | | ___) | |___' -ForegroundColor DarkYellow
        Write-Host '  |____/ \___/|_| \_|_| \_\___|____/|_____|' -ForegroundColor White
        Write-Host '                    T W E A K S' -ForegroundColor White
        Write-Host ''
        foreach ($line in $items | Select-Object -Skip 3) { Say $line }
    }
    Write-Host ''
    Say 'Diagnosticos nao alteram configuracoes. Operacoes exigem SIM + ponto verificado.'
    if (Is-Admin) { Good 'Administrador: ativo | Restauracao: verificada por operacao' }
    else { Warn 'Modo de consulta | Abra como administrador para aplicar ajustes protegidos.' }
}
function Optimize-Games {
    Header 'OTIMIZAR PARA JOGOS'
    Say 'Um lugar para os ajustes de jogo, com um ponto protegendo o conjunto escolhido.'
    Write-Host ''
    Say '[1] Aplicar perfil de jogos: Modo de Jogo ON + captura Xbox/Game DVR OFF'
    Say '[2] Aplicar perfil para quem grava: apenas Modo de Jogo ON'
    Say '[3] Consultar o estado atual desses ajustes (somente leitura)'
    Say '[0] Voltar'
    Write-Host ''
    Say 'Antes: feche o jogo. Depois: reabra o jogo para aplicar e comparar.'
    Say 'Nenhum FPS extra e garantido. Se os valores ja estavam assim, nada sera reaplicado.'
    Say 'Energia e GPU ficam nos menus 02 e 04; esta secao nao altera esses parametros.'
    Say 'Reversao dos ajustes salvos: F > 1 (restaura todas as configuracoes Sunrise salvas).'
    switch (Read-Host '  Opcao') {
        '1' {
            Say 'Resumo: ativa o Modo de Jogo e desativa a captura Xbox/Game DVR.'
            Warn 'As gravacoes e capturas pela Game Bar podem parar. Outros gravadores nao sao configurados.'
            Say 'Ordem: confirmar > criar/verificar um ponto > salvar valores originais > aplicar.'
            Registry-Changes @('GameMode','Capture','DVR') 'Perfil de jogos: priorizacao do Windows e captura Xbox/Game DVR desativada. Um ponto novo protege esta operacao inteira.' 'Aplicacao: feche e reabra o jogo. Nao e solicitado reinicio do PC por este perfil.'
        }
        '2' {
            Registry-Changes @('GameMode') 'Perfil para quem grava: ativa somente o Modo de Jogo. Nao altera as configuracoes de captura existentes.' 'Aplicacao: feche e reabra o jogo. Nao e solicitado reinicio do PC por este perfil.'
        }
        '3' {
            foreach ($id in @('GameMode','Capture','DVR')) {
                $item = $script:Catalog[$id]
                $display = 'Nao definido explicitamente; o Windows usa seu padrao.'
                if (Test-Path -LiteralPath $item.Path) {
                    $key = Get-Item -LiteralPath $item.Path
                    if ($key.GetValueNames() -contains $item.Name) {
                        $value = $key.GetValue($item.Name)
                        $display = "Valor atual: $value (1=habilitado; 0=desabilitado)."
                    }
                }
                Say "${id}: $display"
            }
            Say 'Valores de configuracao nao sao medicao de FPS nem comprovacao de ganho.'
        }
    }
}
function Gaming-Menu {
    Header 'DESEMPENHO EM JOGOS'
    Say '[1] Ativar Modo de Jogo do Windows (reversivel)'
    Say '[2] Desativar captura Xbox/Game DVR (reversivel; perde gravacao)'
    Say '[3] Configurar limite de CPU na tomada (menu de energia)'
    Say '[4] GPU de alto desempenho e otimizacoes de janela (assistente manual)'
    Say '[5] Revisar programas que iniciam com o Windows (manual)'
    Say '[6] Abrir secao Otimizar para jogos (perfil protegido)'
    Say '[0] Voltar'
    Say 'Escolha o ajuste adequado ao gargalo. Nao existe ganho fixo de FPS garantido.'
    switch (Read-Host '  Opcao') {
        '1' { Registry-Changes @('GameMode') 'Ativa o Modo de Jogo do Windows para priorizar recursos durante partidas. Se ja estava ativo, reaplicar nao acrescenta desempenho.' }
        '2' { Registry-Changes @('Capture','DVR') 'Desativa a captura Xbox/Game DVR. Pode ajudar quando captura concorrente consome recursos; afeta gravacoes da Game Bar.' }
        '3' { Power-Menu }
        '4' {
            Say 'Antes: feche o jogo. Apos alterar, reabra o jogo; agendamento de GPU pode pedir reinicio do PC.'
            Say 'Em Graficos, adicione o .exe real do jogo e escolha Alto desempenho se houver mais de uma GPU.'
            Say 'No Windows 11, verifique Otimizacoes para jogos em janela para jogos DX10/DX11 compativeis.'
            Open-Setting 'ms-settings:display-advancedgraphics'
        }
        '5' { Say 'Desative apenas apps opcionais que reconhece. Isso so reduz carga se eles realmente estavam ativos.'; Open-Setting 'ms-settings:startupapps' }
        '6' { Optimize-Games }
    }
}
function General {
    Header 'GENERAL SYSTEM OPTIMIZATIONS'
    Say '[1] Desativar transparencia da interface (reversivel)'
    Say '[2] Desativar captura Xbox/Game DVR (reversivel; afeta gravacoes)'
    Say '[3] Abrir opcoes de efeitos visuais (manual)'
    Say '[0] Voltar'
    switch (Read-Host '  Opcao') {
        '1' { Registry-Changes @('Transparency') 'Desativa transparencia do Windows para reduzir composicao visual.' }
        '2' { Registry-Changes @('Capture','DVR') 'Desativa captura Xbox/Game DVR. Capturas e gravacoes pela Game Bar podem parar.' }
        '3' { Open-ProtectedTool (Join-Path $env:SystemRoot 'System32\SystemPropertiesPerformance.exe') }
    }
}
function Power-Menu {
    Header 'POWER OPTIMIZATIONS'
    Say (Power-Text @('/getactivescheme'))
    Say '[1] Criar/ativar perfil Sunrise: CPU na tomada, minimo 5%, maximo 100%'
    Say '[2] Listar planos disponiveis'
    Say '[3] Abrir configuracoes de energia (manual)'
    Say '[0] Voltar'
    switch (Read-Host '  Opcao') {
        '1' {
            Say 'Duplica o plano atual. Preserva os outros ajustes, inclusive na bateria.'
            Say 'Permite o limite maximo normal da CPU na tomada; nao faz overclock.'
            Say 'Se o maximo ja era 100%, pode nao haver ganho. Consumo/calor podem subir.'
            if (Confirm-Action 'Criar e ativar esse perfil de energia?') {
                $guid = Ensure-Plan
                Native $script:PowerExe @('/setacvalueindex', $guid, 'SUB_PROCESSOR', 'PROCTHROTTLEMIN', '5')
                Native $script:PowerExe @('/setacvalueindex', $guid, 'SUB_PROCESSOR', 'PROCTHROTTLEMAX', '100')
                Native $script:PowerExe @('/setactive', $guid)
                Good 'Perfil Sunrise ativo. O plano original permanece preservado.'
            }
        }
        '2' { Say (Power-Text @('/list')) }
        '3' { Open-Setting 'ms-settings:powersleep' }
    }
}
function Input-Menu {
    Header 'KEYBOARD AND MOUSE OPTIMIZATIONS'
    Say '[1] Desativar aceleracao do mouse (reversivel; exige sair/entrar na conta)'
    Say '[2] Abrir propriedades do mouse (manual)'
    Say '[3] Abrir propriedades do teclado (manual)'
    Say '[0] Voltar'
    switch (Read-Host '  Opcao') {
        '1' { Registry-Changes @('MouseSpeed','MouseThreshold1','MouseThreshold2') 'Desativa aceleracao do ponteiro do Windows. Nao muda DPI, polling rate ou FPS; jogos com raw input podem ignorar este ajuste.' }
        '2' { Open-ProtectedTool (Join-Path $env:SystemRoot 'System32\control.exe') @('main.cpl') }
        '3' { Open-ProtectedTool (Join-Path $env:SystemRoot 'System32\control.exe') @('keyboard') }
    }
}
function GPU-Menu {
    Header 'GPU OPTIMIZATIONS'
    Say '[1] Identificar GPU e driver'
    Say '[2] Preferencia de GPU por jogo / agendamento (manual, se suportado)'
    Say '[3] Abrir configuracoes de Modo de Jogo (manual)'
    Say '[4] Desativar captura Xbox/Game DVR (reversivel)'
    Say '[5] Ajustes voltados a jogos (Modo de Jogo e guia de graficos)'
    Say '[0] Voltar'
    Say 'Drivers, VRAM, clock e agendamento dependem do hardware; nao ha ajuste universal.'
    switch (Read-Host '  Opcao') {
        '1' { Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, VideoModeDescription | Format-List | Out-Host }
        '2' { Open-Setting 'ms-settings:display-advancedgraphics'; Say 'Escolha o executavel do jogo e a GPU desejada. Compare o desempenho no jogo.' }
        '3' { Open-Setting 'ms-settings:gaming-gamemode' }
        '4' { Registry-Changes @('Capture','DVR') 'Desativa captura de jogos do Windows. Voce perde essa funcao enquanto o ajuste estiver ativo.' }
        '5' { Gaming-Menu }
    }
}
function CPU-Menu {
    Header 'CPU OPTIMIZATIONS'
    Say '[1] Identificar processador'
    Say '[2] Ajustar limite de CPU na tomada (abre o menu de energia)'
    Say '[3] Processos com mais tempo acumulado de CPU (diagnostico)'
    Say '[0] Voltar'
    switch (Read-Host '  Opcao') {
        '1' { Get-CimInstance Win32_Processor | Select-Object Name, NumberOfCores, NumberOfLogicalProcessors, MaxClockSpeed | Format-List | Out-Host }
        '2' { Power-Menu }
        '3' { Get-Process | Sort-Object CPU -Descending | Select-Object -First 15 ProcessName, Id, CPU | Format-Table -AutoSize | Out-Host; Say 'CPU = segundos acumulados desde a abertura do processo; nao e uso instantaneo.' }
    }
}

# Limpeza conservadora: apenas arquivos diretamente na pasta TEMP do usuario.
# Move para quarentena no mesmo volume. Nao segue subpastas ou pontos de analise.
function Temp-Root {
    $expected = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'Temp')).TrimEnd('\')
    $actual = [IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')
    if (-not $actual.Equals($expected, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'TEMP personalizado detectado. Por seguranca, use a limpeza do Windows no menu 6.'
    }
    $dir = Get-Item -LiteralPath $actual
    if ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'TEMP e um link. Limpeza automatica cancelada.' }
    return $actual
}
function Clean-Temp {
    $root = Temp-Root
    $files = @(Get-ChildItem -LiteralPath $root -File -Force | Where-Object {
        $_.LastWriteTime -lt (Get-Date).AddDays(-7) -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint)
    })
    $bytes = ($files | Measure-Object Length -Sum).Sum
    Say ('Arquivos elegiveis: {0}. Tamanho: {1:N2} MB.' -f $files.Count, ($bytes / 1MB))
    Say 'Somente arquivos avulsos com mais de 7 dias. Subpastas nao serao tocadas.'
    Say 'Serao movidos para quarentena em dados. Isso NAO libera espaco no mesmo disco.'
    Say 'Para liberar espaco, use a limpeza nativa do Windows, separada deste recurso.'
    if ($files.Count -eq 0 -or -not (Confirm-Action 'Mover esses arquivos para quarentena recuperavel?')) { return }
    $batch = Join-Path $script:Data ('quarentena-' + [guid]::NewGuid().ToString())
    [void](New-Item -ItemType Directory -Path $batch)
    $manifestPath = Join-Path $batch 'manifesto.json'
    $manifest = [pscustomobject]@{ Version=1; UserSid=$script:Sid; Source=$root; Entries=@() }
    $count = 0; $skipped = 0
    foreach ($file in $files) {
        $name = [guid]::NewGuid().ToString() + '.tmp'
        $entry = [pscustomobject]@{ Original=$file.Name; Stored=$name }
        $manifest.Entries = @($manifest.Entries) + $entry
        Save-Json $manifest $manifestPath # Salvo antes do movimento para sobreviver a interrupcoes.
        try {
            $current = Get-Item -LiteralPath $file.FullName -Force
            if ($current.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Arquivo virou link.' }
            if ($current.LastWriteTime -ge (Get-Date).AddDays(-7)) { throw 'Arquivo foi atualizado.' }
            Move-Item -LiteralPath $current.FullName -Destination (Join-Path $batch $name)
            $count++
        } catch { $skipped++; Log "TEMP ignorado: $($file.Name): $($_.Exception.Message)" }
    }
    Good "$count arquivo(s) movido(s); $skipped ignorado(s). Nenhum arquivo foi excluido."
    Log "QUARENTENA movidos=$count ignorados=$skipped"
}
function Restore-Temp {
    $root = Temp-Root
    if (-not (Confirm-Action 'Restaurar arquivos em quarentena sem substituir arquivos existentes?')) { return }
    $restored = 0; $conflicts = 0
    foreach ($batch in @(Get-ChildItem -LiteralPath $script:Data -Directory -Filter 'quarentena-*')) {
        if ($batch.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        $path = Join-Path $batch.FullName 'manifesto.json'
        if (-not (Test-Path -LiteralPath $path)) { continue }
        $m = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
        if ($m.Version -ne 1 -or $m.UserSid -ne $script:Sid -or $m.Source -ne $root) { Warn 'Quarentena de outro ambiente ignorada.'; continue }
        foreach ($entry in @($m.Entries)) {
            if ([IO.Path]::GetFileName($entry.Original) -ne $entry.Original -or $entry.Original -in @('.','..') -or $entry.Original -match '[:\\/]') { throw 'Nome original invalido no manifesto.' }
            if ($entry.Stored -notmatch '^[0-9a-f-]{36}\.tmp$') { throw 'Nome de quarentena invalido.' }
            $stored = Join-Path $batch.FullName $entry.Stored
            $dest = Join-Path $root $entry.Original
            if (-not (Test-Path -LiteralPath $stored)) { continue }
            if ((Get-Item -LiteralPath $stored -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Link inesperado na quarentena.' }
            if (Test-Path -LiteralPath $dest) { $conflicts++; continue }
            try { Move-Item -LiteralPath $stored -Destination $dest; $restored++ }
            catch { $conflicts++; Log "Falha ao recuperar temporario: $($_.Exception.Message)" }
        }
    }
    Good "$restored restaurado(s); $conflicts conflito(s)/falha(s), preservados na quarentena."
    Log "RECUPERACAO TEMP restaurados=$restored conflitos=$conflicts"
}
function Clean-Menu {
    Header 'PC CLEAN'
    Say '[1] Isolar temporarios antigos em quarentena (recuperavel; nao libera espaco)'
    Say '[2] Recuperar temporarios da quarentena'
    Say '[3] Abrir limpeza de armazenamento do Windows (manual; pode excluir arquivos)'
    Say '[0] Voltar'
    switch (Read-Host '  Opcao') {
        '1' { Clean-Temp }
        '2' { Restore-Temp }
        '3' { Open-Setting 'ms-settings:storagesense'; Warn 'Revise Downloads e Lixeira antes de excluir. Essa exclusao nao tem backup Sunrise.' }
    }
}
function Debloat-Menu {
    Header 'SYSTEM DEBLOAT'
    Say '[1] Desativar sugestoes/promocoes e instalacoes sugeridas (reversivel)'
    Say '[2] Gerenciar aplicativos opcionais (abre menu 11)'
    Say '[3] Gerenciar aplicativos de inicializacao (manual)'
    Say '[0] Voltar'
    switch (Read-Host '  Opcao') {
        '1' { Registry-Changes @('Suggestions','SilentApps') 'Desativa dois mecanismos de sugestoes do Windows no usuario atual. Algumas versoes podem ignorar esses valores. Nao remove apps instalados.' }
        '2' { Apps-Menu }
        '3' { Open-Setting 'ms-settings:startupapps' }
    }
}
function Storage-Menu {
    Header 'STORAGE OPTIMIZATIONS'
    Say '[1] Listar volumes e espaco livre'
    Say '[2] Analisar o volume do Windows (administrador)'
    Say '[3] Otimizar o volume do Windows pelo tipo de midia (administrador)'
    Say '[0] Voltar'
    $letter = $env:SystemDrive.Substring(0,1)
    switch (Read-Host '  Opcao') {
        '1' { Get-Volume | Select-Object DriveLetter, FileSystemLabel, HealthStatus, @{N='LivreGB';E={[math]::Round($_.SizeRemaining/1GB,2)}}, @{N='TotalGB';E={[math]::Round($_.Size/1GB,2)}} | Format-Table -AutoSize | Out-Host }
        '2' { if (Require-Admin) { Optimize-Volume -DriveLetter $letter -Analyze -Verbose } }
        '3' {
            Say 'Usa Optimize-Volume com a operacao padrao indicada pelo Windows para a midia.'
            Say 'Em SSD compativel, usa retrim; outros tipos seguem a manutencao nativa.'
            Say 'Pode demorar. Nao ha reversao de manutencao de disco.'
            if ((Require-Admin) -and (Confirm-Action "Otimizar o volume $($letter):?")) {
                Optimize-Volume -DriveLetter $letter -Verbose
                Log "MANUTENCAO volume=$letter concluida"
                Good 'A operacao terminou sem erro informado pelo Windows.'
            }
        }
    }
}
function Memory-Menu {
    Header 'MEMORY OPTIMIZATIONS'
    Say '[1] Ver memoria disponivel e maiores processos'
    Say '[2] Abrir aplicativos de inicializacao (manual)'
    Say '[3] Abrir Gerenciador de Tarefas (manual)'
    Say '[0] Voltar'
    Say 'Nao esvazia cache/standby nem desativa arquivo de paginacao: isso pode piorar o uso.'
    switch (Read-Host '  Opcao') {
        '1' {
            $os = Get-CimInstance Win32_OperatingSystem
            Say ('RAM visivel: {0:N2} GB | Disponivel: {1:N2} GB' -f ($os.TotalVisibleMemorySize/1MB), ($os.FreePhysicalMemory/1MB))
            Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 15 ProcessName, Id, @{N='RAM_MB';E={[math]::Round($_.WorkingSet64/1MB,1)}} | Format-Table -AutoSize | Out-Host
            Say 'Para reduzir uso, revise apps que voce reconhece. O Sunrise nao encerra processos.'
        }
        '2' { Open-Setting 'ms-settings:startupapps' }
        '3' { Open-ProtectedTool (Join-Path $env:SystemRoot 'System32\Taskmgr.exe') }
    }
}
function Qol-Menu {
    Header 'ADDITIONAL / QOL'
    Say '[1] Exibir extensoes de arquivos (reversivel; pode exigir novo login)'
    Say '[2] Abrir pasta de backups e logs'
    Say '[3] Abrir configuracoes de notificacoes (manual)'
    Say '[0] Voltar'
    switch (Read-Host '  Opcao') {
        '1' { Registry-Changes @('Extensions') 'Exibe extensoes como .exe, .jpg e .txt no Explorador.' }
        '2' { Start-Process (Join-Path $env:SystemRoot 'explorer.exe') -ArgumentList ('"' + $script:Data + '"') }
        '3' { Open-Setting 'ms-settings:notifications' }
    }
}
function Apps-Menu {
    Header 'UNINSTALL USELESS APPS'
    Say 'Nenhum app e considerado inutil automaticamente. Escolha apenas o que nao usa.'
    Say '[1] Listar/remover UM app opcional do usuario atual'
    Say '[2] Abrir lista completa de apps do Windows (manual)'
    Say '[0] Voltar'
    switch (Read-Host '  Opcao') {
        '1' {
            $allowed = @('Microsoft.BingNews','Microsoft.BingWeather','Microsoft.MicrosoftSolitaireCollection','Microsoft.GetHelp','Microsoft.Getstarted','Clipchamp.Clipchamp','Microsoft.WindowsFeedbackHub')
            $apps = @(Get-AppxPackage | Where-Object { $_.Name -in $allowed -and -not $_.NonRemovable -and -not $_.IsFramework })
            if ($apps.Count -eq 0) { Say 'Nenhum app da lista opcional esta instalado neste usuario.'; return }
            for ($i=0; $i -lt $apps.Count; $i++) { Say ('[{0}] {1}' -f ($i+1), $apps[$i].Name) }
            $number = 0
            if (-not [int]::TryParse((Read-Host '  Numero do app (Enter cancela)'), [ref]$number)) { return }
            if ($number -lt 1 -or $number -gt $apps.Count) { Warn 'Numero invalido.'; return }
            $app = $apps[$number-1]
            Warn 'Remocao pode apagar dados do app. Nao e desfeita por Restaurar configuracoes.'
            Warn 'Reinstalacao pela Microsoft Store depende de disponibilidade e acesso a internet.'
            if (Confirm-Action "Remover $($app.Name) deste usuario?" 'Reinicio: normalmente dispensavel; o Windows pode pedir fechar o aplicativo antes de remover.') {
                $receipt = Join-Path $script:Data ('app-removido-' + [guid]::NewGuid().ToString() + '.json')
                Save-Json ([pscustomobject]@{ Name=$app.Name; PackageFullName=$app.PackageFullName; Status='Solicitado'; Date=(Get-Date).ToString('o') }) $receipt
                Remove-AppxPackage -Package $app.PackageFullName
                Log "APP REMOVIDO $($app.Name)"
                Good 'Remocao concluida. Identificacao do app salva em dados.'
            }
        }
        '2' { Open-Setting 'ms-settings:appsfeatures' }
    }
}
function Network-Menu {
    Header 'SUNRISE NETWORK TWEAKING UTILITY'
    Say '[1] Exibir adaptadores e DNS'
    Say '[2] Limpar cache DNS (correcao de resolucao; administrador)'
    Say '[3] Verificar resolucao DNS de um dominio'
    Say '[4] Abrir propriedades de rede (manual)'
    Say '[0] Voltar'
    Say 'Nao muda MTU, TCP, DNS do provedor ou limites de banda sem diagnostico.'
    switch (Read-Host '  Opcao') {
        '1' { Get-NetAdapter | Select-Object Name, Status, LinkSpeed | Format-Table -AutoSize | Out-Host; Get-DnsClientServerAddress | Where-Object { $_.ServerAddresses.Count -gt 0 } | Select-Object InterfaceAlias, AddressFamily, ServerAddresses | Format-Table -AutoSize | Out-Host }
        '2' {
            if ((Require-Admin) -and (Confirm-Action 'Limpar cache DNS? Nao e promessa de menos ping; o cache sera reconstruido.')) {
                Clear-DnsClientCache
                Log 'CACHE DNS limpo'
                Good 'Cache DNS limpo.'
            }
        }
        '3' {
            $domain = Read-Host '  Dominio (exemplo: microsoft.com; Enter cancela)'
            if ([string]::IsNullOrWhiteSpace($domain)) { return }
            if ($domain.Length -gt 253 -or $domain -notmatch '^[a-zA-Z0-9](?:[a-zA-Z0-9.-]*[a-zA-Z0-9])?$') { throw 'Digite apenas um nome de dominio, sem URL ou comandos.' }
            Resolve-DnsName -Name $domain -DnsOnly | Format-Table -AutoSize | Out-Host
        }
        '4' { Open-Setting 'ms-settings:network-status' }
    }
}
function Fixes-Menu {
    Header 'FIXES AND REVERTS'
    Say '[1] Restaurar configuracoes alteradas pelo Sunrise'
    Say '[2] Verificar arquivos do Windows: sfc /verifyonly (administrador)'
    Say '[3] Reparar imagem do Windows: DISM RestoreHealth (administrador; pode usar internet)'
    Say '[4] Reparar arquivos do Windows: sfc /scannow (administrador)'
    Say '[5] Abrir Restauracao do Sistema (manual)'
    Say '[0] Voltar'
    switch (Read-Host '  Opcao') {
        '1' { Restore-Settings }
        '2' { if ((Require-Admin) -and (Confirm-Action 'Verificar integridade sem solicitar reparo? Pode demorar.')) { Native (Join-Path $env:SystemRoot 'System32\sfc.exe') @('/verifyonly') } }
        '3' { if ((Require-Admin) -and (Confirm-Action 'Executar reparo DISM? Pode demorar e nao e desfeito pelo backup Sunrise.' 'REINICIO: pode ser necessario apos o reparo; salve seus arquivos antes de continuar.')) { Native (Join-Path $env:SystemRoot 'System32\Dism.exe') @('/Online','/Cleanup-Image','/RestoreHealth','/NoRestart') } }
        '4' { if ((Require-Admin) -and (Confirm-Action 'Executar reparo SFC? Pode demorar e nao e desfeito pelo backup Sunrise.' 'REINICIO: pode ser necessario apos o reparo; salve seus arquivos antes de continuar.')) { Native (Join-Path $env:SystemRoot 'System32\sfc.exe') @('/scannow') } }
        '5' { Open-ProtectedTool (Join-Path $env:SystemRoot 'System32\rstrui.exe') }
    }
}
function Restore-Point {
    Header 'USE RESTORE POINT'
    Say '[1] Criar ponto de restauracao (administrador; depende da Protecao do Sistema)'
    Say '[2] Abrir Protecao do Sistema (manual)'
    Say '[0] Voltar'
    Say 'Ponto de restauracao nao e backup de arquivos nem substitui os backups Sunrise.'
    Say 'R > 2 apenas abre a configuracao inicial da protecao, sem exigir um ponto previo.'
    Say 'A habilitacao nessa janela e manual. Nenhuma protecao/frequencia sera alterada pelo codigo.'
    switch (Read-Host '  Opcao') {
        '1' {
            if (Confirm-Action 'Criar e verificar um ponto SUNRISE TWEAKS, sem aplicar ajustes?') { Good 'Ponto criado e verificado. Nenhum ajuste foi solicitado.' }
        }
        '2' { Start-Process (Join-Path $env:SystemRoot 'System32\SystemPropertiesProtection.exe') }
    }
}
function Notes {
    Header '1.2 PATCH NOTES / SOBRE'
    Say 'SUNRISE TWEAKS 1.4 | Identidade baseada na logo original amarelo/laranja/branco.'
    Say 'Novo: Discord, logo no Windows Terminal, menu de jogos e Modo de Jogo reversivel.'
    Say 'Novo: ponto NOVO verificado antes de cada alteracao. Falha/limite bloqueia a acao.'
    Say 'Novo: avisos de reinicio ou novo login exibidos antes da confirmacao.'
    Say '1.2: [O] Otimizar jogos, perfis com/sem desativar captura e consulta dos valores.'
    Say 'Um ponto protege o conjunto escolhido; falha/limite ainda bloqueia a operacao.'
    Say 'Nao usa codigo, afiliacao ou downloads do Whisky Tweaks.'
    Say 'Ajustes de usuario: backup antes de cada primeira alteracao; reversao no menu F.'
    Say 'Energia: copia do plano original; ajustes de CPU apenas na tomada.'
    Say 'Limpeza recuperavel: quarentena. Limpeza que libera espaco: ferramenta do Windows.'
    Say 'GPU, memoria e inicializacao incluem diagnostico e configuracao manual identificada.'
    Say 'Nao aplica overclock, alteracoes de boot, limpeza de registro ou desativacao de seguranca.'
    Say 'Nao promete FPS, ping ou memoria livre. O efeito depende do gargalo do computador.'
    Say 'Sem reinicio, telemetria ou atualizacao automatica. DISM solicitado pode baixar reparos.'
    Say 'Este pacote nao foi executado/testado no PC do autor do pedido.'
}

# Inicio interativo. Um mutex por usuario evita dois processos disputando o backup.
$script:Sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$mutex = [Threading.Mutex]::new($false, ('Local\SunriseUtility-' + $script:Sid))
$locked = $false
try {
    try { $locked = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked = $true }
    if (-not $locked) { throw 'Outra janela do Sunrise ja esta aberta para este usuario.' }
    if (-not (Test-Path -LiteralPath $script:Data)) { [void](New-Item -ItemType Directory -Path $script:Data) }
    if ((Get-Item -LiteralPath $script:Data).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'A pasta dados nao pode ser um link.' }
    $script:State = Load-State
    try { $Host.UI.RawUI.WindowTitle = 'SUNRISE TWEAKS | 1.4'; $Host.UI.RawUI.BackgroundColor = 'Black' } catch { }
    Initialize-Logo
    Log 'SESSAO iniciada'
    $running = $true
    while ($running) {
        Home
        $option = (Read-Host '  SUNRISE >').Trim().ToUpperInvariant()
        if ($option -match '^0[1-9]$') { $option = ([int]$option).ToString() }
        if ($option -eq 'X') { $running = $false; continue }
        try {
            switch ($option) {
                '1' { General }; '2' { Power-Menu }; '3' { Input-Menu }
                '4' { GPU-Menu }; '5' { CPU-Menu }; '6' { Clean-Menu }
                '7' { Debloat-Menu }; '8' { Storage-Menu }; '9' { Memory-Menu }
                '10' { Qol-Menu }; '11' { Apps-Menu }; '12' { Network-Menu }
                'F' { Fixes-Menu }; 'R' { Restore-Point }; 'P' { Notes }
                'G' { Gaming-Menu }
                'O' { Assert-SunriseLicense; Optimize-Games }
                'M' { Header 'MURAL DA SUNRISE'; Show-SunriseAnnouncements }
                'C' { Header 'MINHA LICENCA'; Show-SunriseAccount }
                'D' { Start-Process $script:Discord; Say 'Convite do Discord aberto no navegador. Nenhuma mensagem foi enviada.' }
                'L' { Start-Process (Join-Path $script:Root 'logo-sunrise.png') }
                'E' { Start-Process (Join-Path $script:Root 'LEIA-ME.txt') }
                default { Warn 'Opcao invalida.' }
            }
        } catch {
            Warn ('Operacao nao concluida: ' + $_.Exception.Message)
            Warn 'Ajustes anteriores podem ter sido aplicados. Use F > 1 para restaurar configuracoes.'
            Log ('ERRO ' + $_.Exception.Message)
        }
        Wait-Menu
    }
} catch {
    Write-Host ('Sunrise: ' + $_.Exception.Message) -ForegroundColor Red
    exit 1
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
