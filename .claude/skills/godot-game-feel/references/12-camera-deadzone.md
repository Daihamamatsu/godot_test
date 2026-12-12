# Camera deadzone

## Godot 4 実装方針

- Camera2D の drag_horizontal_enabled / drag_vertical_enabled を必要な軸で有効化し、drag_left_margin 等の4方向のmarginを設定する。marginだけ変更しても無効の軸には効かない。
- limit_left 等はステージ外を映さないための移動限界であり、追従を始めるdeadzoneとは別に調整する。
- smoothingやlimitがある場合、実際の画面中心は get_screen_center_position() で確認する。global_position だけで表示位置を判断しない。
- 3Dでは専用追従リグで許容範囲を管理する。画面内の領域を仕様とする場合は投影を考慮する。揺れのオフセットは追従の基準位置と分離する。

## 検証・失敗条件
領域内の小移動では画面が動かず、各方向の境界を超えると追従すること。解像度・zoom変更、ステージ端、テレポート後も対象を見失わないこと。

## 公式資料

[Camera2D](https://docs.godotengine.org/en/stable/classes/class_camera2d.html)
