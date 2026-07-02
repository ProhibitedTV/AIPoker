param(
    [string]$Config = "config.json",
    [int]$Port = 8765,
    [string]$Url = "http://127.0.0.1:8765",
    [string]$LockPath = "data/aipoker.pid",
    [switch]$ReplaceExisting,
    [switch]$SkipInstall,
    [switch]$StrictOllama,
    [switch]$DesktopAudio
)

$ErrorActionPreference = "Stop"
$repo = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path
$venv = Join-Path $repo ".venv"
$venvPython = Join-Path $venv "Scripts\python.exe"
$doctor = Join-Path $repo "scripts\runtime_doctor.py"
$logDir = Join-Path $repo "data"
$logFile = Join-Path $logDir "stream-headless.log"
$errLogFile = Join-Path $logDir "stream-headless.err.log"

function Write-Step($Message) {
    Write-Host "==> $Message"
}

function Invoke-ProcessChecked($FilePath, [string[]]$Arguments, $AllowedExitCodes = @(0)) {
    $display = "$FilePath $($Arguments -join ' ')"
    Write-Step $display
    & $FilePath @Arguments
    $code = $LASTEXITCODE
    if ($AllowedExitCodes -notcontains $code) {
        throw "Command failed with exit code $code`: $display"
    }
}

function Test-PythonExe($FilePath, [string[]]$PrefixArgs = @()) {
    try {
        & $FilePath @PrefixArgs -c "import encodings, sys; raise SystemExit(0 if sys.version_info >= (3, 10) else 42)" *> $null
        return $LASTEXITCODE -eq 0
    } catch {
        return $false
    }
}

function Find-SystemPython {
    $candidates = @(
        @{ File = "C:\UE_5.8\Engine\Binaries\ThirdParty\Python3\Win64\python.exe"; Args = @() },
        @{ File = "C:\Program Files\LibreOffice\program\python.exe"; Args = @() },
        @{ File = "python"; Args = @() },
        @{ File = "py"; Args = @("-3.12") },
        @{ File = "py"; Args = @("-3.11") },
        @{ File = "py"; Args = @("-3.10") }
    )
    foreach ($candidate in $candidates) {
        if (-not (Get-Command $candidate.File -ErrorAction SilentlyContinue)) {
            continue
        }
        if (Test-PythonExe $candidate.File $candidate.Args) {
            return $candidate
        }
    }
    throw "No healthy Python 3.10+ launcher found. Install Python, then rerun scripts\start_stream.ps1."
}

function Test-VenvHealthy {
    if (-not (Test-Path -LiteralPath $venvPython)) {
        return $false
    }
    return Test-PythonExe $venvPython
}

function Repair-Venv {
    if (Test-VenvHealthy) {
        Write-Step "Existing .venv Python is healthy."
        return
    }

    if (Test-Path -LiteralPath $venv) {
        $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
        $broken = Join-Path $repo ".venv.broken-$stamp"
        Write-Step "Existing .venv is unhealthy; moving it to $broken"
        Move-Item -LiteralPath $venv -Destination $broken
    }

    $python = Find-SystemPython
    Write-Step "Creating .venv with $($python.File) $($python.Args -join ' ')"
    & $python.File @($python.Args + @("-m", "venv", $venv))
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to create .venv."
    }
    if (-not (Test-VenvHealthy)) {
        throw "Created .venv but Python still failed the encodings health check."
    }
}

function Install-Dependencies {
    if ($SkipInstall) {
        Write-Step "Skipping dependency install by request."
        return
    }
    Invoke-ProcessChecked $venvPython @("-m", "pip", "install", "--upgrade", "pip")
    Invoke-ProcessChecked $venvPython @("-m", "pip", "install", "-r", "requirements.txt")
}

function Get-PortPids {
    $pattern = "^\s*TCP\s+\S+:$Port\s+\S+\s+LISTENING\s+(\d+)"
    $matches = netstat -ano -p TCP | Select-String -Pattern $pattern
    $pids = @()
    foreach ($match in $matches) {
        $pids += [int]$match.Matches[0].Groups[1].Value
    }
    return $pids | Sort-Object -Unique
}

function Stop-PortOwners {
    $pids = @(Get-PortPids)
    if (-not $pids.Count) {
        return
    }
    if (-not $ReplaceExisting) {
        throw "Port $Port is already owned by PID(s): $($pids -join ', '). Rerun with -ReplaceExisting when you are ready to restart the OBS source."
    }
    foreach ($ownerPid in $pids) {
        Write-Step "Stopping existing overlay owner PID $ownerPid"
        Stop-Process -Id $ownerPid -Force
    }
    Start-Sleep -Seconds 2
}

function Get-GitCommit {
    try {
        $commit = (& git -C $repo rev-parse --short=12 HEAD).Trim()
        if ($LASTEXITCODE -eq 0 -and $commit) {
            return $commit
        }
    } catch {
    }
    return ""
}

function Invoke-Doctor($StrictLive) {
    $args = @($doctor, "--url", $Url, "--port", "$Port", "--lock-path", $LockPath)
    if ($StrictLive) {
        $args += "--strict-live-schema"
    }
    Invoke-ProcessChecked $venvPython $args
}

function Wait-LiveSchema($ExpectedCommit) {
    $deadline = (Get-Date).AddSeconds(60)
    $lastError = ""
    while ((Get-Date) -lt $deadline) {
        try {
            $state = Invoke-RestMethod -Uri "$Url/state" -TimeoutSec 4
            $build = $state.build
            $flags = $build.live_schema_flags
            $commit = [string]$build.git_commit
            $commitOk = -not $ExpectedCommit -or $commit -eq $ExpectedCommit -or $ExpectedCommit.StartsWith($commit)
            if ($build.schema_version -eq 1 -and $flags.presentation_retention -and $flags.audio_mix_status -and $commitOk) {
                Write-Step "Live OBS state confirmed at commit $commit."
                return
            }
            $lastError = "build=$($build.schema_version), commit=$commit, retention=$($flags.presentation_retention), audio=$($flags.audio_mix_status)"
        } catch {
            $lastError = $_.Exception.Message
        }
        Start-Sleep -Seconds 2
    }
    throw "Timed out waiting for current live schema at $Url. Last result: $lastError"
}

Set-Location -LiteralPath $repo
New-Item -ItemType Directory -Force -Path $logDir | Out-Null

Repair-Venv
Install-Dependencies

if ($StrictOllama) {
    Invoke-ProcessChecked $venvPython @("-c", "from ollama_integration import get_available_models; models=get_available_models(force=True); assert models, 'No Ollama models visible'; print(models)")
}

Stop-PortOwners

$expectedCommit = Get-GitCommit
if ($expectedCommit) {
    Write-Step "Launching commit $expectedCommit"
}

$appArgs = @(
    "main.py",
    "--config", $Config,
    "--headless",
    "--continuous-play",
    "--overlay-port", "$Port",
    "--single-instance-lock", $LockPath,
    "--voice-tts-backend", "sapi"
)
if ($DesktopAudio) {
    $appArgs += "--desktop-audio"
}

Write-Step "Starting headless OBS process; log: $logFile"
$process = Start-Process -FilePath $venvPython -ArgumentList $appArgs -WorkingDirectory $repo -RedirectStandardOutput $logFile -RedirectStandardError $errLogFile -WindowStyle Hidden -PassThru
Write-Step "Started AI Poker PID $($process.Id)"

Wait-LiveSchema $expectedCommit
Invoke-Doctor $true

Write-Host ""
Write-Host "AI Poker stream is live for OBS: $Url/overlay"
Write-Host "Audio is browser-source-only unless you launched with -DesktopAudio."
