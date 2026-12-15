# KnotEngine依存ライブラリのセットアップ

Haxeを先にインストールしてください。

## Linux / macOS

リポジトリのルートから実行します。

```bash
sh setup/install_haxelibs.sh
```

haxelibの保存先も同時に初期化する場合は、次のようにします。

```bash
KNOTENGINE_SETUP_HAXELIB=1 sh setup/install_haxelibs.sh
```

## Windows

`setup/install_haxelibs.bat` をダブルクリックするか、コマンドプロンプトから実行します。

```bat
setup\install_haxelibs.bat
```

インストールされるライブラリは `Project.xml` と `hmm.json` に合わせており、lime、OpenFL、HaxeFlixel、SScript、LuaJIT、hxvlc、moonchartなどを含みます。

セットアップ後のテストビルド例：

```bash
lime test windows -debug
lime test linux -debug
lime test mac -debug
```
