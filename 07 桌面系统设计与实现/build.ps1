$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
$rfBuild = Join-Path ([System.IO.Path]::GetTempPath()) ('rf-build-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $rfBuild | Out-Null
try {
    $rfFiles = @(Get-ChildItem -LiteralPath 'src/main/java' -Recurse -Filter '*.java' | ForEach-Object FullName)
    & javac --release 21 -encoding UTF-8 -d $rfBuild @rfFiles
    if ($LASTEXITCODE -ne 0) { throw 'javac failed' }
    & jar --create --file research-fund.jar --main-class rf.Main -C $rfBuild .
    if ($LASTEXITCODE -ne 0) { throw 'jar failed' }
} finally {
    $rfResolved = [IO.Path]::GetFullPath($rfBuild)
    if ([IO.Path]::GetDirectoryName($rfResolved) -ieq [IO.Path]::GetTempPath().TrimEnd('\')) {
        Remove-Item -LiteralPath $rfResolved -Recurse -Force
    }
}
