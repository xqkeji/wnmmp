param(
	[Parameter(Mandatory = $true)][string]$OldEtc,
	[Parameter(Mandatory = $true)][string]$NewEtc
)
# Reconcile etc\ during an upgrade: whatever the new release ships stays exactly
# as shipped, whatever only this machine has is carried over from the old install.
#
# ASCII only on purpose: Windows PowerShell 5.1 reads a BOM-less file as ANSI, so
# non-ASCII literals in a .ps1 break the parse. upgrade.bat owns user-facing text.
#
# Earlier upgrades robocopied the whole old etc\ onto the new one, so the machine
# copy beat every shipped default and a release that changed etc\nginx\nginx.conf
# or etc\php\php.ini never reached an installed machine. The local edits that
# copying was protecting are not hand-written anyway: install.bat re-runs
# bin\make-ssl.bat, which puts nginx.conf and conf.d\*.conf into the local
# http/https shape, and bin\download-php.bat, which re-adds the extension= lines
# to php.ini. Both run after this script, in the new directory.
#
# Rules:
#   * a relative path the release also ships -> leave the shipped bytes alone. If
#     the local copy differs it is named on stderr, so the decision is visible
#     rather than silent: the untouched old file is still in the old install root.
#   * a relative path only the machine has -> copy it across, creating the
#     directory it needs. Those are the vhosts bin\add-site.bat wrote under
#     nginx\conf.d (never overwritten there by design) and the certificates under
#     nginx\ssl from bin\make-ssl.bat.
#   * nothing is deleted, and the old install root is never written to.
#
# stdout: "<carried> <differ>" so the caller can report one line. Per-file detail
# goes to stderr, the same split bin\upgrade-paths.ps1 uses.
$ErrorActionPreference = 'Stop'

$OldEtc = $OldEtc.TrimEnd('\')
$NewEtc = $NewEtc.TrimEnd('\')
if (-not (Test-Path -LiteralPath $OldEtc) -or -not (Test-Path -LiteralPath $NewEtc)) {
	Write-Output '0 0'
	exit 1
}

$carried = 0
$differ = 0
Get-ChildItem -LiteralPath $OldEtc -Recurse -File -Force | ForEach-Object {
	$rel = $_.FullName.Substring($OldEtc.Length).TrimStart('\')
	$dest = Join-Path $NewEtc $rel
	if (Test-Path -LiteralPath $dest) {
		$ship = Get-Item -LiteralPath $dest
		$same = ($_.Length -eq $ship.Length)
		if ($same) {
			$same = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash -eq (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
		}
		if (-not $same) {
			$differ++
			[Console]::Error.WriteLine("[etc] keep-shipped $rel")
		}
		return
	}
	# GetDirectoryName rather than Split-Path -Parent because PowerShell 5.1 has no
	# -LiteralPath on Split-Path, and -Path would glob a bracket in a path.
	$parent = [System.IO.Path]::GetDirectoryName($dest)
	if (-not (Test-Path -LiteralPath $parent)) {
		New-Item -ItemType Directory -Path $parent -Force | Out-Null
	}
	Copy-Item -LiteralPath $_.FullName -Destination $dest -Force
	$carried++
	[Console]::Error.WriteLine("[etc] carried $rel")
}
Write-Output "$carried $differ"
