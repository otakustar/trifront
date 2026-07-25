$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$artifactDir = Join-Path $projectRoot 'artifacts'
$testId = [Guid]::NewGuid().ToString('N')
$placeFile = Join-Path $artifactDir ("TriFront-runtime-$testId.rbxlx")
$scriptTemplateFile = Join-Path $PSScriptRoot 'studio_runtime_test.luau'
$scriptFile = Join-Path $artifactDir ("studio-runtime-$testId.luau")
$outputFile = Join-Path $artifactDir 'studio-runtime.log'
$rojo = Join-Path $projectRoot '.tools\rojo.exe'
$projectFile = Join-Path $projectRoot 'default.project.json'
$versionRoot = Join-Path $env:LOCALAPPDATA 'Roblox\Versions'
$successPattern = "STUDIO_RUNTIME_OK $testId"
$failurePattern = "Studio runtime smoke failed $testId"
$alternateSuccessPattern = '[TRI-FRONT][SMOKE][PASS]'
$alternateFailurePattern = '[TRI-FRONT][SMOKE][FAIL]'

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

$launcherPath = $registeredStudioPath
$launcherSignature = Get-AuthenticodeSignature -LiteralPath $launcherPath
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
    throw "Missing Studio runtime test script: $scriptTemplateFile"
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
$scriptText = $scriptText.Replace('Studio runtime smoke failed:', "Studio runtime smoke failed ${testId}:")
$scriptText = $scriptText.Replace('STUDIO_RUNTIME_OK ', "STUDIO_RUNTIME_OK $testId ")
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
$process = Start-Process -FilePath $launcherPath -ArgumentList $arguments -PassThru -WindowStyle Hidden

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

function Find-EnvironmentFailureLine {
    param(
        [string[]]$Lines
    )

    $browserFailure = $Lines | Where-Object {
        $_.Contains('LoginDialog Error: Embedded Web Browser fail to load')
    } | Select-Object -Last 1
    if ($browserFailure) {
        return $browserFailure
    }

    $missingConfiguredUser = $Lines | Where-Object {
        $_.Contains('Is Studio Configured User Id Present: false')
    } | Select-Object -Last 1
    $unauthenticated = $Lines | Where-Object {
        $_.Contains('Authenticated : NO')
    } | Select-Object -Last 1
    $loginDialog = $Lines | Where-Object {
        $_.Contains('show login dialog [end]')
    } | Select-Object -Last 1
    if ($missingConfiguredUser -and $unauthenticated -and $loginDialog) {
        return $loginDialog
    }

    return $null
}

function Remove-TestArtifacts {
    [System.IO.File]::Delete($placeFile)
    [System.IO.File]::Delete($scriptFile)
}

$deadline = $startedAt.AddSeconds(90)
$successLine = $null
$failureLine = $null
$environmentFailureLine = $null
$evidenceLog = $null
$evidenceLines = @()

while ((Get-Date) -lt $deadline -and -not $successLine -and -not $failureLine -and -not $environmentFailureLine) {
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
        $tail = Get-Content -LiteralPath $candidate.FullName -Tail 1400 -ErrorAction SilentlyContinue
        $success = Find-TestMarkerLine -Lines $tail -Marker $successPattern
        if (-not $success) {
            $success = Find-TestMarkerLine -Lines $tail -Marker $alternateSuccessPattern
        }
        $failure = Find-TestMarkerLine -Lines $tail -Marker $failurePattern
        if (-not $failure) {
            $failure = Find-TestMarkerLine -Lines $tail -Marker $alternateFailurePattern
        }
        $environmentFailure = Find-EnvironmentFailureLine -Lines $tail
        if ($success -or $failure -or $environmentFailure) {
            $evidenceLog = $candidate.FullName
            $evidenceLines = $tail | Where-Object {
                $_ -match [regex]::Escape($testId) -or
                    $_.Contains($alternateSuccessPattern) -or
                    $_.Contains($alternateFailurePattern) -or
                    $_.Contains('Authenticated : NO') -or
                    $_.Contains('Is Studio Configured User Id Present: false') -or
                    $_.Contains('show login dialog [end]') -or
                    $_.Contains('LoginDialog Error: Embedded Web Browser fail to load')
            }
            $successLine = $success
            $failureLine = $failure
            $environmentFailureLine = $environmentFailure
            break
        }
    }

    if (-not $successLine -and -not $failureLine) {
        Start-Sleep -Milliseconds 500
    }
}

if (-not $successLine) {
    $taskProcesses = Get-TestStudioProcesses
    foreach ($taskProcess in $taskProcesses) {
        Stop-Process -Id $taskProcess.ProcessId -Force -ErrorAction SilentlyContinue
    }
    if ($environmentFailureLine) {
        $record = @(
            'Result=STUDIO_ENVIRONMENT_BLOCKED',
            'Code=AUTHENTICATION_REQUIRED',
            "StudioLog=$evidenceLog",
            "StartedAt=$($startedAt.ToString('o'))"
        ) + $evidenceLines
        [System.IO.File]::WriteAllLines($outputFile, $record)
        Remove-TestArtifacts
        throw "Studio runtime environment blocked: AUTHENTICATION_REQUIRED ($environmentFailureLine)"
    }
    if ($failureLine) {
        Remove-TestArtifacts
        throw "Studio runtime test failed: $failureLine"
    }
    Remove-TestArtifacts
    throw "Studio runtime test exceeded 90 seconds without a PASS/FAIL result"
}

for ($attempt = 0; $attempt -lt 40; $attempt++) {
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

Remove-TestArtifacts

Write-Output "STUDIO_TEST_OK id=$testId output=$outputFile"
