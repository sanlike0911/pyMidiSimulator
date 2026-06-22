#requires -Version 5
# 正典 spec を docs/vendor/spec/ へ取り込む（読み取り専用ミラー）。
# Usage:
#   ./Tools/sync-spec.ps1 -Tag vX.Y.Z
#   ./Tools/sync-spec.ps1 -Tag vX.Y.Z -LocalPath C:/Users/ID5665/project/Hot/kuuhug-controller-spec
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)][string]$Tag,
  [string]$LocalPath,
  [string]$RepoUrl = 'https://github.com/sanlike0911/kuuhug-controller-spec.git'
)
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot                      # Tools/ -> repo root
$dest = Join-Path $repoRoot 'docs/vendor/spec'
$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("spec-sync-" + [System.Guid]::NewGuid().ToString('N'))
try {
  New-Item -ItemType Directory -Force -Path $tmp | Out-Null
  if ($LocalPath) {
    git -C $LocalPath rev-parse $Tag *> $null                     # タグ存在を検証
    $archive = Join-Path $tmp 'spec.tar'
    git -C $LocalPath archive --format=tar -o $archive $Tag       # バイナリはパイプせずファイル経由
    tar -x -f $archive -C $tmp
    $sha = (git -C $LocalPath rev-parse "$Tag^{commit}").Trim()    # 注釈付きタグでもコミット SHA を得る（peel）
    $source = $LocalPath
  } else {
    git clone --depth 1 --branch $Tag $RepoUrl (Join-Path $tmp 'clone')
    Copy-Item -Recurse -Force (Join-Path $tmp 'clone/*') $tmp
    $sha = (git -C (Join-Path $tmp 'clone') rev-parse HEAD).Trim()
    $source = $RepoUrl
  }
  if (-not (Test-Path (Join-Path $tmp 'spec'))) { throw "spec/ not found in $Tag" }
  if (Test-Path $dest) { Remove-Item -Recurse -Force $dest }
  New-Item -ItemType Directory -Force -Path $dest | Out-Null
  Copy-Item -Recurse -Force (Join-Path $tmp 'spec/*') $dest
  $stamp = @("tag: $Tag", "commit: $sha", "source: $source", "synced: $((Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz'))") -join "`n"
  $utf8NoBom = New-Object System.Text.UTF8Encoding $false
  [System.IO.File]::WriteAllText((Join-Path $dest '.spec-version'), $stamp, $utf8NoBom)
  $notice = "# DO NOT EDIT`n`n``kuuhug-controller-spec`` の読み取り専用ミラー。上流を編集→タグ→ ``Tools/sync-spec.ps1`` を再実行すること。`nVersion: ``.spec-version`` 参照。"
  [System.IO.File]::WriteAllText((Join-Path $dest 'README.md'), $notice, $utf8NoBom)
  Write-Host "Synced spec $Tag -> docs/vendor/spec ($sha)"
} finally {
  if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
}
