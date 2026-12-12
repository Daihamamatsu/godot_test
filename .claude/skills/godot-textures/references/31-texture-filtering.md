# Texture filtering

## Godot 4 実装方針
CanvasItem.texture_filter を用途別に設定。ピクセル絵はnearest、滑らかな絵はlinearを起点にする。

## 検証・失敗条件
実際の拡大率とカメラ移動で比較。
