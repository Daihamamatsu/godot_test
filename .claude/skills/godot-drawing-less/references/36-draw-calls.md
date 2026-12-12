# Draw calls

## Godot 4 実装方針
同一メッシュ・材質の草木は MultiMeshInstance3D を検討。空間単位で分割しカリングを維持。

## 検証・失敗条件
描画回数、CPU時間、影の負荷を比較。
