// 设计 token 集中处（HDS §4）。图标名均已对本机
// <DevEco>/sdk/default/openharmony/ets/build-tools/ets-loader/sysResource.js 校验存在。

export class Icons {
  static readonly HOME: Resource = $r('sys.symbol.house');
  static readonly SEARCH: Resource = $r('sys.symbol.magnifyingglass');
  static readonly MINE: Resource = $r('sys.symbol.person');
  static readonly MINE_FILL: Resource = $r('sys.symbol.person_fill');
  static readonly STAR: Resource = $r('sys.symbol.star');
  static readonly STAR_FILL: Resource = $r('sys.symbol.star_fill');
  static readonly PLAY: Resource = $r('sys.symbol.play_fill');
  static readonly PAUSE: Resource = $r('sys.symbol.pause_fill');
  static readonly BACK10: Resource = $r('sys.symbol.arrow_counterclockwise_clock');
  static readonly FORWARD10: Resource = $r('sys.symbol.fast_fill');
  static readonly CHEVRON_LEFT: Resource = $r('sys.symbol.chevron_left');
  static readonly CLOSE: Resource = $r('sys.symbol.xmark');
  static readonly REPLAY: Resource = $r('sys.symbol.arrow_clockwise');
  static readonly CLOCK: Resource = $r('sys.symbol.clock_fill');
  static readonly MORE: Resource = $r('sys.symbol.dot_grid_2x2');
}

export class Tokens {
  static readonly SPACE_XS: number = 4;
  static readonly SPACE_SM: number = 8;
  static readonly SPACE_MD: number = 12;
  static readonly SPACE_LG: number = 16;
  static readonly SPACE_XL: number = 24;

  static readonly RADIUS_SM: number = 8;
  static readonly RADIUS_MD: number = 12;
  static readonly RADIUS_LG: number = 16;
  static readonly RADIUS_XL: number = 24;

  static readonly TITLE: number = 20;
  static readonly SUBTITLE: number = 16;
  static readonly BODY: number = 14;
  static readonly CAPTION: number = 12;

  static readonly TAB_BAR_HEIGHT: number = 56;
  static readonly TITLE_BAR_HEIGHT: number = 56;
}
