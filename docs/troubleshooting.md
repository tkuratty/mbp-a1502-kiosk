# トラブルシューティング

作業は Ctrl+Alt+T で開くターミナル（foot）か、別のマシンから SSH で行う。

## 画面が真っ暗になった

この構成では画面を自動で消さない（labwc に idle 設定がない）ので、通常は起きない。
起きた場合:

1. F2（明るさを上げる）を何回か押す（F1 では 0 まで下がらないようにしてある）。
2. 別のマシンから SSH でログインできるか確認する。できれば OS は動いている。
   `journalctl -b -p warning` でエラーを見る。
3. だめなら電源ボタン長押しで強制終了。

## スリープから戻らない

蓋を閉じるとスリープする（`/etc/systemd/logind.conf.d/kiosk.conf` の `HandleLidSwitch=suspend`）。
MacBookPro11,1（Late 2013 / Mid 2014）+ Debian 13（カーネル 6.12）では、deep（S3）スリープから
画面・Wi-Fi・セッションが戻ることを確認している。ほかの機種やカーネル更新で戻らなくなった場合は、
以下を**1つずつ**試す。どれも必ず効くとは限らない。

困ったときは `kiosk.conf` を `HandleLidSwitch=ignore`（スリープしない）に戻し、
`sudo systemctl reload systemd-logind` で反映する。

### 状態を確認

```bash
cat /sys/power/mem_sleep          # [s2idle] か [deep] か
cat /proc/acpi/wakeup             # 復帰に使われるデバイス一覧
sudo rtcwake -m mem -s 20         # 20 秒スリープして自動で起きる（キーを押さずに試せる）
journalctl -b -1 -k | tail -100   # 強制終了したあと、前回起動時のカーネルログを見る
```

### 試す候補

**A. スリープしてもすぐ起きてしまう／不安定な場合**: USB コントローラ（XHC1）や蓋（LID0）を復帰元から外す。
MacBook Pro 11,x / 12,x でよく使われる回避策。

```bash
echo XHC1 | sudo tee /proc/acpi/wakeup    # 実行するたびに有効／無効が切り替わる
cat /proc/acpi/wakeup                     # disabled になったか確認
```

効いたら systemd のサービスなどで起動時に毎回実行するようにする。

**B. 復帰後に画面だけ戻らない場合**: Intel GPU の省電力機能（PSR）を止める。
`/etc/default/grub` の `GRUB_CMDLINE_LINUX_DEFAULT` に追記して `sudo update-grub` → 再起動。

```
i915.enable_psr=0
```

**C. スリープ方式を変える**: `mem_sleep_default=deep` または `mem_sleep_default=s2idle` を同じく起動オプションに追記する。

**D. 復帰後に Wi-Fi だけ戻らない場合（BCM4360 / wl）**: スリープ前に `wl` を外し、復帰後に読み込み直すフックを置く。
`/usr/lib/systemd/system-sleep/wl` を次の内容で作り、`sudo chmod 755` で実行できるようにする。

```sh
#!/bin/sh
case "$1" in
  pre)  modprobe -r wl ;;
  post) modprobe wl ;;
esac
```

## Wi-Fi がつながらない

```bash
lspci -nn | grep -i network
ip link
```

- `14e4:43a0`（BCM4360、Late 2013 / Mid 2014）: `broadcom-sta-dkms` が必要。
  `install.sh` が自動で入れるが、カーネル更新後に動かなくなったら
  `sudo apt install --reinstall broadcom-sta-dkms` → 再起動。
- `14e4:43ba`（BCM43602、Early 2015）: `firmware-brcm80211` で動くはず。
  `sudo dmesg | grep brcmfmac` でエラーを見る。

Wi-Fi の接続は Ctrl+Alt+T のターミナルで `nmtui` を開いて設定する。
インストーラーで設定したネットワーク（`/etc/network/interfaces` に書かれたもの）は NetworkManager の管理外になるので、
NetworkManager で管理したい場合はそのファイルから該当の行を消して再起動する。

## 動画がハードウェアデコードされない

```bash
vainfo   # H264 の VLD が並んでいれば GPU 側は OK
```

- Firefox の `about:support` の「メディア」→「コーデックのサポート情報」で、H264 が「ハードウェアデコード」になっているか確認する。
- YouTube は何もしないと VP9 / AV1 になり、この GPU ではハードウェアデコードできない。
  `install.sh` が入れる Firefox のポリシー（`/etc/firefox/policies/policies.json`）で VP9 / AV1 を止めている。
  `about:policies` にポリシーが出ているか、動画の「詳細統計情報」の Codecs が `avc1` かを確認する。
- GPU ドライバは 2 つ入れてある。Early 2015（Broadwell）は `intel-media-va-driver`（iHD）、
  Late 2013 / Mid 2014（Haswell）は `i965-va-driver` が使われる（libva が iHD → i965 の順に試す）。
  `vainfo` の 1 行目近くの `Driver version` でどちらが使われているか分かる。
- Prime Video などの DRM 付きの動画は、どの機種でも CPU でデコードされる（Linux の Widevine の制約）。

**Chrome / Chromium を使わない理由**: Late 2013 / Mid 2014（Haswell）では、Chrome と Chromium は GPU でデコードできない
（設定では直らない）。Chrome の VA-API は、デコード前の GPU のメモリを書き出す（`vaExportSurfaceHandle`）方式だけになっていて、
Haswell 用の i965 ドライバではこれが失敗し、CPU でのデコードに切り替わる
（ログに `vaExportSurfaceHandle failed, VA error: invalid VASurfaceID` が出る）。
実機（MacBookPro11,1）で YouTube（720p60 の H.264）を全画面で再生したときの比較:

| ブラウザ | CPU（ブラウザ全体） | CPU 温度 |
|---|---|---|
| Chrome 158 | 約 145%（デコードする renderer が 100%） | 95〜99℃、ファン全開 |
| Firefox ESR 153 | 約 40%（デコードする RDD は 3%） | 1 分で 91℃ → 79℃ まで下がった |

## 英数／かなキーが効かない

1. Ctrl+Alt+T でターミナルを開き、`wev` を実行する。
2. 英数キー・かなキーを押し、表示される `sym` の名前を確認する。
3. `~/.config/fcitx5/config` の `ActivateKeys`（かな）と `DeactivateKeys`（英数）を、その名前に書き換える。
4. `fcitx5 -d --replace` で再起動して確認する。

何も表示されない場合はキーが OS に届いていないので、Ctrl+Space で切り替える。

GUI で設定したい場合は `sudo apt install fcitx5-config-qt` で設定画面を入れ（Qt 一式が入るので、この構成では外している）、
Ctrl+Alt+T のターミナルから `fcitx5-configtool` を起動する。

## 日本語が入力できない（Firefox）

- `pgrep fcitx5` で fcitx5 が動いているか確認。動いていなければ `fcitx5 -d`。
- Firefox は Wayland の text-input-v3 で fcitx5 とつながる。Firefox を再起動（Ctrl+Alt+R）してから試す。

## 音が出ない

```bash
wpctl status          # 出力デバイス（Sinks）を確認
wpctl set-default <ID>
```

## Firefox が起動しない・おかしい

- Ctrl+Alt+R で Firefox を再起動（自動で立ち上がり直す）。
- Ctrl+Alt+T のターミナルから `firefox-esr` を手で起動してエラーを見る。
- labwc 自体のログは `journalctl -b -t labwc`。
- プロファイルを作り直すときは `mv ~/.config/mozilla ~/.config/mozilla.bak`。

## 起動したあとのロック画面から進まない

- ロック画面はパスワードを入れて return で解除する（何も入れずに return しても何も起きない）。
- 画面が黒いままで、パスワードを入れる輪が出ないときは、ロック画面（swaylock）が落ちている。
  labwc はロックを保ったままなので、control + option + fn + F2 で文字の画面に切り替え、
  ユーザー名とパスワードでログインして `pkill -x labwc` を実行する（tty1 で自動でログインし直し、ロック画面が出る）。
- ロックをかけられなかったときは、何も起動せずにセッションを終える（ロックされていない画面を出さない）。
  `journalctl -b -t labwc` で swaylock のエラーを見る。

## GRUB のパスワードを忘れた・前のカーネルで起動したい

- ふだんの起動は「Debian GNU/Linux (kiosk)」の項目で、パスワードは聞かない。
- 前のカーネル（Advanced options）で起動するときと、起動の設定を書き換えるときは、
  GRUB のユーザー名 `admin` とパスワードが要る。
- メニューを出すときは Esc を押し続け、**メニューが出たらすぐ離す**。押したままにすると、「Enter username:」の入力が
  押しっぱなしの Esc で取り消され続け、固まったように見える（MacBookPro11,1 で確認。離してから操作すれば入力できる）。
  固まったら、電源ボタンの長押しで切って入れ直せば、ふだんどおり起動する。
- 起動メニューから戻せないとき・パスワードを忘れたときは、USB メモリの Debian（インストーラーの「レスキューモード」）で起動し、
  ディスクの / をマウントしてシェルを開き、`rm /etc/grub.d/01_mbp_kiosk_password && update-grub` を実行する。
  もう一度付けるときは `sudo ./tools/set-grub-password`。

## 電池の残量を詳しく見る・警告が出ない

残量は control + option + B で画面の右上に出る（`~/.config/labwc/battery-notify show`）。
劣化の具合なども見るときは、ターミナルか SSH で:

```bash
upower -i /org/freedesktop/UPower/devices/battery_BAT0
```

- `percentage` が残量（満充電に対する割合）、`time to empty` が空になるまでの時間（充電中は `time to full`）。
- `capacity` は、満充電にしたときに設計時の何 % まで入るか（電池の劣化）。`charge-cycles` は充放電の回数。
- `/sys/class/power_supply/BAT0/capacity` は残量として使わない。MacBookPro11,1 では満充電ではなく設計時の容量に対する割合に
  近い値になり、電池が劣化しているほど少なく出る（実測: UPower の `percentage` が 94% のとき 71）。

警告（20% で黄色、5% で赤）が出ないとき:

- `pgrep -x mako` で通知を出す mako が動いているか確認する。動いていなければ `mako &`（次にログインしたときは autostart が起動する）。
- `pgrep -f 'battery-notify watch'` で、残量を見張るスクリプトが動いているか確認する。
- `notify-send テスト` で、通知そのものが出るか試す。
- 警告を出す残量は `/etc/UPower/UPower.conf` の `PercentageLow`（20）と `PercentageCritical`（5）、
  シャットダウンする残量は `PercentageAction`（2）。変えたら `sudo systemctl restart upower`。

## SSH がつながらない（家の外から・別のネットワークから）

ファイアウォール（`/etc/nftables.conf`）で、SSH はプライベートアドレス（192.168.x.x など）とリンクローカルからだけ受け付けている。
ほかから入れたいときは `/etc/nftables.conf` の SSH の行を直して `sudo systemctl restart nftables`。
いま効いているルールは `sudo nft list ruleset` で見られる。

## 前回のタブが戻らない

- 電源ボタン（短押し）や `systemctl poweroff` で切ると、`~/.config/labwc/close-firefox-on-shutdown` が
  先に Firefox を終了させて（Ctrl+Q）ウィンドウとタブを保存してから電源が切れる。
  画面がロックされていたときは、ウィンドウを 1 つずつ閉じるので、最後に閉じたウィンドウだけが戻る。`systemd-inhibit --list` に
  `mbp-a1502-kiosk` が出ていれば待ち受けている。
- 電源ボタンの長押しや電池切れで強制的に切れたときは、Firefox が 15 秒ごとに書いている控えから戻す。
  直前の操作が戻らないことや、「セッションの復元」の画面が出ることがある。
