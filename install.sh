#!/usr/bin/env bash
# mbp-a1502-kiosk: Debian 13 (trixie) 最小構成 + labwc + Chromium のキオスク端末化
#
# 使い方:  sudo ./install.sh [ユーザー名]
#   ユーザー名を省略すると sudo を実行したユーザー（$SUDO_USER）を使う。
#   START_URL 環境変数で起動時に開くページを変えられる:
#     sudo START_URL=https://www.youtube.com ./install.sh
#
# 何度実行しても同じ状態になるように書いてある（冪等）。
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIOSK_USER="${1:-${SUDO_USER:-}}"
START_URL="${START_URL:-https://remotedesktop.google.com/access}"

log() { printf '\n\033[1;32m==> %s\033[0m\n' "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "root で実行してください: sudo ./install.sh"
[[ -n "$KIOSK_USER" ]] || die "ユーザー名を指定してください: sudo ./install.sh <user>"
id "$KIOSK_USER" >/dev/null 2>&1 || die "ユーザー $KIOSK_USER が存在しません"
[[ "$KIOSK_USER" != root ]] || die "root ではなく一般ユーザーを指定してください"
KIOSK_HOME="$(getent passwd "$KIOSK_USER" | cut -d: -f6)"

# ---------------------------------------------------------------------------
log "APT に contrib / non-free / non-free-firmware を追加"
if [[ -f /etc/apt/sources.list.d/debian.sources ]]; then
  sed -i -E 's/^Components:.*/Components: main contrib non-free non-free-firmware/' \
    /etc/apt/sources.list.d/debian.sources
fi
if [[ -f /etc/apt/sources.list ]]; then
  # インストール USB を参照する cdrom 行が残っていると apt が失敗するのでコメントアウト
  sed -i -E 's/^(deb cdrom:)/# \1/' /etc/apt/sources.list
  # "deb ... main" で始まる有効行だけを書き換える
  sed -i -E '/^deb(-src)? +(http|https)/ s/ main( .*)?$/ main contrib non-free non-free-firmware/' \
    /etc/apt/sources.list
fi
apt-get update

# ---------------------------------------------------------------------------
log "パッケージをインストール"
PKGS=(
  # GUI 最小構成
  labwc foot dbus-user-session xwayland
  # ブラウザ
  chromium
  # 日本語入力・フォント
  fcitx5 fcitx5-mozc fcitx5-config-qt fonts-noto-cjk fonts-noto-color-emoji
  # 音
  pipewire-audio wireplumber
  # 動画のハードウェアデコード（Broadwell / Iris 6100）
  intel-media-va-driver vainfo
  # 画面の明るさ・デバッグ用
  brightnessctl wev
  # ファームウェア
  firmware-misc-nonfree firmware-brcm80211
  # 自動セキュリティ更新
  unattended-upgrades apt-listchanges needrestart
  # ネットワーク（Wi-Fi は nmtui で設定）
  network-manager
  # その他
  git curl ca-certificates pciutils
)
DEBIAN_FRONTEND=noninteractive apt-get install -y "${PKGS[@]}"

# ---------------------------------------------------------------------------
log "Wi-Fi チップを確認"
# 14e4:43a0 = BCM4360（Late 2013 / Mid 2014）→ broadcom-sta (wl) が必要
# 14e4:43ba = BCM43602（Early 2015）           → brcmfmac + firmware-brcm80211 で動く
if lspci -nn | grep -qi '14e4:43a0'; then
  log "BCM4360 を検出: broadcom-sta-dkms をインストール"
  DEBIAN_FRONTEND=noninteractive apt-get install -y linux-headers-amd64 broadcom-sta-dkms
  echo "  → 再起動後に Wi-Fi が使えるようになります"
else
  lspci -nn | grep -i 'network' || true
fi

# ---------------------------------------------------------------------------
log "tty1 に $KIOSK_USER で自動ログイン"
install -d /etc/systemd/system/getty@tty1.service.d
sed "s/__USER__/$KIOSK_USER/" "$REPO_DIR/system/getty-autologin.conf" \
  > /etc/systemd/system/getty@tty1.service.d/autologin.conf

log "蓋・電源ボタンの動作（スリープしない）"
install -d /etc/systemd/logind.conf.d
install -m 644 "$REPO_DIR/system/logind-kiosk.conf" /etc/systemd/logind.conf.d/kiosk.conf

log "Chromium の起動フラグ"
install -d /etc/chromium.d
install -m 644 "$REPO_DIR/system/chromium-kiosk-flags" /etc/chromium.d/kiosk-flags

log "自動セキュリティ更新を有効化"
install -m 644 "$REPO_DIR/system/20auto-upgrades" /etc/apt/apt.conf.d/20auto-upgrades

# ---------------------------------------------------------------------------
log "$KIOSK_USER のユーザー設定を配置"
usermod -aG video,input "$KIOSK_USER"

as_user() { sudo -u "$KIOSK_USER" "$@"; }
as_user install -d "$KIOSK_HOME/.config/labwc" "$KIOSK_HOME/.config/fcitx5"

for f in rc.xml environment; do
  as_user install -m 644 "$REPO_DIR/config/labwc/$f" "$KIOSK_HOME/.config/labwc/$f"
done
sed "s|__START_URL__|$START_URL|" "$REPO_DIR/config/labwc/autostart" \
  | as_user tee "$KIOSK_HOME/.config/labwc/autostart" >/dev/null
as_user chmod 755 "$KIOSK_HOME/.config/labwc/autostart"

# fcitx5 の設定は、ユーザーが GUI で変更済みなら上書きしない
for f in profile config; do
  if [[ ! -e "$KIOSK_HOME/.config/fcitx5/$f" ]]; then
    as_user install -m 644 "$REPO_DIR/config/fcitx5/$f" "$KIOSK_HOME/.config/fcitx5/$f"
  fi
done

# tty1 でログインしたら labwc を起動
PROFILE="$KIOSK_HOME/.bash_profile"
MARK="# mbp-a1502-kiosk: start labwc on tty1"
if ! as_user grep -qF "$MARK" "$PROFILE" 2>/dev/null; then
  as_user tee -a "$PROFILE" >/dev/null < "$REPO_DIR/config/bash_profile.snippet"
fi

# ---------------------------------------------------------------------------
log "完了"
cat <<EOF

  再起動すると、$KIOSK_USER で自動ログインし、Chromium が全画面で起動します。
    sudo reboot

  起動後にやること（README の「初回起動後」を参照）:
    - h264ify 拡張を入れる（YouTube を H.264 で再生させる）
    - chrome://gpu で Video Decode が Hardware accelerated か確認
    - 英数／かなキーで日本語入力が切り替わるか確認（だめなら foot で wev）

  ショートカット: Super+Enter = Chromium 再起動 / Super+T = ターミナル
EOF
