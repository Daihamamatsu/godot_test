---
name: godot-systems
description: "Godot 4 のワールド生成、AI、状態管理、エフェクトを設計・実装・修正・検証するときに使用する。"
---
# godot-systems

対象プロジェクトのGodotマイナーバージョン、2D/3D、レンダラー、既存コードを確認し、必要な参照だけを読む。APIや対応機能は対象バージョンの公式資料で確認する。

## 共通の作業方針

- 既存のノード構成と責務を尊重し、依頼の範囲で必要な変更を行う。設計相談だけの場合はコード変更を前提にしない。
- 調整値は必要に応じて @export または Resource に分離する。参照の初期値は調整の起点であり、固定要件ではない。
- 複数技術を組み合わせる場合は、入力の消費、状態遷移、時間基準の責任を揃える。

## 技術別参照
- Chunk streaming: [実装ガイド](references/22-chunk-streaming.md)
- Steering behaviors: [実装ガイド](references/23-steering-behaviors.md)
- Particle system: [実装ガイド](references/24-particle-system.md)
- Finite state machine: [実装ガイド](references/25-finite-state-machine.md)
- A* pathfinding: [実装ガイド](references/26-astar-pathfinding.md)
- Object pooling: [実装ガイド](references/27-object-pooling.md)
- Seeded noise: [実装ガイド](references/28-seeded-noise.md)

## 検証と報告

- 実装を変更した場合は、対象バージョンで構文・インポートエラーを確認し、対象シーンで参照の検証項目と既存機能を確認する。
- 性能改善では同じ条件で変更前後を比較し、解像度・レンダラー・対象機器と測定値を記録する。
- 実行環境や視覚確認が利用できない場合は、実施できた静的確認と未検証の項目を分けて報告する。実行・測定結果を推測で補わない。
- 変更点、検証結果、未解決事項を報告する。検証に失敗した項目を完了扱いにしない。
