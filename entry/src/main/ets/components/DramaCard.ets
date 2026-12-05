import { Drama } from '../model/Models';
import { CryptoImage } from './CryptoImage';
import { Tokens } from '../common/Theme';

/** 剧集卡片：HDS 圆角卡片 + 封面 + 评分 + 集数标签 */
@ComponentV2
export struct DramaCard {
  @Param drama: Drama = {
    id: 0, title: '', cover: '', score: 0, episodes: 0,
    isFinished: false, tags: [], desc: ''
  };
  @Event onTap: (drama: Drama) => void = () => {};

  build() {
    Column() {
      Stack({ alignContent: Alignment.TopEnd }) {
        CryptoImage({ url: this.drama.cover, radius: Tokens.RADIUS_MD })
          .width('100%')
          .aspectRatio(0.75)

        if (!this.drama.isFinished) {
          Text('连载')
            .fontSize(10)
            .fontColor(Color.White)
            .backgroundColor('#CCFF6B35')
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(Tokens.RADIUS_SM)
            .margin(Tokens.SPACE_SM)
        }
      }
      .width('100%')
      .clip(true)

      Column() {
        Text(this.drama.title)
          .fontSize(Tokens.BODY)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.on_surface'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .height(40)
          .alignSelf(ItemAlign.Start)

        Row() {
          Row() {
            SymbolGlyph($r('sys.symbol.star_fill'))
              .fontSize(11)
              .fontColor([$r('app.color.brand_accent')])
            Text(this.drama.score.toFixed(1))
              .fontSize(Tokens.CAPTION)
              .fontColor($r('app.color.on_surface_secondary'))
              .margin({ left: 2 })
          }
          .margin({ right: Tokens.SPACE_SM })

          Text(this.drama.isFinished
            ? `全${this.drama.episodes}集`
            : `更新至${this.drama.episodes}集`)
            .fontSize(Tokens.CAPTION)
            .fontColor($r('app.color.on_surface_secondary'))
        }
        .width('100%')
      }
      .padding({ left: Tokens.SPACE_SM, right: Tokens.SPACE_SM,
        top: Tokens.SPACE_SM, bottom: Tokens.SPACE_SM })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .backgroundColor($r('app.color.surface_bg'))
    .borderRadius(Tokens.RADIUS_MD)
    .clip(true)
    .onClick(() => { this.onTap(this.drama); })
  }
}
