#requires -Version 7.0

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$TenantId   = "<TENANT_ID>"
$TenantName = "<TENANT_NAME>"
$BaseDir    = "C:\AzureResourceInventory"

function ConvertTo-SafeFileName {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    $invalidChars = [System.IO.Path]::GetInvalidFileNameChars()
    $safeName = $Name

    foreach ($char in $invalidChars) {
        $safeName = $safeName.Replace([string]$char, "_")
    }

    return $safeName.Trim().TrimEnd(".")
}

function Complete-AriOutputNames {
    param(
        [Parameter(Mandatory)]
        [string]$OutputDir,

        [Parameter(Mandatory)]
        [string]$Timestamp,

        [Parameter(Mandatory)]
        [datetime]$StartedAt
    )

    $excelTarget = Join-Path $OutputDir "AzureResourceInventory_Report_$Timestamp.xlsx"
    $diagramTarget = Join-Path $OutputDir "AzureResourceInventory_Diagram_$Timestamp.xml"

    $generatedExcel = Get-ChildItem -Path $OutputDir -File -Filter "*.xlsx" |
        Where-Object { $_.LastWriteTime -ge $StartedAt.AddSeconds(-5) } |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1

    if ($generatedExcel -and $generatedExcel.FullName -ne $excelTarget) {
        Move-Item -LiteralPath $generatedExcel.FullName -Destination $excelTarget -Force
    }

    $generatedDiagram = Get-ChildItem -Path $OutputDir -File -Filter "*.xml" |
        Where-Object { $_.LastWriteTime -ge $StartedAt.AddSeconds(-5) } |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1

    if ($generatedDiagram -and $generatedDiagram.FullName -ne $diagramTarget) {
        Move-Item -LiteralPath $generatedDiagram.FullName -Destination $diagramTarget -Force
    }
}

function Invoke-AriInventory {
    param(
        [Parameter(Mandatory)]
        [string[]]$SubscriptionIds,

        [Parameter(Mandatory)]
        [string]$OutputDir
    )

    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

    $timestamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
    $startedAt = Get-Date
    $reportName = "AzureResourceInventory_Report_$timestamp"

    Write-Host ""
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "Gerando inventario" -ForegroundColor Cyan
    Write-Host "Pasta: $OutputDir" -ForegroundColor Cyan
    Write-Host "Data/Hora: $timestamp" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan

    Invoke-ARI `
        -TenantID $TenantId `
        -SubscriptionID $SubscriptionIds `
        -IncludeTags `
        -ReportName $reportName `
        -ReportDir $OutputDir

    Complete-AriOutputNames `
        -OutputDir $OutputDir `
        -Timestamp $timestamp `
        -StartedAt $startedAt

    Write-Host ""
    Write-Host "[OK] Inventario salvo em: $OutputDir" -ForegroundColor Green
}

if (-not (Get-Module -ListAvailable -Name AzureResourceInventory)) {
    throw "O modulo AzureResourceInventory nao esta instalado. Execute: Install-Module AzureResourceInventory -Scope CurrentUser"
}

Import-Module AzureResourceInventory -ErrorAction Stop

Write-Host ""
Write-Host "Login no tenant $TenantName..." -ForegroundColor Cyan

Connect-AzAccount `
    -Tenant $TenantId `
    -UseDeviceAuthentication `
    -ErrorAction Stop | Out-Null

$subscriptions = @(
    Get-AzSubscription -TenantId $TenantId |
        Where-Object { $_.State -eq "Enabled" } |
        Sort-Object Name
)

if ($subscriptions.Count -eq 0) {
    throw "Nenhuma subscription habilitada foi encontrada no tenant $TenantName."
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Azure Resource Inventory - $TenantName" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Subscriptions encontradas:" -ForegroundColor Yellow
Write-Host ""

for ($index = 0; $index -lt $subscriptions.Count; $index++) {
    Write-Host "[$($index + 1)] $($subscriptions[$index].Name)"
}

Write-Host ""
Write-Host "Selecione:" -ForegroundColor Yellow
Write-Host ""
Write-Host "  1             - Uma subscription"
Write-Host "  1,3,4         - Varias subscriptions, em arquivos separados"
Write-Host "  All-Separado  - Todas, um conjunto de arquivos por subscription"
Write-Host "  All-Junto     - Todas em um unico conjunto de arquivos"
Write-Host ""

$selection = (Read-Host "Opcao").Trim()
$normalizedSelection = $selection.ToUpperInvariant().Replace(" ", "")
$tenantOutputDir = Join-Path $BaseDir $TenantName

switch ($normalizedSelection) {
    "ALL-SEPARADO" {
        foreach ($subscription in $subscriptions) {
            $subscriptionFolder = ConvertTo-SafeFileName -Name $subscription.Name
            $outputDir = Join-Path $tenantOutputDir $subscriptionFolder

            Invoke-AriInventory `
                -SubscriptionIds @($subscription.Id) `
                -OutputDir $outputDir
        }
    }

    "ALL-JUNTO" {
        $outputDir = Join-Path $tenantOutputDir "All"
        $subscriptionIds = @($subscriptions | ForEach-Object { $_.Id })

        Invoke-AriInventory `
            -SubscriptionIds $subscriptionIds `
            -OutputDir $outputDir
    }

    default {
        if ($normalizedSelection -notmatch '^\d+(,\d+)*$') {
            throw "Opcao invalida. Use 1, 1,3,4, All-Separado ou All-Junto."
        }

        $selectedIndexes = @(
            $normalizedSelection.Split(",") |
                ForEach-Object { [int]$_ } |
                Select-Object -Unique
        )

        foreach ($selectedIndex in $selectedIndexes) {
            if ($selectedIndex -lt 1 -or $selectedIndex -gt $subscriptions.Count) {
                throw "Indice invalido: $selectedIndex. Escolha um numero entre 1 e $($subscriptions.Count)."
            }
        }

        foreach ($selectedIndex in $selectedIndexes) {
            $subscription = $subscriptions[$selectedIndex - 1]
            $subscriptionFolder = ConvertTo-SafeFileName -Name $subscription.Name
            $outputDir = Join-Path $tenantOutputDir $subscriptionFolder

            Invoke-AriInventory `
                -SubscriptionIds @($subscription.Id) `
                -OutputDir $outputDir
        }
    }
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "Processamento concluido." -ForegroundColor Green
Write-Host "Saida: $tenantOutputDir" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
