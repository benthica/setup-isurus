param(
  [string]$Version = "latest",
  [string]$InstallDir = "$env:LOCALAPPDATA\Programs\yant",
  [switch]$NoPath,
  [switch]$NoVerify
)

$ErrorActionPreference = "Stop"

if ($Version -eq "latest") {
  $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/yantna/yant/releases/latest"
  $tag = $rel.tag_name
} elseif ($Version.StartsWith("v")) {
  $tag = $Version
} else {
  $tag = "v$Version"
}

$asset = "yant-windows-x86_64.zip"
$baseUrl = "https://github.com/yantna/yant/releases/download/$tag"
$tmpDir = Join-Path $env:TEMP "yant-install-$tag"
New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null

try {
  $zipPath = Join-Path $tmpDir $asset
  Write-Host "Downloading $asset ($tag)..."
  Invoke-WebRequest -Uri "$baseUrl/$asset" -OutFile $zipPath

  if (-not $NoVerify) {
    $sumsPath = Join-Path $tmpDir "SHA256SUMS"
    Invoke-WebRequest -Uri "$baseUrl/SHA256SUMS" -OutFile $sumsPath
    $line = Get-Content $sumsPath | Where-Object { $_ -match "  $asset$" } | Select-Object -First 1
    if (-not $line) { throw "Checksum entry for $asset not found in SHA256SUMS" }
    $expected = ($line -split '\s+')[0].ToLower()
    $actual = (Get-FileHash -Path $zipPath -Algorithm SHA256).Hash.ToLower()
    if ($expected -ne $actual) { throw "SHA-256 mismatch: expected $expected, got $actual" }
  }

  New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
  Expand-Archive -Path $zipPath -DestinationPath $InstallDir -Force

  if (-not $NoPath) {
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    if ($userPath -notlike "*$InstallDir*") {
      [Environment]::SetEnvironmentVariable("Path", "$userPath;$InstallDir", "User")
      $env:Path = "$env:Path;$InstallDir"
      Write-Host "Added $InstallDir to your User PATH."
    }
  }

  $exe = Join-Path $InstallDir "yant.exe"
  Write-Host "Installed Yant to $exe"
  & $exe --version
} finally {
  Remove-Item -Recurse -Force $tmpDir -ErrorAction SilentlyContinue
}
