// ============================================================================
// immersive-window.ets — 常驻全屏沉浸窗口管理器
// 综合 ArkDO ImmersiveWindow / WeiboPura / NextE LayoutSafeAreaBridge 的生产写法。
// 用法：EntryAbility.onWindowStageCreate 中：
//   const win = windowStage.getMainWindowSync();
//   ImmersiveWindow.init(win);
//   windowStage.loadContent('pages/Index', ...);
// UI 侧：@StorageProp('sysTopInsetVp') 读取，根部 padding + expandSafeArea。
// ============================================================================

import { window, display } from '@kit.ArkUI';
import { deviceInfo } from '@kit.BasicServicesKit';

/**
 * 系统栏 API 在 2in1 上不生效（SDK 原文 "This API does not take effect on 2-in-1 devices"），
 * 编译期还会给出 "This API is unavailable to 2in1" 告警 → 直接跳过，减少噪音。
 */
function systemBarSupported(): boolean {
  try {
    return deviceInfo.deviceType !== '2in1';
  } catch (e) {
    return true;
  }
}

export class ImmersiveWindow {
  private static win: window.Window | undefined;
  private static lastDark: boolean = false;
  private static suppress: boolean = false; // 图片预览隐藏状态栏时置 true，丢弃归零事件

  /** 在 onWindowStageCreate 中调用一次，之后整个生命周期不再切换布局模式 */
  static init(win: window.Window): void {
    ImmersiveWindow.win = win;
    win.setWindowLayoutFullScreen(true).catch(() => {});
    ImmersiveWindow.applyBarContentColor(ImmersiveWindow.lastDark);
    ImmersiveWindow.syncInsets(win);
    win.on('avoidAreaChange', (data: window.AvoidAreaOptions) => {
      if (data.type === window.AvoidAreaType.TYPE_SYSTEM
        || data.type === window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR) {
        ImmersiveWindow.syncInsets(win);
      }
    });
  }

  /** 全屏图片查看器等场景：隐藏状态栏前调用，防止 insets 归零引起布局跳动 */
  static setSuppressInsetSync(on: boolean): void {
    ImmersiveWindow.suppress = on;
  }

  /** 深浅色变化时更新系统栏前景色 */
  static applyBarContentColor(dark: boolean): void {
    ImmersiveWindow.lastDark = dark;
    ImmersiveWindow.setSystemBar({
      statusBarContentColor: dark ? '#FFFFFF' : '#000000',
      navigationBarContentColor: dark ? '#FFFFFF' : '#000000',
    });
  }

  /** 透明系统栏（与 init 配合，用于需要显式设置的场景） */
  static setTransparentBars(): void {
    ImmersiveWindow.setSystemBar({
      statusBarColor: '#00000000',
      navigationBarColor: '#00000000',
    });
  }

  /**
   * 系统栏属性统一出口。
   * 两个都要防：设备不支持（2in1）跳过；该 API 标注会抛 BusinessError 1300002，
   * 且只写 .catch() 挡不住**同步**抛出的场景，所以外层再加 try/catch。
   */
  private static setSystemBar(props: window.SystemBarProperties): void {
    const w = ImmersiveWindow.win;
    if (w === undefined || !systemBarSupported()) {
      return;
    }
    try {
      w.setWindowSystemBarProperties(props).catch(() => {});
    } catch (_e) {
      // 纯装饰性，失败不影响功能
    }
  }

  private static syncInsets(win: window.Window): void {
    if (ImmersiveWindow.suppress) {
      return; // 抑制期间丢弃，保持 padding 稳定
    }
    // getWindowAvoidArea / getDefaultDisplaySync 都会抛异常，而本方法会在
    // avoidAreaChange 回调里被调用 —— 不兜住就是未捕获异常，安全区会静默失效
    try {
      const sys = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const indicator = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      // Ability 上下文没有 px2vp，手动换算（不要依赖 px2vp）
      const density = display.getDefaultDisplaySync().densityPixels;
      const topVp = sys.topRect.height / density;
      const bottomVp = indicator.bottomRect.height / density;
      // 顶部 0 值防清零：主题切换瞬间 avoidArea 可能短暂为 0（FMphoto 经验）
      const curTop = AppStorage.get<number>('sysTopInsetVp') ?? 0;
      if (!(topVp === 0 && curTop > 0)) {
        AppStorage.setOrCreate('sysTopInsetVp', topVp);
      }
      AppStorage.setOrCreate('sysBottomInsetVp', bottomVp);
    } catch (_e) {
      // 跳过本次安全区刷新
    }
  }
}

// ============================================================================
// 页面消费示例：
// ----------------------------------------------------------------------------
// @Entry
// @Component
// struct Index {
//   @StorageProp('sysTopInsetVp') topInset: number = 0;
//   @StorageProp('sysBottomInsetVp') bottomInset: number = 0;
//
//   build() {
//     Column() {
//       // 页面内容
//     }
//     .width('100%').height('100%')
//     .padding({ top: this.topInset, bottom: this.bottomInset })
//     .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
//   }
// }
// ============================================================================
