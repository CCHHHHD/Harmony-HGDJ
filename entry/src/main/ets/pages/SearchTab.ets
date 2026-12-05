import { Drama } from '../model/Models';
import { ApiClient } from '../api/ApiClient';
import { DramaCard } from '../components/DramaCard';
import { Tokens } from '../common/Theme';

/** 搜索页：热搜词 + 搜索结果网格 */
@ComponentV2
export struct SearchTab {
  @Param onOpenDetail: (id: number) => void = () => {};
  @Local keyword: string = '';
  @Local results: Drama[] = [];
  @Local searched: boolean = false;
  @Local loading: boolean = false;
  @Local errorMsg: string = '';

  private hotWords: string[] = ['高三', '神瞳', '觉醒', '爱情', '总裁'];

  async doSearch(kw?: string): Promise<void> {
    const q = (kw ?? this.keyword).trim();
    if (q.length === 0) return;
    this.keyword = q;
    this.loading = true;
    this.searched = true;
    this.errorMsg = '';
    try {
      this.results = await ApiClient.search(q);
    } catch (e) {
      this.errorMsg = e instanceof Error ? e.message : '搜索失败';
      this.results = [];
    } finally {
      this.loading = false;
    }
  }

  build() {
    Column() {
      Row() {
        TextInput({ text: this.keyword, placeholder: '输入关键词搜索短剧' })
          .onChange((v: string) => { this.keyword = v; })
          .onSubmit(() => { this.doSearch(); })
          .height(42)
          .borderRadius(999)
          .backgroundColor($r('app.color.surface_bg'))
          .fontSize(Tokens.BODY)
          .layoutWeight(1)
        Button('搜索')
          .margin({ left: Tokens.SPACE_SM })
          .borderRadius(999)
          .onClick(() => { this.doSearch(); })
      }
      .width('100%')
      .padding({ left: Tokens.SPACE_LG, right: Tokens.SPACE_LG })
      .margin({ top: Tokens.SPACE_SM, bottom: Tokens.SPACE_MD })

      if (!this.searched) {
        Column() {
          Text('热门搜索')
            .fontSize(Tokens.SUBTITLE)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.on_surface'))
            .alignSelf(ItemAlign.Start)
            .margin({ bottom: Tokens.SPACE_MD })

          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.hotWords, (w: string) => {
              Text(w)
                .fontSize(Tokens.BODY)
                .fontColor($r('app.color.on_surface_secondary'))
                .padding({ left: 14, right: 14, top: 8, bottom: 8 })
                .backgroundColor($r('app.color.surface_bg'))
                .borderRadius(999)
                .margin({ right: Tokens.SPACE_SM, bottom: Tokens.SPACE_SM })
                .onClick(() => { this.doSearch(w); })
            }, (w: string) => w)
          }
          .width('100%')
        }
        .width('100%')
        .padding(Tokens.SPACE_LG)
      } else if (this.loading) {
        LoadingProgress().width(48).height(48).margin({ top: 60 })
      } else if (this.errorMsg.length > 0) {
        Column() {
          Text(this.errorMsg).fontColor($r('sys.color.font_secondary'))
          Button('重试').margin({ top: 12 }).onClick(() => { this.doSearch(); })
        }.height(200).justifyContent(FlexAlign.Center)
      } else if (this.results.length === 0) {
        Column() {
          SymbolGlyph($r('sys.symbol.magnifyingglass'))
            .fontSize(40)
            .fontColor([$r('sys.color.font_secondary')])
          Text('没有找到相关短剧')
            .fontSize(Tokens.BODY)
            .fontColor($r('sys.color.font_secondary'))
            .margin({ top: 12 })
        }.height(200).justifyContent(FlexAlign.Center)
      } else {
        Text(`找到 ${this.results.length} 部短剧`)
          .fontSize(Tokens.CAPTION)
          .fontColor($r('sys.color.font_secondary'))
          .margin({ left: Tokens.SPACE_LG, bottom: Tokens.SPACE_SM })

        Grid() {
          ForEach(this.results, (d: Drama) => {
            GridItem() {
              DramaCard({ drama: d, onTap: (item: Drama) => {
                this.onOpenDetail(item.id);
              } })
            }
          }, (d: Drama) => `search_${d.id}`)
        }
        .columnsTemplate('1fr 1fr 1fr')
        .rowsGap(Tokens.SPACE_SM)
        .columnsGap(Tokens.SPACE_SM)
        .padding({ left: Tokens.SPACE_SM, right: Tokens.SPACE_SM })
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
  }
}
