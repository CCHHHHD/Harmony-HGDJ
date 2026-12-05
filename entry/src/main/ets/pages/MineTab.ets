import { HistoryItem, Drama } from '../model/Models';
import { Preferences } from '../api/Preferences';
import { CryptoImage } from '../components/CryptoImage';
import { Tokens } from '../common/Theme';

/** 我的：观看历史 + VIP 标识 + 清除历史 */
@ComponentV2
export struct MineTab {
  @Param onOpenDetail: (id: number) => void = () => {};
  @Local history: HistoryItem[] = [];
  @Local confirmClear: boolean = false;

  aboutToAppear(): void {
    this.history = Preferences.getHistory();
  }

  build() {
    Column() {
      // 头部卡片
      Row() {
        Stack() {
          Column()
            .width(56).height(56)
            .borderRadius(999)
            .backgroundColor($r('app.color.brand_primary'))
          SymbolGlyph($r('sys.symbol.person_fill'))
            .fontSize(32)
            .fontColor([Color.White])
        }
        Column() {
          Text('黄果短剧 VIP')
            .fontSize(Tokens.SUBTITLE)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.on_surface'))
          Text('解锁全站短剧 · 本地调试版')
            .fontSize(Tokens.CAPTION)
            .fontColor($r('app.color.on_surface_secondary'))
            .margin({ top: 4 })
        }.margin({ left: Tokens.SPACE_MD }).alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .padding(Tokens.SPACE_LG)
      .backgroundColor($r('app.color.surface_bg'))
      .borderRadius(Tokens.RADIUS_LG)
      .margin({ bottom: Tokens.SPACE_LG })

      Row() {
        Text('观看历史')
          .fontSize(Tokens.SUBTITLE)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.on_surface'))
        Blank()
        if (this.history.length > 0) {
          Text('清除')
            .fontSize(Tokens.CAPTION)
            .fontColor($r('sys.color.font_secondary'))
            .onClick(() => { this.confirmClear = true; })
        }
      }
      .width('100%')
      .padding({ left: Tokens.SPACE_LG, right: Tokens.SPACE_LG })
      .margin({ bottom: Tokens.SPACE_SM })

      if (this.history.length === 0) {
        Column() {
          SymbolGlyph($r('sys.symbol.clock'))
            .fontSize(40)
            .fontColor([$r('sys.color.font_secondary')])
          Text('还没有观看记录')
            .fontSize(Tokens.BODY)
            .fontColor($r('sys.color.font_secondary'))
            .margin({ top: 12 })
        }.height(200).justifyContent(FlexAlign.Center)
      } else {
        List() {
          ForEach(this.history, (item: HistoryItem) => {
            ListItem() {
              Row() {
                CryptoImage({ url: item.cover, radius: Tokens.RADIUS_SM })
                  .width(56).height(72)
                Column() {
                  Text(item.title)
                    .fontSize(Tokens.BODY)
                    .fontColor($r('app.color.on_surface'))
                    .maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(`看到第 ${item.episode} 集`)
                    .fontSize(Tokens.CAPTION)
                    .fontColor($r('sys.color.font_secondary'))
                    .margin({ top: 6 })
                }.layoutWeight(1).margin({ left: Tokens.SPACE_MD }).alignItems(HorizontalAlign.Start)
                SymbolGlyph($r('sys.symbol.chevron_right'))
                  .fontSize(16)
                  .fontColor([$r('sys.color.font_secondary')])
              }
              .width('100%')
              .padding(Tokens.SPACE_MD)
              .backgroundColor($r('app.color.surface_bg'))
              .borderRadius(Tokens.RADIUS_MD)
              .margin({ bottom: Tokens.SPACE_SM })
              .onClick(() => { this.onOpenDetail(item.dramaId); })
            }
          }, (item: HistoryItem) => `hist_${item.dramaId}`)
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: Tokens.SPACE_LG, right: Tokens.SPACE_LG })
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .padding({ top: Tokens.SPACE_MD })
    .bindSheet(this.confirmClear, this.clearSheet(), {
      height: 180,
      backgroundColor: $r('app.color.surface_bg'),
      title: { title: '清除观看历史' }
    })
  }

  @Builder
  clearSheet() {
    Column() {
      Text('确定清除全部观看记录？此操作不可恢复。')
        .fontSize(Tokens.BODY)
        .fontColor($r('app.color.on_surface'))
        .margin({ top: Tokens.SPACE_MD })
      Row() {
        Button('取消').layoutWeight(1).onClick(() => { this.confirmClear = false; })
        Button('清除').layoutWeight(1).margin({ left: Tokens.SPACE_MD })
          .onClick(() => {
            Preferences.clearHistory();
            this.history = [];
            this.confirmClear = false;
          })
      }.width('100%').margin({ top: Tokens.SPACE_LG })
    }.width('100%').padding(Tokens.SPACE_LG)
  }
}
