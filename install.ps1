[CmdletBinding()]
param(
    [switch]$Copy,
    [switch]$PowerShellOnly,
    [switch]$SkipFont,
    [switch]$SkipPackages,
    [switch]$IncludeWsl,
    [string]$WslDistro = 'archlinux',
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$DotfilesDir = $PSScriptRoot
$UserHome = $HOME
$MesloFontFace = 'MesloLGS Nerd Font'

function Write-Step {
    param([string]$Message)
    Write-Host "`n==> $Message" -ForegroundColor Cyan
}

function Refresh-SessionPath {
    $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $combined = @($machinePath, $userPath) | Where-Object { $_ } | ForEach-Object { $_ -split ';' } | Where-Object { $_ }
    $seen = @{}
    $unique = foreach ($entry in $combined) {
        $key = $entry.TrimEnd('\').ToLowerInvariant()
        if (-not $seen.ContainsKey($key)) {
            $seen[$key] = $true
            $entry
        }
    }
    $env:Path = $unique -join ';'
}

function Ensure-UserPathEntry {
    param([string]$Directory)
    if (-not $Directory -or -not (Test-Path $Directory)) { return }
    $current = [Environment]::GetEnvironmentVariable('Path', 'User')
    $entries = @()
    if ($current) {
        $entries = $current -split ';' | Where-Object { $_ }
    }
    $norm = $Directory.TrimEnd('\').ToLowerInvariant()
    $exists = $entries | Where-Object { $_.TrimEnd('\').ToLowerInvariant() -eq $norm }
    if (-not $exists) {
        if ($DryRun) {
            Write-Host "[DryRun] Would add '$Directory' to User PATH"
            return
        }
        $newPath = (@($entries) + $Directory) -join ';'
        [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
        Refresh-SessionPath
        Write-Host "Added '$Directory' to User PATH."
    }
}

function Test-IsAdministrator {
    return ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator
    )
}

function Test-CanCreateSymlink {
    if ($Copy) { return $false }
    if (Test-IsAdministrator) { return $true }
    $devMode = (Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock' -ErrorAction SilentlyContinue).AllowDevelopmentWithoutDevLicense
    return ($devMode -eq 1)
}

function Deploy-ConfigFile {
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Destination,
        [bool]$UseSymlink
    )
    if (-not (Test-Path $Source)) {
        throw "Source file not found: $Source"
    }
    $destDir = Split-Path -Parent $Destination
    if ($DryRun) {
        $mode = if ($UseSymlink) { 'symlink' } else { 'copy' }
        Write-Host "[DryRun] Would $mode '$Source' -> '$Destination'"
        return
    }
    if (-not (Test-Path $destDir)) {
        New-Item -ItemType Directory -Path $destDir -Force | Out-Null
    }
    if (Test-Path $Destination) {
        $item = Get-Item -Path $Destination -Force
        $isReparse = [bool]($item.Attributes -band [IO.FileAttributes]::ReparsePoint)
        if ($UseSymlink -and $isReparse) {
            $targets = @($item.Target)
            if ($targets -contains $Source) {
                Write-Host "Already linked: $Destination"
                return
            }
        }
        if ($UseSymlink -or $isReparse) {
            Remove-Item -Path $Destination -Force
        }
    }
    if ($UseSymlink) {
        try {
            New-Item -ItemType SymbolicLink -Path $Destination -Target $Source -Force | Out-Null
            Write-Host "Linked: $Destination -> $Source"
            return
        }
        catch {
            Write-Warning "Symlink failed for $Destination ($($_.Exception.Message)); falling back to copy."
        }
    }
    Copy-Item -Path $Source -Destination $Destination -Force
    Write-Host "Copied: $Destination"
}

function Install-GitHubPortableZip {
    param(
        [Parameter(Mandatory)][string]$Repo,
        [Parameter(Mandatory)][string]$AssetPattern,
        [Parameter(Mandatory)][string]$InstallDir,
        [Parameter(Mandatory)][string]$ExeRelativePath
    )
    $exePath = Join-Path $InstallDir $ExeRelativePath
    if (Test-Path $exePath) {
        $binDir = Split-Path -Parent $exePath
        Ensure-UserPathEntry -Directory $binDir
        Write-Host "Already installed (portable): $exePath"
        return
    }
    if ($DryRun) {
        Write-Host "[DryRun] Would download latest $Repo ($AssetPattern) to '$InstallDir'"
        return
    }
    $headers = @{ 'User-Agent' = 'dotfiles-installer' }
    $release = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers $headers
    $asset = $release.assets | Where-Object { $_.name -match $AssetPattern } | Select-Object -First 1
    if (-not $asset) {
        throw "Could not find release asset matching '$AssetPattern' in $Repo."
    }

    $tempDir = Join-Path ([IO.Path]::GetTempPath()) ("dotfiles-pkg-" + [Guid]::NewGuid().ToString('N'))
    $zipPath = Join-Path $tempDir $asset.name
    $extractDir = Join-Path $tempDir 'extract'
    try {
        New-Item -ItemType Directory -Path $extractDir -Force | Out-Null
        Write-Host "Downloading $($asset.name) from $Repo ($($release.tag_name))..."
        Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zipPath -UseBasicParsing
        Expand-Archive -Path $zipPath -DestinationPath $extractDir -Force

        $topEntries = @(Get-ChildItem -Path $extractDir)
        $sourceRoot = if ($topEntries.Count -eq 1 -and $topEntries[0].PSIsContainer) {
            $topEntries[0].FullName
        } else {
            $extractDir
        }

        if (Test-Path $InstallDir) {
            Remove-Item -Path $InstallDir -Recurse -Force
        }
        $parentDir = Split-Path -Parent $InstallDir
        if (-not (Test-Path $parentDir)) {
            New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
        }
        Move-Item -Path $sourceRoot -Destination $InstallDir

        if (-not (Test-Path $exePath)) {
            throw "Expected executable not found after extraction: $exePath"
        }
        $binDir = Split-Path -Parent $exePath
        Ensure-UserPathEntry -Directory $binDir
        Write-Host "Installed portable $($release.tag_name) to $InstallDir"
    }
    finally {
        if (Test-Path $tempDir) {
            Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

function Install-WingetPackage {
    param(
        [Parameter(Mandatory)][string]$Id,
        [string]$CommandName,
        [scriptblock]$PortableFallback
    )
    if ($CommandName -and (Get-Command $CommandName -ErrorAction SilentlyContinue)) {
        Write-Host "Already installed ($CommandName): $Id"
        return
    }
    $listOut = winget list --id $Id --exact --source winget --accept-source-agreements 2>$null
    if ($LASTEXITCODE -eq 0 -and ($listOut -match [regex]::Escape($Id))) {
        Write-Host "Already installed (winget): $Id"
        return
    }
    if ($DryRun) {
        Write-Host "[DryRun] Would install package: $Id"
        return
    }

    if (-not (Test-IsAdministrator)) {
        $showUser = (winget show --id $Id --exact --source winget --scope user --accept-source-agreements 2>&1) -join "`n"
        $hasUserInstaller = ($LASTEXITCODE -eq 0) -and ($showUser -notmatch 'No applicable installer')
        if ($hasUserInstaller) {
            Write-Host "Installing $Id via winget (user scope)..."
            winget install --id $Id --exact --source winget --scope user --accept-source-agreements --accept-package-agreements --silent
            if ($LASTEXITCODE -eq 0) { return }
            if ($LASTEXITCODE -ne -1978335216 -or -not $PortableFallback) {
                throw "winget user-scope install failed for $Id (exit code $LASTEXITCODE)."
            }
        }
        if ($PortableFallback) {
            Write-Host "$Id has no user-scope winget installer; installing official portable release..."
            & $PortableFallback
            return
        }
    }

    Write-Host "Installing $Id via winget..."
    winget install --id $Id --exact --source winget --accept-source-agreements --accept-package-agreements --silent
    if ($LASTEXITCODE -ne 0) {
        throw "winget install failed for $Id (exit code $LASTEXITCODE)."
    }
}

function Ensure-PowerShellModule {
    param(
        [Parameter(Mandatory)][string]$Name,
        [version]$MinVersion = [version]'0.0.0',
        [switch]$AllowClobber
    )
    $installed = Get-Module -ListAvailable -Name $Name | Sort-Object Version -Descending | Select-Object -First 1
    if ($installed -and ($installed.Version -ge $MinVersion)) {
        Write-Host "Module already installed: $Name ($($installed.Version))"
        return
    }
    if ($DryRun) {
        Write-Host "[DryRun] Would install PowerShell module: $Name"
        return
    }
    Write-Host "Installing PowerShell module: $Name..."
    $params = @{
        Name       = $Name
        Repository = 'PSGallery'
        Scope      = 'CurrentUser'
        Force      = $true
    }
    if ($AllowClobber) {
        $params['AllowClobber'] = $true
    }
    Install-Module @params
}

function Ensure-ProfileLoader {
    param(
        [Parameter(Mandatory)][string]$ProfilePath,
        [Parameter(Mandatory)][string]$UserProfilePath
    )
    $startMarker = '# >>> dotfiles user_profile >>>'
    $endMarker = '# <<< dotfiles user_profile <<<'
    $loaderBlock = @"
$startMarker
`$dotfilesProfile = Join-Path `$HOME '.config\powershell\user_profile.ps1'
if (Test-Path `$dotfilesProfile) {
    . `$dotfilesProfile
}
$endMarker
"@

    if ($DryRun) {
        Write-Host "[DryRun] Would ensure dotfiles loader in '$ProfilePath'"
        return
    }
    $profileDir = Split-Path -Parent $ProfilePath
    if (-not (Test-Path $profileDir)) {
        New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
    }
    $legacyAllHosts = Join-Path $profileDir 'Profile.ps1'
    if ((Test-Path $legacyAllHosts) -and ($legacyAllHosts -ne $ProfilePath)) {
        $legacyContent = Get-Content -Path $legacyAllHosts -Raw -ErrorAction SilentlyContinue
        if ($legacyContent -and $legacyContent.Contains('fish-tide.omp.json') -and -not $legacyContent.Contains($startMarker)) {
            $backupPath = "$legacyAllHosts.bak"
            Move-Item -Path $legacyAllHosts -Destination $backupPath -Force
            Write-Host "Backed up legacy profile to: $backupPath"
        }
    }
    if (Test-Path $ProfilePath) {
        $content = Get-Content -Path $ProfilePath -Raw -ErrorAction SilentlyContinue
        if ($content -and $content.Contains($startMarker)) {
            Write-Host "Profile loader already present: $ProfilePath"
            return
        }
        $prefix = if ($content -and -not $content.EndsWith("`n")) { "`r`n`r`n" } elseif ($content) { "`r`n" } else { '' }
        Add-Content -Path $ProfilePath -Value ($prefix + $loaderBlock) -Encoding UTF8
        Write-Host "Updated profile: $ProfilePath"
    }
    else {
        Set-Content -Path $ProfilePath -Value $loaderBlock -Encoding UTF8
        Write-Host "Created profile: $ProfilePath"
    }
}

function Write-Utf8NoBom {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Content
    )
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

function Get-PowerShellProfilePaths {
    $paths = New-Object System.Collections.Generic.List[string]
    $myDocs = [Environment]::GetFolderPath('MyDocuments')

    if (Get-Command pwsh -ErrorAction SilentlyContinue) {
        $pwshProfile = (& pwsh -NoProfile -Command '$PROFILE' 2>$null | Select-Object -Last 1)
        if ($pwshProfile -and $pwshProfile.Trim()) { $paths.Add($pwshProfile.Trim()) }
    }
    elseif ($myDocs) {
        $paths.Add((Join-Path $myDocs 'PowerShell\Microsoft.PowerShell_profile.ps1'))
    }

    if (Get-Command powershell -ErrorAction SilentlyContinue) {
        $winPsProfile = (& powershell -NoProfile -Command '$PROFILE' 2>$null | Select-Object -Last 1)
        if ($winPsProfile -and $winPsProfile.Trim()) { $paths.Add($winPsProfile.Trim()) }
    }
    elseif ($myDocs) {
        $paths.Add((Join-Path $myDocs 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1'))
    }

    return @($paths | Select-Object -Unique)
}

function Install-MesloNerdFont {
    $userFontsDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    $systemFontsDir = Join-Path $env:WINDIR 'Fonts'
    $existing = @(
        Get-ChildItem -Path $userFontsDir, $systemFontsDir -Filter 'MesloLGS*NerdFont*.ttf' -ErrorAction SilentlyContinue
    )
    if ($existing.Count -gt 0) {
        Write-Host "Meslo Nerd Font already installed ($($existing.Count) font files found)."
        return
    }
    if ($DryRun) {
        Write-Host "[DryRun] Would download and install Meslo Nerd Font into '$userFontsDir'"
        return
    }

    $tempDir = Join-Path ([IO.Path]::GetTempPath()) ("meslo-nerd-font-" + [Guid]::NewGuid().ToString('N'))
    $zipPath = Join-Path $tempDir 'Meslo.zip'
    try {
        New-Item -ItemType Directory -Path $tempDir -Force | Out-Null
        if (-not (Test-Path $userFontsDir)) {
            New-Item -ItemType Directory -Path $userFontsDir -Force | Out-Null
        }

        Write-Host 'Downloading Meslo Nerd Font...'
        $url = 'https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Meslo.zip'
        Invoke-WebRequest -Uri $url -OutFile $zipPath -UseBasicParsing
        Expand-Archive -Path $zipPath -DestinationPath $tempDir -Force

        $regPath = 'HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
        if (-not (Test-Path $regPath)) {
            New-Item -Path $regPath -Force | Out-Null
        }

        $ttfFiles = @(Get-ChildItem -Path $tempDir -Filter 'MesloLGS*.ttf' -Recurse)
        if ($ttfFiles.Count -eq 0) {
            $ttfFiles = @(Get-ChildItem -Path $tempDir -Filter '*.ttf' -Recurse)
        }

        foreach ($font in $ttfFiles) {
            $dest = Join-Path $userFontsDir $font.Name
            Copy-Item -Path $font.FullName -Destination $dest -Force
            $regName = "$($font.BaseName) (TrueType)"
            Set-ItemProperty -Path $regPath -Name $regName -Value $dest
        }
        Write-Host "Installed $($ttfFiles.Count) Meslo Nerd Font files to $userFontsDir."
    }
    finally {
        if (Test-Path $tempDir) {
            Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

function Set-WindowsTerminalFont {
    param([string]$FontFace)
    $wtSettingsPaths = @(
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'),
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json')
    )
    foreach ($settingsPath in $wtSettingsPaths) {
        if (-not (Test-Path $settingsPath)) { continue }
        if ($DryRun) {
            Write-Host "[DryRun] Would set Windows Terminal default font to '$FontFace' in '$settingsPath'"
            continue
        }
        $raw = Get-Content -Path $settingsPath -Raw -Encoding UTF8
        $json = $raw | ConvertFrom-Json
        if ($null -eq $json.PSObject.Properties['profiles']) {
            $json | Add-Member -NotePropertyName 'profiles' -NotePropertyValue ([pscustomobject]@{})
        }
        if ($null -eq $json.profiles.PSObject.Properties['defaults']) {
            $json.profiles | Add-Member -NotePropertyName 'defaults' -NotePropertyValue ([pscustomobject]@{})
        }
        if ($null -eq $json.profiles.defaults.PSObject.Properties['font']) {
            $json.profiles.defaults | Add-Member -NotePropertyName 'font' -NotePropertyValue ([pscustomobject]@{})
        }
        $faceProp = $json.profiles.defaults.font.PSObject.Properties['face']
        $currentFace = if ($null -ne $faceProp) { $faceProp.Value } else { $null }
        if ($currentFace -eq $FontFace) {
            Write-Host "Windows Terminal default font already set to '$FontFace': $settingsPath"
            continue
        }
        $json.profiles.defaults.font | Add-Member -NotePropertyName 'face' -NotePropertyValue $FontFace -Force
        Write-Utf8NoBom -Path $settingsPath -Content ($json | ConvertTo-Json -Depth 32)
        Write-Host "Set Windows Terminal default font to '$FontFace': $settingsPath"
    }
}

function Deploy-NeovimConfig {
    param([bool]$UseSymlink)
    $nvimConfigDir = Join-Path $env:LOCALAPPDATA 'nvim'
    $initLua = Join-Path $nvimConfigDir 'init.lua'
    $initVim = Join-Path $nvimConfigDir 'init.vim'
    $lazyLua = Join-Path $nvimConfigDir 'lua\config\lazy.lua'
    $bootstrap = $true

    if ((Test-Path $initLua) -or (Test-Path $initVim)) {
        $isLazyVim = $false
        foreach ($candidate in @($lazyLua, $initLua)) {
            if ((Test-Path $candidate) -and (Select-String -Path $candidate -SimpleMatch 'LazyVim/LazyVim' -Quiet)) {
                $isLazyVim = $true
                break
            }
        }
        if (-not $isLazyVim) {
            Write-Warning "Existing Neovim config at '$nvimConfigDir' is not recognized as LazyVim; leaving it alone."
            return
        }
        $bootstrap = $false
    }

    Deploy-ConfigFile `
        -Source (Join-Path $DotfilesDir 'nvim\.config\nvim\lua\plugins\dotfiles-vim-port.lua') `
        -Destination (Join-Path $nvimConfigDir 'lua\plugins\dotfiles-vim-port.lua') `
        -UseSymlink $UseSymlink

    if ($bootstrap) {
        Deploy-ConfigFile `
            -Source (Join-Path $DotfilesDir 'scripts\nvim-init.lua') `
            -Destination $initLua `
            -UseSymlink $false
    }
}

# --- Main ---

Refresh-SessionPath
$useSymlink = Test-CanCreateSymlink
Write-Host ("Dotfiles deployment mode: " + $(if ($useSymlink) { 'symlink' } else { 'copy' }))

if (-not $SkipPackages) {
    Write-Step 'Installing Windows packages via winget'
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw 'winget was not found. Install App Installer from Microsoft Store or rerun with -SkipPackages.'
    }
    Install-WingetPackage -Id 'JanDeDobbeleer.OhMyPosh' -CommandName 'oh-my-posh'
    if (-not $PowerShellOnly) {
        Install-WingetPackage -Id 'Starship.Starship' -CommandName 'starship'
        Install-WingetPackage -Id 'Neovim.Neovim' -CommandName 'nvim' -PortableFallback {
            Install-GitHubPortableZip `
                -Repo 'neovim/neovim' `
                -AssetPattern 'win64\.zip$' `
                -InstallDir (Join-Path $env:LOCALAPPDATA 'Programs\nvim') `
                -ExeRelativePath 'bin\nvim.exe'
        }
        Install-WingetPackage -Id 'JesseDuffield.lazygit' -CommandName 'lazygit'
        Install-WingetPackage -Id 'Nushell.Nushell' -CommandName 'nu' -PortableFallback {
            Install-GitHubPortableZip `
                -Repo 'nushell/nushell' `
                -AssetPattern 'x86_64-pc-windows-msvc\.zip$' `
                -InstallDir (Join-Path $env:LOCALAPPDATA 'Programs\nushell') `
                -ExeRelativePath 'nu.exe'
        }
    }
    Refresh-SessionPath

    Write-Step 'Installing PowerShell modules'
    Ensure-PowerShellModule -Name 'Terminal-Icons'
    Ensure-PowerShellModule -Name 'PSReadLine' -MinVersion ([version]'2.2.0')
    Ensure-PowerShellModule -Name 'z' -AllowClobber
}

Write-Step 'Deploying PowerShell dotfiles and profiles'
$psConfigDir = Join-Path $UserHome '.config\powershell'
$targetUserProfile = Join-Path $psConfigDir 'user_profile.ps1'
Deploy-ConfigFile -Source (Join-Path $DotfilesDir 'powershell\.config\powershell\user_profile.ps1') -Destination $targetUserProfile -UseSymlink $useSymlink
Deploy-ConfigFile -Source (Join-Path $DotfilesDir 'powershell\.config\powershell\fish-tide.omp.json') -Destination (Join-Path $psConfigDir 'fish-tide.omp.json') -UseSymlink $useSymlink

foreach ($profilePath in (Get-PowerShellProfilePaths)) {
    Ensure-ProfileLoader -ProfilePath $profilePath -UserProfilePath $targetUserProfile
}

if (-not $PowerShellOnly) {
    Write-Step 'Deploying Starship, lazygit, git-cz, Nushell, and Neovim configs'

    Deploy-ConfigFile `
        -Source (Join-Path $DotfilesDir 'starship\.config\starship.toml') `
        -Destination (Join-Path $UserHome '.config\starship.toml') `
        -UseSymlink $useSymlink

    try {
        Deploy-ConfigFile `
            -Source (Join-Path $DotfilesDir 'gitcz\.czrc') `
            -Destination (Join-Path $UserHome '.czrc') `
            -UseSymlink $useSymlink
    }
    catch [System.UnauthorizedAccessException] {
        Write-Warning "Could not write '$UserHome\.czrc' (access denied on '$UserHome'). Fix folder permissions or run elevated to deploy .czrc."
    }

    $lazygitConfigDir = Join-Path $env:LOCALAPPDATA 'lazygit'
    if (Get-Command lazygit -ErrorAction SilentlyContinue) {
        $detected = (& lazygit --print-config-dir 2>$null | Select-Object -Last 1)
        if ($detected) { $lazygitConfigDir = $detected.Trim() }
    }
    Deploy-ConfigFile `
        -Source (Join-Path $DotfilesDir 'lazygit\.config\lazygit\config.yml') `
        -Destination (Join-Path $lazygitConfigDir 'config.yml') `
        -UseSymlink $useSymlink

    $nuConfigDir = Join-Path $env:APPDATA 'nushell'
    $nuDataDir = $nuConfigDir
    if (Get-Command nu -ErrorAction SilentlyContinue) {
        $detectedNuConfig = (& nu --no-config-file -c '$nu.default-config-dir' 2>$null | Select-Object -Last 1)
        if ($detectedNuConfig) { $nuConfigDir = $detectedNuConfig.Trim() }
        $detectedNuData = (& nu --no-config-file -c '$nu.data-dir' 2>$null | Select-Object -Last 1)
        if ($detectedNuData) { $nuDataDir = $detectedNuData.Trim() }
    }
    Deploy-ConfigFile -Source (Join-Path $DotfilesDir 'nu\.config\nushell\config.nu') -Destination (Join-Path $nuConfigDir 'config.nu') -UseSymlink $useSymlink
    Deploy-ConfigFile -Source (Join-Path $DotfilesDir 'nu\.config\nushell\env.nu') -Destination (Join-Path $nuConfigDir 'env.nu') -UseSymlink $useSymlink

    if ((Get-Command starship -ErrorAction SilentlyContinue) -and -not $DryRun) {
        $autoloadDir = Join-Path $nuDataDir 'vendor\autoload'
        if (-not (Test-Path $autoloadDir)) {
            New-Item -ItemType Directory -Path $autoloadDir -Force | Out-Null
        }
        $starshipNu = Join-Path $autoloadDir 'starship.nu'
        $starshipInit = (& starship init nu) -join "`n"
        Write-Utf8NoBom -Path $starshipNu -Content ($starshipInit + "`n")
        Write-Host "Generated Nushell Starship init: $starshipNu"
    }

    Deploy-NeovimConfig -UseSymlink $useSymlink

    if (-not $SkipPackages) {
        Write-Step 'Installing git-cz via npm'
        if (Get-Command npm -ErrorAction SilentlyContinue) {
            if (-not (Get-Command git-cz -ErrorAction SilentlyContinue)) {
                if ($DryRun) {
                    Write-Host '[DryRun] Would run: npm install --global git-cz'
                }
                else {
                    & npm install --global git-cz
                    if ($LASTEXITCODE -ne 0) {
                        Write-Warning "npm install --global git-cz failed (exit code $LASTEXITCODE); continuing. Run 'npm install -g git-cz' manually once npm network access is available."
                    }
                }
            }
            else {
                Write-Host 'Already installed: git-cz'
            }
            $npmPrefix = (& npm config get prefix 2>$null | Select-Object -Last 1)
            if ($npmPrefix -and $npmPrefix.Trim()) {
                Ensure-UserPathEntry -Directory $npmPrefix.Trim()
            }
            Refresh-SessionPath
        }
        else {
            Write-Warning 'npm was not found; skipping git-cz installation.'
        }
    }
}

if (-not $SkipFont) {
    Write-Step 'Installing Meslo Nerd Font and configuring Windows Terminal'
    Install-MesloNerdFont
    Set-WindowsTerminalFont -FontFace $MesloFontFace
}

if ($IncludeWsl) {
    Write-Step "Setting up WSL ($WslDistro) and Linux dotfiles"
    $linuxInstaller = if ($WslDistro -match 'arch') { './install-omarchy.sh' } else { './install.sh' }
    if ($DryRun) {
        Write-Host "[DryRun] Would check/install WSL distro '$WslDistro' and run '$linuxInstaller' inside WSL."
    }
    else {
        $rawWslList = (& wsl --list --quiet 2>&1) -join "`n"
        $wslList = $rawWslList -replace "`0", ''
        if ($LASTEXITCODE -ne 0 -or ($wslList -notmatch ("(?im)^" + [regex]::Escape($WslDistro) + "\s*$"))) {
            if (-not (Test-IsAdministrator)) {
                Write-Warning "WSL distro '$WslDistro' is not installed yet. Run 'wsl --install -d $WslDistro' (or '.\install.ps1 -IncludeWsl') from an elevated terminal, reboot if prompted, then rerun '.\install.ps1 -IncludeWsl -SkipPackages -SkipFont' to run $linuxInstaller inside WSL."
            }
            else {
                Write-Host "Installing WSL with $WslDistro..."
                & wsl --install -d $WslDistro
                Write-Host "After WSL $WslDistro finishes setup (and any reboot), rerun '.\install.ps1 -IncludeWsl -SkipPackages -SkipFont' or run '$linuxInstaller' inside $WslDistro."
            }
        }
        else {
            $drive = $DotfilesDir.Substring(0, 1).ToLowerInvariant()
            $rest = ($DotfilesDir.Substring(2) -replace '\\', '/')
            $wslPath = "/mnt/$drive$rest"
            Write-Host "Running $linuxInstaller inside WSL ($WslDistro) at $wslPath..."
            & wsl -d $WslDistro -- bash -lc "cd '$wslPath' && $linuxInstaller"
        }
    }
}

Write-Step 'Done'
Write-Host 'Windows/PowerShell dotfiles installed. Restart Windows Terminal or open a new shell to load the updated configuration.' -ForegroundColor Green