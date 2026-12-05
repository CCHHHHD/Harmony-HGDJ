// 全局单例导航栈：避免 V1 @Provide 与 V2 @Component 之间传参的不确定性。
// Index 用它挂载 HdsNavigation，详情页/任意页面直接 Router.push 即可跳转。
interface DetailRouteParam {
  dramaId: number;
}

interface PlayerRouteParam {
  dramaId: number;
  episode: number;
  title: string;
}

export class NavStack {
  private static _stack: NavPathStack | undefined = undefined;

  static get(): NavPathStack {
    if (NavStack._stack === undefined) {
      NavStack._stack = new NavPathStack();
    }
    return NavStack._stack!;
  }

  /**
   * 清除导航栈里所有播放器页面，触发其 aboutToDisappear 释放 AVPlayer。
   * 关键：不这样做的话，点开新视频会在栈里堆多个 PlayerPage，
   * 旧的播放器虽然在后台但仍持有 AVPlayer 实例继续播放/new 的也在播 → 两个声音同时出。
   */
  private static clearPlayers(): void {
    NavStack.get().removeByName('PlayerPage');
  }

  static pushDetail(dramaId: number): void {
    NavStack.clearPlayers();
    const param: DetailRouteParam = { dramaId: dramaId };
    NavStack.get().pushPathByName('DetailPage', param);
  }

  static pushPlayer(dramaId: number, episode: number, title: string): void {
    NavStack.clearPlayers();
    const param: PlayerRouteParam = {
      dramaId: dramaId, episode: episode, title: title
    };
    NavStack.get().pushPathByName('PlayerPage', param);
  }
}
