$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$rojo = Join-Path $projectRoot '.tools\rojo.exe'
$luauCompile = Join-Path $projectRoot '.tools\luau\luau-compile.exe'
$projectFile = Join-Path $projectRoot 'default.project.json'
$outputFile = Join-Path $projectRoot ('.codex\tmp\TriFront-verify-{0}.rbxlx' -f ([guid]::NewGuid().ToString('N')))

if (-not (Test-Path -LiteralPath $rojo)) {
    throw "Missing Rojo CLI: $rojo"
}
if (-not (Test-Path -LiteralPath $luauCompile)) {
    throw "Missing Luau compiler: $luauCompile"
}

Get-Content -LiteralPath $projectFile -Raw | ConvertFrom-Json | Out-Null

$sourceFiles = @(
    Get-ChildItem -LiteralPath (Join-Path $projectRoot 'src') -Recurse -Filter '*.luau'
    Get-ChildItem -LiteralPath (Join-Path $projectRoot 'scripts') -Recurse -Filter '*.luau'
) |
    Sort-Object FullName |
    ForEach-Object { $_.FullName }

& $luauCompile --null @sourceFiles
if ($LASTEXITCODE -ne 0) {
    throw "Luau compile failed with exit code $LASTEXITCODE"
}

New-Item -ItemType Directory -Path (Split-Path -Parent $outputFile) -Force | Out-Null
try {
    & $rojo build $projectFile --output $outputFile
    if ($LASTEXITCODE -ne 0) {
        throw "Rojo build failed with exit code $LASTEXITCODE"
    }

    Write-Output "VERIFY_OK files=$($sourceFiles.Count) temporary_output=$outputFile"
}
finally {
    Remove-Item -LiteralPath $outputFile -Force -ErrorAction SilentlyContinue
}
