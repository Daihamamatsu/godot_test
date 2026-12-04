# スクリーンショット撮影

実行中のゲーム画面をPNGとして保存する、開発用のデバッグ機能です。
ゲーム本体の表示や操作には影響せず、撮影機能を有効にした場合だけ動作します。

## 対応している撮影方法

### 実行中にF12を押す

`--capture-screen` を付けてゲームを起動すると、実行中に `F12` を押して撮影できます。

```bash
/g/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64.exe \
  --path G:/git_work2/godot_test \
  --capture-screen
```

保存先を指定しない場合は、Godotのユーザーデータフォルダーに次の名前で保存されます。

```text
user://debug_screenshot.png
```

### 起動時に1枚撮影する

起動引数に `--capture-screen` と `--capture-screen-quit` を付けると、起動後に1枚撮影して終了します。

```bash
/g/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64.exe \
  --path G:/git_work2/godot_test \
  --capture-screen \
  --capture-path=G:/git_work2/godot_test/debug_screenshot.png \
  --capture-frame=3 \
  --capture-screen-quit
```

撮影に成功すると、次のようなログが出力されます。

```text
DEBUG SCREENSHOT SAVED: G:/git_work2/godot_test/debug_screenshot.png (1280x720)
```

## 起動オプション

| オプション | 説明 |
| --- | --- |
| `--capture-screen` | スクリーンショット機能を有効にする。未指定時は自動撮影しない。 |
| `--capture-path=PATH` | PNGの保存先を指定する。未指定時は `user://debug_screenshot.png`。 |
| `--capture-frame=N` | 撮影前に待機するフレーム数。未指定時は3フレーム。最低値は1。 |
| `--capture-screen-quit` | 起動時撮影後にゲームを終了する。F12撮影後の終了にも適用される。 |

`--capture-path` の値に空白を含める場合は、シェル側で引数全体を引用してください。

```bash
--capture-path="G:/debug images/mario-like.png"
```

## 撮影タイミング

撮影処理は、指定フレーム数だけゲームの処理フレームと描画完了を待ってから実行します。
起動直後で表示が安定しない場合は、`--capture-frame=10` など待機フレーム数を増やしてください。

## 注意事項

- 撮影機能を使うには、起動引数に `--capture-screen` が必要です。
- PNG保存に失敗した場合は、Godotのエラーログに保存先とエラーコードが出力されます。
- 保存先の親フォルダーは事前に作成してください。
- ヘッドレス実行時は、通常のスモークテストと同じく `--audio-driver Dummy` を付けてください。
- 撮影機能は開発用のため、通常のゲーム起動では自動撮影しません。

## 関連ファイル

- `scripts/debug_screenshot.gd`: 撮影処理本体
- `scripts/main.gd`: 起動引数が指定された場合の撮影機能登録