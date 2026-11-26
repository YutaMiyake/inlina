# inlina — agent 向けメモ

macOS のメニューバー常駐アプリ。テキスト選択 → ショートカットでフローティングパネルを出し、
カスタムプロンプトで AI に変換させて Replace する。SwiftPM 製(Xcode プロジェクトなし)。

## ビルドと適用(「apply して」と言われたらこれ)

```sh
./build-app.sh                      # release ビルド + inlina.app 生成 + 署名
pkill -x inlina
rm -rf /Applications/inlina.app && cp -R inlina.app /Applications/
open /Applications/inlina.app
```

- 署名は login キーチェーンの自己署名証明書「inlina Local Signing」(無ければ `scripts/make-signing-cert.sh` で作る)。
  ad-hoc 署名だと TCC がアプリを cdhash で識別するので、再ビルドのたびに Accessibility の許可が外れ、
  一覧の古い inlina を ON にしても効かない(2026-11-26)。証明書が無いと build-app.sh は WARNING を出して ad-hoc に落ちる。
- 許可がおかしい時は `tccutil reset Accessibility com.inlina.app` してから Settings > General で許可し直す。
- メニューバーのアイコンがノッチに隠れても、アプリをもう一度 `open` するとパネルが開く。
- Screen Recording 権限が無いので `screencapture -l` でパネルは撮れない。見た目の確認は user に頼む。
- デバッグビルドの確認だけなら `swift build`。テストは `swift test`(`Tests/inlinaTests`)。
- Claude Code の sandbox 内では swift build が通らない(xcrun cache と Foundation の
  atomic write が `/var/folders` を要求し deny される。SwiftPM 自身の sandbox も
  二重適用できず失敗)。sandbox を無効にしてもらう必要がある(2026-08-04 実測)。

## 設定・カスタムプロンプトの保存場所

- UserDefaults ドメインは **`com.inlina.app`**(Info.plist の CFBundleIdentifier)。
- API キーだけは UserDefaults ではなく Keychain(service `com.inlina.app`・account `inlina_apiKey`)。
  旧ビルドの平文キーは起動時に移して消す。ad-hoc 署名なので再ビルド後に Keychain の許可ダイアログが出ることがある。
- ⚠️ `inlina` という別ドメイン(裸バイナリ実行時代の残骸)が過去に存在し、
  それらしい中身が入っていて誤爆した(2026-08-04)。削除済みだが、`swift run` 等で
  bundle 外実行するとまた生まれる。**書き込む前に必ず両方確認すること**:
  `ls ~/Library/Preferences | grep -i inlina`
- プロンプトは key `inlina_customPrompts` に JSON(`[{id: UUID文字列, name, prompt}]`)を
  Data として保存。読み方:

  ```sh
  defaults export com.inlina.app - | plutil -extract inlina_customPrompts raw -o - - | base64 -d | python3 -m json.tool
  ```

- 外部から書き換える時は **必ずアプリを終了してから**(SettingsStore がメモリ上の値を
  didSet で書き戻すため、起動中に外から書いても上書きされうる)。手順:
  ①`pkill -x inlina` ② JSON を編集して `xxd -p` で hex 化し
  `defaults write com.inlina.app inlina_customPrompts -data <hex>` ③読み返して確認 ④`open /Applications/inlina.app`
- GUI からは Settings > Prompts でも編集できる(こちらが本来の経路)。

## コード構成

| ファイル | 役割 |
|---|---|
| `InlinaApp.swift` | エントリ。MenuBarExtra、AppDelegate(選択テキスト取得・Replace の paste 制御) |
| `FloatingPanel.swift` | NSPanel。高さは SwiftUI の中身に合わせて自動で変わり、上端を固定して伸び縮みする。幅は FloatingPanelView の `width` |
| `FloatingPanelView.swift` | パネル UI。TEXT 欄 + prompt 検索 + 縦リスト(↑↓で選択・Enter で実行)。結果は diff 表示(Changes / Result 切替)、⌘↩ で Replace。検索欄は prompts 検索専用 |
| `Theme.swift` | 色・文字・余白の部品(InDraft の DESIGN.md 由来、MIT)。UI の色や文字はここから取り、直接書かない |
| `TextBridge.swift` | 選択テキストの取得と Replace。AX で書き込み → 値が変わらなければ Cmd+V。クリップボードは全種類を退避・復元 |
| `WordDiff.swift` | 単語単位の diff(日本語は1文字単位) |
| `SettingsView.swift` | Settings ウィンドウ(General / Shortcuts / Prompts / About) |
| `SettingsStore.swift` | UserDefaults 永続化。`CustomPrompt` 定義もここ |
| `AIService.swift` | OpenAI / Anthropic / Gemini 呼び出し |

- パネルからの Settings 起動は `@Environment(\.openSettings)` +
  `NSApp.setActivationPolicy(.regular)` → `activate` の順(MenuBarView と同じパターン)。
- 自由入力(検索欄の入力文を直接指示として実行)は廃止 → 復活 → 再廃止(いずれも 2026-08-04)。
  検索欄は prompts 検索のみ。復活させる時は `handleSubmit` に直接指示の分岐を戻す。

## Raycast 版(`raycast/`)

同じ「選択テキスト → prompt を選ぶ → 結果を貼る」を Raycast 拡張(TypeScript + React)で作ったもの。
Raycast の画面は標準部品(List / Detail / Form)しか使えず、位置や配色は変えられない。

```sh
cd raycast
npm install
npm test            # node --test(src/lib の純粋な関数だけ)
npx ray develop     # Raycast に開発版として読み込む。止めても拡張は Raycast に残る
```

- 共通の system prompt は `raycast/src/lib/transform.ts` の `BASE_SYSTEM_PROMPT` と
  `inlina/AIService.swift` の `baseSystemPrompt`。**変える時は両方そろえる**。
- prompt は Raycast の LocalStorage に別に持つ。初回起動時だけ inlina の UserDefaults
  (`inlina_customPrompts`)を `plutil` で読んで取り込む。以後は各自で編集され、同期しない。
- コマンドは2つ。`inlina`(prompt を選んで変換)と `添削`(英語・日本語を言語そのままで直し、修正ごとに日本語で理由を出す)。
  添削の system prompt は `src/lib/proofread.ts`。共通の `BASE_SYSTEM_PROMPT` とは別物で、JSON を返させる。
- 変換結果は LocalStorage の `history` に裏で残す(最新 1000 件・Replace したかの印付き・添削は修正内容も)。見る画面はまだ無い。
- 開発モードは React の effect が2回走る。2回目の `getSelectedText()` は Raycast が前面に出た後なので失敗する。
  1回目で取れた値を2回目の失敗で上書きしない(2026-11-26、選択テキストが一瞬出て消える不具合の原因)。
- `src/lib` の中の import は拡張子 `.ts` 付き。node の型除去でテストから直接読むため。
