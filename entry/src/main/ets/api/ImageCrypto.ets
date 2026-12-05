import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { buffer } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ApiClient } from './ApiClient';

const TAG: string = 'ImageCrypto';

/** AES-128-CBC / NoPadding 图片解密（与站点 crypto-image-protocol.js 对齐） */
export class ImageCrypto {
  private static keyStr: string = 'f5d965df75336270';
  private static ivStr: string = '97b60394abc2fbe1';
  private static credsReady: boolean = false;
  /** 解密后的 PixelMap 字节缓存（URL -> ArrayBuffer），避免重复下载解密 */
  private static cache: Map<string, ArrayBuffer> = new Map();

  /** 启动时拉取站点协议，刷新密钥（失败则用内置值） */
  static async refreshCredentials(): Promise<void> {
    try {
      const js = await ApiClient.getText(
        'https://huangguoai.com/static/web/js/plugins/crypto-image-protocol.js');
      const km = js.match(/"decryptKey"\s*:\s*"([^"]+)"/);
      const im = js.match(/"decryptIV"\s*:\s*"([^"]+)"/);
      if (km !== null && km.length > 1 && km[1].length === 16) ImageCrypto.keyStr = km[1];
      if (im !== null && im.length > 1 && im[1].length === 16) ImageCrypto.ivStr = im[1];
      ImageCrypto.credsReady = true;
    } catch (e) {
      hilog.warn(0x0000, TAG, 'refresh credentials failed, use builtin');
    }
  }

  /** 判断字节是否已是明文 JPEG/PNG */
  private static isPlainImage(data: Uint8Array): boolean {
    if (data.length < 4) return false;
    const jpeg = data[0] === 0xff && data[1] === 0xd8;
    const png = data[0] === 0x89 && data[1] === 0x50 && data[2] === 0x4e && data[3] === 0x47;
    return jpeg || png;
  }

  /** 下载 + 解密，返回可直接给 Image 组件用的字节 */
  static async load(url: string): Promise<ArrayBuffer> {
    if (url.length === 0) return new ArrayBuffer(0);
    const cached = ImageCrypto.cache.get(url);
    if (cached !== undefined) return cached;

    try {
      const raw = await ApiClient.getBytes(url);
      const bytes = new Uint8Array(raw);
      if (bytes.length === 0) return raw;

      let result: ArrayBuffer = raw;
      if (!ImageCrypto.isPlainImage(bytes)) {
        result = ImageCrypto.decryptAes(bytes);
      }
      if (ImageCrypto.cache.size > 300) ImageCrypto.cache.clear();
      ImageCrypto.cache.set(url, result);
      return result;
    } catch (e) {
      hilog.error(0x0000, TAG, 'load failed: %{public}s', JSON.stringify(e));
      return new ArrayBuffer(0);
    }
  }

  /** AES-128-CBC NoPadding 解密，并去掉尾部 PKCS#7 填充 */
  private static decryptAes(cipher: Uint8Array): ArrayBuffer {
    // NoPadding 要求密文长度为 16 的整数倍
    if (cipher.length % 16 !== 0) {
      throw new Error('cipher length not aligned');
    }
    const keyGen = cryptoFramework.createSymKeyGenerator('AES128');
    const keyBlob: cryptoFramework.DataBlob = {
      data: ImageCrypto.toUint8(ImageCrypto.keyStr)
    };
    const symKey = keyGen.convertKeySync(keyBlob);

    const cipherObj = cryptoFramework.createCipher('AES128|CBC|NoPadding');
    const ivParams: cryptoFramework.IvParamsSpec = {
      algName: 'IvParamsSpec',
      iv: { data: ImageCrypto.toUint8(ImageCrypto.ivStr) }
    };
    cipherObj.initSync(cryptoFramework.CryptoMode.DECRYPT_MODE, symKey, ivParams);

    const plain = cipherObj.doFinalSync({ data: cipher }).data;

    // 去掉 PKCS#7 填充
    let end = plain.length;
    const pad = plain[plain.length - 1];
    if (pad > 0 && pad <= 16 && plain.length > pad) {
      let ok = true;
      for (let i = plain.length - pad; i < plain.length; i++) {
        if (plain[i] !== pad) { ok = false; break; }
      }
      if (ok) end = plain.length - pad;
    }
    const out = new Uint8Array(plain.buffer.slice(0, end));
    return out.buffer;
  }

  private static toUint8(str: string): Uint8Array {
    const arr = new Uint8Array(str.length);
    for (let i = 0; i < str.length; i++) arr[i] = str.charCodeAt(i);
    return arr;
  }
}
