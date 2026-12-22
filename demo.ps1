param(
    [string]$MySqlHome,
    [string]$MySqlZip,
    [string]$JavaHome = $env:JAVA_HOME,
    [string]$StateDir = (Join-Path $env:LOCALAPPDATA 'ResearchFund41'),
    [ValidateRange(1024, 65535)][int]$Port = 33342,
    [switch]$Verify
)
$ErrorActionPreference = 'Stop'
$desktop = Join-Path $PSScriptRoot '07 桌面系统设计与实现'
$database = Join-Path $PSScriptRoot '06 数据库设计与实施'
$state = [IO.Path]::GetFullPath($StateDir)
$data = Join-Path $state 'data'
$ready = Join-Path $state 'initialized'
$app = Join-Path $state 'app'
$initLog = Join-Path $state 'mysql-init.log'
$serverLog = Join-Path $state 'mysql-server.log'
$clientOptions = Join-Path $state 'admin.cnf'
$accountFile = Join-Path $state 'desktop-accounts.json'
$accountSql = Join-Path $state 'initialize-accounts.sql'
$server = $null
$lock = $null

function New-Secret {
    $bytes = New-Object byte[] 24
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    return 'Rf1!' + [Convert]::ToBase64String($bytes)
}

function Invoke-SqlFile([string]$File, [string[]]$Options) {
    $quoted = $Options | ForEach-Object { '"' + $_ + '"' }
    $client = Start-Process -FilePath $mysql -ArgumentList $quoted -RedirectStandardInput $File -NoNewWindow -PassThru -Wait
    if ($client.ExitCode -ne 0) { throw "MySQL execution failed for $([IO.Path]::GetFileName($File)), exit code $($client.ExitCode)." }
}

try {
    if ($MySqlHome -and $MySqlZip) { throw 'Specify either -MySqlHome or -MySqlZip.' }
    if ($JavaHome) {
        $env:Path = (Join-Path $JavaHome 'bin') + ';' + $env:Path
    }
    $java = Get-Command java.exe -ErrorAction SilentlyContinue
    if (!$java) { throw 'Install Java 21 or later and set JAVA_HOME or PATH.' }
    $version = & $java.Source --version | Select-Object -First 1
    if ($version -notmatch '^(?:openjdk|java) (\d+)' -or [int]$Matches[1] -lt 21) {
        throw 'Java 21 or later is required.'
    }

    New-Item -ItemType Directory -Path $state,$app -Force | Out-Null
    $lock = [IO.File]::Open((Join-Path $state 'run.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
    if (!$MySqlHome) {
        $MySqlHome = Join-Path $state 'mysql-8.0.46-winx64'
        if (!(Test-Path -LiteralPath (Join-Path $MySqlHome 'bin/mysqld.exe'))) {
            $zip = $MySqlZip
            if (!$zip) {
                $zip = Join-Path $state 'mysql-8.0.46-winx64.zip'
                Write-Host 'Downloading MySQL Community 8.0.46 for Windows x64...'
                & curl.exe --fail --location --retry 2 --output $zip 'https://cdn.mysql.com/Downloads/MySQL-8.0/mysql-8.0.46-winx64.zip'
                if ($LASTEXITCODE) { throw 'MySQL download failed. Pass the official ZIP with -MySqlZip.' }
            }
            & tar.exe -xf $zip -C $state
            if ($LASTEXITCODE) { throw 'Cannot extract the official MySQL ZIP.' }
            if (!$MySqlZip) { Remove-Item -LiteralPath $zip }
        }
    }
    $MySqlHome = (Resolve-Path -LiteralPath $MySqlHome).Path
    $mysqld = Join-Path $MySqlHome 'bin/mysqld.exe'
    $mysql = Join-Path $MySqlHome 'bin/mysql.exe'
    if (!(Test-Path -LiteralPath $mysql) -or !(Test-Path -LiteralPath $mysqld)) {
        throw 'MySqlHome must contain bin/mysql.exe and bin/mysqld.exe.'
    }

    $jar = Join-Path $desktop 'research-fund.jar'
    if (!(Test-Path -LiteralPath $jar)) { & (Join-Path $desktop 'build.ps1') }
    Copy-Item -LiteralPath $jar -Destination $app -Force
    $lib = Join-Path $app 'lib'
    New-Item -ItemType Directory -Path $lib -Force | Out-Null
    $driverName = 'mysql-connector-j-9.6.0.jar'
    $bundledDriver = Join-Path $desktop "lib/$driverName"
    $driver = Join-Path $lib $driverName
    if (Test-Path -LiteralPath $bundledDriver) {
        Copy-Item -LiteralPath $bundledDriver -Destination $driver -Force
    } elseif (!(Test-Path -LiteralPath $driver)) {
        & curl.exe --fail --location --retry 2 --output "$driver.part" "https://repo.maven.apache.org/maven2/com/mysql/mysql-connector-j/9.6.0/$driverName"
        if ($LASTEXITCODE) { throw 'Connector/J download failed.' }
        Move-Item -LiteralPath "$driver.part" -Destination $driver
    }

    $probe = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, $Port)
    try {
        $probe.Start()
    } catch {
        throw "Cannot bind to local port ${Port}. Check that it is free and run with -Port if needed. $($_.Exception.Message)"
    } finally {
        $probe.Stop()
    }
    $baseArgs = @('--no-defaults', ('"--basedir={0}"' -f $MySqlHome), ('"--datadir={0}"' -f $data))
    $firstRun = !(Test-Path -LiteralPath $ready)
    if ($firstRun) {
        if (Test-Path -LiteralPath $data) {
            throw "Previous initialization did not finish. Keep the existing data and use -StateDir with a fresh directory. See $serverLog"
        }
        Write-Host 'Initializing a new local demonstration database...'
        $init = Start-Process -FilePath $mysqld -ArgumentList ($baseArgs + @('--initialize', ('"--log-error={0}"' -f $initLog))) -WindowStyle Hidden -Wait -PassThru
        if ($init.ExitCode -ne 0) { throw "MySQL initialization failed. See $initLog" }
        $match = Select-String -LiteralPath $initLog -Pattern 'temporary password is generated for root@localhost: (\S+)$' | Select-Object -Last 1
        if (!$match) { throw "Initial MySQL password was not generated. See $initLog" }
        $temporaryPassword = $match.Matches[0].Groups[1].Value.Replace('\', '\\').Replace('"', '\"')
        "[client]`nuser=root`npassword=`"$temporaryPassword`"" | Set-Content -LiteralPath $clientOptions -Encoding Ascii
    }

    $server = Start-Process -FilePath $mysqld -ArgumentList ($baseArgs + @(
        "--port=$Port", '--bind-address=127.0.0.1', '--mysqlx=OFF', '--skip-log-bin',
        ('"--log-error={0}"' -f $serverLog)
    )) -WindowStyle Hidden -PassThru
    $connection = @('--protocol=TCP', '-h127.0.0.1', "-P$Port", '--default-character-set=utf8mb4')
    $admin = @("--defaults-file=$clientOptions") + $connection
    $adminTool = Join-Path $MySqlHome 'bin/mysqladmin.exe'
    $deadline = (Get-Date).AddSeconds(45)
    while ($true) {
        if ($server.HasExited -or (Get-Date) -ge $deadline) { throw "MySQL failed to start. See $serverLog" }
        Start-Sleep -Milliseconds 250
        $probeConnection = [Net.Sockets.TcpClient]::new()
        try {
            $probeConnection.Connect([Net.IPAddress]::Loopback, $Port)
            if (!$server.HasExited) { break }
        } catch [Net.Sockets.SocketException] {
        } finally {
            $probeConnection.Dispose()
        }
    }

    if ($firstRun) {
        $rootPassword = New-Secret
        "ALTER USER 'root'@'localhost' IDENTIFIED BY '$rootPassword';" |
            Set-Content -LiteralPath $accountSql -Encoding Ascii
        Invoke-SqlFile $accountSql ($admin + '--connect-expired-password')
        "[client]`nuser=root`npassword=`"$rootPassword`"" | Set-Content -LiteralPath $clientOptions -Encoding Ascii
        Remove-Item -LiteralPath $initLog,$accountSql
        Invoke-SqlFile (Join-Path $database 'research_fund.sql') $admin

        $accounts = [ordered]@{}
        $statements = @('USE research_fund_41;')
        foreach ($spec in @(
            @('owner','U001',0), @('admin','A001',1), @('finance','F001',1),
            @('expert','E001',0), @('catalog','A001',0)
        )) {
            $role, $person, $allProjects = $spec
            $name = "rf41_demo_$role"
            $secret = New-Secret
            $accounts[$role] = @{ user = $name; password = $secret }
            $roles = "'f41_$role'"
            if ($role -in 'owner','admin','finance') { $roles += ",'f41_reader'" }
            $statements += "CREATE USER '$name'@'localhost' IDENTIFIED BY '$secret';"
            $statements += "GRANT $roles TO '$name'@'localhost';"
            $statements += "SET DEFAULT ROLE $roles TO '$name'@'localhost';"
            $statements += "INSERT INTO db_identity(login_name,person_id,all_projects) VALUES ('$name','$person',$allProjects);"
        }
        $statements | Set-Content -LiteralPath $accountSql -Encoding Ascii
        Invoke-SqlFile $accountSql $admin
        $accounts | ConvertTo-Json | Set-Content -LiteralPath $accountFile -Encoding ASCII
        New-Item -ItemType File -Path $ready | Out-Null
    }
    $accounts = Get-Content -LiteralPath $accountFile -Raw | ConvertFrom-Json
    @('host=127.0.0.1', "port=$Port", 'database=research_fund_41', 'sslMode=PREFERRED') |
        Set-Content -LiteralPath (Join-Path $app 'database.properties') -Encoding Ascii
    if ($Verify) {
        Invoke-SqlFile (Join-Path $database 'verify_research_fund.sql') $admin
        foreach ($role in 'owner','admin','finance','expert','catalog') {
            [Environment]::SetEnvironmentVariable("RF_${role}_USER".ToUpperInvariant(), $accounts.$role.user)
            [Environment]::SetEnvironmentVariable("RF_${role}_PASS".ToUpperInvariant(), $accounts.$role.password)
        }
    } else {
        Write-Host 'Select a demonstration role and use its local credentials.'
        foreach ($role in 'owner','admin','finance','expert','catalog') {
            Write-Host ("{0,-8} {1,-20} {2}" -f $role, $accounts.$role.user, $accounts.$role.password)
        }
    }
    Push-Location $app
    try {
        $javaArgs = @('-Dstdout.encoding=UTF-8', '-Dstderr.encoding=UTF-8', '-cp', 'research-fund.jar;lib/*', 'rf.Main')
        if ($Verify) { $javaArgs += '--verify-ui' }
        & $java.Source @javaArgs
        if ($LASTEXITCODE) { throw "Application exited with code $LASTEXITCODE." }
    } finally {
        Pop-Location
    }
} finally {
    if ($server -and !$server.HasExited) {
        if ($adminTool -and (Test-Path -LiteralPath $clientOptions)) {
            & $adminTool @admin shutdown 2>$null
        }
        if (!$server.WaitForExit(15000)) {
            Stop-Process -Id $server.Id
            $server.WaitForExit()
        }
    }
    if ($Verify) {
        foreach ($role in 'OWNER','ADMIN','FINANCE','EXPERT','CATALOG') {
            Remove-Item "Env:RF_${role}_USER","Env:RF_${role}_PASS" -ErrorAction SilentlyContinue
        }
    }
    if ($lock) {
        if (Test-Path -LiteralPath $accountSql) { Remove-Item -LiteralPath $accountSql }
        $lock.Dispose()
    }
}
