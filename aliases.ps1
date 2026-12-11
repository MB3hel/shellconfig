# Aliases for unix commands
function which{
    (Get-Command @args | Format-Table -HideTableHeaders -Property CommandType, Name, Source | Out-String).Trim()
}
if($IsWindows){
    function ln ($target, $link) {
	    New-Item -Path $link -ItemType SymbolicLink -Value $target
    }
    function tmux(){
        $ZshArgs = ($args | ForEach-Object { 
                if ($_ -match '\s') { "`"$_`"" } else { $_ } 
        }) -join ' ' -replace '"', '\\\"'
        zsh.cmd --login -c "script -q -O /dev/null -c `\`"tmux $ZshArgs`\`""
    }
}
if(-not $IsWindows) {
    # Use alias same as on windows by default instead of ls application
    New-Alias ls Get-ChildItem
}

# vimx / gvim aliases
function InvokeVimx() {
    vimx @args
}
function InvokeGvimV() {
    gvim -v @args
}
if (-not ($IsWindows -or $IsMacOS)){
    # Some linux distros split the vim package
    if (Get-Command -CommandType Application -TotalCount 1 "vimx" -ErrorAction SilentlyContinue) {
        New-Alias vim InvokeVimx
    } elseif (Get-Command -CommandType Application -TotalCount 1 "gvim" -ErrorAction SilentlyContinue) {
        New-Alias vim InvokeGvimV
    }
}

# Run pwsh with nologo
function InvokePwsh() {
    & (Get-Command pwsh -CommandType Application | Select-Object -First 1) -NoLogo @args
}
New-Alias pwsh InvokePwsh

# open and trash aliases
New-Alias open ii
if ($IsWindows) {
    Add-Type -AssemblyName Microsoft.VisualBasic
    function trash() {
         foreach ($f in $args) {
            $fabs = Convert-Path "$f"
            if (Test-Path -LiteralPath $fabs) {
                if (Test-Path -LiteralPath $fabs -PathType Leaf) {
                    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($fabs,'OnlyErrorDialogs','SendToRecycleBin')
                } elseif (Test-Path -LiteralPath $fabs -PathType Container) {
                    [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($fabs,'OnlyErrorDialogs','SendToRecycleBin')
                }
            }
        }
    }
}
if($IsLinux) {
    function InvokeGioTrash() {
        gio trash @args
    }
    New-Alias trash InvokeGioTrash
    if (Get-Command -CommandType Application -TotalCount 1 "wslpath" -ErrorAction SilentlyContinue) {
        function openwin() {
            $target = & "wslpath" -w $args[0]
            cmd.exe /c start "" "$target" >$null 2>&1
        }
    }
}

# NOTE: There is no point to implementing an __in_putty type check in pwsh
#       On Linux, bash or zsh will be the login shell and have already set
#       the variable anyway
#       On Windows, ssh logins go through conhost which intercepts the device
#       attribute queries so can't detect putty anyway (on windows best workaround
#       is to manually run set IN_PUTTY=1 in cmd before starting pwsh, zsh, or bash)

function LoadEnvVarTmux($var) {
    $response = tmux showenv $var 2>$null
    if($response){
        $name, $value = $response -split '=', 2
        Set-Content -Path "env:\$name" -Value $value
    }
}

function RefreshEnvTmux() {
    if ($Env:TMUX) {
        if(-not $IsWindows){
            LoadEnvVarTmux SSH_AUTH_SOCK
            LoadEnvVarTmux SSH_AGENT_PID
        }
        LoadEnvVarTmux IN_PUTTY
        LoadEnvVarTmux DISPLAY
        LoadEnvVarTMux WAYLAND_DISPLAY
    }
}
 
