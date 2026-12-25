param(
	[Parameter(Mandatory = $true)][string]$OldRoot,
	[Parameter(Mandatory = $true)][string]$NewRoot
)
# Recreate the directory junctions that robocopy cannot carry over.
#
# A site whose packages come from local source trees is wired with composer path
# repositories, and composer writes those as directory junctions under
# www\<site>\vendor\xqkeji\. robocopy has no flag for them on this platform:
# without one it follows the link and copies the whole source tree into the
# destination (so the package stops being the working copy), and with /XJ it
# skips the link so the package is simply missing. Either way the site stops
# resolving classes after the move, and a junction whose target no longer exists
# makes robocopy return 8, which upgrade.bat would report as an incomplete copy.
#
# So upgrade.bat migrates with /XJ and calls this once, which lists the links in
# the old tree and makes the same link at the same relative path in the new tree.
# mklink is used rather than New-Item -ItemType Junction because New-Item refuses
# a target that does not exist, and keeping the link is what tells the user which
# package was source-linked and where it pointed; a missing target is counted
# separately so the caller can say those need re-pointing by hand, since the new
# location of a source tree outside this install is not something either script
# can guess. The two counts go to stdout as "<made> <dead>", details to stderr.
$ErrorActionPreference = 'Stop'
$OldRoot = $OldRoot.TrimEnd('\')
$NewRoot = $NewRoot.TrimEnd('\')
if ($OldRoot -eq '' -or $NewRoot -eq '' -or $OldRoot -eq $NewRoot) { Write-Output '0 0'; exit 0 }

$links = @()
foreach ($rel in @('www', 'etc', 'data\mysql', 'data\mongodb')) {
	$dir = Join-Path $OldRoot $rel
	if (-not (Test-Path -LiteralPath $dir)) { continue }
	$links += @(Get-ChildItem -LiteralPath $dir -Recurse -Force -Directory -ErrorAction SilentlyContinue | Where-Object { $_.LinkType })
}

# A link found inside another link would be recreated through the outer junction
# and land in the source tree instead of the new install, so only the outermost
# ones are kept.
$paths = @($links | ForEach-Object { $_.FullName.TrimEnd('\') })
$made = 0
$dead = 0
foreach ($l in $links) {
	$full = $l.FullName.TrimEnd('\')
	$nested = $false
	foreach ($o in $paths) {
		if ($o -ne $full -and $full.StartsWith($o + '\')) { $nested = $true; break }
	}
	if ($nested) { [Console]::Error.WriteLine("[links] nested skipped $full"); continue }
	$rel = $full.Substring($OldRoot.Length).TrimStart('\')
	$dst = Join-Path $NewRoot $rel
	$tgt = ($l.Target | Select-Object -First 1)
	if (-not $tgt) { [Console]::Error.WriteLine("[links] no target $rel"); continue }
	# A link into the old install itself must follow the move, or the new tree would
	# keep reaching back into the directory kept for rollback. A link out of it,
	# which is what a composer path repository to a source tree is, stays as it was.
	if ($tgt.StartsWith($OldRoot + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
		$tgt = $NewRoot + $tgt.Substring($OldRoot.Length)
	}
	if (Test-Path -LiteralPath $dst) {
		if (@(Get-ChildItem -LiteralPath $dst -Force -Recurse -ErrorAction SilentlyContinue).Count -gt 0) {
			[Console]::Error.WriteLine("[links] kept non-empty $rel")
			continue
		}
		Remove-Item -LiteralPath $dst -Force
	}
	# GetDirectoryName rather than Split-Path -Parent because PowerShell 5.1 has no
	# -LiteralPath on Split-Path, and -Path would glob a bracket in a path.
	$parent = [System.IO.Path]::GetDirectoryName($dst)
	if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
	& cmd.exe /c "mklink /J `"$dst`" `"$tgt`"" | Out-Null
	if (-not (Test-Path -LiteralPath $dst)) { [Console]::Error.WriteLine("[links] failed $rel"); continue }
	if (-not (Test-Path -LiteralPath $tgt)) { $dead++ }
	$made++
	[Console]::Error.WriteLine("[links] $rel -> $tgt")
}
Write-Output "$made $dead"
