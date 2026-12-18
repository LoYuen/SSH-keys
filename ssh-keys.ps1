# ssh-keys.ps1 - 在自己的电脑上生成 SSH 密钥，存到当前文件夹。
#
# 先建一个机器文件夹（例如 DMIT-LAX1），在里面打开 PowerShell 运行。
# 生成 DMIT-LAX1_ed25519 和 DMIT-LAX1_ed25519.pub（或 mldsa44-ed25519 版）。
# 无私钥密码，不覆盖已有文件，不联网，不上传。

[CmdletBinding()]
param(
    [ValidateSet('ed25519', 'mldsa44-ed25519')]
    [string]$Type,
    [string]$Name,
    [switch]$Yes,
    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Show-Usage {
    Write-Host '用法: ssh-keys.ps1 [-Type ed25519|mldsa44-ed25519] [-Name 名称] [-Yes]'
    Write-Host ''
    Write-Host '在当前文件夹里生成 SSH 密钥，文件名是 <名称>_<类型>。'
    Write-Host '名称默认取当前文件夹名。只在自己的电脑上运行，不要在 VPS 上生成。'
    Write-Host ''
    Write-Host '  -Type   密钥类型，不填则运行时选择（默认 Ed25519）'
    Write-Host '  -Name   密钥名称，英文、数字、-、_，不填则用文件夹名'
    Write-Host '  -Yes    跳过保存前的确认'
    Write-Host '  -Help   显示帮助'
}

function Die([string]$Message) {
    Write-Host "错误: $Message"
    exit 1
}

function Test-ValidName([string]$Value) {
    return ($Value -match '^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$')
}

if ($Help) {
    Show-Usage
    exit 0
}

if (-not (Get-Command ssh-keygen -ErrorAction SilentlyContinue)) {
    Die '找不到 ssh-keygen，请先安装 OpenSSH Client（设置 -> 应用 -> 可选功能）。'
}

if ((Get-Location).Provider.Name -ne 'FileSystem') {
    Die '请先进入机器文件夹再运行。'
}
$currentDir = (Resolve-Path -LiteralPath '.').ProviderPath
$baseName = Split-Path -Leaf $currentDir
$normalizedDir = $currentDir.TrimEnd('\')

if (($normalizedDir -match '^[A-Za-z]:$') -or (-not $baseName) -or ($baseName -eq '.ssh')) {
    Die '不要在磁盘根目录或 .ssh 里生成。先建一个机器文件夹，在里面运行。'
}
if ($env:USERPROFILE -and ($normalizedDir -eq $env:USERPROFILE.TrimEnd('\'))) {
    Die '不要在用户主目录里生成。先建一个机器文件夹，在里面运行。'
}
if ($env:WINDIR -and ($normalizedDir -like "$($env:WINDIR.TrimEnd('\'))*")) {
    Die '不要在 Windows 系统目录里生成。先建一个机器文件夹，在里面运行。'
}

$warnings = @()
if ($currentDir -match 'OneDrive|iCloud|Dropbox|Google Drive') {
    $warnings += '当前文件夹看起来在同步目录里，无密码私钥会被同步到云端。'
}
$checkDir = $currentDir
while ($checkDir) {
    if (Test-Path -LiteralPath (Join-Path $checkDir '.git')) {
        $warnings += '当前文件夹在 Git 仓库里，别把私钥提交上去。'
        break
    }
    $parentDir = Split-Path -Parent $checkDir
    if (-not $parentDir -or ($parentDir -eq $checkDir)) { break }
    $checkDir = $parentDir
}

if ($Name) {
    if (-not (Test-ValidName $Name)) {
        Die '密钥名称只能用英文、数字、-、_，且以英文或数字开头，最长 64 个字符。'
    }
    $keyName = $Name
} elseif (Test-ValidName $baseName) {
    $keyName = $baseName
} else {
    Write-Host "文件夹名 `"$baseName`" 不适合做密钥名称。"
    while ($true) {
        $entered = (Read-Host '请输入密钥名称（英文、数字、-、_）').Trim()
        if (Test-ValidName $entered) {
            $keyName = $entered
            break
        }
        Write-Host '名称不合规，再试一次。'
    }
}

if ($Type) {
    $keyType = $Type
} else {
    Write-Host '在自己的电脑上运行，不要在 VPS 上生成私钥。'
    Write-Host ''
    Write-Host '请选择密钥类型:'
    Write-Host '  1) Ed25519           兼容最好，推荐'
    Write-Host '  2) mldsa44-ed25519   抗量子，需客户端和 VPS 都支持 OpenSSH 10.6+'
    while ($true) {
        $choice = (Read-Host '输入 1 或 2 [默认 1]').Trim()
        if (($choice -eq '') -or ($choice -eq '1') -or ($choice -eq 'ed25519')) {
            $keyType = 'ed25519'
            break
        }
        if (($choice -eq '2') -or ($choice -eq 'mldsa44-ed25519')) {
            $keyType = 'mldsa44-ed25519'
            break
        }
        Write-Host '只能输入 1 或 2。'
    }
}

if ($keyType -eq 'mldsa44-ed25519') {
    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $keygenUsage = (& ssh-keygen -? 2>&1 | Out-String)
    $ErrorActionPreference = $oldPreference
    if ($keygenUsage -notmatch 'mldsa44-ed25519') {
        Die '本机 ssh-keygen 不支持 mldsa44-ed25519（需要 OpenSSH 10.6+）。请更新 OpenSSH，或改选 Ed25519。'
    }
}

$privateName = "${keyName}_${keyType}"
$publicName = "${privateName}.pub"
$privatePath = Join-Path $currentDir $privateName
$publicPath = Join-Path $currentDir $publicName

if ((Test-Path -LiteralPath $privatePath) -or (Test-Path -LiteralPath $publicPath)) {
    Die "已存在同名文件，不覆盖: $privateName / $publicName。换个文件夹，或先把旧文件移走。"
}

Write-Host ''
Write-Host "将保存到 $currentDir"
Write-Host "  私钥: $privateName"
Write-Host "  公钥: $publicName"
Write-Host "  类型: $keyType"
foreach ($warning in $warnings) {
    Write-Host "注意: $warning"
}

if (-not $Yes) {
    $confirm = (Read-Host '继续吗? [y/N]').Trim()
    if (($confirm -ne 'y') -and ($confirm -ne 'Y') -and ($confirm -ne 'yes') -and ($confirm -ne 'YES')) {
        Write-Host '已取消，没有生成任何文件。'
        exit 0
    }
}

& ssh-keygen -q -t $keyType -f $privatePath -N '""' -C $keyName
if ($LASTEXITCODE -ne 0) {
    Remove-Item -LiteralPath $privatePath, $publicPath -Force -ErrorAction SilentlyContinue
    Die '生成失败，已清理本次产生的文件。'
}

try {
    $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
    & icacls $privatePath /inheritance:r /grant:r "${identity}:F" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'icacls failed' }
} catch {
    Write-Host '注意: 私钥权限没设上，请手动限制为只有自己可读。'
}

$derived = & ssh-keygen -y -P '""' -f $privatePath
if ($LASTEXITCODE -ne 0) {
    Die "已生成，但自检失败，不要使用这把钥匙: $privatePath"
}
$publicLine = (Get-Content -LiteralPath $publicPath -Raw).Trim()
$derivedFields = (($derived -split '\s+')[0..1] -join ' ')
$publicFields = (($publicLine -split '\s+')[0..1] -join ' ')
if ($derivedFields -ne $publicFields) {
    Die "已生成，但公钥和私钥对不上，不要使用这把钥匙: $privatePath"
}

$fingerprintLine = & ssh-keygen -lf $publicPath
$fingerprint = ($fingerprintLine -split '\s+')[1]

$copied = $false
try {
    Set-Clipboard -Value $publicLine
    $copied = $true
} catch {
    $copied = $false
}

Write-Host ''
Write-Host "已生成: $privatePath"
Write-Host "指纹: $fingerprint"
if ($copied) {
    Write-Host '公钥已复制到剪贴板:'
} else {
    Write-Host '公钥:'
}
Write-Host $publicLine
Write-Host '私钥不要发给任何人，也不要上传。把公钥加到 VPS 后，先新开窗口测通，再关密码登录。'
