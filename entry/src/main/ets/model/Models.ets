// 数据模型：ArkTS 要求对象字面量必须有 interface/class 类型标注

export interface Drama {
  id: number;
  title: string;
  cover: string;
  score: number;
  episodes: number;
  isFinished: boolean;
  tags: string[];
  desc: string;
}

export interface DramaListResult {
  items: Drama[];
  hasMore: boolean;
}

export interface DetailInfo {
  id: number;
  title: string;
  cover: string;
  desc: string;
  tags: string[];
  score: number;
  totalEpisodes: number;
  episodes: number[];
  isFinished: boolean;
}

export interface PlaybackInfo {
  url: string;
  authKey: string;
  authValue: string;
  app: string;
}

export interface HistoryItem {
  dramaId: number;
  episode: number;
  title: string;
  cover: string;
}

export enum FilterStatus {
  ALL = 'all',
  COMPLETED = 'completed',
  UNFINISHED = 'unfinished'
}

export enum SortMode {
  HOT = 'hot',
  NEW = 'new'
}
