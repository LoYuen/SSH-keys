#!/usr/bin/env bash
# ssh-keys.sh - 在自己的电脑上生成 SSH 密钥，存到当前文件夹。
#
# 先建一个机器文件夹（例如 DMIT-LAX1），在里面运行：
#   bash <(curl -fsSL https://raw.githubusercontent.com/LoYuen/SSH-keys/main/ssh-keys.sh)
#
# 生成 DMIT-LAX1_ed25519 和 DMIT-LAX1_ed25519.pub（或 mldsa44-ed25519 版）。
# 无私钥密码，不覆盖已有文件，不联网，不上传。

set -u

type_arg=""
name_arg=""
assume_yes=0
answer=""

usage() {
  cat <<'EOF'
用法: ssh-keys.sh [--type ed25519|mldsa44-ed25519] [--name 名称] [--yes]

在当前文件夹里生成 SSH 密钥，文件名是 <名称>_<类型>。
名称默认取当前文件夹名。只在自己的电脑上运行，不要在 VPS 上生成。

  --type   密钥类型，不填则运行时选择（默认 Ed25519）
  --name   密钥名称，英文、数字、-、_，不填则用文件夹名
  --yes    跳过保存前的确认
  -h       显示帮助
EOF
}

die() {
  printf '错误: %s\n' "$*" >&2
  exit 1
}

prompt_read() {
  printf '%s' "$1"
  if [ -t 0 ]; then
    IFS= read -r answer
  elif { exec 3</dev/tty; } 2>/dev/null; then
    IFS= read -r answer <&3
    exec 3<&-
  else
    IFS= read -r answer
  fi
}

trim_answer() {
  answer=$(printf '%s' "$answer" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
}

valid_name() {
  case "$1" in
    ''|*[!A-Za-z0-9_-]*) return 1 ;;
  esac
  case "$1" in
    [A-Za-z0-9]*) ;;
    *) return 1 ;;
  esac
  [ "${#1}" -le 64 ]
}

while [ $# -gt 0 ]; do
  case "$1" in
    --type)
      [ $# -ge 2 ] || die "--type 后面要跟密钥类型。"
      type_arg=$2
      shift 2
      ;;
    --type=*)
      type_arg=${1#--type=}
      shift
      ;;
    --name)
      [ $# -ge 2 ] || die "--name 后面要跟密钥名称。"
      name_arg=$2
      shift 2
      ;;
    --name=*)
      name_arg=${1#--name=}
      shift
      ;;
    -y|--yes)
      assume_yes=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf '错误: 不认识的参数 %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

command -v ssh-keygen >/dev/null 2>&1 || die "找不到 ssh-keygen，请先安装 OpenSSH Client。"

current_dir=$(pwd -P)
base_name=$(basename "$current_dir")

if [ "$current_dir" = "/" ] || [ "$current_dir" = "${HOME:-}" ] || [ "$base_name" = ".ssh" ]; then
  die "不要在根目录、主目录或 .ssh 里生成。先建一个机器文件夹，在里面运行。"
fi
case "$current_dir" in
  /etc|/etc/*|/usr|/usr/*|/var|/var/*|/System|/System/*)
    die "不要在系统目录里生成。先建一个机器文件夹，在里面运行。"
    ;;
esac

warnings=""
case "$current_dir" in
  *OneDrive*|*iCloud*|*Dropbox*|*"Google Drive"*)
    warnings="${warnings}当前文件夹看起来在同步目录里，无密码私钥会被同步到云端。
"
    ;;
esac
check_dir=$current_dir
while [ "$check_dir" != "/" ]; do
  if [ -e "$check_dir/.git" ]; then
    warnings="${warnings}当前文件夹在 Git 仓库里，别把私钥提交上去。
"
    break
  fi
  check_dir=$(dirname "$check_dir")
done

if [ -n "$name_arg" ]; then
  valid_name "$name_arg" || die "密钥名称只能用英文、数字、-、_，且以英文或数字开头，最长 64 个字符。"
  name=$name_arg
elif valid_name "$base_name"; then
  name=$base_name
else
  printf '文件夹名 "%s" 不适合做密钥名称。\n' "$base_name"
  while :; do
    prompt_read "请输入密钥名称（英文、数字、-、_）: " || die "没有读到输入，已取消。"
    trim_answer
    if valid_name "$answer"; then
      name=$answer
      break
    fi
    printf '名称不合规，再试一次。\n'
  done
fi

if [ -n "$type_arg" ]; then
  case "$type_arg" in
    ed25519|mldsa44-ed25519) key_type=$type_arg ;;
    *) die "密钥类型只能是 ed25519 或 mldsa44-ed25519。" ;;
  esac
else
  printf '在自己的电脑上运行，不要在 VPS 上生成私钥。\n\n'
  printf '请选择密钥类型:\n'
  printf '  1) Ed25519           兼容最好，推荐\n'
  printf '  2) mldsa44-ed25519   抗量子，需客户端和 VPS 都支持 OpenSSH 10.6+\n'
  while :; do
    prompt_read "输入 1 或 2 [默认 1]: " || die "没有读到输入，已取消。"
    trim_answer
    case "$answer" in
      ''|1|ed25519) key_type=ed25519; break ;;
      2|mldsa44-ed25519) key_type=mldsa44-ed25519; break ;;
      *) printf '只能输入 1 或 2。\n' ;;
    esac
  done
fi

if [ "$key_type" = "mldsa44-ed25519" ]; then
  keygen_usage=$(ssh-keygen -? 2>&1 || true)
  case "$keygen_usage" in
    *mldsa44-ed25519*) ;;
    *) die "本机 ssh-keygen 不支持 mldsa44-ed25519（需要 OpenSSH 10.6+）。请更新 OpenSSH，或改选 Ed25519。" ;;
  esac
fi

private_name="${name}_${key_type}"
public_name="${private_name}.pub"
private_path="$current_dir/$private_name"
public_path="$current_dir/$public_name"

if [ -e "$private_path" ] || [ -L "$private_path" ] || [ -e "$public_path" ] || [ -L "$public_path" ]; then
  die "已存在同名文件，不覆盖: $private_name / $public_name。换个文件夹，或先把旧文件移走。"
fi

printf '\n将保存到 %s\n' "$current_dir"
printf '  私钥: %s\n' "$private_name"
printf '  公钥: %s\n' "$public_name"
printf '  类型: %s\n' "$key_type"
if [ -n "$warnings" ]; then
  printf '%s' "$warnings" | while IFS= read -r line; do
    [ -n "$line" ] && printf '注意: %s\n' "$line"
  done
fi

if [ "$assume_yes" -ne 1 ]; then
  prompt_read "继续吗? [y/N] " || die "没有读到输入，已取消。"
  trim_answer
  case "$answer" in
    y|Y|yes|YES) ;;
    *) printf '已取消，没有生成任何文件。\n'; exit 0 ;;
  esac
fi

if ! ssh-keygen -q -t "$key_type" -f "$private_path" -N "" -C "$name"; then
  rm -f "$private_path" "$public_path"
  die "生成失败，已清理本次产生的文件。"
fi

chmod 600 "$private_path" 2>/dev/null || printf '注意: 私钥权限没设上，请手动限制为只有自己可读。\n'
chmod 644 "$public_path" 2>/dev/null || true

derived=$(ssh-keygen -y -P "" -f "$private_path" 2>/dev/null) || die "已生成，但自检失败，不要使用这把钥匙: $private_path"
derived_fields=$(printf '%s' "$derived" | awk '{print $1" "$2}')
public_fields=$(awk '{print $1" "$2}' "$public_path")
[ "$derived_fields" = "$public_fields" ] || die "已生成，但公钥和私钥对不上，不要使用这把钥匙: $private_path"

public_line=$(cat "$public_path")
fingerprint=$(ssh-keygen -lf "$public_path" 2>/dev/null | awk '{print $2}')

copied=0
if command -v pbcopy >/dev/null 2>&1; then
  printf '%s' "$public_line" | pbcopy 2>/dev/null && copied=1
elif command -v wl-copy >/dev/null 2>&1; then
  printf '%s' "$public_line" | wl-copy 2>/dev/null && copied=1
elif command -v xclip >/dev/null 2>&1; then
  printf '%s' "$public_line" | xclip -selection clipboard 2>/dev/null && copied=1
elif command -v xsel >/dev/null 2>&1; then
  printf '%s' "$public_line" | xsel --clipboard --input 2>/dev/null && copied=1
fi

printf '\n已生成: %s\n' "$private_path"
printf '指纹: %s\n' "$fingerprint"
if [ "$copied" -eq 1 ]; then
  printf '公钥已复制到剪贴板:\n'
else
  printf '公钥:\n'
fi
printf '%s\n' "$public_line"
printf '私钥不要发给任何人，也不要上传。把公钥加到 VPS 后，先新开窗口测通，再关密码登录。\n'
