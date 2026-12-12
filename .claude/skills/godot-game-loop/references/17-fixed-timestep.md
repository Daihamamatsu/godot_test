# Fixed timestep

## Godot 4 実装方針
物理は _physics_process、表示更新は _process。必要に応じ物理補間を利用。

## 検証・失敗条件
描画fpsを変えて物理結果を比較。
