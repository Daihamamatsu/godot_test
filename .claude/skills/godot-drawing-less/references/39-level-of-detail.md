# Level of detail

## Godot 4 実装方針
インポート時のメッシュLODと GeometryInstance3D の visibility range を使い分ける。遠景は簡略モデルも検討。

## 検証・失敗条件
境界往復時のちらつき、シルエット、GPU時間を確認。
