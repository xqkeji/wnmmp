param(
	[Parameter(Mandatory = $true)][string]$OldIni,
	[Parameter(Mandatory = $true)][string]$NewIni
)
# wnmmp.ini after an upgrade: the release owns the component version keys, this
# machine owns every other key.
#
# ASCII only on purpose, see bin\upgrade-etc.ps1: Windows PowerShell 5.1 reads a
# BOM-less file as ANSI and non-ASCII literals then break the parse.
#
# Earlier upgrades left the new directory with the repository's own wnmmp.ini and
# printed a reminder to re-apply rr= by hand, while copying the old file across
# instead would keep installing the old php= / xqkeji= pins. One rule covers both:
# nginx, mysql, mongodb, mongosh, php and xqkeji are taken from the new release
# (reported old -> new, because a pin this machine moved on purpose has to be
# visible), and every other key -- rr, rr_sha256, rr_url, and anything a later
# release adds that this machine has since changed -- is carried from the old file.
#
# Parsing follows bin\wnmmp-ini.bat: keys and values split on '=' or space, '#'
# and ';' comments dropped, and an empty value means unset. That last point is
# what keeps an empty "rr=" in the old file from erasing a value the new release
# ships. A key the new file does not have at all is appended.
#
# Only the new file is written, and only when something actually moved. Line
# endings and the BOM state are preserved, the same way bin\upgrade-paths.ps1
# does it.
#
# stdout: number of keys carried from the old file. Details go to stderr.
$ErrorActionPreference = 'Stop'

$VersionKeys = @('nginx', 'mysql', 'mongodb', 'mongosh', 'php', 'xqkeji')

function Get-IniMap([string]$Path) {
	$map = @{}
	if (-not (Test-Path -LiteralPath $Path)) { return $map }
	foreach ($line in [System.IO.File]::ReadAllLines($Path)) {
		$tok = $line -split '[= ]+'
		if ($tok.Count -lt 2) { continue }
		$key = $tok[0]
		if ($key -eq '' -or $key.StartsWith('#') -or $key.StartsWith(';')) { continue }
		$val = $tok[1].Trim()
		if ($val -eq '') { continue }
		$map[$key] = $val
	}
	return $map
}

$old = Get-IniMap $OldIni
$new = Get-IniMap $NewIni
if (-not (Test-Path -LiteralPath $NewIni)) {
	Write-Output 0
	exit 1
}

$bytes = [System.IO.File]::ReadAllBytes($NewIni)
$hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
$text = [System.Text.Encoding]::UTF8.GetString($bytes)
if ($hasBom) { $text = $text.Substring(1) }
$nl = "`n"
if ($text.Contains("`r`n")) { $nl = "`r`n" }

$carried = 0
foreach ($key in ($old.Keys | Sort-Object)) {
	$val = $old[$key]
	if ($VersionKeys -contains $key) {
		$ship = $new[$key]
		if ($ship -and $ship -ne $val) {
			[Console]::Error.WriteLine("[ini] $key $val -> $ship (release pin)")
		}
		continue
	}
	$esc = [regex]::Escape($key)
	$m = [regex]::Match($text, "(?m)^([ \t]*$esc[ \t]*=[ \t]*)([^\r\n]*)")
	if (-not $m.Success) {
		if (-not $text.EndsWith($nl)) { $text += $nl }
		$text += "$key=$val$nl"
		$carried++
		[Console]::Error.WriteLine("[ini] $key appended $val")
		continue
	}
	$cur = $m.Groups[2].Value.Trim()
	if ($cur -eq $val) { continue }
	$text = $text.Remove($m.Groups[2].Index, $m.Groups[2].Length).Insert($m.Groups[2].Index, $val)
	$carried++
	[Console]::Error.WriteLine("[ini] $key '$cur' -> '$val' (local)")
}

if ($carried -gt 0) {
	$enc = New-Object System.Text.UTF8Encoding($hasBom)
	[System.IO.File]::WriteAllText($NewIni, $text, $enc)
}
Write-Output $carried
