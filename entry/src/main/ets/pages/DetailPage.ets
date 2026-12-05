import { DetailInfo } from '../model/Models';
import { ApiClient } from '../api/ApiClient';
import { Preferences } from '../api/Preferences';
import { CryptoImage } from '../components/CryptoImage';
import { Tokens } from '../common/Theme';
import { NavStack } from '../common/NavStack';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG: string = 'DetailPage';

interface PlayerNavParam {
  dramaId: number;
  episode: number;
  title: string;
}

/** 详情页：封面 + 信息 + 标签 + 简介 + 选集网格 */
@ComponentV2
export struct DetailPage {
  @Param dramaId: number = 0;
  @Local detail: DetailInfo | undefined = undefined;
  @Local loading: boolean = true;
  @Local errorMsg: string = '';
  @Local selectedEp: number = 1;

  aboutToAppear(): void {
    this.loadDetail();
  }

  async loadDetail(): Promise<void> {
    this.loading = true;
    this.errorMsg = '';
    try {
      const d = await ApiClient.fetchDetail(this.dramaId);
      this.detail = d;
      const saved = Preferences.getProgress(this.dramaId, 1);
      if (saved > 0) this.selectedEp = 1;
    } catch (e) {
      this.errorMsg = e instanceof Error ? e.message : '加载失败';
      hilog.error(0x0000, TAG, 'detail failed: %{public}s', this.errorMsg);
    } finally {
      this.loading = false;
    }
  }

  private openPlayer(episode: number): void {
    const d = this.detail;
    if (d === undefined) return;
    hilog.info(0x0000, TAG, 'openPlayer id=%{public}d ep=%{public}d', this.dramaId, episode);
    NavStack.pushPlayer(this.dramaId, episode, d.title);
  }

  build() {
    NavDestination() {
      Column() {
        if (this.loading) {
          LoadingProgress().width(48).height(48).margin({ top: 100 })
        } else if (this.errorMsg.length > 0 || this.detail === undefined) {
          Column() {
            Text(this.errorMsg.length > 0 ? this.errorMsg : '详情加载失败')
              .fontColor($r('sys.color.font_secondary'))
            Button('重试').margin({ top: 12 }).onClick(() => { this.loadDetail(); })
          }.height(300).justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column() {
              // 封面 + 渐变氛围
              Stack({ alignContent: Alignment.BottomStart }) {
                CryptoImage({ url: this.detail!.cover, radius: 0, fit: ImageFit.Cover })
                  .width('100%').height(240)
                Column()
                  .width('100%').height(120)
                  .linearGradient({
                    angle: 180,
                    colors: [['#00000000', 0], ['#E6000000', 1]]
                  })
              }
              .width('100%').height(240).clip(true)

              // 信息区
              Column() {
                Text(this.detail!.title)
                  .fontSize(22).fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.on_surface'))
                  .alignSelf(ItemAlign.Start)
                Row() {
                  Row() {
                    SymbolGlyph($r('sys.symbol.star_fill')).fontSize(14)
                      .fontColor([$r('app.color.brand_accent')])
                    Text(this.detail!.score.toFixed(1))
                      .fontSize(Tokens.BODY).fontColor($r('app.color.on_surface'))
                      .margin({ left: 4 })
                  }
                  Text('·').fontColor($r('sys.color.font_secondary')).margin({ left: 8, right: 8 })
                  Text(this.detail!.isFinished ? '已完结' : '连载中')
                    .fontSize(Tokens.BODY).fontColor($r('app.color.brand_primary'))
                  Text('·').fontColor($r('sys.color.font_secondary')).margin({ left: 8, right: 8 })
                  Text(this.detail!.isFinished
                    ? `全${this.detail!.totalEpisodes}集`
                    : `更新至${this.detail!.episodes.length}集`)
                    .fontSize(Tokens.BODY).fontColor($r('app.color.on_surface_secondary'))
                }.margin({ top: 10 }).alignSelf(ItemAlign.Start)

                // 标签
                if (this.detail!.tags.length > 0) {
                  Flex({ wrap: FlexWrap.Wrap }) {
                    ForEach(this.detail!.tags, (tag: string) => {
                      Text(tag)
                        .fontSize(Tokens.CAPTION)
                        .fontColor($r('sys.color.font_secondary'))
                        .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                        .backgroundColor($r('app.color.surface_secondary'))
                        .borderRadius(999)
                        .margin({ right: 8, bottom: 8 })
                    }, (tag: string) => tag)
                  }.margin({ top: 12 })
                }

                Text(this.detail!.desc)
                  .fontSize(Tokens.BODY)
                  .fontColor($r('app.color.on_surface_secondary'))
                  .lineHeight(22)
                  .margin({ top: 12 })
                  .alignSelf(ItemAlign.Start)
              }
              .padding(Tokens.SPACE_LG)
              .backgroundColor($r('app.color.surface_bg'))
              .borderRadius(Tokens.RADIUS_LG)
              .margin({ top: -Tokens.SPACE_LG, left: Tokens.SPACE_LG, right: Tokens.SPACE_LG })

              // 选集
              Row() {
                Text('选集')
                  .fontSize(Tokens.SUBTITLE).fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.on_surface'))
                Blank()
                Text(`共 ${this.detail!.episodes.length} 集`)
                  .fontSize(Tokens.CAPTION).fontColor($r('sys.color.font_secondary'))
              }
              .width('100%')
              .padding({ left: Tokens.SPACE_LG, right: Tokens.SPACE_LG })
              .margin({ top: Tokens.SPACE_LG, bottom: Tokens.SPACE_MD })

              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(this.detail!.episodes, (ep: number) => {
                  Text(`${ep}`)
                    .fontSize(Tokens.BODY)
                    .fontColor(this.selectedEp === ep ? Color.White : $r('app.color.on_surface'))
                    .width(46).height(40)
                    .textAlign(TextAlign.Center)
                    .backgroundColor(this.selectedEp === ep
                      ? $r('app.color.brand_primary') : $r('app.color.surface_bg'))
                    .borderRadius(Tokens.RADIUS_SM)
                    .border({ width: 0.5, color: $r('app.color.divider') })
                    .margin({ left: 8, bottom: 8 })
                    .onClick(() => {
                      this.selectedEp = ep;
                      this.openPlayer(ep);
                    })
                }, (ep: number) => `ep_${ep}`)
              }
              .padding({ left: Tokens.SPACE_LG, right: Tokens.SPACE_LG })
              .margin({ bottom: 40 })
            }
            .width('100%')
          }
          .width('100%').layoutWeight(1)
          .scrollBar(BarState.Off)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])

          // 底部播放按钮
          Row() {
            Button('播放第 ' + this.selectedEp + ' 集')
              .width('100%').height(46)
              .borderRadius(999)
              .backgroundColor($r('app.color.brand_primary'))
              .onClick(() => { this.openPlayer(this.selectedEp); })
          }
          .padding({ left: Tokens.SPACE_LG, right: Tokens.SPACE_LG,
            top: Tokens.SPACE_SM, bottom: Tokens.SPACE_MD })
        }
      }
      .width('100%').height('100%')
      .backgroundColor($r('app.color.page_bg'))
    }
    .title('剧集详情')
    .hideBackButton(false)
  }
}

/** 系统路由表入口（兼容 router_map 方式） */
@Builder
export function DetailPageBuilder(): void {
  DetailPage()
}
