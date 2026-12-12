# Sprite sheet animation

## Godot 4 実装方針
AnimatedSprite2D と SpriteFrames または Sprite2D の hframes/vframes を使用。攻撃判定は明示的な時間軸で同期。

## 検証・失敗条件
fps変更、ループ、非ループ終了を確認。
