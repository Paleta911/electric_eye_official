$ErrorActionPreference = 'Stop'

$repoRoot = $PSScriptRoot
$envPath = Join-Path $repoRoot '.env'
$templatePath = Join-Path $repoRoot '.env.example'
$venvPython = Join-Path $repoRoot '.venv\Scripts\python.exe'
$nodeVersionFile = Join-Path $repoRoot '.nvmrc'

function Require-Command([string]$Name, [string]$InstallHint) {
  if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
    throw "$Name no está instalado o no está en PATH. $InstallHint"
  }
}

function New-Secret {
  $bytes = New-Object byte[] 48
  $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
  try {
    $rng.GetBytes($bytes)
  } finally {
    $rng.Dispose()
  }
  return [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_')
}

function Set-EnvValue([System.Collections.Generic.List[string]]$Lines, [string]$Name, [string]$Value) {
  $prefix = "$Name="
  $index = -1
  for ($i = 0; $i -lt $Lines.Count; $i++) {
    if ($Lines[$i].StartsWith($prefix, [System.StringComparison]::Ordinal)) {
      $index = $i
      break
    }
  }

  if ($index -ge 0) {
    $Lines[$index] = "$prefix$Value"
  } else {
    [void]$Lines.Add("$prefix$Value")
  }
}

Require-Command 'node' 'Instala Node.js 22.22.3 (la versión indicada en .nvmrc).'
Require-Command 'npm.cmd' 'Instala Node.js con npm.'
Require-Command 'py' 'Instala Python 3.13 x64 y el Python Install Manager.'
Require-Command 'cmake' 'Instala CMake y agrégalo al PATH para compilar dlib.'

$nodeVersion = (& node -p 'process.versions.node').Trim()
$requiredNodeVersion = [System.IO.File]::ReadAllText($nodeVersionFile).Trim().TrimStart('v')
if ($nodeVersion -ne $requiredNodeVersion) {
  throw "Se requiere Node.js $requiredNodeVersion, indicado en .nvmrc; está activo $nodeVersion. Usa nvm install y nvm use $requiredNodeVersion si utilizas NVM."
}

$pythonVersionOutput = & py -3.13 --version 2>&1
if ($LASTEXITCODE -ne 0 -or $pythonVersionOutput -notmatch '^Python 3\.13\.') {
  throw 'No se encontró Python 3.13 x64. Instálalo y vuelve a ejecutar setup.ps1.'
}
$pythonBits = (& py -3.13 -c 'import struct; print(struct.calcsize("P") * 8)').Trim()
if ($LASTEXITCODE -ne 0 -or $pythonBits -ne '64') {
  throw 'Python debe ser de 64 bits. Instala Python 3.13 x64 y vuelve a ejecutar setup.ps1.'
}

$cmakeVersionOutput = (& cmake --version | Select-Object -First 1)
if ($cmakeVersionOutput -notmatch 'cmake version (\d+)\.(\d+)') {
  throw 'No se pudo identificar la versión de CMake.'
}
$cmakeMajor = [int]$Matches[1]
$cmakeMinor = [int]$Matches[2]
if ($cmakeMajor -lt 3 -or ($cmakeMajor -eq 3 -and $cmakeMinor -lt 17)) {
  throw "Se requiere CMake 3.17 o posterior; está activo: $cmakeVersionOutput"
}

$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
if (-not (Test-Path -LiteralPath $vswhere)) {
  throw 'Falta Microsoft Visual Studio Build Tools con la carga Desarrollo para escritorio con C++. Se necesita para compilar dlib.'
}
$vsPath = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if ($LASTEXITCODE -ne 0 -or -not $vsPath) {
  throw 'No se encontró el compilador MSVC x64. En Visual Studio Installer agrega Desarrollo para escritorio con C++ y Windows SDK.'
}

if (-not (Test-Path -LiteralPath $envPath)) {
  Copy-Item -LiteralPath $templatePath -Destination $envPath
}

$envLines = [System.Collections.Generic.List[string]]::new()
[System.IO.File]::ReadAllLines($envPath) | ForEach-Object { [void]$envLines.Add($_) }
foreach ($secretName in @('JWT_SECRET', 'AI_INGEST_KEY')) {
  $secretLine = $envLines | Where-Object { $_.StartsWith("$secretName=", [System.StringComparison]::Ordinal) } | Select-Object -First 1
  $secretValue = if ($secretLine) { ($secretLine -split '=', 2)[1] } else { '' }
  if ($secretValue.Length -lt 32 -or $secretValue.StartsWith('CHANGE_ME', [System.StringComparison]::Ordinal)) {
    Set-EnvValue $envLines $secretName (New-Secret)
  }
}
[System.IO.File]::WriteAllLines($envPath, $envLines, [System.Text.UTF8Encoding]::new($false))
Write-Host 'Configuración local .env lista; los secretos se generaron y no se mostrarán.'

if (-not (Test-Path -LiteralPath $venvPython)) {
  & py -3.13 -m venv (Join-Path $repoRoot '.venv')
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo crear el entorno virtual de Python.' }
}
& $venvPython -m pip install --upgrade pip
if ($LASTEXITCODE -ne 0) { throw 'No se pudo actualizar pip.' }
& $venvPython -m pip install -r (Join-Path $repoRoot 'requirements.txt')
if ($LASTEXITCODE -ne 0) { throw 'Falló la instalación de dependencias de IA. Revisa CMake, MSVC y Windows SDK.' }

foreach ($directory in @('backend', 'frontend')) {
  Push-Location (Join-Path $repoRoot $directory)
  try {
    & npm.cmd ci
    if ($LASTEXITCODE -ne 0) { throw "Falló npm ci en $directory." }
  } finally {
    Pop-Location
  }
}

Write-Host ''
Write-Host 'Instalación terminada.'
Write-Host 'Asegúrate de que el servicio MongoDB esté activo en 127.0.0.1:27017.'
Write-Host 'Consulta INSTALACION.md para iniciar backend, frontend e IA y crear el primer usuario.'
