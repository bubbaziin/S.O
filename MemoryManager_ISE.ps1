
Set-StrictMode -Off
$ErrorActionPreference = "SilentlyContinue"


function Write-Separator {
    param([string]$Char = "-", [int]$Width = 72, [ConsoleColor]$Color = "DarkGray")
    Write-Host ($Char * $Width) -ForegroundColor $Color
}


function Write-SectionTitle {
    param([string]$Title)
    Write-Host ""
    Write-Host "  [ $Title ]" -ForegroundColor Yellow
    Write-Separator "-" 72 DarkGray
}


function Write-LabelValue {
    param(
        [string]$Label,
        [string]$Value,
        [ConsoleColor]$ValueColor = "White",
        [string]$Extra = ""
    )
    Write-Host ("    {0,-20}" -f $Label) -ForegroundColor Gray -NoNewline
    Write-Host $Value -ForegroundColor $ValueColor -NoNewline
    if ($Extra) {
        Write-Host "  $Extra" -ForegroundColor DarkGray -NoNewline
    }
    Write-Host ""
}

function Get-BarColor {
    param([double]$Percent)
    if ($Percent -ge 90) { return "Red" }
    if ($Percent -ge 75) { return "Yellow" }
    if ($Percent -ge 50) { return "DarkYellow" }
    return "Green"
}

function Write-ProgressBar {
    param(
        [string]$Label,
        [double]$UsedGB,
        [double]$TotalGB,
        [int]$BarWidth = 40
    )

    if ($TotalGB -le 0) { return }

    $pct    = [math]::Round($UsedGB / $TotalGB * 100, 1)
    $filled = [math]::Round($pct / 100 * $BarWidth)
    $empty  = $BarWidth - $filled
    $color  = Get-BarColor $pct

    $filledStr = "#" * $filled
    $emptyStr  = "." * $empty

    Write-Host ("    {0,-20}" -f $Label) -ForegroundColor Gray -NoNewline
    Write-Host "[" -ForegroundColor DarkGray -NoNewline
    Write-Host $filledStr -ForegroundColor $color -NoNewline
    Write-Host $emptyStr -ForegroundColor DarkGray -NoNewline
    Write-Host "]" -ForegroundColor DarkGray -NoNewline
    Write-Host (" {0,5:N1}%" -f $pct) -ForegroundColor $color -NoNewline
    Write-Host ("  {0:N2} / {1:N2} GB" -f $UsedGB, $TotalGB) -ForegroundColor DarkGray
}

function Get-StatusLabel {
    param([double]$Percent)
    if ($Percent -ge 90) { return @{ Text = "  !! CRITICO !!  "; Color = "Red" } }
    if ($Percent -ge 75) { return @{ Text = "  >> ATENCAO <<  "; Color = "Yellow" } }
    if ($Percent -ge 50) { return @{ Text = "  ~  MODERADO ~  "; Color = "DarkYellow" } }
    return @{ Text = "  OK  NORMAL  OK  "; Color = "Green" }
}

# ── Coleta de dados ────────────────────────────────────────────

function Get-MemoryData {
    $os  = Get-CimInstance Win32_OperatingSystem
    $cs  = Get-CimInstance Win32_ComputerSystem
    $memModules = Get-CimInstance Win32_PhysicalMemory

    $totalGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
    $freeGB  = [math]::Round($os.FreePhysicalMemory / 1MB, 2)
    $usedGB  = [math]::Round($totalGB - $freeGB, 2)
    $usedPct = [math]::Round($usedGB / $totalGB * 100, 1)

    $totalVirtGB = [math]::Round($os.TotalVirtualMemorySize / 1MB, 2)
    $freeVirtGB  = [math]::Round($os.FreeVirtualMemory / 1MB, 2)
    $usedVirtGB  = [math]::Round($totalVirtGB - $freeVirtGB, 2)

    $pagefile = Get-CimInstance Win32_PageFileUsage
    $pfUsedGB = if ($pagefile) { [math]::Round($pagefile.CurrentUsage / 1024, 2) } else { 0 }
    $pfMaxGB  = if ($pagefile) { [math]::Round($pagefile.AllocatedBaseSize / 1024, 2) } else { 0 }
    $pfPct    = if ($pfMaxGB -gt 0) { [math]::Round($pfUsedGB / $pfMaxGB * 100, 1) } else { 0 }

    $firstMod = $memModules | Select-Object -First 1
    $memType  = switch ($firstMod.MemoryType) {
        26 { "DDR4" } 34 { "DDR5" } 24 { "DDR3" } 20 { "DDR2" } default { "DDR" }
    }
    $memSpeed  = if ($firstMod.Speed) { $firstMod.Speed } else { "N/A" }
    $slotCount = @($memModules).Count
    $uptime    = (Get-Date) - $os.LastBootUpTime

    return [PSCustomObject]@{
        TotalGB      = $totalGB
        UsedGB       = $usedGB
        FreeGB       = $freeGB
        UsedPct      = $usedPct
        VirtTotalGB  = $totalVirtGB
        VirtUsedGB   = $usedVirtGB
        VirtFreePct  = [math]::Round($freeVirtGB / $totalVirtGB * 100, 1)
        PfUsedGB     = $pfUsedGB
        PfMaxGB      = $pfMaxGB
        PfPct        = $pfPct
        MemType      = $memType
        MemSpeed     = $memSpeed
        SlotCount    = $slotCount
        Hostname     = $env:COMPUTERNAME
        OS           = $os.Caption
        Uptime       = $uptime
        Timestamp    = Get-Date -Format "dd/MM/yyyy  HH:mm:ss"
    }
}

function Get-TopProcesses {
    param([int]$Top = 12)
    Get-Process |
        Sort-Object WorkingSet64 -Descending |
        Select-Object -First $Top |
        ForEach-Object {
            [PSCustomObject]@{
                Name   = $_.Name
                PID    = $_.Id
                MemMB  = [math]::Round($_.WorkingSet64 / 1MB, 1)
                CPU    = if ($_.CPU) { [math]::Round($_.CPU, 1) } else { 0 }
            }
        }
}


function Show-Dashboard {
    $d = Get-MemoryData

    Clear-Host
    Write-Header

    Write-SectionTitle "INFORMACOES DO SISTEMA"
    Write-LabelValue "Hostname:"     $d.Hostname     Cyan
    Write-LabelValue "Sistema Op.:"  $d.OS           White
    $uts = "{0} dias  {1:D2}h {2:D2}m {3:D2}s" -f $d.Uptime.Days, $d.Uptime.Hours, $d.Uptime.Minutes, $d.Uptime.Seconds
    Write-LabelValue "Uptime:"       $uts            Green
    Write-LabelValue "Atualizado:"   $d.Timestamp    DarkCyan
    Write-LabelValue "Hardware RAM:" "$($d.MemType) @ $($d.MemSpeed) MHz  ($($d.SlotCount) modulo(s))" Yellow

    Write-SectionTitle "MEMORIA RAM FISICA"
    Write-ProgressBar "RAM Usada" $d.UsedGB $d.TotalGB
    Write-Host ""
    Write-LabelValue "Total:"   ("{0:N2} GB" -f $d.TotalGB)  White
    Write-LabelValue "Em uso:"  ("{0:N2} GB" -f $d.UsedGB)   (Get-BarColor $d.UsedPct)
    Write-LabelValue "Livre:"   ("{0:N2} GB" -f $d.FreeGB)   Green
    $st = Get-StatusLabel $d.UsedPct
    Write-LabelValue "Status:"  $st.Text  $st.Color


    Write-SectionTitle "MEMORIA VIRTUAL"
    Write-ProgressBar "Virt. Usada" $d.VirtUsedGB $d.VirtTotalGB
    if ($d.PfMaxGB -gt 0) {
        Write-ProgressBar "Paginacao"   $d.PfUsedGB  $d.PfMaxGB
    } else {
        Write-Host "    Arquivo de paginacao nao detectado." -ForegroundColor DarkGray
    }

    Write-SectionTitle "TOP 12 PROCESSOS POR USO DE MEMORIA"
    Write-Host ""
    Write-Host ("    {0,-5} {1,-30} {2,8}   {3,10}   {4,8}" -f `
        "RANK", "PROCESSO", "MEM (MB)", "CPU (seg)", "PID") -ForegroundColor DarkGray
    Write-Separator "-" 72 DarkGray

    $procs = Get-TopProcesses 12
    $rank = 1
    foreach ($p in $procs) {
        $nameStr  = if ($p.Name.Length -gt 28) { $p.Name.Substring(0,25) + "..." } else { $p.Name }
        $memColor = if ($p.MemMB -ge 1000) { "Red" }
                    elseif ($p.MemMB -ge 500) { "Yellow" }
                    elseif ($p.MemMB -ge 200) { "DarkYellow" }
                    else { "Green" }
        $rankColor = if ($rank -le 3) { "Magenta" } else { "DarkGray" }

        Write-Host ("    {0,-5}" -f "$rank.") -ForegroundColor $rankColor -NoNewline
        Write-Host ("{0,-30}" -f $nameStr)    -ForegroundColor White -NoNewline
        Write-Host ("{0,8:N1}   " -f $p.MemMB) -ForegroundColor $memColor -NoNewline
        Write-Host ("{0,10:N1}   " -f $p.CPU)   -ForegroundColor Cyan -NoNewline
        Write-Host ("{0,8}" -f $p.PID)           -ForegroundColor DarkGray
        $rank++
    }

    Write-Host ""
    Write-Separator "=" 72 DarkCyan
    Write-Host ""
}


function Invoke-MemoryCleanup {
    Write-Host ""
    Write-Host "  Iniciando rotina de limpeza de memoria..." -ForegroundColor Cyan
    Write-Host ""

    $steps = @(
        @{ Desc = "Coleta de lixo .NET (GC)";         Code = {
            [System.GC]::Collect()
            [System.GC]::WaitForPendingFinalizers()
            [System.GC]::Collect()
        }},
        @{ Desc = "Limpando pasta TEMP do usuario";    Code = {
            Get-ChildItem $env:TEMP -Recurse -Force |
                Where-Object { -not $_.PSIsContainer } |
                Remove-Item -Force
        }},
        @{ Desc = "Limpando pasta TEMP do sistema";    Code = {
            Get-ChildItem "$env:SystemRoot\Temp" -Recurse -Force |
                Where-Object { -not $_.PSIsContainer } |
                Remove-Item -Force
        }},
        @{ Desc = "Esvaziando Lixeira";                Code = {
            Clear-RecycleBin -Force
        }},
        @{ Desc = "Limpando cache DNS";                Code = {
            ipconfig /flushdns | Out-Null
        }},
        @{ Desc = "Limpando cache de miniaturas";      Code = {
            Remove-Item "$env:LocalAppData\Microsoft\Windows\Explorer\thumbcache_*" -Force
        }}
    )

    foreach ($step in $steps) {
        Write-Host ("    >> {0,-45}" -f $step.Desc) -ForegroundColor Gray -NoNewline
        try {
            & $step.Code
            Write-Host "  [OK]" -ForegroundColor Green
        } catch {
            Write-Host "  [IGNORADO]" -ForegroundColor DarkYellow
        }
        Start-Sleep -Milliseconds 200
    }

    Write-Host ""
    Write-Host "  Limpeza concluida!" -ForegroundColor Green
    Write-Host ""

    $after = Get-MemoryData
    Write-Host ("  Memoria livre agora: {0:N2} GB" -f $after.FreeGB) -ForegroundColor Cyan
    Write-Host ""
}


function Invoke-KillProcess {
    param([string]$ProcessName)

    if (-not $ProcessName) {
        Write-Host "  Nome de processo nao informado." -ForegroundColor Yellow
        return
    }

    $procs = Get-Process -Name $ProcessName
    if ($procs) {
        $procs | Stop-Process -Force
        Write-Host "  $($procs.Count) processo(s) '$ProcessName' encerrado(s)." -ForegroundColor Green
    } else {
        Write-Host "  Nenhum processo '$ProcessName' encontrado em execucao." -ForegroundColor Yellow
    }
}


function Show-Menu {
    Write-Host ""
    Write-Separator "=" 72 DarkCyan
    Write-Host "  MENU PRINCIPAL" -ForegroundColor Yellow
    Write-Separator "-" 72 DarkGray
    Write-Host "  1  -  Exibir Dashboard de Memoria" -ForegroundColor White
    Write-Host "  2  -  Executar Limpeza de Memoria" -ForegroundColor White
    Write-Host "  3  -  Encerrar Processo por Nome"   -ForegroundColor White
    Write-Host "  4  -  Monitoramento Continuo (loop a cada 5s)" -ForegroundColor White
    Write-Host "  0  -  Sair"                         -ForegroundColor DarkGray
    Write-Separator "=" 72 DarkCyan
    Write-Host ""
    $choice = Read-Host "  >> Escolha uma opcao"
    return $choice
}

Write-Host ""
Write-Host "  Carregando Memory Manager Pro..." -ForegroundColor DarkCyan
Start-Sleep -Milliseconds 500

$running = $true
while ($running) {
    $option = Show-Menu

    switch ($option.Trim()) {
        "1" {
            Show-Dashboard
            Write-Host "  Pressione ENTER para voltar ao menu..." -ForegroundColor DarkGray
            Read-Host | Out-Null
        }
        "2" {
            Clear-Host
            Write-Header
            Invoke-MemoryCleanup
            Write-Host "  Pressione ENTER para voltar ao menu..." -ForegroundColor DarkGray
            Read-Host | Out-Null
        }
        "3" {
            Write-Host ""
            $pname = Read-Host "  >> Nome do processo para encerrar"
            Invoke-KillProcess -ProcessName $pname.Trim()
            Write-Host "  Pressione ENTER para continuar..." -ForegroundColor DarkGray
            Read-Host | Out-Null
        }
        "4" {
            Write-Host ""
            Write-Host "  Monitoramento continuo iniciado. Pressione CTRL+C para parar." -ForegroundColor Cyan
            Write-Host ""
            while ($true) {
                Show-Dashboard
                Write-Host "  Proxima atualizacao em 5 segundos... (CTRL+C para parar)" -ForegroundColor DarkGray
                Start-Sleep -Seconds 5
            }
        }
        "0" {
            $running = $false
            Write-Host ""
            Write-Host "  Encerrando Memory Manager Pro. Ate logo!" -ForegroundColor Cyan
            Write-Host ""
        }
        default {
            Write-Host "  Opcao invalida. Tente novamente." -ForegroundColor Red
            Start-Sleep -Seconds 1
        }
    }
}