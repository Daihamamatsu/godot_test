# MarioLike

Godot 4.7.2 で作成した 2D プラットフォーマです。
プレイヤーを操作して地形を進み、コインを集め、敵を踏みつけながらコースクリアを目指します。

## ビジュアルとサウンド

- プレイヤーの歩行アニメーションは、`assets/player/walk/` にある 32 枚の PNG フレームを使用します。キック攻撃は `assets/player/attack/` の 24 枚の PNG フレームを使用します。待機(アイドル)は `assets/player/idle/` の 8 枚の PNG フレームを地上でループ再生します。現在のフレームは 2026-12-15 にメイキャラクターのシート(歩行 `qa_walk_v5.png`、キック `qa_kick_v3.png`、待機 `redhood_idle30_sheet_v4.png`、セル 256×256・行優先)をスライスして差し替えたものです。
- 敵キャラクターは `assets/enemy/pien/` の `pien.png`、`korae.png`、`panti.png`、`namida.png` を使用します。この敵素材は本Issueで承認した例外として導入しています。
- 遠景は `assets/background/distant_sky.png` を画面固定のレイヤーにアスペクト比を維持してカバー表示します。中景は `assets/background/3d/battlefield_env.glb` を専用の `SubViewport` と `Camera3D` で描画し、近景の地形やコイン、ゴールは `Polygon2D` などで構成します。ビューポート内の `Camera3D` はプレイヤーの移動に応じて近景より遅い比率で動くため、城壁の手前の建物群が視差で通り過ぎて見えます。
- 背景は空の遠景、中景の3Dフィールド、プレイヤーがいる近景で構成します。3Dフィールドはユーザー提供素材としてGit管理し、他のローカル専用素材は引き続きGit管理外です。
- 効果音は外部音声ファイルを使わず、`autoload/sfx.gd` の `Sfx` オートロードがコードで生成します。
- BGMはローカル素材 `assets/bgm/from_tohogenkyoku_silent_town01.mp3` を使用し、ゲーム開始時にループ再生します。GAME OVER / COURSE CLEAR 時に停止し、リスタート時は頭から再生します。素材が欠落した環境では無音で続行します。
- 外部プラグイン、アセットパック、外部フォントは使用していません。背景、プレイヤー、敵にはローカルのPNGを使用します。
- `assets/`と`assets_backup/`は原則Git管理対象外です。`assets/background/3d/battlefield_env.glb`のみユーザー提供の中景素材としてGit管理します。PR完了後は実行日時付きの`assets_backup/assets_<YYYYMMDD_HHMMSS>/`へ素材をバックアップします。

## 必要環境

- Godot 4.7.2 stable
- Windows 64bit
- レンダリング方式: `mobile`

## 実行方法

Godot エディタで本プロジェクトを開き、メインシーンを実行してください。

- メインシーン: `scenes/main.tscn`
- エディタから実行: `F6` または `F5`

### ヘッドレススモークテスト

Git Bash から次のコマンドを実行します。

```bash
/g/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe \
  --headless --audio-driver Dummy --quit-after 300 res://scenes/main.tscn test
```

テストが成功すると、次の出力と終了コードになります。

```text
TEST SUMMARY: ALL PASS
EXIT_CODE=0
```

## 操作方法

| 操作 | 内容 |
| --- | --- |
| `A` / `←` | 左へ移動 |
| `D` / `→` | 右へ移動 |
| `SPACE` / `↑` / `W` | ジャンプ |
| `J` | キック攻撃 |
- `P` | 判定可視化モードの切り替え |
| `R` | 現在のコースをリスタート |

ゲーム内 UI は現在英語表示です。

## 開発用スクリーンショット撮影

実行中の画面をPNGで保存できます。`F12`撮影、起動引数、保存先、待機フレーム数などの詳細は [`docs/screenshot-capture.md`](docs/screenshot-capture.md) を参照してください。

- `SCORE`: スコア
- `LIVES`: 残機
- `READY?`: 開始案内
- `COURSE CLEAR!`: コースクリア
- `GAME OVER`: ゲームオーバー

## ゲーム要素

- 左右移動とジャンプ
- ジャンプバッファ、コヨーテタイム、可変ジャンプ高度
- 32 フレームの歩行アニメーション
- 8 フレームの待機(アイドル)アニメーション(地上で無移動時にループ再生)
- 歩行・待機・プレイヤー攻撃・敵攻撃を Resource として編集できるモーションデータ
- 巡回する敵と、壁・崖での方向転換
- Pien敵の正面索敵攻撃（正面180px以内・上下差96px以内）
- Pien敵の攻撃予備10フレーム、panti拡大8フレーム、攻撃判定3フレーム、残心6フレーム
- Pien敵のパンチは向いている方向の前方へ出現し、korae表示は通常表示と同じサイズ
- プレイヤーの攻撃を受けたPien敵はプレイヤーの方向を向く
- Pien敵の表示サイズを存在判定・攻撃判定に合わせた表示
- Pien敵の攻撃後180フレームのクールタイム
- Pien敵のHP0時の半透明表示90フレーム後の消滅
- プレイヤーと敵のHP/AP制ダメージ
- プレイヤーHPバーと敵HPバー
- 敵の踏みつけ(50 AP)とプレイヤーのキック攻撃(25 AP)
- 敵との接触だけではダメージを受けない攻撃判定・くらい判定
- プレイヤーと敵の攻撃別くらいモーション値、命中時の動作中断、くらい終了後のニュートラル復帰
- プレイヤーと敵の存在判定・攻撃判定・くらい判定の可視化モード(`P`)
- コイン取得とスコア加算
- 残機、リスポーン、ゲームオーバー
- ゴール到達によるコースクリア
- コード生成による効果音
- BGM(silent town)のループ再生、ゲーム終了時の停止

## ファイル構成

```text
scenes/
  main.tscn
  player.tscn
  enemy.tscn
  coin.tscn

scripts/
  motion_data.gd
  main.gd
  player.gd
  enemy.gd
  coin.gd

data/motions/
  player_walk.tres
  player_idle.tres
  player_attack.tres
  enemy_attack.tres

docs/
  motion-tuning.md
  screenshot-capture.md

autoload/
  sfx.gd

assets/player/walk/
  walk_01.png ～ walk_32.png
assets/player/idle/
  idle_01.png ～ idle_08.png
assets/player/attack/
  attack_01.png ～ attack_24.png
assets/enemy/pien/
  pien.png / korae.png / panti.png / namida.png
assets/bgm/
  from_tohogenkyoku_silent_town01.mp3
```

`.uid` ファイルは Godot がスクリプトやリソースを識別するためのサイドカーファイルで、Git 管理対象です。

## モーション調整

歩行フレーム、歩行 FPS、表示倍率、攻撃力、ヒットストップフレーム数、攻撃判定フレーム、判定位置・サイズなどは、`data/motions/` の `.tres` ファイルから調整できます。攻撃命中時は、攻撃側と被攻撃側のモーションが設定されたヒットストップフレーム数だけ停止し、その間はカメラが小刻みに揺れます。初期値はプレイヤー攻撃・敵攻撃ともに8フレームです。
詳しい編集手順は [`docs/motion-tuning.md`](docs/motion-tuning.md) を参照してください。

## 開発ワークフロー

1. GitHub Issue を作成し、変更内容と受け入れ基準を記述する
2. 同じ機能のOpen Issue・Open PRがないことを確認する。存在する場合は既存PRへ修正を積む
3. `main` から `issue/N-キーワード` 形式のブランチを作成する
4. 変更を実装する
5. ヘッドレススモークテストを実行する
6. Conventional Commits 形式で、日本語の説明と Issue 番号を含むコミットを作成する
7. `origin/main`との差分、変更ファイル、重複コミットを確認する
8. 本文に `Closes #N` を含む Pull Request を作成する
9. レビュー後に `main` へマージする
10. PR完了後、`assets/`を実行日時付きの`assets_backup/assets_<YYYYMMDD_HHMMSS>/`へバックアップする

`main` への直接コミット、force push、無関係な変更の混在は行いません。
