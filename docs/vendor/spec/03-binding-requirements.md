# 03. バインディング規約と差分カタログ

各プラットフォーム実装が `02-logical-contract.md` を満たすために守るべき条件（チェックリスト）と、論理→各プラットフォームの**差分カタログ**を定義する。差分カタログは「違いを認識して実装できる」ことを担保する中核。

## バインディング規約（チェックリスト）

- [ ] 各処理サイクル（フレーム / tick）で最新状態を読める pull API を提供する
- [ ] ボタン down/up エッジを処理サイクル単位で解決して公開する
- [ ] アナログ入力を双極化（`s=clamp((v−8192)/8191, −1, +1)`・**分母 8191**で両端 ±1.0 対称／負側 v=0 は **clamp 必須**〔未 clamp だと −1.00012 が漏れる〕）し、スティック＝複数入力のマッピング合成 / スライダー＝単一入力で論理軸 −1..+1 を構築する（合成結果も clamp。ともデッドゾーン適用。詳細＝`02`「双極化スケール（÷8191・対称）」）
- [ ] スティックのマッピング（合成対象の入力と符号/係数）を**構成可能**にする（参考式・パターン例は設計書 §3.1）
- [ ] アナログ入力 14bit は MSB/LSB の各到着ごとに直近の相方バイトと合成して値を更新する（到着駆動。初回到着前は中央 8192。片側のみ受信時の相方既定は実装依存＝差分カタログ参照）
- [ ] 初回 CC 到着前の値はコールドスタート既定値（アナログ入力 中央 8192＝論理 0.0 / Button OFF / State・Mode・Error = 0）に従う
- [ ] State/Mode/Error を 0–127 生値で公開する（量子化しない）
- [ ] レンジテーブル（選択可能な KPa 値）を保持し、`SetRange` の ARG2 にはテーブル内の値のみを送る
- [ ] 入力別レンジ通知（CC28–31/60–63）を pull で公開する
- [ ] Command 送信は ARG1→(ARG2)→OP の順で送り、ACK を seq 照合する。タイムアウトは自分の処理サイクル計数で判定する（実時間で判定しない）
- [ ] コマンド送信 API は受理/不受理（応答待ち中の破棄・引数範囲外・未接続を含む）を**同期戻り値**で返す（pending 中の新規要求はキューせず破棄・既存保留は維持）
- [ ] **inbound Ping(opcode0)**（コントローラ → アプリ）は受信モジュールが内部で ACK し、アプリ公開イベント／手動送信 UI には出さない（「手動送信 UI には出さない」とは (a) inbound を公開イベントに出さない、(b) コマンドピッカーへ重複表示しない、の 2 点を指し、プログラム的な `SendCommand(0)` 送信は妨げない）
- [ ] **生存確認の送信を妨げない**：ゲームは汎用コマンド送信 `SendCommand(0)`（opcode0）でコントローラの生存を確認できる（拒否しない。応答は通常のコマンド結果＝OK で生存／timeout で不通）
- [ ] Event（Ping 以外）受信時、受信モジュールは即座に `EVTRSP_STATUS` で ACK を返す
- [ ] 切断検出時、影響を受ける入力をコールドスタート既定値へリセットし、同時に保留コマンド・seq 状態もリセットする（リセット粒度＝切断ポートのスコープ。全ポート/omni 受信時は個別切断ではリセットしない）

## 差分カタログ（論理 → プラットフォーム）

| 論理概念 | 中立な契約 | Unity バインディング | Web バインディング |
|---------|-----------|------------------|------------------|
| アナログ入力 | 符号なし 14bit 生値（中央 8192=0KPa） | （実装名は consumer 側で定義・**要追従**） | （同左・**要追従**） |
| スティック | 複数入力を係数付き合成→双極 −1..+1（÷8191）・DZ | `leftStick` 等（**要追従**） | `snapshot.axes.leftX` 等（**要追従**） |
| スライダー | 単一入力を双極化（÷8191）→ −1..+1・DZ（旧 0..1 から変更） | 旧 `slider1..4`/`GetSlider` は廃止→双極入力へ（**要追従**） | 旧 `snapshot.sliders.*` は廃止（**要追従**） |
| 入力別レンジ（受信） | CC28–31/60–63 を pull 公開 | **要追従** | **要追従** |
| Button 現在値 | ON/OFF | `GetButton(i)`（`ButtonControl`） | `snapshot.buttons[i]`（boolean） |
| Button エッジ | down/up を処理サイクルで解決 | `GetButtonDown(i)` / `GetButtonUp(i)` | `snapshot.edges.down[]` / `edges.up[]` |
| 取得モデル | 各処理サイクルで最新状態を pull | Gamepad コントロール（Input System が更新） | `tick()` → `ControllerSnapshot` を返す |
| State/Mode/Error | 0–127 生値 | `State` / `Mode` / `Error` プロパティ（`Preset` 廃止＝**要追従**） | `snapshot.state` / `operatingMode` / `error`（`preset` 廃止＝**要追従**） |
| Command 送信 | opcode+ARG・ACK・seq・**受理/不受理を同期返却** | `SendCommand(opcode, arg1, arg2=0)` / `OnCommandResponse`。**現状 `void`＝破棄を返さず未追従の差分（`void`→`bool` 要追従・受理 true / 破棄・失敗 false。`CommandPanel.cs` の「判別できない」コメントは追従後に解消）** | `sendCommand(opcode, arg1, arg2, timeoutSec): boolean` / `onCommandOutcome`（受理 true / 破棄・範囲外・未接続 false・**実装済み**） |
| タイムアウト | 処理サイクル(tick)数で規定・実時間でない | `timeoutFrames`（フレーム = tick・既定 30） | `timeoutSec × frameRate → ceil(tick)`（既定 0.5s × 60fps = 30 tick） |
| Ping(op0) | **inbound**＝受信モジュールが内部 ACK・アプリへ出さない／**送信**＝ゲームは `SendCommand(0)` で生存確認でき、拒否しない | **inbound 抑止**＝`MidiBackend` が内部処理し公開 `OnEventReceived` に出さない（準拠済）。**送信**＝現状 `SendCommand(0)` を拒否（`opcode==OP_PING` で warning＋return false）＝**未追従の差分（拒否解除が要修正）** | **inbound 抑止**＝`CkdController` が `transport` 経由で自動 ACK するが、現状 `onEvent` に Ping も commit される＝**未追従の差分（inbound を `onEvent` に出さないよう要修正）**。**送信**＝`sendCommand(0)` は実装済み（送れる・済） |
| Event 受信 | 受信側が即 ACK | `OnEventReceived(opcode, arg)` | `onEvent(ev)` ＋ `onEventReplySent` |
| 切断時リセット | 切断検出で影響入力をコールドスタート既定値へ＋seq/保留リセット（omni は個別切断でリセットしない） | `MidiBackend` は seq/保留リセット(`ResetPendingForReconnect`)のみ実装。**入力状態のコールドスタート既定値リセットは未追従の差分**（切断後も最後の状態が Gamepad コントロール経由で残る・要追従） | 切断検出 → 既定値へリセット＋seq/保留リセット（`controller-runtime.md §1`） |
| コールドスタート初期状態 | 初回 CC 到着前は既定値 | 公開状態の初期値 | `controller-runtime.md §5` 既定値（`controller-state.ts`） |
| 起動時の片側バイト先行 | 初回は中央 8192。片側のみ受信時の相方既定は実装依存（**LSB 先行は標準 MIDI で稀。可能なら MSB 既定=64＝中央維持を推奨**） | アナログ入力 MSB 初期値=64（LSB 先行でも中央寄りを維持・**要追従**） | 未受信相方=0、ただし両方未受信のみ中央 8192 に特例（**要追従**） |

> **双極化 ÷8191 化（v0.4.0）の consumer 要再追従**：上記スティック／スライダーの双極化は ÷8192→÷8191（両端 ±1.0 対称）＋ **clamp 必須化** へ変わった（式・根拠は `02`「双極化スケール（÷8191・対称）」）。v0.3.0 までの ÷8192 双極化を実装済みの ②③ も正規化の **要再追従** が必要（分母を ÷8191 へ替えるだけでなく、負側 v=0 で −1.00012 を畳む clamp が必須）。FW（①）の生値マッピングは変更不要。
