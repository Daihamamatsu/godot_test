# Frame budget

## Godot 4 実装方針
Godot Profiler と Monitors でCPU/GPUの負荷を分離。60fpsなら16.67msを目標にする。

## 検証・失敗条件
同一シーンで中央値とp95を記録。
