# mbp-a1502-kiosk

古い MacBook Pro（A1502 / 13インチ Retina, Late 2013〜Early 2015）を、
**Debian 13 最小構成 + labwc + Firefox ESR** だけの軽量端末にするためのセットアップ一式。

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
| ブラウザ | Debian 公式の `firefox-esr`（セキュリティ更新は Debian が配信。DRM の Widevine は Firefox が自動で入れるので Prime Video・Netflix も見られる） |
| 日本語入力 | fcitx5 + Mozc |
| 音 | PipeWire |
| 動画 | VA-API（Haswell は i965、Broadwell は iHD）で H.264 を GPU でデコード。YouTube は Firefox のポリシーで VP9 / AV1 を止めて H.264 にする |
| ログイン | tty1 でパスワードだけを入力 → labwc → Firefox を最大化で起動 |
| 電源 | 蓋を閉じたらスリープ、開けたら復帰。電源ボタン短押しでシャットダウン。電池が 2% でシャットダウン |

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

起動時に開くページや、画面の表示倍率を変えたい場合:

```bash
sudo START_URL=https://www.youtube.com SCALE=2 ./install.sh
```

`SCALE` は内蔵ディスプレイ（2560×1600）の倍率。既定の 1.75 で約 1463×914 相当（macOS の「1440×900」に近い）。
2 にすると macOS の既定と同じ「1280×800 相当」で、文字がもう一回り大きくなる。

US 配列の MacBook なら、実行前に `config/labwc/environment` と `config/fcitx5/profile` の
`jp` を `us` に変える。

### 3. 初回起動後

- **Wi-Fi**: Ctrl+Alt+T でターミナルを開き、`nmtui` →「接続をアクティベートする」で SSID を選ぶ。
- **YouTube の動画形式を確認**: 動画を右クリック →「詳細統計情報」の Codecs が `avc1` なら H.264（GPU でデコード）。
  `install.sh` が入れる Firefox のポリシー（`/etc/firefox/policies/policies.json`）で、
  YouTube に VP9 / AV1 を使わせないようにしている（1440p / 4K は選べなくなる）。
  ポリシーで設定しているので、Firefox の設定画面に「組織によって管理されています」と出る（外部から管理されているわけではない）。
  うまくいかなければ [docs/troubleshooting.md](docs/troubleshooting.md#動画がハードウェアデコードされない)。
- **Prime Video・Netflix**: 初回は Firefox が DRM（Widevine）を自動でダウンロードする。少し待ってから再生する。
- **日本語入力**: かな → 日本語、英数 → 直接入力。効かなければ
  [docs/troubleshooting.md](docs/troubleshooting.md#英数かなキーが効かない)。
- **Chrome リモートデスクトップ**: Google にログインしてつなぎ先を選ぶ。
  接続中の日本語入力はつなぎ先（Mac）の IME が受け持つ。

## ショートカット

| キー | 動作 |
|---|---|
| Ctrl + Alt + T | ターミナル（foot）を開く。閉じるときは `exit` |
| Ctrl + Alt + R | Firefox を再起動 |
| Alt + Tab | Firefox とターミナルを切り替える |
| Ctrl + Space | 入力メソッドの切り替え |
| F1 / F2 | 画面の明るさ |
| F10 / F11 / F12 | ミュート / 音量 |
| 電源ボタン | シャットダウン |

⌘ キーとの組み合わせは割り当てていない。Chrome リモートデスクトップ中の ⌘+Q・⌘+T などは、そのまま Mac に届く。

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
config/profile.snippet        ~/.profile に追記。tty1 ログイン時に labwc を起動
system/                       /etc 以下に入るファイル
docs/background.md            この構成にした経緯
docs/troubleshooting.md       スリープ・Wi-Fi・動画・日本語入力の対処
```

## 注意

- 起動時にパスワードを聞く（ユーザー名は聞かない）。家の外に持ち出さないなら
  `sudo AUTOLOGIN=1 ./install.sh` でパスワードなしの自動ログインにもできる。
- スリープの直前に画面をロックするので、蓋を開けたらパスワードを入れる（swaylock）。
- SSH は鍵認証だけ（`install.sh` を実行したときに `~/.ssh/authorized_keys` があれば）。
  鍵がないうちはパスワード認証が残るので、`ssh-copy-id` で鍵を登録してから `install.sh` をもう一度実行する。
- 使わないサービス（avahi-daemon・ModemManager・Bluetooth）は外している。
  Bluetooth を使うときは `sudo apt install bluez` で入れ、以後は `sudo BLUETOOTH=1 ./install.sh` で実行する。
- Chrome リモートデスクトップの接続には PIN が要るので、つなぎ先は守られる。
  ただし接続時の「この端末では PIN を求めない」は**選ばない**（端末を開いた人なら誰でも Mac に入れてしまう）。
- ディスクは暗号化していない。端末を盗まれると Google のログイン状態も持ち出されるので、
  なくしたら Google アカウントの「デバイス」からこの端末をログアウトさせる。
- 蓋を閉じるとスリープする（MacBookPro11,1 で、画面・Wi-Fi が戻ることを確認済み）。
  スリープ中も電池は少しずつ減るので、長く使わないときは電源ボタンでシャットダウンする。

## ライセンス

[MIT](LICENSE)
