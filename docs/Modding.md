# KnotEngine Mod作成ガイド

## 雛形の生成

リポジトリのルートで次を実行します。

```bash
python3 tools/create_mod.py MyMod
```

`mods/MyMod/` に `pack.json`、`README.md`、Mod用フォルダ、Lua/HScriptの最小スクリプトが作られます。生成するスクリプトを選ぶ場合は次のようにします。

```bash
python3 tools/create_mod.py MyMod --script lua
python3 tools/create_mod.py MyMod --script hscript
python3 tools/create_mod.py MyMod --script none
python3 tools/create_mod.py MyMod --script both --zip
```

既存フォルダを作り直す場合だけ `--force` を指定してください。

## ファイルの配置

Modはベースゲームのファイルを上書きする形式です。例えば、次のファイルを置くと対応するゲームデータとして読み込まれます。

- `images/`: 画像・スプライト
- `songs/<song>/`: 楽曲データ
- `data/`: チャート、イベントなどのデータ
- `weeks/`: Week定義
- `scripts/`: LuaまたはHScript
- `stages/`: ステージデータ
- `sounds/`, `music/`, `videos/`, `shaders/`, `fonts/`: 各種素材

Modはゲーム内のModsメニューから有効化します。`pack.json` の `runsGlobally` を `true` にすると、曲専用ではなくグローバルModとして扱われます。毎フレーム呼ばれる `onUpdate` は重い処理を避け、必要な処理だけを実行してください。

## 速度について

リリースビルドではHaxeのAnalyzer最適化を有効にしています。開発中はデバッグビルドを使い、配布時はリリースビルドを使ってください。

```bash
lime test windows -debug
lime build windows -release
```

速度改善のために、スクリプトの `onUpdate` 内で毎フレームのファイル読み込み、画像生成、大量の検索処理を行わないでください。素材は `onCreate` または `onEventPushed` で準備し、毎フレームは状態更新だけにするのが安全です。
