#!/usr/bin/env bash
# mbp-a1502-kiosk: Debian 13 (trixie) 最小構成 + labwc + Firefox ESR のキオスク端末化
#
# 使い方:  sudo ./install.sh [ユーザー名]
#   ユーザー名を省略すると sudo を実行したユーザー（$SUDO_USER）を使う。
#   環境変数で次の値を変えられる:
#     SCALE      内蔵ディスプレイの表示倍率（既定: 1.75 = 約 1463x914 相当。2 なら 1280x800 相当）
#     KEYBOARD   キーボード配列。jp（JIS、既定）か us
#     AUTOLOGIN  1 にすると起動時にパスワードを聞かない（既定: 0 = 自動でログインし、ロック画面でパスワードを聞く）
#     BLUETOOTH  1 にすると Bluetooth を残す（既定: 0 = 使わないので外す）
#   例: sudo KEYBOARD=us SCALE=2 ./install.sh
#
# 何度実行しても同じ状態になるように書いてある（冪等）。
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIOSK_USER="${1:-${SUDO_USER:-}}"
SCALE="${SCALE:-1.75}"
KEYBOARD="${KEYBOARD:-jp}"

log() { printf '\n\033[1;32m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m%s\033[0m\n' "$*"; }
die() { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "root で実行してください: sudo ./install.sh"
[[ -n "$KIOSK_USER" ]] || die "ユーザー名を指定してください: sudo ./install.sh <user>"
id "$KIOSK_USER" >/dev/null 2>&1 || die "ユーザー $KIOSK_USER が存在しません"
[[ "$KIOSK_USER" != root ]] || die "root ではなく一般ユーザーを指定してください"
[[ "$SCALE" =~ ^[0-9]+(\.[0-9]+)?$ ]] || die "SCALE は数値にしてください（例: 1.75, 2）: $SCALE"
[[ "$KEYBOARD" =~ ^(jp|us)$ ]] || die "KEYBOARD は jp か us にしてください: $KEYBOARD"
KIOSK_HOME="$(getent passwd "$KIOSK_USER" | cut -d: -f6)"
as_user() { sudo -u "$KIOSK_USER" "$@"; }

APT_INSTALL=(apt-get install -y --no-install-recommends -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)
# 端末から実行しても途中で質問や needrestart の画面が出て止まらないようにする
export DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1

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
log "推奨パッケージ（Recommends）を自動では入れない・ダウンロードしたパッケージを残さない"
install -m 644 "$REPO_DIR/system/apt-no-recommends" /etc/apt/apt.conf.d/90mbp-kiosk-no-recommends
install -m 644 "$REPO_DIR/system/apt-no-cache" /etc/apt/apt.conf.d/90mbp-kiosk-no-cache
apt-get update

# ---------------------------------------------------------------------------
# カーネルを含めて最新にしておく。Debian 13 のカーネルパッケージは更新のたびに
# 名前が変わるので、古いカーネルのままだと Wi-Fi ドライバ（DKMS）のビルドがずれる。
log "インストール済みのパッケージを最新にする"
apt-get full-upgrade -y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold

# ---------------------------------------------------------------------------
log "パッケージをインストール"
# 推奨パッケージは入れないので、要るものはここにすべて書く。
PKGS=(
  # GUI 最小構成（xwayland は labwc が必要とする。X11 のアプリが接続したときだけ起動する）
  labwc foot dbus-user-session xwayland wlr-randr
  # シャットダウン前に Firefox を終了させる（config/labwc/close-firefox-on-shutdown）
  wlrctl wtype
  # 画面ロック（スリープの直前にロックし、復帰したらパスワードを聞く）
  swaylock swayidle
  # 通知（電池の残量と警告を画面の右上に出す。config/labwc/battery-notify。makoctl は mako-notifier に入っている）
  mako-notifier libnotify-bin
  # ブラウザ（Debian 公式。H.264 の GPU デコードは libavcodec 経由の VA-API で行う）
  firefox-esr firefox-esr-l10n-ja libavcodec61
  # 日本語入力・フォント（Firefox と foot は Wayland の text-input-v3 でつながるので、
  # GTK / Qt 用のフロントエンドや設定画面（Qt 一式）は入れない）
  fcitx5 fcitx5-mozc fonts-noto-cjk fonts-noto-color-emoji
  # 音（rtkit は PipeWire の音切れ防止、alsa-*-conf は音声デバイスの設定）
  pipewire-audio wireplumber rtkit alsa-ucm-conf alsa-topology-conf
  # 動画のハードウェアデコード
  #   iHD: Broadwell 以降（Early 2015 / Iris 6100）
  #   i965: Haswell（Late 2013・Mid 2014 / Iris 5100）。libva が iHD → i965 の順に試す
  intel-media-va-driver i965-va-driver vainfo
  # 画面の明るさ（brightness-udev は video グループで変えられるようにする）・電池・デバッグ用
  brightnessctl brightness-udev upower wev
  # GTK のアプリ（Firefox のファイル選択など）に要る設定とアイコン
  gsettings-desktop-schemas librsvg2-common
  # ファームウェア
  firmware-misc-nonfree firmware-brcm80211
  # 自動セキュリティ更新
  unattended-upgrades needrestart
  # ネットワーク（Wi-Fi は nmtui で設定。wpasupplicant・wireless-regdb は Wi-Fi に、polkitd は
  # 一般ユーザーが nmtui で接続するのに要る。network-manager-l10n は nmtui を日本語にする）
  network-manager wpasupplicant wireless-regdb polkitd network-manager-l10n
  # セキュリティ・起動まわり（AppArmor、ファイアウォール、GRUB の更新に要る efibootmgr、ログイン記録）
  apparmor nftables efibootmgr libpam-wtmpdb
  # その他
  git curl ca-certificates pciutils
)
"${APT_INSTALL[@]}" "${PKGS[@]}"

log "以前のバージョンが入れた Debian の chromium を外す"
rm -f /etc/chromium.d/kiosk-flags
rm -rf /usr/share/chromium/extensions/h264only
OLD_CHROMIUM=()
for p in chromium chromium-common chromium-l10n chromium-sandbox; do
  if dpkg -s "$p" >/dev/null 2>&1; then OLD_CHROMIUM+=("$p"); fi
done
if [[ ${#OLD_CHROMIUM[@]} -gt 0 ]]; then
  apt-get purge -y "${OLD_CHROMIUM[@]}"
fi
rmdir --ignore-fail-on-non-empty /etc/chromium.d /usr/share/chromium/extensions /usr/share/chromium 2>/dev/null || true

# ---------------------------------------------------------------------------
log "Wi-Fi チップを確認"
# 14e4:43a0 = BCM4360（Late 2013 / Mid 2014）→ broadcom-sta (wl) が必要
# 14e4:43ba = BCM43602（Early 2015）           → brcmfmac + firmware-brcm80211 で動く
if [[ -n "$(lspci -d 14e4:43a0)" ]]; then
  log "BCM4360 を検出: broadcom-sta-dkms をインストール"
  "${APT_INSTALL[@]}" linux-headers-amd64 broadcom-sta-dkms
  # 起動中のカーネル用のヘッダーもあれば入れる（再起動前に wl を読み込めるように）
  "${APT_INSTALL[@]}" "linux-headers-$(uname -r)" 2>/dev/null \
    || warn "  起動中のカーネル $(uname -r) のヘッダーは入手できません（再起動後の新しいカーネルで動きます）"
  dkms autoinstall >/dev/null 2>&1 || true
  DKMS_STATUS="$(dkms status broadcom-sta 2>/dev/null || true)"
  printf '%s\n' "$DKMS_STATUS"
  if [[ "$DKMS_STATUS" != *installed* ]]; then
    warn "  wl のビルドに失敗した可能性があります。'sudo dkms status' と /var/lib/dkms/broadcom-sta/ のログを確認してください"
  fi
else
  lspci -nn | grep -i 'network' || true
fi

# ---------------------------------------------------------------------------
log "ネットワークを NetworkManager にまとめる"
# インストーラーは有線 LAN（や Wi-Fi）を /etc/network/interfaces（ifupdown + dhcpcd）に書く。
# ifupdown と NetworkManager が両方動いていると、LAN ケーブルを抜いたときに dhcpcd が
# /etc/resolv.conf を空にしてしまい、Wi-Fi はつながっているのに名前解決できなくなる。
# loopback 以外は NetworkManager に任せる（反映は再起動後）。
if [[ -f /etc/network/interfaces ]] \
  && awk '$1 == "iface" && $2 != "lo" { found = 1 } END { exit !found }' /etc/network/interfaces; then
  [[ -e /etc/network/interfaces.orig ]] || cp -a /etc/network/interfaces /etc/network/interfaces.orig
  install -m 644 "$REPO_DIR/system/network-interfaces" /etc/network/interfaces
  if grep -qE '^[[:space:]]*wpa-' /etc/network/interfaces.orig; then
    warn "  インストーラーで設定した Wi-Fi は、再起動後に nmtui でもう一度つなぎ直してください"
  fi
fi

# tty1 には自動でログインし、パスワードは labwc の起動直後のロック画面（swaylock）で聞く。
# ロック画面の裏で Firefox などを読み込むので、パスワードを入れたらすぐに使える。
if [[ "${AUTOLOGIN:-0}" == 1 ]]; then
  log "tty1 に $KIOSK_USER で自動ログイン（パスワードを聞かない）"
  LOCK_AT_LOGIN=0
else
  log "tty1 に $KIOSK_USER で自動ログインし、ロック画面でパスワードを聞く"
  LOCK_AT_LOGIN=1
fi
GETTY_DIR=/etc/systemd/system/getty@tty1.service.d
install -d "$GETTY_DIR"
rm -f "$GETTY_DIR/autologin.conf"   # 以前のバージョンの自動ログイン設定
sed "s/__USER__/$KIOSK_USER/" "$REPO_DIR/system/getty-autologin.conf" > "$GETTY_DIR/kiosk.conf"

log "蓋・電源ボタンの動作（蓋を閉じたらスリープ）"
install -d /etc/systemd/logind.conf.d
install -m 644 "$REPO_DIR/system/logind-kiosk.conf" /etc/systemd/logind.conf.d/kiosk.conf

log "電池が残りわずか（2%）になったらシャットダウン"
# 20% と 5% での警告は、UPower の値を見て config/labwc/battery-notify が画面に出す。
# 既定の HybridSleep はハイバネーションを使う。この機種では試していないので、確実な PowerOff にする
sed -i -E 's/^CriticalPowerAction=.*/CriticalPowerAction=PowerOff/' /etc/UPower/UPower.conf

log "Firefox の設定（ポリシー）"
# - YouTube に VP9 / AV1 を使わせず、GPU でデコードできる H.264 を選ばせる
# - GPU でのデコード（VA-API）を有効にする（Haswell の i965 でも動くことを確認済み）
# - DRM（Widevine）を有効にする（Prime Video・Netflix 用。Firefox が初回に自動でダウンロードする）
# - テレメトリと Firefox Studies（実験的な機能の配信）を止める
# Debian の firefox-esr はシステム全体のポリシーを /etc/firefox/policies/ から読む
install -d /etc/firefox/policies
install -m 644 "$REPO_DIR/system/firefox-policies.json" /etc/firefox/policies/policies.json

log "自動セキュリティ更新を有効化"
install -m 644 "$REPO_DIR/system/20auto-upgrades" /etc/apt/apt.conf.d/20auto-upgrades

log "起動メニュー（GRUB）を待たずに起動する"
install -d /etc/default/grub.d
install -m 644 "$REPO_DIR/system/grub-kiosk.cfg" /etc/default/grub.d/kiosk.cfg
# ふだんの起動に使う項目（パスワードなしで起動できる。tools/set-grub-password で GRUB にパスワードを付けても）
install -m 755 "$REPO_DIR/system/grub-09-kiosk" /etc/grub.d/09_mbp_kiosk
update-grub
grep -E "^[[:space:]]*set timeout" /boot/grub/grub.cfg || true

log "使わないサービスを外す"
# 推奨パッケージとして入るが、この端末では使わない:
#   avahi-daemon  mDNS。LAN に向けて待ち受ける（攻撃面になる）
#   modemmanager  携帯回線のモデム用
#   bluez         Bluetooth（BLUETOOTH=1 のときは残す）
# 以前のバージョンやインストーラーが入れたが、いまは使わない:
#   fcitx5-config-qt      fcitx5 の設定画面（Qt 一式を引き込む。設定ファイルを配っている）
#   ifupdown dhcpcd-base  ネットワークは NetworkManager が管理する（loopback は systemd が上げる）
UNUSED=(avahi-daemon modemmanager fcitx5-config-qt ifupdown dhcpcd-base)
[[ "${BLUETOOTH:-0}" == 1 ]] || UNUSED+=(bluez)
apt-get purge -y "${UNUSED[@]}"

log "推奨パッケージとして入っていた、使わないものを外す"
# 上の PKGS に書いたもの（と、その依存）だけを残す
apt-get autoremove --purge -y -o APT::AutoRemove::RecommendsImportant=false \
  -o APT::AutoRemove::SuggestsImportant=false
# ダウンロード済みのパッケージ（/var/cache/apt/archives）を消す
apt-get clean

log "起動を待たせているものを外す"
# /boot/efi（EFI システムパーティション）は GRUB を更新するときにしか使わないので、
# 起動時には fsck もマウントもせず、使うときだけマウントする（ふだんはマウントしないので停電にも強い）
if awk '$1 !~ /^#/ && $2 == "/boot/efi" && $4 !~ /x-systemd\.automount/ { found = 1 } END { exit !found }' /etc/fstab; then
  [[ -e /etc/fstab.orig ]] || cp -a /etc/fstab /etc/fstab.orig
  awk 'BEGIN { OFS = "\t" } $1 !~ /^#/ && $2 == "/boot/efi" && $4 !~ /x-systemd\.automount/ {
         $4 = $4 ",noauto,x-systemd.automount,x-systemd.idle-timeout=60" } { print }' \
    /etc/fstab > /etc/fstab.new
  mv /etc/fstab.new /etc/fstab
  systemctl daemon-reload
fi
# binfmt_misc（Python の .pyc などを直接実行する仕組み）は使わない。起動時に 0.5 秒ほどかかる
systemctl mask systemd-binfmt.service >/dev/null

log "initramfs を小さくする（この Mac に要るモジュールだけ）"
install -m 644 "$REPO_DIR/system/initramfs-kiosk" /etc/initramfs-tools/conf.d/mbp-kiosk
update-initramfs -u -k all

log "ファイアウォール（外からの接続は、家の LAN からの SSH だけ）"
install -m 755 "$REPO_DIR/system/nftables.conf" /etc/nftables.conf
nft -c -f /etc/nftables.conf   # 文法を確かめてから
systemctl enable nftables.service >/dev/null 2>&1
nft -f /etc/nftables.conf

log "SSH は鍵認証だけにする"
if [[ -s "$KIOSK_HOME/.ssh/authorized_keys" ]]; then
  install -m 644 "$REPO_DIR/system/sshd-kiosk.conf" /etc/ssh/sshd_config.d/kiosk.conf
  if sshd -t; then
    systemctl reload ssh
  else
    rm -f /etc/ssh/sshd_config.d/kiosk.conf
    die "sshd の設定チェックに失敗したので、SSH の設定は元に戻しました"
  fi
else
  warn "  $KIOSK_HOME/.ssh/authorized_keys がないので、SSH のパスワード認証は残しています"
  warn "  （別のマシンから ssh-copy-id で鍵を登録してから、install.sh をもう一度実行すると鍵認証だけになります）"
fi

# ---------------------------------------------------------------------------
log "$KIOSK_USER のユーザー設定を配置"
# 画面の明るさを変えるために video グループに入れる。
# 入力デバイスは labwc が logind 経由で開くので input グループは不要。
usermod -aG video "$KIOSK_USER"

as_user install -d "$KIOSK_HOME/.config/labwc" "$KIOSK_HOME/.config/fcitx5" "$KIOSK_HOME/.config/mako"

as_user install -m 644 "$REPO_DIR/config/labwc/rc.xml" "$KIOSK_HOME/.config/labwc/rc.xml"
# KEYBOARD は jp か us であることを上で確認済み
sed "s/__KEYBOARD__/$KEYBOARD/" "$REPO_DIR/config/labwc/environment" \
  | as_user tee "$KIOSK_HOME/.config/labwc/environment" >/dev/null
# SCALE は数値であることを上で確認済み
sed -e "s/__SCALE__/$SCALE/" -e "s/__LOCK_AT_LOGIN__/$LOCK_AT_LOGIN/" "$REPO_DIR/config/labwc/autostart" \
  | as_user tee "$KIOSK_HOME/.config/labwc/autostart" >/dev/null
as_user chmod 755 "$KIOSK_HOME/.config/labwc/autostart"
as_user install -m 755 "$REPO_DIR/config/labwc/close-firefox-on-shutdown" \
  "$KIOSK_HOME/.config/labwc/close-firefox-on-shutdown"
as_user install -m 755 "$REPO_DIR/config/labwc/battery-notify" "$KIOSK_HOME/.config/labwc/battery-notify"
as_user install -m 644 "$REPO_DIR/config/mako/config" "$KIOSK_HOME/.config/mako/config"
rm -f "$KIOSK_HOME/.config/labwc/start-url"   # 以前のバージョンの起動 URL（いまは前回のタブを開き直す）

# fcitx5 の設定は、ユーザーが変えているかもしれないので、なければ置く。
# すでにある profile は、キーボード配列の行だけを KEYBOARD に合わせる
if [[ -e "$KIOSK_HOME/.config/fcitx5/profile" ]]; then
  as_user sed -i -E "s/^Default Layout=.*/Default Layout=$KEYBOARD/; s/^Name=keyboard-[a-z]+$/Name=keyboard-$KEYBOARD/" \
    "$KIOSK_HOME/.config/fcitx5/profile"
else
  sed "s/__KEYBOARD__/$KEYBOARD/" "$REPO_DIR/config/fcitx5/profile" \
    | as_user tee "$KIOSK_HOME/.config/fcitx5/profile" >/dev/null
fi
if [[ ! -e "$KIOSK_HOME/.config/fcitx5/config" ]]; then
  as_user install -m 644 "$REPO_DIR/config/fcitx5/config" "$KIOSK_HOME/.config/fcitx5/config"
fi

# tty1 でログインしたら labwc を起動する。
# ~/.bash_profile を作ると bash が ~/.profile（と ~/.bashrc）を読まなくなるので、~/.profile に追記する。
PROFILE="$KIOSK_HOME/.profile"
MARK="# mbp-a1502-kiosk: start labwc on tty1"
if [[ -f "$KIOSK_HOME/.bash_profile" ]]; then
  warn "  $KIOSK_HOME/.bash_profile があると ~/.profile が読まれず labwc が起動しません。不要なら削除してください"
fi
if ! as_user grep -qF "$MARK" "$PROFILE" 2>/dev/null; then
  as_user tee -a "$PROFILE" >/dev/null < "$REPO_DIR/config/profile.snippet"
fi

# ---------------------------------------------------------------------------
log "完了"
cat <<EOF

  再起動すると、ロック画面でパスワードを聞かれます。裏で Firefox を読み込んでいるので、解除するとすぐに使えます。
    sudo reboot

  起動後にやること（README の「初回起動後」を参照）:
    - Wi-Fi: Ctrl+Alt+T でターミナルを開いて nmtui
    - YouTube の「詳細統計情報」で Codecs が avc1 か確認
    - 英数／かなキーで日本語入力が切り替わるか確認（だめなら foot で wev）

  ショートカット: Ctrl+Alt+T = ターミナル / Ctrl+Alt+R = Firefox 再起動 / Ctrl+Alt+B = 電池の残量
EOF
