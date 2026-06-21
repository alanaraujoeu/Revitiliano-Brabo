<#
.SYNOPSIS
    Faz upload de todos os assets do release para o GitHub.
    Cria ou atualiza o release com a tag informada.

.EXAMPLE
    .\upload-release.ps1 -Token "ghp_..." -Tag "1.1.10"
    .\upload-release.ps1 -Token "ghp_..." -Tag "1.1.10" -DraftRelease
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$Token,

    [string]$Tag = "",

    [string]$Owner = "alanaraujoeu",
    [string]$Repo  = "Revitiliano-Brabo",

    [switch]$DraftRelease
)

$ErrorActionPreference = "Stop"
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

# ── Lê versão do manifest ────────────────────────────────────────────────────
$manifestPath = Join-Path $scriptDir "update-manifest.json"
if (-not (Test-Path $manifestPath)) { throw "update-manifest.json não encontrado em: $scriptDir" }

$manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
$version   = $manifest.latestVersion

if ([string]::IsNullOrWhiteSpace($Tag)) { $Tag = $version }

Write-Host "Versao: $version  |  Tag: $Tag  |  Repo: $Owner/$Repo" -ForegroundColor Cyan

# ── Lista de arquivos para upload ────────────────────────────────────────────
$files = @(
    @{ Path = Join-Path $scriptDir "Revitiliano Brabo-Installer.exe";                    Name = "Revitiliano.Brabo-Installer.exe"              }
    @{ Path = Join-Path $scriptDir "Revitiliano.Brabo-Payload-$version-2025.zip";        Name = "Revitiliano.Brabo-Payload-$version-2025.zip"  }
    @{ Path = Join-Path $scriptDir "Revitiliano.Brabo-Payload-$version-2026.zip";        Name = "Revitiliano.Brabo-Payload-$version-2026.zip"  }
    @{ Path = Join-Path $scriptDir "Revitiliano.Brabo-Payload-$version-2027.zip";        Name = "Revitiliano.Brabo-Payload-$version-2027.zip"  }
    @{ Path = Join-Path $scriptDir "update-manifest.json";                               Name = "update-manifest.json"                         }
    @{ Path = Join-Path $scriptDir "announcements.json";                                 Name = "announcements.json"                           }
)

foreach ($f in $files) {
    if (-not (Test-Path $f.Path)) {
        Write-Warning "Arquivo não encontrado (será ignorado): $($f.Path)"
    }
}

# ── Headers padrão ───────────────────────────────────────────────────────────
$headers = @{
    Authorization = "token $Token"
    Accept        = "application/vnd.github+json"
    "User-Agent"  = "AlandoRevit-Uploader/1.0"
}

$apiBase = "https://api.github.com/repos/$Owner/$Repo"

# ── Procura ou cria o release ────────────────────────────────────────────────
Write-Host "Verificando release $Tag..." -ForegroundColor Yellow

$release = $null
try {
    $release = Invoke-RestMethod -Uri "$apiBase/releases/tags/$Tag" -Headers $headers -Method Get
    Write-Host "Release encontrado: id=$($release.id)" -ForegroundColor Green
} catch {
    Write-Host "Release $Tag não encontrado. Criando..." -ForegroundColor Yellow
    $body = @{
        tag_name         = $Tag
        name             = "Revitiliano Brabo $Tag"
        body             = "Release $Tag"
        draft            = [bool]$DraftRelease
        prerelease       = $false
        target_commitish = "main"
    } | ConvertTo-Json
    $release = Invoke-RestMethod -Uri "$apiBase/releases" -Headers $headers -Method Post -Body $body -ContentType "application/json"
    Write-Host "Release criado: id=$($release.id)" -ForegroundColor Green
}

$releaseId = $release.id

# ── Busca assets existentes ───────────────────────────────────────────────────
$existingAssets = Invoke-RestMethod -Uri "$apiBase/releases/$releaseId/assets" -Headers $headers -Method Get

# ── Upload de cada arquivo ────────────────────────────────────────────────────
foreach ($f in $files) {
    if (-not (Test-Path $f.Path)) { continue }

    # Remove asset existente com mesmo nome
    $existing = $existingAssets | Where-Object { $_.name -eq $f.Name }
    if ($existing) {
        Write-Host "Removendo asset existente: $($f.Name)" -ForegroundColor DarkYellow
        Invoke-RestMethod -Uri "$apiBase/releases/assets/$($existing.id)" -Headers $headers -Method Delete | Out-Null
    }

    # Determina content-type
    $ct = switch ([System.IO.Path]::GetExtension($f.Name).ToLower()) {
        ".exe"  { "application/octet-stream" }
        ".zip"  { "application/zip" }
        ".json" { "application/json" }
        default { "application/octet-stream" }
    }

    $uploadUrl = "https://uploads.github.com/repos/$Owner/$Repo/releases/$releaseId/assets?name=$([Uri]::EscapeDataString($f.Name))"

    Write-Host "Enviando: $($f.Name) ..." -ForegroundColor Cyan
    $uploadHeaders = $headers.Clone()
    $uploadHeaders["Content-Type"] = $ct

    $bytes = [System.IO.File]::ReadAllBytes($f.Path)
    Invoke-RestMethod -Uri $uploadUrl -Headers $uploadHeaders -Method Post -Body $bytes | Out-Null
    Write-Host "  OK: $($f.Name)" -ForegroundColor Green
}

Write-Host ""
Write-Host "Upload concluido!" -ForegroundColor Green
Write-Host "Release: https://github.com/$Owner/$Repo/releases/tag/$Tag" -ForegroundColor Cyan
