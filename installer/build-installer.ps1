param(
    [ValidateSet("Debug", "Release")]
    [string]$Configuration = "Release",
    [switch]$AllowPartial,
    [string]$SourcePath = ""
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

if ([string]::IsNullOrWhiteSpace($SourcePath)) {
    # Tenta o comportamento padrão (pai da pasta do script)
    $rootDir = Split-Path -Parent $scriptDir
    
    # Se não encontrar a pasta 'src', tenta procurar na pasta 'AlandoRevitOficial' ao lado
    if (-not (Test-Path (Join-Path $rootDir "src"))) {
        $siblingPath = Join-Path (Split-Path -Parent $rootDir) "AlandoRevitOficial"
        if (Test-Path (Join-Path $siblingPath "src")) {
            $rootDir = $siblingPath
            Write-Host "Fonte detectada automaticamente em: $rootDir" -ForegroundColor Cyan
        }
    }
} else {
    $rootDir = $SourcePath
}

if (-not (Test-Path (Join-Path $rootDir "src"))) {
    throw "Caminho de código-fonte inválido ou não encontrado: $rootDir. Use o parâmetro -SourcePath para indicar onde está a pasta AlandoRevitOficial."
}

$launcherProject = Join-Path $rootDir "src\AlandoRevitLauncher\AlandoRevitLauncher.csproj"
$pluginProject = Join-Path $rootDir "src\AlandoRevit2\AlandoRevit2.csproj"
$setupIssPath = Join-Path $scriptDir "Setup.iss"
$stageDir = Join-Path $scriptDir "stage"
$payloadDir = Join-Path $stageDir "payload"
$manifestsDir = Join-Path $stageDir "manifests"
$appDir = Join-Path $stageDir "app"
$buildDir = Join-Path $stageDir "build"

function New-RevitManifestTemplate {
    @"
<?xml version="1.0" encoding="utf-8" standalone="no"?>
<RevitAddIns>
  <AddIn Type="Application">
    <Name>AlandoRevitOficial</Name>
    <Assembly>AlandoRevit2.dll</Assembly>
    <AddInId>2D884E59-77D6-4E31-87E4-47AA92FA1D09</AddInId>
    <FullClassName>AlandoRevit2.App</FullClassName>
    <VendorId>BEE1</VendorId>
    <VendorDescription>AlandoRevit2 Migration Host v1.0.2</VendorDescription>
  </AddIn>
</RevitAddIns>
"@
}

function Resolve-RevitInstallDir {
    param([Parameter(Mandatory = $true)][string]$Version)

    $bases = @($env:ProgramW6432, $env:ProgramFiles, "C:\Program Files", "C:\Arquivos de Programas") |
        Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
        Select-Object -Unique

    foreach ($base in $bases) {
        $candidate = Join-Path $base "Autodesk\Revit $Version"
        if (Test-Path (Join-Path $candidate "RevitAPI.dll")) {
            return $candidate
        }
    }

    return $null
}

function Copy-FolderContent {
    param(
        [Parameter(Mandatory = $true)][string]$Source,
        [Parameter(Mandatory = $true)][string]$Target
    )

    if (-not (Test-Path $Source)) {
        return
    }

    New-Item -ItemType Directory -Path $Target -Force | Out-Null
    Copy-Item -Path (Join-Path $Source "*") -Destination $Target -Recurse -Force
}

if (Test-Path $stageDir) {
    Remove-Item $stageDir -Recurse -Force
}

New-Item -ItemType Directory -Path $payloadDir -Force | Out-Null
New-Item -ItemType Directory -Path $manifestsDir -Force | Out-Null
New-Item -ItemType Directory -Path $appDir -Force | Out-Null
New-Item -ItemType Directory -Path $buildDir -Force | Out-Null

Write-Host "Publicando launcher..."
$launcherPublishDir = Join-Path $buildDir "launcher\publish"
dotnet publish "$launcherProject" -c Release -o "$launcherPublishDir"
if (-not $?) {
    throw "Falha ao publicar launcher."
}

$launcherExe = Join-Path $launcherPublishDir "AlandoRevitLauncher.exe"
if (-not (Test-Path $launcherExe)) {
    throw "Launcher nao encontrado em: $launcherExe"
}
Copy-Item $launcherExe (Join-Path $appDir "AlandoRevitLauncher.exe") -Force

$builtVersions = @()
foreach ($version in @("2025", "2026", "2027")) {
    $installDir = Resolve-RevitInstallDir -Version $version
    if (-not $installDir) {
        if ($AllowPartial) {
            Write-Warning "Revit $version nao encontrado. Pulando esta versao."
            continue
        }

        throw "Revit $version nao encontrado. Instale o Revit ou execute com -AllowPartial."
    }

    $tfm = if ($version -eq "2027") { "net10.0-windows" } else { "net8.0-windows" }

    Write-Host "Compilando plugin para Revit $version ($tfm)..."
    $outputDir = Join-Path $buildDir "plugin\$version"
    dotnet build "$pluginProject" -c $Configuration -p:RevitVersion=$version -p:RevitInstallDir="$installDir" -o "$outputDir"
    if (-not $?) {
        throw "Falha ao compilar plugin para Revit $version."
    }

    $targetVersionDir = Join-Path $payloadDir $version
    Copy-FolderContent -Source $outputDir -Target $targetVersionDir

    foreach ($folder in @("config", "icons", "lib")) {
        Copy-FolderContent -Source (Join-Path $rootDir "src\AlandoRevit2\$folder") -Target (Join-Path $targetVersionDir $folder)
    }

    $manifest = Join-Path $rootDir "Revit$version.addin"
    $manifestTarget = Join-Path $manifestsDir "Revit$version.addin"
    if (Test-Path $manifest) {
        Copy-Item $manifest $manifestTarget -Force
    }
    else {
        Write-Warning "Manifesto nao encontrado em '$manifest'. Gerando template padrao para Revit $version."
        Set-Content -Path $manifestTarget -Value (New-RevitManifestTemplate) -Encoding UTF8
    }

    $builtVersions += $version
}

if ($builtVersions.Count -eq 0) {
    throw "Nenhuma versao foi preparada para o instalador."
}

Write-Host "Versoes preparadas: $($builtVersions -join ', ')"

$isccCandidates = @(
    (Get-Command "ISCC.exe" -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -ErrorAction SilentlyContinue),
    "C:\Users\alane\AppData\Local\Programs\Inno Setup 6\ISCC.exe",
    "C:\Program Files (x86)\Inno Setup 6\ISCC.exe",
    "C:\Program Files\Inno Setup 6\ISCC.exe"
) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique

$iscc = $isccCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) {
    Write-Warning "Inno Setup (ISCC.exe) nao encontrado. Stage pronto em: $stageDir"
    Write-Host "Para gerar o setup depois, execute: ISCC.exe /DSourceRoot=`"$rootDir`" `"$scriptDir\Setup.iss`""
    exit 0
}

Write-Host "Gerando instalador com Inno Setup..."
& $iscc "/DSourceRoot=$rootDir" "$scriptDir\Setup.iss"
if (-not $?) {
    throw "Falha ao gerar instalador com ISCC."
}

Write-Host "Pronto. Instalador em: $(Join-Path $scriptDir 'output')"
