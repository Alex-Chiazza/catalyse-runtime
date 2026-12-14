#Requires -Version 7.6
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $UpstreamArchive,
    [Parameter(Mandatory)][string] $Candidate,
    [Parameter(Mandatory)][string] $OutputDirectory
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if (-not $IsWindows) { throw 'Package on Windows with the accepted Windows candidate.' }
$provenance = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'provenance.json') -Raw | ConvertFrom-Json
foreach ($inputFile in @(
    @($UpstreamArchive, $provenance.upstream.archiveSha256),
    @($Candidate, $provenance.build.binarySha256),
    @((Join-Path $PSScriptRoot $provenance.patch.file), $provenance.patch.sha256)
)) {
    if ((Get-FileHash -LiteralPath $inputFile[0] -Algorithm SHA256).Hash -ine $inputFile[1]) { throw 'Package input checksum mismatch.' }
}
if ((Get-Item -LiteralPath $Candidate).Length -ne $provenance.build.binaryBytes) { throw 'Candidate size mismatch.' }
if (-not [IO.Path]::IsPathFullyQualified($OutputDirectory)) { throw 'OutputDirectory must be absolute.' }
$outputRoot = [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetFullPath($OutputDirectory))
New-Item -ItemType Directory -Path $outputRoot -Force | Out-Null
$archive = Join-Path $outputRoot ('codex-' + $provenance.distributionVersion + '-windows-x64.zip')
if (Test-Path -LiteralPath $archive) { throw 'Output archive already exists; choose a fresh output directory.' }
$stage = Join-Path $outputRoot ('codex-package-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
$complete = $false
try {
    & (Join-Path $env:SystemRoot 'System32\tar.exe') -xf $UpstreamArchive -C $stage
    if ($LASTEXITCODE -ne 0) { throw 'Upstream package extraction failed.' }
    $originalFiles = @(Get-ChildItem -LiteralPath $stage -File -Recurse | Sort-Object FullName -Culture 'en-GB' | ForEach-Object {
        [ordered]@{ path = [IO.Path]::GetRelativePath($stage, $_.FullName).Replace('\', '/'); sha256 = (Get-FileHash -LiteralPath $_.FullName).Hash.ToLowerInvariant() }
    })
    $main = @($originalFiles | Where-Object { $_.sha256 -ceq $provenance.upstream.binarySha256 })
    if ($main.Count -ne 1) { throw 'Upstream package must contain exactly one pinned main executable.' }
    Copy-Item -LiteralPath $Candidate -Destination (Join-Path $stage $main[0].path) -Force
    $notices = Join-Path $stage 'catalyse-provenance'
    New-Item -ItemType Directory -Path $notices | Out-Null
    foreach ($name in @('LICENSE', 'NOTICE', 'README.md', 'provenance.json', $provenance.patch.file)) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination $notices
    }
    $retained = @($originalFiles | Where-Object { $_.path -cne $main[0].path })
    [IO.File]::WriteAllText((Join-Path $notices 'retained-upstream-files.json'), ($retained | ConvertTo-Json -Depth 4) + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))
    $stream = [IO.File]::Open($archive, [IO.FileMode]::CreateNew)
    try {
        $zip = [IO.Compression.ZipArchive]::new($stream, [IO.Compression.ZipArchiveMode]::Create, $true)
        try {
            foreach ($file in @(Get-ChildItem -LiteralPath $stage -File -Recurse | Sort-Object FullName -Culture 'en-GB')) {
                $relative = [IO.Path]::GetRelativePath($stage, $file.FullName).Replace('\', '/')
                $entry = $zip.CreateEntry($relative, [IO.Compression.CompressionLevel]::Optimal)
                $entry.LastWriteTime = [DateTimeOffset]::new(2026, 11, 18, 0, 0, 0, [TimeSpan]::Zero)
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
        binaryPath = $main[0].path
        binarySha256 = $provenance.build.binarySha256
        retainedUpstreamFiles = $retained.Count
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
