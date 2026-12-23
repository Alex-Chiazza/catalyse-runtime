#Requires -Version 7.6
# Builds the catalyse.3 package from the pinned catalyse.2 package: the three executables
# built from the catalyse.3 source replace their catalyse.2 counterparts, and every other
# file is kept and checked against the hashes catalyse.2 recorded for the upstream files.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $BaseArchive,
    [Parameter(Mandatory)][string] $Candidate,
    [Parameter(Mandatory)][string] $RunnerCandidate,
    [Parameter(Mandatory)][string] $SetupCandidate,
    [Parameter(Mandatory)][string] $OutputDirectory
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if (-not $IsWindows) { throw 'Package on Windows with the accepted Windows candidates.' }
$provenance = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'provenance.json') -Raw | ConvertFrom-Json
$replaced = @(
    @{ Candidate = $Candidate; Entry = $provenance.build },
    @{ Candidate = $RunnerCandidate; Entry = $provenance.runner },
    @{ Candidate = $SetupCandidate; Entry = $provenance.setup }
)
foreach ($inputFile in @(
    @($BaseArchive, $provenance.base.archiveSha256),
    @((Join-Path $PSScriptRoot $provenance.patch.file), $provenance.patch.sha256)
) + @($replaced | ForEach-Object { , @($_.Candidate, $_.Entry.binarySha256) })) {
    if ((Get-FileHash -LiteralPath $inputFile[0] -Algorithm SHA256).Hash -ine $inputFile[1]) { throw "Package input checksum mismatch: $($inputFile[0])" }
}
foreach ($item in $replaced) {
    if ((Get-Item -LiteralPath $item.Candidate).Length -ne $item.Entry.binaryBytes) { throw "Candidate size mismatch: $($item.Candidate)" }
}
if (-not [IO.Path]::IsPathFullyQualified($OutputDirectory)) { throw 'OutputDirectory must be absolute.' }
$outputRoot = [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetFullPath($OutputDirectory))
New-Item -ItemType Directory -Path $outputRoot -Force | Out-Null
$archive = Join-Path $outputRoot ('codex-' + $provenance.distributionVersion + '-windows-x64.zip')
if (Test-Path -LiteralPath $archive) { throw 'Output archive already exists; choose a fresh output directory.' }
$stage = Join-Path $outputRoot ('codex-package-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
$complete = $false
try {
    [IO.Compression.ZipFile]::ExtractToDirectory($BaseArchive, $stage)
    $notices = Join-Path $stage 'catalyse-provenance'
    $retained = Get-Content -LiteralPath (Join-Path $notices 'retained-upstream-files.json') -Raw | ConvertFrom-Json
    Remove-Item -LiteralPath $notices -Recurse -Force
    $replacedPaths = @($replaced | ForEach-Object { $_.Entry.path })
    $files = @(Get-ChildItem -LiteralPath $stage -File -Recurse | ForEach-Object { [IO.Path]::GetRelativePath($stage, $_.FullName).Replace('\', '/') })
    # Exactly the recorded upstream files plus the replaced executables, nothing else.
    if (@($files | Where-Object { $_ -cnotin $replacedPaths -and $_ -cnotin @($retained.path) }).Count -or
        @($replacedPaths | Where-Object { $_ -cnotin $files }).Count) { throw 'The base package does not have the expected files.' }
    $kept = @($retained | Where-Object { $_.path -cnotin $replacedPaths })
    foreach ($file in $kept) {
        if ((Get-FileHash -LiteralPath (Join-Path $stage $file.path)).Hash -ine $file.sha256) { throw "Retained upstream file changed: $($file.path)" }
    }
    $setupUpstream = @($retained | Where-Object { $_.path -ceq $provenance.setup.path })
    if ($setupUpstream.Count -ne 1 -or $setupUpstream[0].sha256 -ine $provenance.base.upstreamSetupSha256) { throw 'The base package does not hold the pinned upstream setup helper.' }
    foreach ($item in $replaced) { Copy-Item -LiteralPath $item.Candidate -Destination (Join-Path $stage $item.Entry.path) -Force }
    New-Item -ItemType Directory -Path $notices | Out-Null
    foreach ($name in @('LICENSE', 'NOTICE', 'README.md', 'provenance.json', $provenance.patch.file)) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination $notices
    }
    [IO.File]::WriteAllText((Join-Path $notices 'retained-upstream-files.json'), ($kept | ConvertTo-Json -Depth 4) + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))
    $stream = [IO.File]::Open($archive, [IO.FileMode]::CreateNew)
    try {
        $zip = [IO.Compression.ZipArchive]::new($stream, [IO.Compression.ZipArchiveMode]::Create, $true)
        try {
            foreach ($file in @(Get-ChildItem -LiteralPath $stage -File -Recurse | Sort-Object FullName -Culture 'en-GB')) {
                $relative = [IO.Path]::GetRelativePath($stage, $file.FullName).Replace('\', '/')
                $entry = $zip.CreateEntry($relative, [IO.Compression.CompressionLevel]::Optimal)
                $entry.LastWriteTime = [DateTimeOffset]::new(2026, 12, 18, 0, 0, 0, [TimeSpan]::Zero)
                $inputStream = [IO.File]::OpenRead($file.FullName)
                $entryStream = $entry.Open()
                try { $inputStream.CopyTo($entryStream) } finally { $entryStream.Dispose(); $inputStream.Dispose() }
            }
        } finally { $zip.Dispose() }
    } finally { $stream.Dispose() }
    $complete = $true
    [ordered]@{
        archive = $archive
        archiveSha256 = (Get-FileHash -LiteralPath $archive).Hash.ToLowerInvariant()
        binarySha256 = $provenance.build.binarySha256
        runnerSha256 = $provenance.runner.binarySha256
        setupSha256 = $provenance.setup.binarySha256
        retainedUpstreamFiles = $kept.Count
        bytes = (Get-Item -LiteralPath $archive).Length
    } | ConvertTo-Json
}
finally {
    $resolvedStage = [IO.Path]::GetFullPath($stage)
    if (-not $resolvedStage.StartsWith($outputRoot + '\', [StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetFileName($resolvedStage) -notmatch '^codex-package-[a-f0-9]{32}$') { throw 'Package cleanup path refused.' }
    Remove-Item -LiteralPath $resolvedStage -Recurse -Force
    if (-not $complete -and (Test-Path -LiteralPath $archive)) { Remove-Item -LiteralPath $archive -Force }
}
