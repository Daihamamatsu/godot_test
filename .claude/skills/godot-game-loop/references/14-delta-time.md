# Delta time

## Godot 4 実装方針
速度積分とタイマーに delta を使う。move_and_slide() に渡す速度を事前に delta 倍しない。

## 検証・失敗条件
30/60/120fpsで移動距離を比較。
