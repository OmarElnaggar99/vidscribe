param(
    [Parameter(Mandatory=$true)]
    [ValidateSet('audio', 'video')]
    [string]$Mode,

    [Parameter(Mandatory=$true)]
    [string]$InputPath,

    [Parameter(Mandatory=$true)]
    [string]$OutputDir,

    [int]$StartSec = 0,
    [int]$StopSec = 0,
    [int]$ChunkMinutes = 0,
    [int]$VideoBitrate = 220000,
    [int]$Fps = 3,
    [ValidateSet('Qvga', 'Vga')]
    [string]$Quality = 'Qvga'
)

$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Media.Transcoding.MediaTranscoder, Windows.Media.Transcoding, ContentType = WindowsRuntime]
$null = [Windows.Media.MediaProperties.MediaEncodingProfile, Windows.Media.MediaProperties, ContentType = WindowsRuntime]
$null = [Windows.Storage.Streams.RandomAccessStream, Windows.Storage.Streams, ContentType = WindowsRuntime]

$asTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
})[0]
$asTaskProg = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncActionWithProgress`1'
})[0]

function Await-WinRT($op, $resultType) {
    $m = $asTaskGeneric.MakeGenericMethod($resultType)
    $t = $m.Invoke($null, @($op))
    $t.Wait()
    return $t.Result
}

function Await-WinRTProg($op) {
    $m = $asTaskProg.MakeGenericMethod([double])
    $t = $m.Invoke($null, @($op))
    $t.Wait()
}

function Get-MediaDurationSeconds($filePath) {
    try {
        $shell = New-Object -ComObject Shell.Application
        $folder = $shell.Namespace((Split-Path -Parent $filePath))
        $item = $folder.ParseName((Split-Path -Leaf $filePath))
        # Property 27 is Length (HH:MM:SS) on Windows
        $lenStr = $folder.GetDetailsOf($item, 27)
        if ($lenStr -match '^(\d+):(\d+):(\d+)$') {
            return ([int]$Matches[1] * 3600) + ([int]$Matches[2] * 60) + [int]$Matches[3]
        }
    } catch {}
    return 0
}

function Invoke-Transcode($srcPath, $outPath, $profile, $trimStart, $trimStop) {
    if (Test-Path -LiteralPath $outPath) { Remove-Item -LiteralPath $outPath -Force }
    $transcoder = New-Object Windows.Media.Transcoding.MediaTranscoder
    if ($trimStart -gt 0) { $transcoder.TrimStartTime = [TimeSpan]::FromSeconds($trimStart) }
    if ($trimStop -gt 0) { $transcoder.TrimStopTime = [TimeSpan]::FromSeconds($trimStop) }

    $inStream = [System.IO.File]::OpenRead($srcPath)
    $outStream = [System.IO.File]::Create($outPath)
    try {
        $inRas = [System.IO.WindowsRuntimeStreamExtensions]::AsRandomAccessStream($inStream)
        $outRas = [System.IO.WindowsRuntimeStreamExtensions]::AsRandomAccessStream($outStream)
        $prep = Await-WinRT ($transcoder.PrepareStreamTranscodeAsync($inRas, $outRas, $profile)) ([Windows.Media.Transcoding.PrepareTranscodeResult])
        if (-not $prep.CanTranscode) {
            return "FAILED|$($prep.FailureReason)"
        }
        Await-WinRTProg ($prep.TranscodeAsync())
        return "OK"
    } finally {
        $outStream.Dispose()
        $inStream.Dispose()
    }
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null

$vidExts = @('.mp4','.m4v','.wmv','.mov','.mkv','.avi','.3gp','.mpg','.mpeg')
$items = @()
if (Test-Path -LiteralPath $InputPath -PathType Container) {
    $items = Get-ChildItem -LiteralPath $InputPath -File | Where-Object { $vidExts -contains $_.Extension.ToLower() } | Sort-Object Name
} elseif (Test-Path -LiteralPath $InputPath -PathType Leaf) {
    $items = @(Get-Item -LiteralPath $InputPath)
} else {
    throw "InputPath not found: $InputPath"
}

$idx = 0
foreach ($f in $items) {
    $idx++
    $prefix = '{0:D2}' -f $idx
    $safeBase = ($f.BaseName -replace '[^\w\-\.\s]', '_') -replace '\s+', '_'
    if ($safeBase.Length -gt 55) { $safeBase = $safeBase.Substring(0, 55) }

    if ($Mode -eq 'audio') {
        if ($f.Extension.ToLower() -eq '.m4a' -and ($StartSec -gt 0 -or $ChunkMinutes -gt 0)) {
            throw "Do NOT trim .m4a files directly (produces malformed AAC headers). Pass the source video (.mp4/.m4v) instead."
        }
        $profile = [Windows.Media.MediaProperties.MediaEncodingProfile]::CreateM4a([Windows.Media.MediaProperties.AudioEncodingQuality]::Low)

        if ($ChunkMinutes -gt 0 -and $StartSec -eq 0 -and $StopSec -eq 0) {
            $durSec = Get-MediaDurationSeconds $f.FullName
            $chunkSec = $ChunkMinutes * 60
            if ($durSec -gt $chunkSec) {
                $part = 0
                for ($s = 0; $s -lt $durSec; $s += $chunkSec) {
                    $part++
                    $e = [math]::Min($s + $chunkSec, $durSec)
                    $outName = "${prefix}_${safeBase}_part$('{0:D2}' -f $part).m4a"
                    $outPath = Join-Path $OutputDir $outName
                    $status = Invoke-Transcode $f.FullName $outPath $profile $s $e
                    if ($status -ne 'OK') {
                        Write-Output "$status|$($f.Name)|part$part"
                        continue
                    }
                    $szMB = [math]::Round((Get-Item -LiteralPath $outPath).Length / 1MB, 2)
                    $warn = if ($szMB -gt 12) { 'WARN_OVER_12MB' } else { 'OK' }
                    Write-Output "$warn|$outName|$($f.Name)|${s}s-${e}s|${szMB} MB"
                }
                continue
            }
        }

        $trimTag = if ($StartSec -gt 0 -or $StopSec -gt 0) { "_${StartSec}s_${StopSec}s" } else { '' }
        $outName = "${prefix}_${safeBase}${trimTag}.m4a"
        $outPath = Join-Path $OutputDir $outName
        $status = Invoke-Transcode $f.FullName $outPath $profile $StartSec $StopSec
        if ($status -ne 'OK') {
            Write-Output "$status|$($f.Name)"
            continue
        }
        $szMB = [math]::Round((Get-Item -LiteralPath $outPath).Length / 1MB, 2)
        $warn = if ($szMB -gt 12) { 'WARN_OVER_12MB' } else { 'OK' }
        Write-Output "$warn|$outName|$($f.Name)|${szMB} MB"
    } else {
        $trimTag = if ($StartSec -gt 0 -or $StopSec -gt 0) { "_${StartSec}s_${StopSec}s" } else { '' }
        $outName = "${prefix}_${safeBase}${trimTag}_low.mp4"
        $qEnum = if ($Quality -eq 'Vga') { [Windows.Media.MediaProperties.VideoEncodingQuality]::Vga } else { [Windows.Media.MediaProperties.VideoEncodingQuality]::Qvga }
        $profile = [Windows.Media.MediaProperties.MediaEncodingProfile]::CreateMp4($qEnum)
        $profile.Video.Bitrate = [uint32]$VideoBitrate
        $profile.Video.FrameRate.Numerator = [uint32]$Fps
        $profile.Video.FrameRate.Denominator = 1
        $profile.Audio.Bitrate = 48000
        $profile.Audio.ChannelCount = 1

        $outPath = Join-Path $OutputDir $outName
        $status = Invoke-Transcode $f.FullName $outPath $profile $StartSec $StopSec
        if ($status -ne 'OK') {
            Write-Output "$status|$($f.Name)"
            continue
        }
        $szMB = [math]::Round((Get-Item -LiteralPath $outPath).Length / 1MB, 2)
        $warn = if ($szMB -gt 12) { 'WARN_OVER_12MB' } else { 'OK' }
        Write-Output "$warn|$outName|$($f.Name)|${szMB} MB"
    }
}
