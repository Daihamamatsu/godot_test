# Normal map

## Godot 4 実装方針
StandardMaterial3D の normal_enabled と normal_texture を設定。色画像と区別し、接線空間とY方向を確認。

## 検証・失敗条件
斜め照明で凹凸の反転や継ぎ目を確認。
