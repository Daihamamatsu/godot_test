# Screen shake

## Godot 4 実装方針
Camera2D.offset または専用カメラリグに FastNoiseLite による揺れを加える。強度は減衰させ、追従位置とは分離。

## 検証・失敗条件
連続攻撃後に基準位置へ戻ること。無効化設定も確認。
