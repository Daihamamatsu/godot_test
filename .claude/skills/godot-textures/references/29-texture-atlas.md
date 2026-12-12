# Texture atlas

## Godot 4 実装方針
AtlasTexture または SpriteFrames を利用。余白と縁の押し出しを設定し、材質の共有を検討。

## 検証・失敗条件
縮小時の隣接画像混入と描画回数を確認。
