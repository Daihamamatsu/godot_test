# Frustum culling

## Godot 4 実装方針
標準カリングを活用し、変形メッシュやMultiMeshのAABBを正しく設定。

## 検証・失敗条件
カメラ端やアニメーション中の消失を確認。
