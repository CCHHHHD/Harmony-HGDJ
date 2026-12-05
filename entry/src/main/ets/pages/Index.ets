import {
  HdsNavigation, HdsNavigationTitleMode, HdsTabs, HdsTabsController,
  HdsTabsFloatingStyle
} from '@kit.UIDesignKit';
import { MaterialGate } from '../common/MaterialGate';
import { Tokens, Icons } from '../common/Theme';
import { HomeTab } from './HomeTab';
import { SearchTab } from './SearchTab';
import { MineTab } from './MineTab';
import { ImageCrypto } from '../api/ImageCrypto';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { DetailPage } from './DetailPage';
import { PlayerPage } from './PlayerPage';
import { NavStack } from '../common/NavStack';

const TAG: string = 'Index';

interface DetailParam {
  dramaId: number;
}

interface PlayerParam {
  dramaId: number;
  episode: number;
  title: string;
}

function isDetailParam(o: Object): boolean {
  return (o as DetailParam).dramaId !== undefined;
}

function isPlayerParam(o: Object): boolean {
  return (o as PlayerParam).episode !== undefined;
}

@Entry
@Component
struct Index {
  private tabController: HdsTabsController = new HdsTabsController();
  navStack: NavPathStack = NavStack.get();
  @StorageProp('sysTopInsetVp') topInset: number = 0;
  @StorageProp('sysBottomInsetVp') bottomInset: number = 0;
  @State currentIndex: number = 0;

  aboutToAppear(): void {
    ImageCrypto.refreshCredentials().catch((e: Object) => {
      hilog.warn(0x0000, TAG, 'credentials refresh failed');
    });
  }

  private openDetail(id: number): void {
    NavStack.pushDetail(id);
  }

  @Builder
  PageMap(name: string, param: Object) {
    if (name === 'DetailPage') {
      DetailPage({ dramaId: (param as DetailParam).dramaId })
    } else if (name === 'PlayerPage') {
      PlayerPage({ dramaId: (param as PlayerParam).dramaId,
        episode: (param as PlayerParam).episode,
        title: (param as PlayerParam).title })
    }
  }

  @Builder
  tabItem(icon: Resource, label: string, selected: boolean) {
    Column() {
      SymbolGlyph(icon)
        .fontSize(24)
        .fontColor([selected ? $r('app.color.brand_primary') : $r('sys.color.font_secondary')])
      Text(label)
        .fontSize(10)
        .fontColor(selected ? $r('app.color.brand_primary') : $r('sys.color.font_secondary'))
    }
    .justifyContent(FlexAlign.Center)
    .height(Tokens.TAB_BAR_HEIGHT)
  }

  build() {
    HdsNavigation(this.navStack) {
      HdsTabs({ controller: this.tabController, index: this.currentIndex }) {
        TabContent() {
          HomeTab({ onOpenDetail: (id: number) => { this.openDetail(id); },
            topInset: this.topInset, bottomInset: this.bottomInset })
        }
        .tabBar(this.tabItem(Icons.HOME, '首页', this.currentIndex === 0))

        TabContent() {
          SearchTab({ onOpenDetail: (id: number) => { this.openDetail(id); } })
        }
        .tabBar(this.tabItem(Icons.SEARCH, '搜索', this.currentIndex === 1))

        TabContent() {
          MineTab({ onOpenDetail: (id: number) => { this.openDetail(id); } })
        }
        .tabBar(this.tabItem(this.currentIndex === 2 ? Icons.MINE_FILL : Icons.MINE,
          '我的', this.currentIndex === 2))
      }
      .barPosition(BarPosition.End)
      .vertical(false)
      .barOverlap(true)
      .barHeight(Tokens.TAB_BAR_HEIGHT)
      .barFloatingStyle({
        barBottomMargin: this.bottomInset > 0 ? this.bottomInset : 24,
        barSideMargin: 16,
        gradientMask: { maskColor: '#00000000', maskHeight: 92 },
        thermoCtrl: true,
        systemMaterialEffect: MaterialGate.systemMaterialEffect()
      } as HdsTabsFloatingStyle)
      .onChange((index: number) => { this.currentIndex = index; })
    }
    .titleMode(HdsNavigationTitleMode.MINI)
    // 2in1/平板宽屏：Auto 分栏，左栏放首页列表，右栏放详情/播放页。
    // 左栏给足宽度并允许拖动分隔条调整；首页自带搜索框，隐藏顶栏大标题避免遮挡。
    .mode(NavigationMode.Auto)
    .navBarWidth(400)
    .navBarWidthRange({ minWidth: 280, maxWidth: 600 })
    .minContentWidth(480)
    .enableDragBar(true)
    .divider({ color: '#33000000' })
    .hideTitleBar(true)
    .backgroundColor($r('app.color.page_bg'))
    .navDestination(this.PageMap)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
