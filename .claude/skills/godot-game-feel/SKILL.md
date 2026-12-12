---
name: godot-game-feel
description: "Godot 4 の操作感、ジャンプ、戦闘演出、カメラを設計・実装・修正・検証するときに使用する。"
---
# godot-game-feel

対象プロジェクトのGodotマイナーバージョン、2D/3D、レンダラー、既存コードを確認し、必要な参照だけを読む。APIや対応機能は対象バージョンの公式資料で確認する。

## 共通の作業方針

- 既存のノード構成と責務を尊重し、依頼の範囲で必要な変更を行う。設計相談だけの場合はコード変更を前提にしない。
- 調整値は必要に応じて @export または Resource に分離する。参照の初期値は調整の起点であり、固定要件ではない。
- 複数技術を組み合わせる場合は、入力の消費、状態遷移、時間基準の責任を揃える。

## 技術別参照
- Hit stop: [実装ガイド](references/05-hit-stop.md)
- Coyote time: [実装ガイド](references/06-coyote-time.md)
- Screen shake: [実装ガイド](references/07-screen-shake.md)
- Input buffering: [実装ガイド](references/08-input-buffering.md)
- Invincibility frames: [実装ガイド](references/09-invincibility-frames.md)
- Acceleration and friction: [実装ガイド](references/10-acceleration-and-friction.md)
- Easing: [実装ガイド](references/11-easing.md)
- Camera deadzone: [実装ガイド](references/12-camera-deadzone.md)
- Squash and stretch: [実装ガイド](references/13-squash-and-stretch.md)

## 検証と報告

- 実装を変更した場合は、対象バージョンで構文・インポートエラーを確認し、対象シーンで参照の検証項目と既存機能を確認する。
- 性能改善では同じ条件で変更前後を比較し、解像度・レンダラー・対象機器と測定値を記録する。
- 実行環境や視覚確認が利用できない場合は、実施できた静的確認と未検証の項目を分けて報告する。実行・測定結果を推測で補わない。
- 変更点、検証結果、未解決事項を報告する。検証に失敗した項目を完了扱いにしない。
