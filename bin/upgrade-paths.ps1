param(
	[Parameter(Mandatory = $true)][string]$OldRoot,
	[Parameter(Mandatory = $true)][string]$NewRoot
)
# Rewrite the install root path inside the migrated config tree.
#
# wnmmp writes absolute paths into its own configs: nginx vhosts carry
# root/fastcgi_param/ssl paths, a "# PHP backend: rr ... dir=" mark that
# bin\rr-util.bat parses, and php.ini carries extension_dir. Moving the install
# to a sibling directory breaks every one of them, so upgrade.bat copies the tree
# first and calls this once with old and new root.
#
# Only etc\ is touched, never www\: a project's own files may mention absolute
# paths that belong to the project rather than to this install, and rewriting
# those silently is worse than leaving them.
#
# Rewriting is done in PowerShell rather than in batch because a config line such
# as "if (!-e $request_filename)" is ordinary in these vhosts, and a batch loop
# with delayed expansion swallows the two exclamation marks. Line endings and the
# BOM state of each file are preserved, and the count of rewritten paths goes to
# stdout so the caller can report it.
$ErrorActionPreference = 'Stop'
$OldRoot = $OldRoot.TrimEnd('\')
$NewRoot = $NewRoot.TrimEnd('\')
if ($OldRoot -eq '' -or $NewRoot -eq '' -or $OldRoot -eq $NewRoot) { Write-Output 0; exit 0 }

$root = Join-Path $NewRoot 'etc'
if (-not (Test-Path -LiteralPath $root)) { Write-Output 0; exit 0 }

$OldFwd = $OldRoot.Replace('\', '/')
$NewFwd = $NewRoot.Replace('\', '/')
$total = 0
Get-ChildItem -LiteralPath $root -Recurse -File -Include *.conf, *.ini | ForEach-Object {
	$p = $_.FullName
	$bytes = [System.IO.File]::ReadAllBytes($p)
	$hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
	$text = [System.Text.Encoding]::UTF8.GetString($bytes)
	if ($hasBom) { $text = $text.Substring(1) }
	$n = ([regex]::Matches($text, [regex]::Escape($OldRoot))).Count
	$n += ([regex]::Matches($text, [regex]::Escape($OldFwd))).Count
	if ($n -eq 0) { return }
	$text = $text.Replace($OldRoot, $NewRoot).Replace($OldFwd, $NewFwd)
	$enc = New-Object System.Text.UTF8Encoding($hasBom)
	[System.IO.File]::WriteAllText($p, $text, $enc)
	$total += $n
	[Console]::Error.WriteLine("[paths] $($_.Name) $n")
}
Write-Output $total
