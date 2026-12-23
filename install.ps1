param(
  [string]$Version = "latest",
  [string]$InstallDir = "$env:LOCALAPPDATA\Programs\isurus",
  [switch]$NoPath,
  [switch]$NoVerify
)

$ErrorActionPreference = "Stop"

if ($Version -eq "latest") {
  $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/__ORG_ISURUSNA__/isurus/releases/latest"
  $tag = $rel.tag_name
} elseif ($Version.StartsWith("v")) {
  $tag = $Version
} else {
  $tag = "v$Version"
}

$asset = "isurus-windows-x86_64.zip"
$baseUrl = "https://github.com/__ORG_ISURUSNA__/isurus/releases/download/$tag"
$tmpDir = Join-Path $env:TEMP "isurus-install-$tag"
New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null

try {
  $zipPath = Join-Path $tmpDir $asset
  Write-Host "Downloading $asset ($tag)..."
  Invoke-WebRequest -Uri "$baseUrl/$asset" -OutFile $zipPath

  if (-not $NoVerify) {
    $sumsPath = Join-Path $tmpDir "SHA256SUMS"
    Invoke-WebRequest -Uri "$baseUrl/SHA256SUMS" -OutFile $sumsPath
    $escapedAsset = [regex]::Escape($asset)
    $line = Get-Content $sumsPath | Where-Object { $_ -match "  $escapedAsset$" } | Select-Object -First 1
    if (-not $line) { throw "Checksum entry for $asset not found in SHA256SUMS" }
    $expected = ($line -split '\s+')[0].ToLower()
    $actual = (Get-FileHash -Path $zipPath -Algorithm SHA256).Hash.ToLower()
    if ($expected -ne $actual) { throw "SHA-256 mismatch: expected $expected, got $actual" }
  }

  New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
  Expand-Archive -Path $zipPath -DestinationPath $InstallDir -Force

  if (-not $NoPath) {
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    $entries = @()
    if ($userPath) {
      $entries = $userPath -split ';' | Where-Object { $_ -ne '' } | ForEach-Object { $_.TrimEnd('\') }
    }
    $normalizedDir = $InstallDir.TrimEnd('\')
    if ($entries -notcontains $normalizedDir) {
      $newUserPath = if ($userPath) { "$($userPath.TrimEnd(';'));$InstallDir" } else { $InstallDir }
      [Environment]::SetEnvironmentVariable("Path", $newUserPath, "User")
      $env:Path = if ($env:Path) { "$($env:Path.TrimEnd(';'));$InstallDir" } else { $InstallDir }
      Write-Host "Added $InstallDir to your User PATH."
    }
  }

  $exe = Join-Path $InstallDir "isurus.exe"
  Write-Host "Installed Isurus to $exe"
  & $exe --version
} finally {
  Remove-Item -Recurse -Force $tmpDir -ErrorAction SilentlyContinue
}
