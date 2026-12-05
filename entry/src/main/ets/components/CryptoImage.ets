import { image } from '@kit.ImageKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ImageCrypto } from '../api/ImageCrypto';
import { Tokens } from '../common/Theme';

const TAG: string = 'CryptoImage';

/** 解密图组件：下载密文 -> AES 解密 -> PixelMap 显示，带占位与错误兜底 */
@ComponentV2
export struct CryptoImage {
  @Param url: string = '';
  @Param fit: ImageFit = ImageFit.Cover;
  @Param radius: number = Tokens.RADIUS_MD;
  @Local pixelMap: image.PixelMap | undefined = undefined;
  @Local failed: boolean = false;

  aboutToAppear(): void {
    this.load();
  }

  @Monitor('url')
  onUrlChanged(): void {
    this.pixelMap = undefined;
    this.failed = false;
    this.load();
  }

  private async load(): Promise<void> {
    if (this.url.length === 0) {
      this.failed = true;
      return;
    }
    try {
      const bytes = await ImageCrypto.load(this.url);
      if (bytes.byteLength === 0) {
        this.failed = true;
        return;
      }
      const source = image.createImageSource(bytes);
      const pm = await source.createPixelMap();
      this.pixelMap = pm;
    } catch (e) {
      hilog.error(0x0000, TAG, 'decode failed: %{public}s', JSON.stringify(e));
      this.failed = true;
    }
  }

  build() {
    Stack() {
      if (this.pixelMap !== undefined) {
        Image(this.pixelMap)
          .width('100%')
          .height('100%')
          .objectFit(this.fit)
          .borderRadius(this.radius)
      } else {
        Column() {
          SymbolGlyph($r('sys.symbol.video'))
            .fontSize(28)
            .fontColor([$r('sys.color.font_secondary')])
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor($r('app.color.surface_secondary'))
        .borderRadius(this.radius)
      }
    }
    .width('100%')
    .height('100%')
    .clip(true)
  }
}
