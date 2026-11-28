# この構成にした経緯

## 1. ChromeOS Flex を試した

A1502 に ChromeOS Flex を入れたところ、次の問題が出た。

- しばらく操作しないと画面が暗くなり、そのまま復帰しない。
  Caps Lock の LED は反応するので、OS は動いていて画面だけが戻らない。
- 「カバーを閉じたときにスリープ」→ 開けても復帰しない。

2013〜2015 年の Retina MacBook Pro は、Linux 系 OS で「画面消灯・スリープから戻らない」という報告が多い。
Flex はカーネルの起動オプションを変えられないので、設定で回避するしかない。

回避策（Flex のまま使う場合）:

- 設定 → デバイス → 電源 → アイドル時 を「ディスプレイをオンのままにする」
- スリープは使わず、使わないときはシャットダウン

## 2. 検討した選択肢

| 選択肢 | 判断 |
|---|---|
| ChromeOS Flex のまま | スリープ以外は完成度が高い。シャットダウン運用で割り切れるなら十分 |
| 本物の Chromebook | スリープ・復帰はハードウェアと一緒に検証されているので確実。更新期限（AUE）に注意 |
| 普通の Linux（Ubuntu 等） | カーネルの起動オプションを試せる。日本語入力は fcitx5-mozc で実用的だが、最初に調整が要る |
| Porteus Kiosk | 「起動したらブラウザだけ」の形は理想に近いが、2023 年の 5.5.0 以降更新が止まっているようで不安 |
| **Debian 最小構成 + キオスク用コンポジタ + Chromium** | 軽くて速く、更新も Debian 公式で安全。スリープ問題の回避策も試せる → **採用** |

## 3. cage ではなく labwc にした理由

最初は cage（アプリを 1 つ全画面で出すだけの Wayland コンポジタ）を考えたが、
cage は IME 用のプロトコル（input-method / text-input）にほぼ対応していないため、
Chromium で日本語を打てない可能性が高い。

labwc は同じくらい軽く、input-method-v2 / text-input-v3 に対応しているので、
fcitx5-mozc で日本語入力ができる。キー割り当て（明るさ・音量）も rc.xml に書ける。

## 4. 日本語入力について

- Chrome リモートデスクトップで Mac mini につないでいる間は、Mac 側の IME で入力する。
  手元の IME は使わない。
- YouTube の検索など、手元の Chromium で日本語を打つときは fcitx5-mozc を使う。
- Mac の英数／かなキーは Linux では `Hangul_Hanja` / `Hangul` として届くことが多いので、
  fcitx5 のホットキーにそれを割り当てている。

## 5. 更新の方針

- Debian stable のまま使う（testing / sid にしない）。
- 外部リポジトリはなるべく足さない。Chromium も Debian 公式のものを使う。
- unattended-upgrades で Debian 公式の stable と security の更新を自動適用する。
