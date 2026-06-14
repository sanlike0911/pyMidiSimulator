# 03. バインディング規約と差分カタログ

各プラットフォーム実装が `02-logical-contract.md` を満たすために守るべき条件（チェックリスト）と、論理→各プラットフォームの**差分カタログ**を定義する。差分カタログは「違いを認識して実装できる」ことを担保する中核。

## バインディング規約（チェックリスト）

- [ ] 各処理サイクル（フレーム / tick）で最新状態を読める pull API を提供する
- [ ] ボタン down/up エッジを処理サイクル単位で解決して公開する
- [ ] Stick は双極 -1..1・デッドゾーン適用、Slider は単極 0..1・デッドゾーンなしで正規化する
- [ ] 14bit アナログ軸は MSB/LSB の各到着ごとに直近の相方バイトと合成して値を更新する（到着駆動。初回到着前は中央 8192。片側のみ受信時の相方既定は実装依存＝差分カタログ参照）
- [ ] 初回 CC 到着前の値はコールドスタート既定値（Stick 中央 0.0 / Slider 0.0 / Button OFF / State・Mode・Error・Preset = 0）に従う
- [ ] State/Mode/Error/Preset を 0–127 生値で公開する（量子化しない）
- [ ] Command 送信は ARG1→(ARG2)→OP の順で送り、ACK を seq 照合する。タイムアウトは自分の処理サイクル計数で判定する（実時間で判定しない）
- [ ] Ping(opcode0) は受信モジュールが内部で ACK し、アプリ公開イベント／手動送信 UI には出さない
- [ ] Event（Ping 以外）受信時、受信モジュールは即座に `EVTRSP_STATUS` で ACK を返す
- [ ] 切断検出時、影響を受ける入力をコールドスタート既定値へリセットし、同時に保留コマンド・seq 状態もリセットする（リセット粒度＝切断ポートのスコープ。全ポート/omni 受信時は個別切断ではリセットしない）

## 差分カタログ（論理 → プラットフォーム）

| 論理概念 | 中立な契約 | Unity バインディング | Web バインディング |
|---------|-----------|------------------|------------------|
| Stick | 双極 -1..1・デッドゾーン適用 | `CkdGameController.current.leftStick.ReadValue()`（Gamepad `stickDeadzone`） | `snapshot.axes.leftX` 等（`options.deadzone` 既定 0.08） |
| Slider | 単極 0..1・デッドゾーンなし | `GetSlider(i)`（インデックス）/ `slider1..4`（名前付きプロパティ） | `snapshot.sliders.slider1` 等 |
| Button 現在値 | ON/OFF | `GetButton(i)`（`ButtonControl`） | `snapshot.buttons[i]`（boolean） |
| Button エッジ | down/up を処理サイクルで解決 | `GetButtonDown(i)` / `GetButtonUp(i)` | `snapshot.edges.down[]` / `edges.up[]` |
| 取得モデル | 各処理サイクルで最新状態を pull | Gamepad コントロール（Input System が更新） | `tick()` → `ControllerSnapshot` を返す |
| State/Mode/Error/Preset | 0–127 生値 | `State` / `Mode` / `Error` / `Preset` プロパティ | `snapshot.state` / `operatingMode` / `error` / `preset` |
| Command 送信 | opcode+ARG・ACK・seq | `SendCommand(opcode, arg1, arg2=0)` / `OnCommandResponse` | `sendCommand(opcode, arg1, arg2, timeoutSec)` / `onCommandOutcome` |
| タイムアウト | 処理サイクル(tick)数で規定・実時間でない | `timeoutFrames`（フレーム = tick・既定 30） | `timeoutSec × frameRate → ceil(tick)`（既定 0.5s × 60fps = 30 tick） |
| Ping(op0) | 受信モジュールが内部 ACK・アプリへ出さない | `MidiBackend` が内部処理（公開 `SendCommand`/`OnEventReceived` に出さない） | `CkdController` が `transport` 経由で自動 ACK。**現状は `onEvent` に Ping も commit される＝未追従の差分（要追従）** |
| Event 受信 | 受信側が即 ACK | `OnEventReceived(opcode, arg)` | `onEvent(ev)` ＋ `onEventReplySent` |
| 切断時リセット | 切断検出で影響入力をコールドスタート既定値へ＋seq/保留リセット（omni は個別切断でリセットしない） | `MidiBackend` は seq/保留リセット(`ResetPendingForReconnect`)のみ実装。**入力状態のコールドスタート既定値リセットは未追従の差分**（切断後も最後の状態が Gamepad コントロール経由で残る・要追従） | 切断検出 → 既定値へリセット＋seq/保留リセット（`controller-runtime.md §1`） |
| コールドスタート初期状態 | 初回 CC 到着前は既定値 | 公開状態の初期値 | `controller-runtime.md §5` 既定値（`controller-state.ts`） |
| 起動時の片側バイト先行 | 初回は中央 8192。片側のみ受信時の相方既定は実装依存 | Stick MSB 初期値=64（LSB 先行でも中央寄りを維持・`MidiBackend`） | 未受信相方=0、ただし両方未受信のみ中央 8192 に特例（`controller-state.ts`） |
