# Tunneling

## Godot 4 実装方針
高速弾は移動区間を RayCast または ShapeCast で検査。RigidBodyのCCDも検討。

## 検証・失敗条件
薄い壁に最高速度で衝突させる。
