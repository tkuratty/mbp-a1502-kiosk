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
| ログイン | tty1 に自動でログイン → labwc がすぐにロック画面を出し、その裏で Firefox を起動（前回のタブを開き直す。ホームボタンはリモートデスクトップ）→ パスワードで解除するとすぐに使える |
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

画面の表示倍率を変えたい場合:

```bash
sudo SCALE=2 ./install.sh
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

## キーボードショートカット

Mac のキーボードの **control** と **option** を使う（Linux の Ctrl と Alt）。
**⌘（command）はこの端末では使わない**。Chrome リモートデスクトップで Mac を操作するときに、
⌘ を使うショートカットがそのまま Mac に届くようにあけてある。

### この端末の操作

| キー | 動作 |
|---|---|
| control + option + T | ターミナル（foot）を開く。閉じるときは `exit` |
| control + option + R | Firefox を再起動する（固まったとき） |
| option + Tab | Firefox とターミナルを切り替える |

### 最上段のキー

fn を押さずにそのまま押すと、キーに書いてある機能になる。

| キー | 動作 |
|---|---|
| F1 / F2 | 画面を暗く / 明るく（真っ暗にはならない） |
| F5 / F6 | キーボードのバックライトを暗く / 明るく |
| F10 / F11 / F12 | ミュート / 音量を下げる / 上げる |
| fn + F1〜F12 | F1〜F12 として使う（例: fn + F11 で Firefox の全画面表示） |
| 電源ボタン（短く押す） | シャットダウン |
| 電源ボタン（長押し） | 強制的に電源を切る（固まったとき） |

### 日本語入力（fcitx5-mozc）

| キー | 動作 |
|---|---|
| かな | 日本語入力にする |
| 英数 | 直接入力（英字）にする |
| control + Space | 日本語入力と直接入力を切り替える |

### Firefox

Linux 版なので、Mac の ⌘ のかわりに **control** を使う。

| キー | 動作 |
|---|---|
| control + C / V / X | コピー / 貼り付け / 切り取り |
| control + L | アドレスバーに移る（検索語を入れて return で検索） |
| control + T / control + W | 新しいタブ / タブを閉じる |
| control + Tab | 次のタブに移る |
| control + R | 再読み込み |
| option + ← / → | 戻る / 進む |
| control + プラス / マイナス / 0 | 拡大 / 縮小 / 元の大きさ |
| fn + F11 | 全画面表示のオン / オフ |

YouTube の再生画面では、F（全画面）、K またはスペース（再生 / 一時停止）、← / →（5 秒戻る / 進む）、M（ミュート）が使える。

### ターミナル（foot）

| キー | 動作 |
|---|---|
| control + shift + C / V | コピー / 貼り付け |
| control + プラス / マイナス | 文字を大きく / 小さく |

### Chrome リモートデスクトップで Mac を操作しているとき

- **全画面にする: fn + F11**（もう一度押すと戻る）。Firefox ごと全画面になるので、Esc も Mac に届く。
  リモートデスクトップの右端のメニューにある「全画面表示」は、Esc で全画面が解除されてしまう。
- ⌘ を使うショートカット（⌘ + C / V、⌘ + Tab、⌘ + Q、⌘ + Space など）は、そのまま Mac に届く。
- 日本語は Mac 側の入力ソースで入力する。
- control + option + T / R、option + Tab、最上段のキー（明るさ・音量）は、この端末側で処理されるので Mac には届かない。
- Firefox 自身のショートカット（control + T / W / L など）も、この端末側の Firefox が受け取る。

### 起動・ログイン・ロック

| いつ | キー | 動作 |
|---|---|---|
| 電源を入れた直後 | option を押し続ける | 起動ディスクを選ぶ（USB メモリから起動するとき） |
| 電源を入れた直後 | Esc を押し続ける | 起動メニュー（GRUB）を出す（前のカーネルで起動したいとき） |
| 電源を入れたあとのロック画面 | パスワード → return | 解除すると、裏で読み込んでいた Firefox がすぐに使える |
| 蓋を開けたときのロック画面 | パスワード → return | もとの画面に戻る |
| 画面が固まったとき | control + option + fn + F2 | 文字だけの画面（tty2）に切り替える。ユーザー名とパスワードでログインして調べられる |
| tty2 から戻るとき | control + option + fn + F1 | もとの画面（tty1）に戻る |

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

推奨パッケージ（Recommends）は自動では入れない設定にしている（`/etc/apt/apt.conf.d/90mbp-kiosk-no-recommends`）。
何かを足すときに推奨パッケージも入れたい場合は `sudo apt install --install-recommends <パッケージ>`。
なお `install.sh` を再実行すると、`install.sh` に書いていない推奨パッケージは外れる（手で入れたパッケージは残る）。
ダウンロードしたパッケージ（.deb）も残さない設定にしている（`/var/cache/apt` を毎日空にする）。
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

- 起動時はロック画面（swaylock）でパスワードを聞く。ログイン自体は自動で、ロックがかかってから Firefox を起動する。
  そのため、パスワードを入れる前から Firefox は前回のタブを読み込み、ネットワークにつながる。
  パスワードを間違えると 3 秒ほど待たされる。家の外に持ち出さないなら
  `sudo AUTOLOGIN=1 ./install.sh` でパスワードを聞かないようにもできる。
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
