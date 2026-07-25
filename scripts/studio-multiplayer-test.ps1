param(
    [ValidateSet('Full', 'AudioOnly', 'MonetizationOnly', 'ViewmodelOnly')]
    [string]$Scope = 'Full'
)

$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$artifactDir = Join-Path $projectRoot 'artifacts'
$testId = [Guid]::NewGuid().ToString('N')
$placeFile = Join-Path $artifactDir ("TriFront-multiplayer-$testId.rbxlx")
$scriptTemplateFile = Join-Path $PSScriptRoot 'studio_multiplayer_test.luau'
$scriptFile = Join-Path $artifactDir ("studio-multiplayer-$testId.luau")
$outputFile = Join-Path $artifactDir 'studio-multiplayer.log'
$rojo = Join-Path $projectRoot '.tools\rojo.exe'
$projectFile = Join-Path $projectRoot 'default.project.json'
$versionRoot = Join-Path $env:LOCALAPPDATA 'Roblox\Versions'
$successPattern = "STUDIO_MULTIPLAYER_OK $testId"
$failurePattern = "Studio multiplayer smoke failed $testId"
$alternateSuccessPattern = '[TRI-FRONT][MULTI][PASS]'
$alternateFailurePattern = '[TRI-FRONT][MULTI][FAIL]'

$protocolKey = 'HKCU:\Software\Classes\roblox-studio\shell\open\command'
$protocolCommand = (Get-ItemProperty -LiteralPath $protocolKey -ErrorAction SilentlyContinue).'(default)'
$registeredStudioPath = $null
if ($protocolCommand -match '^"([^"]+RobloxStudioBeta\.exe)"') {
    $registeredStudioPath = $Matches[1]
}

if (-not $registeredStudioPath -or -not (Test-Path -LiteralPath $registeredStudioPath)) {
    throw "The roblox-studio protocol does not point to an installed Studio binary"
}
if (-not $registeredStudioPath.StartsWith($versionRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Registered Studio path is outside the Roblox versions directory: $registeredStudioPath"
}

$launcherSignature = Get-AuthenticodeSignature -LiteralPath $registeredStudioPath
if ($launcherSignature.Status -ne 'Valid') {
    $versionDirectory = Split-Path -Leaf (Split-Path -Parent $registeredStudioPath)
    $versionInfo = (Get-Item -LiteralPath $registeredStudioPath).VersionInfo
    if ($versionDirectory -notmatch '^version-[0-9a-f]+$' -or
        $versionInfo.CompanyName -ne 'Roblox Corporation' -or
        $versionInfo.ProductName -ne 'Roblox Studio' -or
        $versionInfo.OriginalFilename -ne 'RobloxStudioBeta.exe') {
        throw "Registered Studio binary failed path and product metadata validation: $registeredStudioPath"
    }

    $bootstrapperPath = Join-Path $versionRoot 'RobloxStudioInstaller.exe'
    if (-not (Test-Path -LiteralPath $bootstrapperPath)) {
        throw "Signed Roblox bootstrapper is missing: $bootstrapperPath"
    }
    $bootstrapperSignature = Get-AuthenticodeSignature -LiteralPath $bootstrapperPath
    if ($bootstrapperSignature.Status -ne 'Valid' -or $bootstrapperSignature.SignerCertificate.Subject -notmatch 'Roblox Corporation') {
        throw "Roblox bootstrapper signature validation failed: $bootstrapperPath"
    }
}
if (-not (Test-Path -LiteralPath $rojo)) {
    throw "Missing Rojo CLI: $rojo"
}
if (-not (Test-Path -LiteralPath $projectFile)) {
    throw "Missing Rojo project: $projectFile"
}
if (-not (Test-Path -LiteralPath $scriptTemplateFile)) {
    throw "Missing Studio multiplayer test script: $scriptTemplateFile"
}

New-Item -ItemType Directory -Force -Path $artifactDir | Out-Null
if (Test-Path -LiteralPath $outputFile) {
    [System.IO.File]::Delete($outputFile)
}

& $rojo build $projectFile --output $placeFile
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $placeFile)) {
    throw "Rojo test-place build failed with exit code $LASTEXITCODE"
}
$scriptText = Get-Content -LiteralPath $scriptTemplateFile -Raw
$scriptText = $scriptText.Replace('Scope = "Full"', ('Scope = "' + $Scope + '"'))
$scriptText = $scriptText.Replace('Studio multiplayer smoke failed:', "Studio multiplayer smoke failed ${testId}:")
$scriptText = $scriptText.Replace('STUDIO_MULTIPLAYER_OK ', "STUDIO_MULTIPLAYER_OK $testId ")
[System.IO.File]::WriteAllText($scriptFile, $scriptText)

$startedAt = Get-Date
$robloxLogDir = Join-Path $env:LOCALAPPDATA 'Roblox\logs'

$arguments = @(
    '--task', 'RunScript',
    '--localPlaceFile', ('"' + $placeFile + '"'),
    '--runScriptFile', ('"' + $scriptFile + '"'),
    '--outputFile', ('"' + $outputFile + '"'),
    '--quitAfterExecution'
)
$process = Start-Process -FilePath $registeredStudioPath -ArgumentList $arguments -PassThru -WindowStyle Hidden

function Get-TestStudioProcesses {
    return @(Get-CimInstance Win32_Process | Where-Object {
        $_.Name -eq 'RobloxStudioBeta.exe' -and (
            $_.ProcessId -eq $process.Id -or
            $_.ParentProcessId -eq $process.Id -or
            ($_.CommandLine -and $_.CommandLine.Contains($testId))
        )
    })
}

function Find-TestMarkerLine {
    param(
        [string[]]$Lines,
        [string]$Marker
    )

    return $Lines | Where-Object {
        $trimmed = $_.Trim()
        $trimmed.StartsWith($Marker, [System.StringComparison]::Ordinal) -or
            ($_ -match '\[FLog::(Output|Error|Warning)\]' -and $_.Contains($Marker))
    } | Select-Object -Last 1
}

$deadline = $startedAt.AddSeconds(230)
$successLine = $null
$failureLine = $null
$evidenceLog = $null
$evidenceLines = @()

while ((Get-Date) -lt $deadline -and -not $successLine -and -not $failureLine) {
    if (Test-Path -LiteralPath $outputFile) {
        $nativeOutput = Get-Content -LiteralPath $outputFile -Raw -ErrorAction SilentlyContinue
        $nativeLines = $nativeOutput -split "`r?`n"
        $successLine = Find-TestMarkerLine -Lines $nativeLines -Marker $successPattern
        if (-not $successLine) {
            $successLine = Find-TestMarkerLine -Lines $nativeLines -Marker $alternateSuccessPattern
        }
        $failureLine = Find-TestMarkerLine -Lines $nativeLines -Marker $failurePattern
        if (-not $failureLine) {
            $failureLine = Find-TestMarkerLine -Lines $nativeLines -Marker $alternateFailurePattern
        }
    }

    $candidateLogs = Get-ChildItem -LiteralPath $robloxLogDir -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '_Studio_' -and $_.LastWriteTime -ge $startedAt.AddSeconds(-2) } |
        Sort-Object LastWriteTime -Descending

    foreach ($candidate in $candidateLogs) {
        $tail = Get-Content -LiteralPath $candidate.FullName -Tail 1800 -ErrorAction SilentlyContinue
        $success = Find-TestMarkerLine -Lines $tail -Marker $successPattern
        if (-not $success) {
            $success = Find-TestMarkerLine -Lines $tail -Marker $alternateSuccessPattern
        }
        $failure = Find-TestMarkerLine -Lines $tail -Marker $failurePattern
        if (-not $failure) {
            $failure = Find-TestMarkerLine -Lines $tail -Marker $alternateFailurePattern
        }
        if ($success -or $failure) {
            $evidenceLog = $candidate.FullName
            $evidenceLines = $tail | Where-Object {
                $_ -match [regex]::Escape($testId) -or
                    $_.Contains($alternateSuccessPattern) -or
                    $_.Contains($alternateFailurePattern)
            }
            $successLine = $success
            $failureLine = $failure
            break
        }
    }

    if (-not $successLine -and -not $failureLine) {
        Start-Sleep -Milliseconds 500
    }
}

if (-not $successLine) {
    foreach ($taskProcess in (Get-TestStudioProcesses)) {
        Stop-Process -Id $taskProcess.ProcessId -Force -ErrorAction SilentlyContinue
    }
    if ($failureLine) {
        throw "Studio multiplayer test failed: $failureLine"
    }
    throw "Studio multiplayer test exceeded 230 seconds without a PASS/FAIL result"
}

for ($attempt = 0; $attempt -lt 80; $attempt++) {
    $taskProcesses = Get-TestStudioProcesses
    if (-not $taskProcesses) {
        break
    }
    Start-Sleep -Milliseconds 250
}
foreach ($taskProcess in $taskProcesses) {
    Stop-Process -Id $taskProcess.ProcessId -Force -ErrorAction SilentlyContinue
}

$nativeOutput = if (Test-Path -LiteralPath $outputFile) {
    Get-Content -LiteralPath $outputFile -Raw -ErrorAction SilentlyContinue
} else {
    $null
}
if (-not (Find-TestMarkerLine -Lines ($nativeOutput -split "`r?`n") -Marker $successPattern) -and $evidenceLog) {
    $record = @("StudioLog=$evidenceLog", "StartedAt=$($startedAt.ToString('o'))") + $evidenceLines
    [System.IO.File]::WriteAllLines($outputFile, $record)
}

[System.IO.File]::Delete($placeFile)
[System.IO.File]::Delete($scriptFile)

Write-Output "STUDIO_MULTIPLAYER_TEST_OK id=$testId output=$outputFile"
