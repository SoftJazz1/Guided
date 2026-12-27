# The Update button: gets the newest Guided with GuidedAI from its GitHub page and puts it over this one.
# It installs only when you press the button. With -Look it just asks which version is the newest, and changes nothing. It sends nothing about you, and changes only files inside AddOns\Guided.
# helper.ps1 runs this beside the window. The answer is one object: ok, text, version, restart, fresh (new files came along).
param([string]$AddOns, [string]$Data, [string]$Feed, $Step, [switch]$Look)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Page = 'https://github.com/SoftJazz1/Guided/releases/download/'
function Answer($ok, $text, $version = '', $restart = $false, $fresh = $false) { [pscustomobject]@{ ok = $ok; text = $text; version = $version; restart = $restart; fresh = $fresh } }
function VersionIn($toc) { $m = [regex]::Match([IO.File]::ReadAllText($toc), '(?m)^## Version: (\d+\.\d+\.\d+)\s*$'); if (-not $m.Success) { throw 'The version number is missing.' }; [version]$m.Groups[1].Value }
function Same($a, $b) { (Test-Path -LiteralPath $b) -and (Get-FileHash -LiteralPath $a).Hash -eq (Get-FileHash -LiteralPath $b).Hash }

$home_ = Join-Path $AddOns 'Guided'
$work = Join-Path $Data 'update'
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    # A linked folder leads somewhere else, such as a copy someone is working on.
    if ((Get-Item -LiteralPath $home_).Attributes -band [IO.FileAttributes]::ReparsePoint) { return Answer $false 'The Guided folder is a link to another folder, so it is left alone.' }
    $mine = VersionIn (Join-Path $home_ 'Guided.toc')
    $Step.text = 'Looking'
    try { $release = Invoke-RestMethod -Uri $Feed -UseBasicParsing -TimeoutSec 20 -Headers @{ 'User-Agent' = 'GuidedAI' } }
    catch { return Answer $false "GitHub didn't answer. Check your connection and try again in a while." }
    if ([string]$release.tag_name -notmatch '^v(\d+\.\d+\.\d+)$') { return Answer $false "The newest version on GitHub couldn't be read." }
    $new = [version]$Matches[1]
    if ($new -eq $mine) { return Answer $true "You have the newest version, $mine." "$mine" }
    if ($new -lt $mine) { return Answer $true "You have $mine, which is newer than $new on GitHub." "$mine" }

    $file = @($release.assets | Where-Object { $_.name -eq "Guided-$new-with-AI.zip" })[0]
    if (-not $file) { return Answer $false "Version $new has no download with GuidedAI yet. Try again later." }
    if ($Look) { return Answer $true "Update available: $new." "$new" $false $true }
    $from = [string]$file.browser_download_url
    $trusted = if ($Feed -like 'https://api.github.com/*') { $Page } else { $Feed.Substring(0, $Feed.LastIndexOf('/') + 1) } # the second one is for tests
    if (-not $from.StartsWith($trusted, 'Ordinal') -or [string]$file.digest -notmatch '^sha256:[0-9a-f]{64}$' -or [long]$file.size -gt 100MB) { return Answer $false "The download for $new doesn't look right, so nothing was changed." }

    $Step.text = "Getting $new"
    if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
    $fresh = Join-Path $work 'new'; $old = Join-Path $work 'old'
    [void](New-Item -ItemType Directory -Force $fresh, $old)
    $zip = Join-Path $work 'Guided.zip'
    try { Invoke-WebRequest -Uri $from -OutFile $zip -UseBasicParsing -TimeoutSec 120 -Headers @{ 'User-Agent' = 'GuidedAI' } }
    catch { return Answer $false "The download didn't finish. Nothing was changed." }
    if ('sha256:' + (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower() -ne $file.digest) { return Answer $false 'The download arrived damaged. Nothing was changed. Try again.' }

    # Everything has to belong in the Guided folder.
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $root = [IO.Path]::GetFullPath((Join-Path $fresh 'Guided')) + '\'
    $box = [IO.Compression.ZipFile]::OpenRead($zip)
    try {
        foreach ($one in $box.Entries) {
            $to = [IO.Path]::GetFullPath((Join-Path $fresh $one.FullName))
            if (-not $to.StartsWith($root, 'OrdinalIgnoreCase')) { return Answer $false 'The download holds files that are not part of Guided. Nothing was changed.' }
            if ($one.FullName.EndsWith('/')) { continue }
            [void](New-Item -ItemType Directory -Force (Split-Path $to))
            [IO.Compression.ZipFileExtensions]::ExtractToFile($one, $to, $false)
        }
    } finally { $box.Dispose() }
    if ((VersionIn ($root + 'Guided.toc')) -ne $new -or -not (Test-Path -LiteralPath ($root + 'GuidedAI\helper.ps1'))) { return Answer $false 'The download is incomplete. Nothing was changed.' }

    # Only what differs is written, the version number last, so a half-finished update can simply be run again.
    $Step.text = 'Installing'
    $names = @(Get-ChildItem -LiteralPath $root -Recurse -File | ForEach-Object { $_.FullName.Substring($root.Length) } | Where-Object { -not (Same ($root + $_) (Join-Path $home_ $_)) } | Sort-Object { $_ -eq 'Guided.toc' })
    $added = New-Object Collections.ArrayList; $swapped = New-Object Collections.ArrayList
    try {
        foreach ($name in $names) {
            $to = Join-Path $home_ $name; $keep = Join-Path $old $name
            if (Test-Path -LiteralPath $to) {
                [void](New-Item -ItemType Directory -Force (Split-Path $keep)); Copy-Item -LiteralPath $to -Destination $keep
                [void]$swapped.Add($name)
            } else { [void](New-Item -ItemType Directory -Force (Split-Path $to)); [void]$added.Add($name) }
            for ($i = 0; ; $i++) { try { Copy-Item -LiteralPath ($root + $name) -Destination $to -Force; break } catch { if ($i -ge 4) { throw }; Start-Sleep -Milliseconds 200 } }
        }
    } catch {
        $why = $_.Exception.Message; $left = 0
        foreach ($name in $swapped) { $to = Join-Path $home_ $name; $keep = Join-Path $old $name; try { if (-not (Same $keep $to)) { Copy-Item -LiteralPath $keep -Destination $to -Force } } catch { $left++ } }
        foreach ($name in $added) { $to = Join-Path $home_ $name; if (Test-Path -LiteralPath $to) { try { Remove-Item -LiteralPath $to -Force } catch { $left++ } } }
        if ($left) { return Answer $false "The update stopped halfway. Close WoW and press Update again. ($why)" }
        return Answer $false "The update couldn't be installed, so $mine was put back. Close WoW and try again. ($why)"
    }
    return Answer $true "Updated to $new." "$new" $true ($added.Count -gt 0)
} catch { return Answer $false "The update didn't work: $($_.Exception.Message)" }
