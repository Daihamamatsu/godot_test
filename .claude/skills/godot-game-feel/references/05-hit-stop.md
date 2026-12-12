# Hit stop

## Godot 4 実装方針

- 攻撃者と被弾者の移動・行動・アニメーションを短時間停止する。軽攻撃0.04秒、強攻撃0.09秒を調整の起点にする。入力記録、UI、必要な演出は継続する。
- 停止対象ごとの期限または停止要求を管理する。重複命中は期限を延長するなど方針を定め、古い解除処理が新しい停止を解除しないようにする。
- 解除期限を更新する管理処理は停止対象の外に置く。実時間で解除する場合は単調増加時計、または time scale の影響を受けないタイマーを使う。SceneTree.create_timer() は ignore_time_scale が既定で false のため、停止方法に応じて指定する。
- 入力記録と行動実行を分け、復帰後に保存した入力を一度だけ消費する。停止中のバッファ期限の扱いは [Input buffering](08-input-buffering.md) と揃える。
- 死亡・シーン遷移を優先し、停止前の状態を無条件に復元しない。死亡済み・解放済みの対象を復帰させない。

## 検証・失敗条件
連続命中でも早期解除・復帰不能が起きないこと。停止中の入力が方針どおり一度だけ実行され、死亡した対象が行動へ復帰しないこと。UIと停止対象外の演出が継続すること。

## 公式資料

[SceneTree.create_timer](https://docs.godotengine.org/en/stable/classes/class_scenetree.html#class-scenetree-method-create-timer)
