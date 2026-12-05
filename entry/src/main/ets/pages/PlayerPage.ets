import { media } from '@kit.MediaKit';
import { window } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { ApiClient } from '../api/ApiClient';
import { Preferences } from '../api/Preferences';
import { PlaybackInfo } from '../model/Models';
import { Tokens } from '../common/Theme';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG: string = 'PlayerPage';

/** 原生 AVPlayer 播放器：代次守卫 + 完整控件 + 横竖屏 */
@ComponentV2
export struct PlayerPage {
  @Param dramaId: number = 0;
  @Param episode: number = 1;
  @Param title: string = '';

  @Local loading: boolean = true;
  @Local errorMsg: string = '';
  @Local playing: boolean = false;
  @Local positionMs: number = 0;
  @Local durationMs: number = 0;
  @Local showControls: boolean = true;
  @Local landscape: boolean = false;
  @Local scaleMode: number = media.VideoScaleType.VIDEO_SCALE_TYPE_SCALED_ASPECT; // 默认保持原始比例
  @Local speedIndex: number = 0; // 倍速档位索引，见 SPEEDS
  @Local totalEpisodes: number = 0; // 总集数（用于下一话按钮）
  @Local currentEpisode: number = 1; // 当前集（@Param episode 只读，切集用此本地副本）

  // 倍速档位：1.0 / 1.25 / 1.5 / 2.0
  private static readonly SPEEDS: media.PlaybackSpeed[] = [
    media.PlaybackSpeed.SPEED_FORWARD_1_00_X,
    media.PlaybackSpeed.SPEED_FORWARD_1_25_X,
    media.PlaybackSpeed.SPEED_FORWARD_1_50_X,
    media.PlaybackSpeed.SPEED_FORWARD_2_00_X
  ];
  private static readonly SPEED_LABELS: string[] = ['1.0x', '1.25x', '1.5x', '2.0x'];

  private player: media.AVPlayer | undefined = undefined;
  private surfaceController: XComponentController = new XComponentController();
  private generation: number = 0;
  private playInfo: PlaybackInfo | undefined = undefined;
  private lastSaveMs: number = 0;
  private pendingSeekSec: number = 0;
  private surfaceId: string = '';   // XComponent onLoad 后缓存
  private sourceReady: boolean = false;  // AVPlayer 到达 initialized
  private preparing: boolean = false;
  private diag: string = '';  // 诊断信息，便于定位播放失败原因

  aboutToAppear(): void {
    // 不强制方向：跟随系统当前方向播放。竖屏进入就竖屏播，横屏进入就横屏播。
    // 用户可通过控件里的方向按钮主动切换。
    this.landscape = false;
    this.currentEpisode = this.episode;
    // 顺便取详情拿总集数，用于“下一话”按钮；失败不影响播放
    this.fetchTotalEpisodes();
  }

  aboutToDisappear(): void {
    this.saveProgress(true);
    this.generation++;
    try { this.player?.stop(); } catch (_e) {}
    try { this.player?.release(); } catch (_e) {}
    this.player = undefined;
    // 退出播放器恢复“跟随系统旋转”，绝不锁死 PORTRAIT（否则整个 App 变强制竖屏）
    this.applyOrientation(window.Orientation.AUTO_ROTATION_RESTRICTED);
  }

  /** 仅改方向偏好；沉浸式全屏由 ImmersiveWindow 常驻维护，不要在这里来回切 */
  private applyOrientation(orientation: window.Orientation): void {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      window.getLastWindow(ctx).then((win: window.Window) => {
        win.setPreferredOrientation(orientation).catch(() => {});
      }).catch(() => {});
    } catch (e) {
      hilog.warn(0x0000, TAG, 'applyOrientation failed: %{public}s', JSON.stringify(e));
    }
  }

  private toggleOrientation(): void {
    this.landscape = !this.landscape;
    this.applyOrientation(this.landscape
      ? window.Orientation.LANDSCAPE : window.Orientation.PORTRAIT);
  }

  private async prepare(): Promise<void> {
    const gen = ++this.generation;
    // 关键：切集/重试前必须先停掉旧播放器，否则上一集仍在后台播放。
    // gen++ 已让旧播放器所有回调失效，这里再真正 stop + release 释放它。
    const old = this.player;
    this.player = undefined;
    if (old !== undefined) {
      try { old.stop(); } catch (_e) {}
      try { old.release(); } catch (_e) {}
    }
    this.playing = false;
    this.positionMs = 0;
    this.durationMs = 0;
    this.pendingSeekSec = 0;
    this.preparing = false;
    this.sourceReady = false;
    // 关键：绝不在这里清空 surfaceId。onLoad 可能已经缓存了它，
    // 清空会导致握手条件永远不满足、prepare 永不执行。
    this.loading = true;
    this.errorMsg = '';

    // 步骤1：取播放地址
    this.diag = '① 获取播放地址...';
    let info: PlaybackInfo;
    try {
      info = await ApiClient.fetchPlayback(this.dramaId, this.currentEpisode);
    } catch (e) {
      if (gen !== this.generation) return;
      const be = e as BusinessError;
      this.errorMsg = `①取址失败(${be.code}): ${be.message ?? ''}`;
      this.loading = false;
      hilog.error(0x0000, TAG, 'step1 fetchPlayback failed code=%{public}d msg=%{public}s',
        be.code, be.message);
      return;
    }
    if (gen !== this.generation) return;
    this.playInfo = info;
    if (info.url.length === 0) {
      this.errorMsg = '①播放地址为空';
      this.loading = false;
      return;
    }
    this.diag = `①取址OK url长=${info.url.length}`;

    // 步骤2：创建 AVPlayer
    this.diag = '② 创建播放器...';
    let player: media.AVPlayer;
    try {
      player = await media.createAVPlayer();
    } catch (e) {
      if (gen !== this.generation) return;
      const be = e as BusinessError;
      this.errorMsg = `②创建播放器失败(${be.code}): ${be.message ?? ''}`;
      this.loading = false;
      hilog.error(0x0000, TAG, 'step2 createAVPlayer failed code=%{public}d msg=%{public}s',
        be.code, be.message);
      return;
    }
    if (gen !== this.generation) {
      try { player.release(); } catch (_e) {}
      return;
    }
    this.player = player;
    this.bindPlayer(player, gen);

    // 步骤3：设置播放源
    // 该站 m3u8 的鉴权(auth_key)已包含在 URL query 内，curl 实测无需任何自定义头。
    // 传 x-cdn-auth/x-cdn-app 头反而可能触发 createMediaSourceWithUrl 的 401 参数校验。
    // 这里用最简 URL 方式，并在失败时降级到直接 player.url。
    this.diag = `③ 设置播放源 (surface=${this.surfaceId.length})...`;
    try {
      const src = media.createMediaSourceWithUrl(info.url);
      const strategy: media.PlaybackStrategy = { showFirstFrameOnPrepare: true };
      await player.setMediaSource(src, strategy);
      hilog.info(0x0000, TAG, 'step3 setMediaSource OK, state=%{public}s', player.state);
    } catch (e) {
      if (gen !== this.generation) return;
      const be = e as BusinessError;
      hilog.error(0x0000, TAG,
        'step3 setMediaSource failed code=%{public}d msg=%{public}s, fallback to url',
        be.code, be.message);
      // 降级：直接设 url（idle 状态合法，SDK 支持 HLS）
      try {
        player.url = info.url;
        this.diag = '③降级 player.url 已设';
      } catch (e2) {
        const be2 = e2 as BusinessError;
        this.errorMsg = `③设置播放源失败(${be2.code}): ${be2.message ?? ''}`;
        this.loading = false;
        hilog.error(0x0000, TAG, 'step3 fallback url failed code=%{public}d msg=%{public}s',
          be2.code, be2.message);
        return;
      }
    }

    // 完全依赖 stateChange('initialized') 回调置 sourceReady，
    // 提前 prepare 会触发"参数无效"。surface 就绪时由握手完成 prepare。
    const saved = Preferences.getProgress(this.dramaId, this.currentEpisode);
    if (saved > 0) this.pendingSeekSec = saved;
  }

  /**
   * surface 与 url 都是异步就绪的：XComponent onLoad 缓存 surfaceId，
   * AVPlayer 到 initialized 走这里。任一方未就绪就返回，谁最后到谁完成握手。
   */
  private attachSurfaceAndPrepare(): void {
    const player = this.player;
    if (player === undefined || this.preparing) return;
    if (!this.sourceReady) return;
    if (this.surfaceId.length === 0) {
      this.diag = '等待画面 surface...';
      return;
    }
    this.preparing = true;
    this.diag = `prepare (surface=${this.surfaceId.slice(0, 16)}...)`;
    try {
      player.surfaceId = this.surfaceId;
      player.prepare().catch((e: BusinessError) => {
        this.preparing = false;
        this.errorMsg = `播放准备失败(${e.code}): ${e.message ?? ''}`;
        this.loading = false;
        hilog.error(0x0000, TAG, 'prepare() failed code=%{public}d msg=%{public}s',
          e.code, e.message);
      });
    } catch (e) {
      this.preparing = false;
      const be = e as BusinessError;
      this.errorMsg = `画面绑定失败(${be.code}): ${be.message ?? ''}`;
      this.loading = false;
      hilog.error(0x0000, TAG, 'set surfaceId failed code=%{public}d msg=%{public}s',
        be.code, be.message);
    }
  }

  /** 应用当前缩放模式到播放器（仅 prepared 及之后状态有效） */
  private applyScaleType(player?: media.AVPlayer): void {
    const p = player ?? this.player;
    if (p === undefined) return;
    try {
      // 旧设备(API<20)不支持 SCALED_ASPECT 时降级为 FIT_CROP（保持比例但裁剪，至少不变形）
      const mode: media.VideoScaleType =
        this.scaleMode === media.VideoScaleType.VIDEO_SCALE_TYPE_SCALED_ASPECT &&
        this.isScaledAspectSupported()
          ? this.scaleMode
          : media.VideoScaleType.VIDEO_SCALE_TYPE_FIT_CROP;
      p.videoScaleType = mode;
    } catch (e) {
      hilog.warn(0x0000, TAG, 'applyScaleType failed: %{public}s', JSON.stringify(e));
    }
  }

  /** SCALED_ASPECT 自 API 20 引入，本工程 target 26 / compatible 23，默认可用 */
  private isScaledAspectSupported(): boolean {
    return true;
  }

  /** 循环切换：原始比例(带黑边) -> 裁剪填充 -> 拉伸铺满 */
  private cycleScaleType(): void {
    let next: number;
    if (this.scaleMode === media.VideoScaleType.VIDEO_SCALE_TYPE_SCALED_ASPECT) {
      next = media.VideoScaleType.VIDEO_SCALE_TYPE_FIT_CROP;
    } else if (this.scaleMode === media.VideoScaleType.VIDEO_SCALE_TYPE_FIT_CROP) {
      next = media.VideoScaleType.VIDEO_SCALE_TYPE_FIT; // FIT = 拉伸铺满
    } else {
      next = media.VideoScaleType.VIDEO_SCALE_TYPE_SCALED_ASPECT;
    }
    this.scaleMode = next;
    this.applyScaleType();
  }

  private scaleModeLabel(): string {
    if (this.scaleMode === media.VideoScaleType.VIDEO_SCALE_TYPE_SCALED_ASPECT) return '原始比例';
    if (this.scaleMode === media.VideoScaleType.VIDEO_SCALE_TYPE_FIT_CROP) return '裁剪填充';
    return '拉伸铺满';
  }

  /** 异步取详情拿总集数，仅用于“下一话”按钮；失败静默忽略 */
  private async fetchTotalEpisodes(): Promise<void> {
    try {
      const d = await ApiClient.fetchDetail(this.dramaId);
      this.totalEpisodes = d.totalEpisodes > 0 ? d.totalEpisodes : d.episodes.length;
    } catch (e) {
      hilog.warn(0x0000, TAG, 'fetchTotalEpisodes failed: %{public}s', JSON.stringify(e));
    }
  }

  /** 应用当前倍速（仅 prepared/playing/paused 状态有效） */
  private applySpeed(player?: media.AVPlayer): void {
    const p = player ?? this.player;
    if (p === undefined) return;
    try {
      p.setSpeed(PlayerPage.SPEEDS[this.speedIndex]);
    } catch (e) {
      hilog.warn(0x0000, TAG, 'applySpeed failed: %{public}s', JSON.stringify(e));
    }
  }

  /** 循环切换倍速 1.0 -> 1.25 -> 1.5 -> 2.0 */
  private cycleSpeed(): void {
    this.speedIndex = (this.speedIndex + 1) % PlayerPage.SPEEDS.length;
    this.applySpeed();
  }

  private speedLabel(): string {
    return PlayerPage.SPEED_LABELS[this.speedIndex];
  }

  /** 播放下一话：保存进度后用下一集参数重新走 prepare */
  private playNext(): void {
    if (this.totalEpisodes > 0 && this.currentEpisode >= this.totalEpisodes) return;
    this.saveProgress(true);
    this.currentEpisode = this.currentEpisode + 1;
    this.prepare();
  }

  private hasNext(): boolean {
    return this.totalEpisodes === 0 || this.currentEpisode < this.totalEpisodes;
  }

  private bindPlayer(player: media.AVPlayer, gen: number): void {
    player.on('stateChange', (state: media.AVPlayerState) => {
      if (gen !== this.generation) return;
      hilog.info(0x0000, TAG, 'state: %{public}s', state);
      if (state === 'initialized') {
        // 媒体源已就绪；若 surface 还没到，由 onLoad 触发握手
        this.sourceReady = true;
        this.diag = 'initialized, 绑定画面...';
        this.attachSurfaceAndPrepare();
      } else if (state === 'prepared') {
        this.preparing = false;
        this.durationMs = player.duration;
        // 关键：videoScaleType 只能在 prepared/playing/paused/completed 状态设置。
        // 默认 FIT 会把画面拉伸铺满（用户看到的"被铺平"）；这里保持原始宽高比，
        // 未填充区域留黑边，不裁剪、不变形。
        this.applyScaleType(player);
        this.applySpeed(player);
        this.loading = false;
        player.play();
      } else if (state === 'playing') {
        this.playing = true;
        if (this.pendingSeekSec > 0 && this.durationMs > 0) {
          player.seek(this.pendingSeekSec * 1000);
          this.pendingSeekSec = 0;
        }
      } else if (state === 'paused') {
        this.playing = false;
      } else if (state === 'completed' || state === 'stopped') {
        this.playing = false;
      } else if (state === 'error') {
        this.errorMsg = `播放状态错误 (${this.diag})`;
        this.loading = false;
      }
    });
    // error 事件带真实错误码，便于定位（如参数错误 401 / 5400108）
    player.on('error', (err: BusinessError) => {
      if (gen !== this.generation) return;
      this.errorMsg = `播放失败(${err.code}): ${err.message}`;
      this.loading = false;
      hilog.error(0x0000, TAG, 'AVPlayer error code=%{public}d msg=%{public}s diag=%{public}s',
        err.code, err.message, this.diag);
    });
    player.on('timeUpdate', (time: number) => {
      if (gen !== this.generation) return;
      this.positionMs = time;
      if (time - this.lastSaveMs > 5000) {
        this.lastSaveMs = time;
        Preferences.saveProgress(this.dramaId, this.currentEpisode, Math.floor(time / 1000));
      }
    });
  }

  private saveProgress(force: boolean): void {
    if (force || this.positionMs > 0) {
      Preferences.saveProgress(this.dramaId, this.currentEpisode, Math.floor(this.positionMs / 1000));
      Preferences.saveHistory({
        dramaId: this.dramaId, episode: this.currentEpisode, title: this.title, cover: ''
      });
    }
  }

  private togglePlay(): void {
    const p = this.player;
    if (p === undefined) return;
    if (this.playing) p.pause(); else p.play();
  }

  private seekBy(seconds: number): void {
    const p = this.player;
    if (p === undefined) return;
    const target = Math.max(0, Math.min(this.durationMs, this.positionMs + seconds * 1000));
    p.seek(target);
  }

  private formatTime(ms: number): string {
    const total = Math.floor(ms / 1000);
    const m = Math.floor(total / 60);
    const s = total % 60;
    return `${m.toString().padStart(2, '0')}:${s.toString().padStart(2, '0')}`;
  }

  build() {
    NavDestination() {
    Stack({ alignContent: Alignment.Center }) {
      XComponent({
        id: 'hg_video_surface',
        type: XComponentType.SURFACE,
        controller: this.surfaceController
      })
        .onLoad(() => {
          this.surfaceId = this.surfaceController.getXComponentSurfaceId();
          hilog.info(0x0000, TAG, 'XComponent onLoad surface=%{public}s', this.surfaceId);
          // surface 就绪：若播放器还没建则启动加载，否则完成握手
          if (this.player === undefined) {
            this.prepare();
          } else {
            this.attachSurfaceAndPrepare();
          }
        })
        .width('100%').height('100%')
        .backgroundColor(Color.Black)

      if (this.loading) {
        Column() {
          LoadingProgress().width(48).height(48).color(Color.White)
          Text('正在加载...').fontSize(Tokens.CAPTION).fontColor('#AAFFFFFF').margin({ top: 12 })
          Text(this.diag).fontSize(11).fontColor('#77FFFFFF')
            .textAlign(TextAlign.Center).padding(8).maxLines(3)
        }.width('100%').height('100%').justifyContent(FlexAlign.Center)
      } else if (this.errorMsg.length > 0) {
        Column() {
          Text(this.errorMsg).fontSize(Tokens.BODY).fontColor('#FFFFFF')
            .textAlign(TextAlign.Center).padding(24)
          Text(this.diag).fontSize(11).fontColor('#99FFFFFF')
            .textAlign(TextAlign.Center).padding({ left: 24, right: 24 })
          Button('重试').onClick(() => { this.prepare(); }).margin({ top: 16 })
        }.width('100%').height('100%').justifyContent(FlexAlign.Center)
      }

      // 隐藏状态下：点画面任意位置显示控件
      if (!this.showControls && !this.loading && this.errorMsg.length === 0) {
        Column()
          .width('100%').height('100%')
          .onClick(() => { this.showControls = true; })
      }

      if (this.showControls && !this.loading) {
        Column() {
          Row() {
            Text(`${this.title} · 第${this.currentEpisode}集`)
              .fontSize(Tokens.SUBTITLE).fontColor(Color.White)
              .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            SymbolGlyph($r('sys.symbol.arrow_left_arrow_right'))
              .fontSize(22).fontColor([Color.White])
              .onClick(() => { this.toggleOrientation(); })
          }
          .width('100%')
          .padding({ left: Tokens.SPACE_LG, right: Tokens.SPACE_LG, top: 16, bottom: 12 })
          .linearGradient({ angle: 180, colors: [['#CC000000', 0], ['#00000000', 1]] })

          // 画面中间空白区：点击隐藏控件
          Blank()
            .onClick(() => { this.showControls = false; })

          Column() {
            Row() {
              Text(this.formatTime(this.positionMs))
                .fontSize(Tokens.CAPTION).fontColor('#CCFFFFFF')
              Slider({
                value: this.positionMs,
                min: 0,
                max: this.durationMs > 0 ? this.durationMs : 1,
                step: 1000
              })
                .layoutWeight(1)
                .margin({ left: 8, right: 8 })
                .selectedColor($r('app.color.brand_primary'))
                .trackThickness(4)
                .onChange((v: number, mode: SliderChangeMode) => {
                  if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
                    this.player?.seek(v);
                  }
                  this.positionMs = v;
                })
              Text(this.formatTime(this.durationMs))
                .fontSize(Tokens.CAPTION).fontColor('#CCFFFFFF')
            }.width('100%')

            // 第一行：居中的播放控制
            Row() {
              SymbolGlyph($r('sys.symbol.arrow_counterclockwise_clock'))
                .fontSize(28).fontColor([Color.White])
                .onClick(() => { this.seekBy(-10); })
              SymbolGlyph(this.playing ? $r('sys.symbol.pause_fill') : $r('sys.symbol.play_fill'))
                .fontSize(40).fontColor([Color.White])
                .margin({ left: 40, right: 40 })
                .onClick(() => { this.togglePlay(); })
              SymbolGlyph($r('sys.symbol.fast_fill'))
                .fontSize(28).fontColor([Color.White])
                .onClick(() => { this.seekBy(10); })
            }
            .width('100%').justifyContent(FlexAlign.Center)
            .margin({ top: 12, bottom: 10 })

            // 第二行：三个等宽功能按钮，点击区域足够大，竖屏横屏都能点到
            Row() {
              Column() {
                Text('倍速').fontSize(11).fontColor('#AAFFFFFF')
                Text(this.speedLabel()).fontSize(16).fontColor(Color.White).margin({ top: 2 })
              }
              .layoutWeight(1).height(52).borderRadius(10)
              .backgroundColor('#33FFFFFF').justifyContent(FlexAlign.Center)
              .onClick(() => { this.cycleSpeed(); })

              Column() {
                Text('画面').fontSize(11).fontColor('#AAFFFFFF')
                Text(this.scaleModeLabel()).fontSize(15).fontColor(Color.White).margin({ top: 2 })
              }
              .layoutWeight(1).height(52).borderRadius(10)
              .backgroundColor('#33FFFFFF').justifyContent(FlexAlign.Center)
              .margin({ left: 12, right: 12 })
              .onClick(() => { this.cycleScaleType(); })

              Column() {
                Text('剧集').fontSize(11).fontColor('#AAFFFFFF')
                Text('下一话').fontSize(15)
                  .fontColor(this.hasNext() ? Color.White : '#66FFFFFF')
                  .margin({ top: 2 })
              }
              .layoutWeight(1).height(52).borderRadius(10)
              .backgroundColor('#33FFFFFF').justifyContent(FlexAlign.Center)
              .onClick(() => { if (this.hasNext()) this.playNext(); })
            }
            .width('100%').margin({ bottom: 20 })
          }
          .width('100%')
          .padding({ left: Tokens.SPACE_LG, right: Tokens.SPACE_LG })
          .linearGradient({ angle: 0, colors: [['#00000000', 0], ['#E6000000', 1]] })
        }
        .width('100%').height('100%')
      }
    }
    .width('100%').height('100%')
    .backgroundColor(Color.Black)
    }
    .hideTitleBar(true)
    .backgroundColor(Color.Black)
  }
}

@Builder
export function PlayerPageBuilder(): void {
  PlayerPage()
}
