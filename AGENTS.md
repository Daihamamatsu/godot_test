# godot_test (MarioLike) 開発ルール

このファイルは Codex 向けのプロジェクト指示です。Cline 向けの `.clinerules` と内容を同期してください。

## プロジェクト概要

- Godot 4.7.2 stable / Windows 64-bit で開発する 2D プラットフォームゲームです。
- GDScript のみを使用し、C#、GDExtension、外部プラグイン、外部ライブラリは追加しません。
- 画像・音声・フォントなどの外部アセットは追加しません。ビジュアルと効果音はプロシージャルに生成します。
- 効果音は `autoload/sfx.gd` に実装し、`Sfx.play(id)` で再生します。
- Godot のバージョンは 4.7.2、レンダラーは `mobile` に固定します。変更が必要な場合は、変更前にユーザーへ確認します。

## 言語と構成

- 会話とドキュメントは日本語で行います。
- コードコメントは日本語、識別子は英語にします。編集対象に既存の英語コメントがある場合は、該当箇所だけ日本語に直します。
- ゲーム内 UI の既存英語表記（SCORE / LIVES / READY? など）を維持します。
- シーンは `scenes/`、スクリプトは `scripts/`、autoload は `autoload/` に置きます。
- 入力操作は `project.godot` の `[input]` に定義します。既存アクションは `move_left` / `move_right` / `jump` / `restart` です。
- ノード間連携では既存のグループ（`player` / `enemy` / `coin`）やシグナルを優先し、壊れやすい直接ノードパス参照を避けます。

## GitHub とブランチ運用

ファイルを変更する作業は、原則として次の流れにします。

1. GitHub で同じ機能の Open Issue / Open PR がないか確認します。
2. 既存の作業がなければ Issue に変更内容と受け入れ基準を記載します。
3. 最新の `main` から `issue/N-keyword` 形式のブランチを作ります。
4. Issue 1 件につき PR 1 件とし、PR 本文で `Closes #N` を指定します。

- `main` に直接コミットしません。無関係な変更を混ぜず、同一機能の Issue / PR を重複作成しません。
- PR への修正は同じブランチに追加します。force push はしません。
- PR を新規作成する前に `origin/main` との差分、変更ファイル、コミットを確認します。
- コミットメッセージは Conventional Commits の type、日本語の説明、Issue 番号を含めます。例: `feat: 二段ジャンプを追加 (Issue #8)`。
- PR マージ後の整理は、PR が `MERGED` と確認できた場合だけ行います。`main` に切り替え、fetch と fast-forward 更新を終えてから、対象と確認できた作業ブランチのみ削除します。他者のブランチや未マージのブランチは削除しません。
- Git の状態確認ではページャーによる停止を防ぐため `git --no-pager ...` を使います。

## Windows での GitHub CLI 認証

- GitHub CLI はホスト Windows 環境で認証済みです。
- Codex のサンドボックスから Windows 資格情報マネージャーにアクセスできない場合があります。
- `gh` コマンドが認証エラーになった場合は、ユーザーの承認を得たうえで `require_escalated` を指定し、サンドボックス外で再実行します。
- 認証情報の再認証や変更を自動で行いません。
- 認証トークンを表示・共有しません。

## アセットとローカル環境

- `assets/` と `assets_backup/` は Git 管理外です。Godot の実行や検証ではローカルの `assets/` が必要です。
- PR 完了後は `assets/` 全体を `assets_backup/assets_<YYYYMMDD_HHMMSS>/` にコピーし、コピー内容を確認します。必要に応じて別の場所にもバックアップします。
- `.godot/` と一時調査ファイル、診断用 `print` はコミットしません。

## Godot 実装上の注意

- 2D レイキャストには `get_world_2d().direct_space_state.intersect_ray(query)` を使います。`PhysicsRayQueryParameters2D` のフラグ名は `collide_with_bodies` / `collide_with_areas` です。
- `Label` のフォントやアウトラインは `LabelSettings`（`label.label_settings`）で設定します。`Label` に `outline_width` / `outline_size` を直接設定しません。
- `InputEventKey` は `keycode` / `physical_keycode` を使います。入力設定を変更した場合は、各アクションに実キーが割り当てられていることも確認します。
- ヘッドレス実行には必ず `--audio-driver Dummy` を付けます。

## 検証

ゲームロジックを変更した場合は、対応する自動テスト（`_run_test_step`）も更新し、PR 前に次のスモークテストを実行します。

```bash
/g/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe \
  --headless --audio-driver Dummy --quit-after 300 \
  res://scenes/main.tscn test
```

成功条件は、`SCRIPT ERROR` / `Parse Error` / `Failed to load` がなく、すべての `TEST [name]` が PASS、`TEST SUMMARY: ALL PASS`、終了コード 0 であることです。現状のテスト数は 10 件です。`assets/` がない場合、スモークテストを成功扱いにしません。

- `git diff --check` は今回の変更ファイルに限定します。既存の無関係な差分や CRLF 警告を今回の変更と混同しません。
- Godot のログを保存するときは実行直後に終了コードを退避し、最新ログの内容と終了コードを確認します。過去ログを流用しません。
- 検証がタイムアウトしたりターミナルが途中終了した場合は、成功扱いにせずログと終了状態を確認します。
- ゲームの停止に専用ツールが使える環境ではそのツールを使います。確認コマンドのためだけに実行中のゲームを停止しません。

## ドキュメント

- `README.md` が存在する場合は機能変更と同期して更新します。README の新規作成は独立した Issue で扱います。
