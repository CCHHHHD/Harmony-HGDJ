import { rcp } from '@kit.RemoteCommunicationKit';
import { http } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Drama, DetailInfo, PlaybackInfo, FilterStatus, SortMode } from '../model/Models';

const TAG: string = 'ApiClient';
const UA: string = 'Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15';

interface ApiEnvelope {
  status: number;
  msg: string;
  data: object | null;
}

interface VideoItemRaw {
  id: number;
  title: string;
  cover: string;
  score: number;
  episode_count: number;
  is_finished: boolean | number;
  tags: string[];
  description: string;
}

interface VideosDataRaw {
  items: VideoItemRaw[];
}

interface TrackingRaw {
  total_episode: number | string;
}

interface DetailDataRaw {
  title: string;
  posterSrc: string;
  coverSrc: string;
  description: string;
  tags: string[];
  score: number;
  tracking: TrackingRaw;
  trackingEpisodes: object;
  epPlaySrcs: object;
  is_finished: boolean | number;
}

interface PlaybackStreamsRaw {
  main: string;
}

interface PlaybackCdnRaw {
  authKey: string;
  authValue: string;
  app: string;
}

interface PlaybackDataRaw {
  streams: PlaybackStreamsRaw;
  cdn: PlaybackCdnRaw;
}

/** rcp 单例会话（手册 §1.1：连接复用 + 超时配置） */
export class ApiClient {
  private static session: rcp.Session | undefined = undefined;

  private static getSession(): rcp.Session {
    if (ApiClient.session === undefined) {
      ApiClient.session = rcp.createSession({
        requestConfiguration: {
          transfer: {
            autoRedirect: true,
            maxAutoRedirects: 10,
            timeout: { connectMs: 15000, transferMs: 30000 }
          }
        }
      });
    }
    return ApiClient.session!;
  }

  /** 统一的 GET 文本请求，带状态码 + body 片段日志 */
  static async getText(url: string, headers?: Map<string, string>): Promise<string> {
    const h: Record<string, string> = { 'user-agent': UA, 'accept': '*/*' };
    if (headers !== undefined) {
      headers.forEach((v: string, k: string) => { h[k] = v; });
    }
    const req = new rcp.Request(url, 'GET', h);
    const resp = await ApiClient.getSession().fetch(req);
    const body: string = resp.toString() ?? '';
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      hilog.error(0x0000, TAG, 'GET %{public}s -> %{public}d body=%{public}s',
        url, resp.statusCode, body.slice(0, 200));
      throw new Error(`HTTP ${resp.statusCode}`);
    }
    return body;
  }

  /**
   * 统一 POST JSON 请求 —— 对齐原始可播放版本(Flutter http.post)的直发方式。
   *
   * 重要：不要用 rcp.RequestContent 传 string/object。SDK 定义
   *   RequestContent = string | ArrayBuffer | object
   * rcp 会对 object 再次 JSON.stringify：'{}' -> "\"{}\""（字符串），
   * 或 {body:'{}'} -> "{\"body\":\"{}\"}"，两者服务端都返回 msg=播放参数无效。
   * 改用 @ohos.net.http 的 createHttp()，body 原样发送，与 Flutter http.post 完全一致。
   */
  static async postJson(url: string, body: string): Promise<string> {
    const req = http.createHttp();
    try {
      const resp = await req.request(url, {
        method: http.RequestMethod.POST,
        header: {
          'content-type': 'application/json',
          'User-Agent': UA,
          'accept': 'application/json'
        },
        body: body,               // 原样发送 '{}'，不做二次序列化
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 30000
      });
      const text: string = typeof resp.result === 'string' ? resp.result : '';
      hilog.info(0x0000, TAG, 'POST %{public}s -> %{public}d len=%{public}d head=%{public}s',
        url, resp.responseCode, text.length, text.slice(0, 160));
      if (resp.responseCode < 200 || resp.responseCode >= 300) {
        throw new Error(`HTTP ${resp.responseCode}`);
      }
      return text;
    } finally {
      req.destroy();
    }
  }

  /** 下载图片密文（二进制） */
  static async getBytes(url: string): Promise<ArrayBuffer> {
    const h: Record<string, string> = { 'user-agent': UA };
    const req = new rcp.Request(url, 'GET', h);
    const resp = await ApiClient.getSession().fetch(req);
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw new Error(`HTTP ${resp.statusCode}`);
    }
    if (resp.body === undefined) return new ArrayBuffer(0);
    return resp.body;
  }

  private static parseEnvelope(text: string): ApiEnvelope {
    const obj: ApiEnvelope = JSON.parse(text) as ApiEnvelope;
    if (obj.status !== 1) {
      throw new Error(obj.msg || '接口返回异常');
    }
    return obj;
  }

  private static toDrama(raw: VideoItemRaw): Drama {
    let tags: string[] = [];
    if (Array.isArray(raw.tags)) tags = raw.tags;
    return {
      id: raw.id,
      title: raw.title ?? '',
      cover: raw.cover ?? '',
      score: typeof raw.score === 'number' ? raw.score : 0,
      episodes: raw.episode_count ?? 1,
      isFinished: raw.is_finished === true || raw.is_finished === 1,
      tags: tags,
      desc: raw.description ?? ''
    };
  }

  /** 首页剧集列表：失败时回退备用主机 */
  static async fetchVideos(page: number, sort: SortMode, status: FilterStatus): Promise<Drama[]> {
    const params: Map<string, string> = new Map();
    params.set('page', page.toString());
    params.set('sort', sort);
    if (status === FilterStatus.COMPLETED) params.set('is_finished', '1');
    if (status === FilterStatus.UNFINISHED) params.set('is_finished', '0');

    const hosts: string[] = ['https://huangguoai.com', 'https://ctb09.ir95e08v.cc'];
    let lastErr: Error | undefined = undefined;
    for (const host of hosts) {
      try {
        const qs: string[] = [];
        params.forEach((v: string, k: string) => { qs.push(`${k}=${encodeURIComponent(v)}`); });
        const url = `${host}/api/videos?${qs.join('&')}`;
        const text = await ApiClient.getText(url);
        const env = ApiClient.parseEnvelope(text);
        const data = env.data as VideosDataRaw;
        if (data !== null && Array.isArray(data.items)) {
          return data.items.map((r: VideoItemRaw) => ApiClient.toDrama(r));
        }
        return [];
      } catch (e) {
        lastErr = e instanceof Error ? e : new Error(String(e));
        hilog.warn(0x0000, TAG, 'host %{public}s failed: %{public}s', host, lastErr.message);
      }
    }
    throw lastErr ?? new Error('列表加载失败');
  }

  /** 搜索：GET /api/search?q=关键词 */
  static async search(keyword: string): Promise<Drama[]> {
    const url = `https://huangguoai.com/api/search?q=${encodeURIComponent(keyword)}`;
    const text = await ApiClient.getText(url);
    const env = ApiClient.parseEnvelope(text);
    const data = env.data as VideosDataRaw;
    if (data !== null && Array.isArray(data.items)) {
      return data.items.map((r: VideoItemRaw) => ApiClient.toDrama(r));
    }
    return [];
  }

  /** 详情：抓 HTML 里的 videoInitialData JSON */
  static async fetchDetail(id: number): Promise<DetailInfo> {
    const url = `https://huangguoai.com/video/${id}/`;
    const html = await ApiClient.getText(url);
    const m = html.match(/<script[^>]*id="videoInitialData"[^>]*>([\s\S]*?)<\/script>/);
    if (m === null || m.length < 2) throw new Error('详情页数据缺失');
    const data: DetailDataRaw = JSON.parse(m[1]) as DetailDataRaw;

    const total: number = Number(data.tracking?.total_episode ?? 1) || 1;
    const epMap = data.trackingEpisodes as Record<string, object> | null;
    const srcMap = data.epPlaySrcs as Record<string, string> | null;
    let keys: string[] = [];
    if (srcMap !== null && Object.keys(srcMap).length > 0) {
      keys = Object.keys(srcMap);
    } else if (epMap !== null) {
      keys = Object.keys(epMap);
    }
    const episodes: number[] = [];
    for (const k of keys) {
      const n = Number(k);
      if (isFinite(n) && n > 0) episodes.push(n);
    }
    episodes.sort((a: number, b: number) => a - b);
    if (episodes.length === 0) {
      for (let i = 1; i <= total; i++) episodes.push(i);
    }
    let tags: string[] = [];
    if (Array.isArray(data.tags)) tags = data.tags;

    return {
      id: id,
      title: data.title ?? '',
      cover: data.posterSrc ?? data.coverSrc ?? '',
      desc: data.description ?? '',
      tags: tags,
      score: typeof data.score === 'number' ? data.score : 0,
      totalEpisodes: total,
      episodes: episodes,
      isFinished: episodes.length >= total || data.is_finished === true
    };
  }

  /** 播放取址：POST /api/videos/{id}/episodes/{ep}/playback */
  static async fetchPlayback(id: number, episode: number): Promise<PlaybackInfo> {
    const url = `https://huangguoai.com/api/videos/${id}/episodes/${episode}/playback`;
    const text = await ApiClient.postJson(url, '{}');
    const env = ApiClient.parseEnvelope(text);
    const data = env.data as PlaybackDataRaw;
    const main = data.streams?.main ?? '';
    if (main.length === 0) throw new Error('没有可用的播放地址');
    const cdn = data.cdn;
    return {
      url: main,
      authKey: cdn?.authKey ?? '',
      authValue: cdn?.authValue ?? '',
      app: cdn?.app ?? ''
    };
  }
}
