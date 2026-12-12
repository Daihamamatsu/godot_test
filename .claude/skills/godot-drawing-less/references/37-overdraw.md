# Overdraw

## Godot 4 実装方針
透明エフェクトの画面占有率と重なりを減らす。適切ならalpha scissor/hashを比較。

## 検証・失敗条件
煙が画面を覆う場面でGPU時間を比較。
