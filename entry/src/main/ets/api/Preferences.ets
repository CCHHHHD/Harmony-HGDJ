import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HistoryItem } from '../model/Models';

const TAG: string = 'Preferences';
const STORE_NAME: string = 'huangguo_settings';

/** 进度/历史的轻量持久化封装（手册 §8.2：单例 + getSync 区分 undefined） */
export class Preferences {
  private static store: preferences.Preferences | undefined = undefined;

  static init(context: common.Context): void {
    try {
      Preferences.store = preferences.getPreferencesSync(context, { name: STORE_NAME });
    } catch (e) {
      hilog.error(0x0000, TAG, 'init failed: %{public}s', JSON.stringify(e));
    }
  }

  static put(key: string, value: preferences.ValueType): void {
    const s = Preferences.store;
    if (s === undefined) return;
    try {
      s.putSync(key, value);
      s.flush();
    } catch (e) {
      hilog.error(0x0000, TAG, 'put failed: %{public}s', JSON.stringify(e));
    }
  }

  static getNumber(key: string, def: number): number {
    const s = Preferences.store;
    if (s === undefined) return def;
    try {
      const v: preferences.ValueType = s.getSync(key, def);
      return typeof v === 'number' ? v : def;
    } catch (e) {
      return def;
    }
  }

  static getString(key: string, def: string): string {
    const s = Preferences.store;
    if (s === undefined) return def;
    try {
      const v: preferences.ValueType = s.getSync(key, def);
      return typeof v === 'string' ? v : def;
    } catch (e) {
      return def;
    }
  }

  static saveProgress(dramaId: number, episode: number, seconds: number): void {
    Preferences.put(`progress_${dramaId}_${episode}`, seconds);
  }

  static getProgress(dramaId: number, episode: number): number {
    return Preferences.getNumber(`progress_${dramaId}_${episode}`, 0);
  }

  static saveHistory(item: HistoryItem): void {
    const list = Preferences.getHistory();
    const filtered = list.filter((h: HistoryItem) => h.dramaId !== item.dramaId);
    filtered.unshift(item);
    Preferences.put('history', JSON.stringify(filtered.slice(0, 30)));
  }

  static getHistory(): HistoryItem[] {
    const raw = Preferences.getString('history', '[]');
    try {
      return JSON.parse(raw) as HistoryItem[];
    } catch (e) {
      return [];
    }
  }

  static clearHistory(): void {
    Preferences.put('history', '[]');
  }
}
