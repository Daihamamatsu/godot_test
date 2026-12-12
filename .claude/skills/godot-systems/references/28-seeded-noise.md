# Seeded noise

## Godot 4 実装方針

- FastNoiseLite.seed と専用 RandomNumberGenerator を使用し、世界seed、ノイズ設定、生成アルゴリズムのバージョンを保存する。見た目だけの乱数と世界生成の乱数を分ける。
- ノイズはチャンク内のローカル座標ではなく世界座標でサンプリングし、隣接境界の同じ地点では同じ値を使う。
- 配置用RNGは世界全体で1つを消費し続けず、世界seed・チャンク座標・用途識別子から固定した混合/ハッシュ方式でseedを導出する。チャンク内の走査順も固定し、ロード順やスレッドの完了順に依存させない。
- GodotのRNG内部方式は実装詳細であり、エンジン更新をまたぐ同一列を無条件に保証しない。長期互換が必要なら生成済みデータを保存するか、固定した生成方式と移行手順を用意する。

## 検証・失敗条件
同じseed・設定・対応バージョンで、ロード順を逆転させても地形と配置が一致すること。正負座標の境界が連続し、別seedでは変化すること。保存・再開後も生成結果を維持すること。

## 公式資料

[RandomNumberGenerator](https://docs.godotengine.org/en/stable/classes/class_randomnumbergenerator.html)
