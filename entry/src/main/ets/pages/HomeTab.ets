import { Drama, FilterStatus, SortMode } from '../model/Models';
import { ApiClient } from '../api/ApiClient';
import { DramaCard } from '../components/DramaCard';
import { Tokens } from '../common/Theme';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG: string = 'HomeTab';

/** 首页：筛选 + 搜索 + 网格 + 分页加载更多 */
@ComponentV2
export struct HomeTab {
  @Param onOpenDetail: (id: number) => void = () => {};
  @Param topInset: number = 0;
  @Param bottomInset: number = 0;

  @Local dramas: Drama[] = [];
  @Local loading: boolean = false;
  @Local refreshing: boolean = false;
  @Local errorMsg: string = '';
  @Local page: number = 1;
  @Local hasMore: boolean = true;
  @Local status: FilterStatus = FilterStatus.ALL;
  @Local sort: SortMode = SortMode.HOT;
  @Local keyword: string = '';
  @Local searchMode: boolean = false;

  aboutToAppear(): void {
    this.loadList(true);
  }

  async loadList(reset: boolean): Promise<void> {
    if (this.loading) return;
    if (reset) {
      this.page = 1;
      this.refreshing = true;
    }
    this.loading = true;
    this.errorMsg = '';
    try {
      const items = await ApiClient.fetchVideos(this.page, this.sort, this.status);
      if (reset) {
        this.dramas = items;
      } else {
        const merged = this.dramas.slice();
        for (const item of items) {
          if (!merged.some((d: Drama) => d.id === item.id)) merged.push(item);
        }
        this.dramas = merged;
      }
      this.hasMore = items.length > 0;
    } catch (e) {
      this.errorMsg = e instanceof Error ? e.message : '加载失败';
      hilog.error(0x0000, TAG, 'load failed: %{public}s', this.errorMsg);
    } finally {
      this.loading = false;
      this.refreshing = false;
    }
  }

  async doSearch(): Promise<void> {
    const kw = this.keyword.trim();
    if (kw.length === 0) {
      this.searchMode = false;
      return;
    }
    this.loading = true;
    this.errorMsg = '';
    try {
      const items = await ApiClient.search(kw);
      this.dramas = items;
      this.searchMode = true;
      this.hasMore = false;
    } catch (e) {
      this.errorMsg = e instanceof Error ? e.message : '搜索失败';
    } finally {
      this.loading = false;
    }
  }

  exitSearch(): void {
    this.searchMode = false;
    this.keyword = '';
    this.loadList(true);
  }

  @Builder
  filterChip(label: string, selected: boolean, onClick: () => void) {
    Text(label)
      .fontSize(Tokens.CAPTION)
      .fontColor(selected ? Color.White : $r('app.color.on_surface_secondary'))
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .backgroundColor(selected ? $r('app.color.brand_primary') : $r('app.color.surface_bg'))
      .borderRadius(999)
      .border({ width: 0.5, color: selected ? Color.Transparent : $r('app.color.divider') })
      .onClick(onClick)
  }

  build() {
    Column() {
      // 应用标题（最顶部，避开状态栏）
      Row() {
        Text($r('app.string.app_name'))
          .fontSize(26)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.on_surface'))
      }
      .width('100%')
      .padding({
        left: Tokens.SPACE_LG,
        right: Tokens.SPACE_LG,
        top: this.topInset + Tokens.SPACE_SM,
        bottom: Tokens.SPACE_SM
      })

      // 搜索框
      Row() {
        TextInput({ text: this.keyword, placeholder: '搜索短剧、演员',
          controller: undefined })
          .onChange((v: string) => { this.keyword = v; })
          .onSubmit(() => { this.doSearch(); })
          .height(40)
          .borderRadius(999)
          .backgroundColor($r('app.color.surface_bg'))
          .fontSize(Tokens.BODY)
          .layoutWeight(1)
        if (this.searchMode) {
          SymbolGlyph($r('sys.symbol.xmark'))
            .fontSize(18)
            .fontColor([$r('app.color.on_surface_secondary')])
            .margin({ left: Tokens.SPACE_SM })
            .onClick(() => { this.exitSearch(); })
        } else {
          SymbolGlyph($r('sys.symbol.magnifyingglass'))
            .fontSize(20)
            .fontColor([$r('app.color.on_surface_secondary')])
            .margin({ left: Tokens.SPACE_SM })
            .onClick(() => { this.doSearch(); })
        }
      }
      .width('100%')
      .padding({ left: Tokens.SPACE_LG, right: Tokens.SPACE_LG })
      .margin({ top: Tokens.SPACE_MD, bottom: Tokens.SPACE_SM })

      // 筛选行（搜索模式下隐藏）
      if (!this.searchMode) {
        Row() {
          this.filterChip('全部', this.status === FilterStatus.ALL, () => {
            this.status = FilterStatus.ALL; this.loadList(true);
          })
          this.filterChip('已完结', this.status === FilterStatus.COMPLETED, () => {
            this.status = FilterStatus.COMPLETED; this.loadList(true);
          })
          this.filterChip('连载中', this.status === FilterStatus.UNFINISHED, () => {
            this.status = FilterStatus.UNFINISHED; this.loadList(true);
          })
          Blank()
          this.filterChip(this.sort === SortMode.HOT ? '热门' : '最新', true, () => {
            this.sort = this.sort === SortMode.HOT ? SortMode.NEW : SortMode.HOT;
            this.loadList(true);
          })
        }
        .width('100%')
        .padding({ left: Tokens.SPACE_LG, right: Tokens.SPACE_LG })
        .margin({ bottom: Tokens.SPACE_SM })
      }

      if (this.errorMsg.length > 0) {
        Column() {
          Text(this.errorMsg)
            .fontSize(Tokens.BODY)
            .fontColor($r('sys.color.font_secondary'))
          Button('重试')
            .margin({ top: Tokens.SPACE_MD })
            .onClick(() => { this.loadList(true); })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
      } else if (this.refreshing) {
        LoadingProgress().height(48).width(48)
          .margin({ top: 80 })
      } else {
        Grid() {
          ForEach(this.dramas, (d: Drama) => {
            GridItem() {
              DramaCard({ drama: d, onTap: (item: Drama) => {
                this.onOpenDetail(item.id);
              } })
            }
          }, (d: Drama) => `home_${d.id}`)

          if (this.hasMore && !this.searchMode) {
            GridItem() {
              Column() {
                if (this.loading) {
                  LoadingProgress().width(32).height(32)
                } else {
                  Text('加载更多')
                    .fontSize(Tokens.BODY)
                    .fontColor($r('sys.color.font_secondary'))
                }
              }
              .width('100%').height('100%')
              .justifyContent(FlexAlign.Center)
              .onClick(() => {
                if (!this.loading) {
                  this.page++;
                  this.loadList(false);
                }
              })
            }
          }
        }
        .columnsTemplate('1fr 1fr 1fr')
        .rowsGap(Tokens.SPACE_SM)
        .columnsGap(Tokens.SPACE_SM)
        .padding({ left: Tokens.SPACE_SM, right: Tokens.SPACE_SM })
        .width('100%')
        .layoutWeight(1)
        .cachedCount(3)
        .scrollBar(BarState.Off)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
      }

      // 底部留白占位 item 的替代：给 Grid 底部内边距（列表自己滚走）
      Column().height(this.bottomInset)
    }
    .width('100%')
    .height('100%')
  }
}
