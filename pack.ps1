[CmdletBinding()]
param(
    [string]$Configuration = "Release",
    [string]$Version,
    [string]$ArtifactsDir
)

$ErrorActionPreference = "Stop"

# $PSScriptRoot 在 powershell -File 调用时可能为空，用 $PSCommandPath 兜底
if (-not $PSScriptRoot) {
    $PSScriptRoot = Split-Path -Parent -Path $PSCommandPath
}
if (-not $PSScriptRoot) {
    $PSScriptRoot = Split-Path -Parent -Path $MyInvocation.MyCommand.Path
}
if (-not $ArtifactsDir) {
    $ArtifactsDir = Join-Path $PSScriptRoot "artifacts"
}

# 版本号：未传参则读 PLATFORM_VERSION.txt，再不行用默认
if (-not $Version) {
    $versionFile = Join-Path $PSScriptRoot "PLATFORM_VERSION.txt"
    if (Test-Path $versionFile) {
        $Version = (Get-Content $versionFile -TotalCount 1).Trim()
    }
    if (-not $Version) { $Version = "1.0.0" }
}

Write-Host "[pack] Building platform DLLs v$Version (Configuration=$Configuration)..."

# 元数据（git 字段做容错：本地目录可能不是 git 仓库）
$commit = "no-git"
$branch = "no-git"
try {
    $commit = (git -C $PSScriptRoot rev-parse HEAD 2>$null)
    $branch = (git -C $PSScriptRoot rev-parse --abbrev-ref HEAD 2>$null)
    if (-not $commit) { $commit = "no-git" }
    if (-not $branch) { $branch = "no-git" }
} catch {
    # 保留默认 "no-git"
}

$versionJson = @{
    version    = $Version
    buildTime  = (Get-Date -Format "o")
    commit     = $commit
    branch     = $branch
    configuration = $Configuration
} | ConvertTo-Json -Depth 3

# 项目列表（5 个，不含尚未创建的 Wms.Core.Logging）
$projects = @(
    "src\Wms.Core.Domain.Shared",
    "src\Wms.Core.Domain",
    "src\Wms.Core.Application.Contracts",
    "src\Wms.Core.Application",
    "src\Wms.Core.Engine"
)

# 编译每个项目
foreach ($proj in $projects) {
    $csproj = Join-Path $PSScriptRoot $proj
    $projName = Split-Path $proj -Leaf
    Write-Host ""
    Write-Host "[pack] Building $projName ..."

    dotnet build $csproj -c $Configuration `
        /p:Version=$Version `
        /p:EmbedAllSources=true `
        /p:DebugType=embedded `
        /p:IncludeSymbols=false `
        /p:CopyLocalLockFileAssemblies=true

    if ($LASTEXITCODE -ne 0) {
        throw "Build failed for $projName (exit code $LASTEXITCODE)"
    }
}

# 准备 artifacts 目录
if (Test-Path $ArtifactsDir) {
    Remove-Item $ArtifactsDir -Recurse -Force
}
New-Item -ItemType Directory -Path $ArtifactsDir -Force | Out-Null

# 收集 DLL + PDB
Write-Host ""
Write-Host "[pack] Collecting artifacts to $ArtifactsDir ..."

foreach ($proj in $projects) {
    $projName = Split-Path $proj -Leaf
    $outputPath = Join-Path $PSScriptRoot "$proj\bin\$Configuration\net8.0"

    if (-not (Test-Path $outputPath)) {
        throw "Output path not found: $outputPath"
    }

    # 主 DLL
    $mainDll = Join-Path $outputPath "$projName.dll"
    if (Test-Path $mainDll) {
        Copy-Item $mainDll -Destination $ArtifactsDir -Force
        Write-Host "  -> $projName.dll"
    } else {
        throw "Main DLL not found: $mainDll"
    }

    # PDB（EmbedAllSources=true 时 PDB 包含源码）
    $mainPdb = Join-Path $outputPath "$projName.pdb"
    if (Test-Path $mainPdb) {
        Copy-Item $mainPdb -Destination $ArtifactsDir -Force
    }
}

# 写入 version.json
$versionJsonPath = Join-Path $ArtifactsDir "version.json"
$versionJson | Out-File $versionJsonPath -Encoding UTF8

Write-Host ""
Write-Host "[pack] Done. Version=$Version"
Write-Host "[pack] Artifacts at: $ArtifactsDir"
Write-Host ""
Write-Host "Files:"
Get-ChildItem $ArtifactsDir | Format-Table Name, Length -AutoSize
