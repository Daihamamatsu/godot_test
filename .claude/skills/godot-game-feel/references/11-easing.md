# Easing

## Godot 4 実装方針
create_tween() と Tween.TRANS_CUBIC 等を使用。再実行時は古いTweenを停止。

## 検証・失敗条件
途中で反転・キャンセルしても位置が破綻しないこと。
