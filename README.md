# SSH-keys

在自己的电脑上生成 SSH 密钥，存到当前文件夹。Windows / macOS / Linux 都能用，调用系统自带的 `ssh-keygen`，不联网、不上传。

先建一个机器文件夹，一台机器一个，例如：

```
SSH-Keys/
└── DMIT/
    └── DMIT-LAX1/
```

在 `DMIT-LAX1` 文件夹里运行脚本，生成：

```
DMIT-LAX1_ed25519        私钥
DMIT-LAX1_ed25519.pub    公钥，备注是 DMIT-LAX1
```

密钥类型运行时选：Ed25519（默认，兼容最好）或 mldsa44-ed25519（抗量子，需客户端和 VPS 都支持 OpenSSH 10.6+）。同一文件夹可以放两种类型，同类型已有文件时不覆盖。无私钥密码，不打包 ZIP。

只在自己的电脑上运行，不要在 VPS 上生成私钥。

## 使用

Windows：在机器文件夹里打开 PowerShell（文件夹地址栏输入 `powershell` 回车），运行：

```powershell
$url = 'https://raw.githubusercontent.com/LoYuen/SSH-keys/main/ssh-keys.ps1'; $path = Join-Path $env:TEMP 'ssh-keys.ps1'; Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $path; $text = Get-Content -LiteralPath $path -Raw -Encoding UTF8; Set-Content -LiteralPath $path -Value $text -Encoding UTF8; powershell -NoProfile -ExecutionPolicy Bypass -File $path
```

macOS / Linux：在机器文件夹里打开终端，运行：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/LoYuen/SSH-keys/main/ssh-keys.sh)
```

脚本会先显示将保存到的路径，确认后才生成。生成完打印指纹和公钥，Windows / macOS 会把公钥复制到剪贴板。

链接里的 `main` 永远是最新版。想固定版本，把 `main` 换成某个 commit 的完整哈希。

## 选项

Windows：

```powershell
-Type ed25519|mldsa44-ed25519   密钥类型，不填则运行时选择
-Name 名称                      密钥名称，不填则用文件夹名
-Yes                            跳过保存前的确认
```

macOS / Linux：

```bash
--type ed25519|mldsa44-ed25519   密钥类型，不填则运行时选择
--name 名称                      密钥名称，不填则用文件夹名
--yes                            跳过保存前的确认
```

## 注意

- 私钥没有密码，谁拿到文件谁就能登录。不要发给任何人，不要上传，不要放在 OneDrive、iCloud 这类同步目录里。备份放加密的 U 盘或密码管理器。
- 上传到 VPS、GitHub 的是 `.pub` 公钥文件。
- 把公钥加到 VPS 后，先新开窗口测通密钥登录，再关密码登录。关之前保证还有商家控制台等第二条路能进机器。
- 换钥匙时建新文件夹（例如 `DMIT-LAX1-v2`）生成，新钥匙测通后再删 VPS 上的旧公钥。
- Windows 需要 OpenSSH Client，Windows 10 / 11 通常自带。找不到 `ssh-keygen` 时，到「设置 -> 应用 -> 可选功能」里添加。

## License

MIT
