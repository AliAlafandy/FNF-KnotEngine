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

## スクリプト編集とテストプレイ

Modを一覧表示します。

```bash
python3 tools/mod_workbench.py list
```

既存ファイルを環境変数で指定したエディタで開きます。`KNOT_EDITOR`、`VISUAL`、`EDITOR` の順に使い、未指定時はOSの標準エディタを使います。

```bash
python3 tools/mod_workbench.py edit MyMod scripts/MyMod.lua
python3 tools/mod_workbench.py edit MyMod pack.json
```

新しいスクリプトを作成して、そのまま編集画面を開きます。

```bash
python3 tools/mod_workbench.py new-script MyMod gameplay --language lua
python3 tools/mod_workbench.py new-script MyMod gameplay --language hscript
```

`--no-open` を付けるとファイルだけ作成します。

```bash
python3 tools/mod_workbench.py new-script MyMod events --language lua --no-open
```

Modを有効化し、現在のOS向けにデバッグビルドして起動します。

```bash
python3 tools/mod_workbench.py test MyMod
```

ターゲットやビルド種別を指定することもできます。

```bash
python3 tools/mod_workbench.py test MyMod --target windows --debug
python3 tools/mod_workbench.py test MyMod --target linux --release
```

テストコマンドは `modsList.txt` に対象Modを有効化するエントリを追加してから `lime test` を実行します。Lime/Haxeがインストールされている開発環境で使用してください。
