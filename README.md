# mbp-a1502-kiosk

古い MacBook Pro（A1502 / 13インチ Retina, Late 2013〜Early 2015）を、
**Debian 13 最小構成 + labwc + Chromium** だけの軽量端末にするためのセットアップ一式。

- Chrome リモートデスクトップで別のマシン（Mac mini など）につなぐシンクライアント
- Web 閲覧・YouTube
- 日本語入力（fcitx5-mozc、英数／かなキーで切り替え）
- セキュリティ更新は自動（unattended-upgrades）

なぜ ChromeOS Flex をやめてこの構成にしたかは [docs/background.md](docs/background.md) を参照。

## 構成

| 役割 | 使うもの |
|---|---|
| OS | Debian 13 (trixie) stable、デスクトップ環境なし |
| 画面 | labwc（軽量な Wayland コンポジタ。IME に対応しているので cage ではなくこちら） |
| ブラウザ | Debian 公式の `chromium`（セキュリティ更新は Debian が配信） |
| 日本語入力 | fcitx5 + Mozc |
| 音 | PipeWire |
| 動画 | VA-API（intel-media-va-driver）＋ h264ify 拡張 |
| ログイン | tty1 で自動ログイン → labwc → Chromium を最大化で起動 |
| 電源 | スリープしない。電源ボタン短押しでシャットダウン |

## セットアップ手順

### 1. Debian をインストール

1. [Debian の netinst ISO](https://www.debian.org/distrib/netinst)（amd64）を USB メモリに書き込む。
   Debian 12 以降の ISO には非フリーのファームウェアも入っている。
2. MacBook の **option キーを押しながら電源を入れ**、USB（EFI Boot）から起動する。
3. インストーラーでの注意点:
   - **ネットワーク**: 内蔵 Wi-Fi が認識されないことがある。USB の有線 LAN アダプタか、
     Android の USB テザリングを使うと確実。
   - **root のパスワードは空欄にする** → 作成した一般ユーザーが sudo を使えるようになる。
   - **ソフトウェアの選択**: 「Debian デスクトップ環境」「GNOME」の**チェックを外し**、
     「SSH サーバー」「標準システムユーティリティ」だけにする。
   - ディスク全体を使う設定で問題ない（macOS は消える）。

### 2. このリポジトリを入れて実行

インストール後、黒い画面でログインして:

```bash
sudo apt install -y git
git clone https://github.com/tkuratty/mbp-a1502-kiosk.git
cd mbp-a1502-kiosk
sudo ./install.sh
sudo reboot
```

起動時に開くページを変えたい場合:

```bash
sudo START_URL=https://www.youtube.com ./install.sh
```

US 配列の MacBook なら、実行前に `config/labwc/environment` と `config/fcitx5/profile` の
`jp` を `us` に変える。

### 3. 初回起動後

- **Wi-Fi**: ⌘+T でターミナルを開き、`nmtui` →「接続をアクティベートする」で SSID を選ぶ。
- **h264ify 拡張を入れる**: Chrome ウェブストアで「h264ify」を検索して追加。
  YouTube が VP9/AV1 ではなく H.264 で再生され、GPU でデコードされるので CPU とバッテリーが楽になる。
- **`chrome://gpu` を開く**: 「Video Decode」が *Hardware accelerated* になっているか確認。
  なっていなければ [docs/troubleshooting.md](docs/troubleshooting.md#動画がハードウェアデコードされない)。
- **日本語入力**: かな → 日本語、英数 → 直接入力。効かなければ
  [docs/troubleshooting.md](docs/troubleshooting.md#英数かなキーが効かない)。
- **Chrome リモートデスクトップ**: Google にログインしてつなぎ先を選ぶ。
  接続中の日本語入力はつなぎ先（Mac）の IME が受け持つ。

## ショートカット

| キー | 動作 |
|---|---|
| ⌘ + Enter | Chromium を再起動 |
| ⌘ + T | ターミナル（foot）を開く |
| ⌘ + Q | ウィンドウを閉じる |
| Ctrl + Space | 入力メソッドの切り替え |
| F1 / F2 | 画面の明るさ |
| F10 / F11 / F12 | ミュート / 音量 |
| 電源ボタン | シャットダウン |

## 更新

セキュリティ更新は毎日自動で入る。反映には再起動が必要なものもあるが、
使わないときにシャットダウンしていれば次の起動で反映される。

手動で確認・更新するとき:

```bash
apt list --upgradable
sudo apt update && sudo apt full-upgrade
ls /var/log/unattended-upgrades/
```

このリポジトリの設定を変えたら、`git pull` してから `sudo ./install.sh` を再実行すればよい（何度実行しても同じ状態になる）。
ただし `~/.config/fcitx5/` の設定は、すでにあるときは上書きしない。

## ファイル構成

```
install.sh                    セットアップ本体
config/labwc/                 ~/.config/labwc/ に入るファイル
config/fcitx5/                ~/.config/fcitx5/ に入るファイル（初回のみ）
config/bash_profile.snippet   tty1 ログイン時に labwc を起動
system/                       /etc 以下に入るファイル
docs/background.md            この構成にした経緯
docs/troubleshooting.md       スリープ・Wi-Fi・動画・日本語入力の対処
```

## 注意

- 自動ログインなので、端末を開けば誰でも使える。家の中で使う前提。
  Chrome リモートデスクトップの接続には PIN が要るので、つなぎ先は守られる。
- スリープはしない設定。蓋を閉じても画面は消えないので、持ち歩くときは電源を切る。

## ライセンス

[MIT](LICENSE)
