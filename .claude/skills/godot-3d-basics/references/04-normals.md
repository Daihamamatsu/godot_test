# Normals

## Godot 4 実装方針
衝突法線と up_direction の内積で斜面を判定。反射は velocity.bounce(normal)。

## 検証・失敗条件
床、壁、急斜面を区別できること。
