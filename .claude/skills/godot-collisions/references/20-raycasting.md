# Raycasting

## Godot 4 実装方針
PhysicsDirectSpaceState の intersect_ray と PhysicsRayQueryParameters2D/3D を利用。maskとexcludeを指定。

## 検証・失敗条件
自己衝突、遮蔽物、空振りを確認。
