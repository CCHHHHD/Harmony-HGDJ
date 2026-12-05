import { AbilityConstant, UIAbility, Want, Configuration } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ImmersiveWindow } from '../common/ImmersiveWindow';
import { Preferences } from '../api/Preferences';

const TAG: string = 'EntryAbility';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(0x0000, TAG, 'onCreate');
    Preferences.init(this.context);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    let win: window.Window | undefined = undefined;
    try {
      win = windowStage.getMainWindowSync();
    } catch (e) {
      hilog.error(0x0000, TAG, 'getMainWindowSync failed');
    }
    if (win !== undefined) {
      ImmersiveWindow.init(win);
      ImmersiveWindow.setTransparentBars();
    }
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(0x0000, TAG, 'loadContent failed: %{public}s', JSON.stringify(err));
      }
    });
  }

  onConfigurationUpdate(config: Configuration): void {
    ImmersiveWindow.applyBarContentColor(false);
  }

  onWindowStageDestroy(): void {}
  onForeground(): void {}
  onBackground(): void {}
}
