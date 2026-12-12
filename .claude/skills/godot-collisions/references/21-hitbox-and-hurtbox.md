# Hitbox and hurtbox

## Godot 4 実装方針
Area2D/3D を攻撃用と被弾用に分離。攻撃IDと対象IDで重複ダメージを防ぐ。

## 検証・失敗条件
有効期間外、複数hurtbox、開始時に重なる敵を検証。
