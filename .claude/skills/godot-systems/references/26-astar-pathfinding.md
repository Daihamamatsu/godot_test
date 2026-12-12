# A* pathfinding

## Godot 4 実装方針
格子には AStarGrid2D、任意グラフには AStar2D/3D、ナビメッシュには NavigationAgent を選択。

## 検証・失敗条件
到達不能、斜めの角抜け、動的障害物を確認。
