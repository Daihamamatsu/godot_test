# Fragment shader

## Godot 4 実装方針
ShaderMaterial と spatial / canvas_item の fragment() を使用。UV、TIME、uniform で調整可能にする。

## 検証・失敗条件
対象レンダラーでコンパイルし、時間変化と透明度を確認。
