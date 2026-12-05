// ============================================================================
// hds-material-gate.ets — 沉浸光感统一门禁：能力探测 + 档位管理 + uiMaterial 工厂 + 降级
// 合并 WeiboPura(createMaterial 口袋函数) / CalculatorX(ImmersiveMaterialUtils) /
// Next2V·NextE(ImmersiveMaterialSettings) / YourPipe(MaterialUtil) / HarmonyOS-book(HdsCompat)
// 五家生产实现，并按官方《沉浸光感》文档校正。
//
// 规则提要：
//  1) Hds 组件（HdsNavigation/HdsTabs）→ systemMaterialEffect()，参数类型 SystemMaterialParams
//     来自 @kit.UIDesignKit 顶层导出（不是 hdsMaterial 的属性！）
//  2) 普通组件 → createImmersiveMaterial()（uiMaterial，API 26 门禁），
//     返回值直接传 .systemMaterial()；undefined = 恢复系统默认（低版本等价关闭）
//  3) 显式关闭某个组件材质（例如 DEFAULT 模式下自动开启的 Dialog/Toast/Select）
//     → uiMaterial.Material.empty
//  4) 两者都不可用 → 调用方退回 backgroundBlurStyle/backgroundEffect 手动玻璃
// ============================================================================

import { uiMaterial } from '@kit.ArkUI';
import { hdsMaterial, SystemMaterialParams } from '@kit.UIDesignKit';
import { deviceInfo } from '@kit.BasicServicesKit';

export type MaterialLevelKey = 'adaptive' | 'exquisite' | 'gentle' | 'smooth';

const HDS_SYSCAP = 'SystemCapability.UIDesign.HDSComponent.Core';

export class MaterialGate {
  private static cachedSupported: boolean | undefined = undefined;
  private static cachedUiMaterialOk: boolean | undefined = undefined;
  /** 用户档位偏好，接到设置页（NextE 四档可选，默认 adaptive） */
  static levelKey: MaterialLevelKey = 'adaptive';

  // ---------------------------------------------------------------------------
  // HDS 分支（API 23+，hdsMaterial）
  // ---------------------------------------------------------------------------

  /** 双探测：syscap（旧设备无此能力项）+ 设备材质白名单（YourPipe MaterialUtil 模式） */
  static supportsImmersive(): boolean {
    if (MaterialGate.cachedSupported === undefined) {
      try {
        const syscapOk: boolean = canIUse(HDS_SYSCAP);
        const types: Array<hdsMaterial.MaterialType> = hdsMaterial.getSystemMaterialTypes();
        // 官方语义：支持 IMMERSIVE 才能自定义 EXQUISITE/GENTLE；
        // types 非空但不含 IMMERSIVE 时仍可用 ADAPTIVE（系统自适应）
        MaterialGate.cachedSupported = syscapOk && types.length > 0;
      } catch (_e) {
        MaterialGate.cachedSupported = false;
      }
    }
    return MaterialGate.cachedSupported;
  }

  /**
   * HdsTabs.barFloatingStyle / HdsNavigation titleBar.style 的 systemMaterialEffect 参数。
   * 官方模式：materialType 恒为 ADAPTIVE（系统自适应），仅按能力决定 materialLevel；
   * 不支持时返回 undefined → HdsTabs/titleBar 走默认渲染（YourPipe 模式，
   * 避免低端机/模拟器上"灰白实色玻璃"反效果）。
   *
   * 社区变体（tieba/WeiboPura）：支持时写 materialType: IMMERSIVE + 档位；
   * 不支持时写 BACKGROUND_BLUR + SMOOTH（CSDN 官方示例变体）。
   * 两种写法都在生产验证过，团队内统一其一即可。
   */
  static systemMaterialEffect(level: MaterialLevelKey = MaterialGate.levelKey): SystemMaterialParams | undefined {
    if (!MaterialGate.supportsImmersive()) {
      return undefined;
    }
    let materialLevel = hdsMaterial.MaterialLevel.ADAPTIVE;
    if (level !== 'adaptive') {
      // 非自适应档位只在设备支持 IMMERSIVE 时有意义（官方示例逻辑）
      materialLevel = level === 'exquisite' ? hdsMaterial.MaterialLevel.EXQUISITE
        : level === 'gentle' ? hdsMaterial.MaterialLevel.GENTLE
          : hdsMaterial.MaterialLevel.SMOOTH;
    }
    return {
      materialType: hdsMaterial.MaterialType.ADAPTIVE,
      materialLevel: materialLevel,
    };
  }

  // ---------------------------------------------------------------------------
  // 普通组件分支（API 26+，uiMaterial）
  // ---------------------------------------------------------------------------

  /**
   * uiMaterial 是否可用。双判断原因（WeiboPura 生产注释）：
   *  - `uiMaterial` 命名空间在 API 23~25 上不存在，构造会抛异常；
   *  - 某些 API 24 平板构建会通过 apiAvailable 误报支持 26，但运行时
   *    ImmersiveStyle 枚举缺失 → 必须同时要求 sdkApiVersion >= 26；
   *  - apiAvailable 必须直接置于 if 条件中，才能同时形成运行时保护
   *    并消除低版本 API 编译告警。
   */
  static canUseUiMaterial(): boolean {
    if (MaterialGate.cachedUiMaterialOk === undefined) {
      let ok = false;
      if (deviceInfo.sdkApiVersion >= 26 && deviceInfo.apiAvailable('26.0.0')) {
        try {
          // 即便声称支持，也实际构造一次 probe，异常系统立即回退（WeiboPura）
          const probe: uiMaterial.ImmersiveMaterial = new uiMaterial.ImmersiveMaterial();
          ok = !!probe;
        } catch (_e) {
          ok = false;
        }
      }
      MaterialGate.cachedUiMaterialOk = ok;
    }
    return MaterialGate.cachedUiMaterialOk;
  }

  /**
   * 普通组件材质工厂；不可用返回 undefined（.systemMaterial() 接受 undefined，
   * 等价官方兼容写法 `apiVersion >= 26 ? material : undefined`）。
   * 版本判断必须直接包围构造代码（勿抽走），便于 ArkTS 兼容性分析。
   */
  static createImmersiveMaterial(style: uiMaterial.ImmersiveStyle, interactive: boolean = true,
    lightEffectColor: ResourceColor | null = null): uiMaterial.Material | undefined {
    if (!MaterialGate.canUseUiMaterial()) {
      return undefined;
    }
    try {
      // lightEffect: { color: undefined } 启用默认白色流光；null 禁用（官方语义）
      const lightEffect: uiMaterial.LightEffectOptions | null =
        lightEffectColor === null ? null : { color: lightEffectColor };
      return new uiMaterial.ImmersiveMaterial({
        style: style,
        interactive: interactive,
        applyShadow: true,
        colorInvert: true,
        lightEffect: lightEffect,
      });
    } catch (_e) {
      return undefined; // 构造失败降级，绝不返回 Material.empty 伪装成功（WeiboPura 规则）
    }
  }

  // —— 常用预设（对应 CalculatorX 五档）——
  static topBar(): uiMaterial.Material | undefined {
    return MaterialGate.createImmersiveMaterial(uiMaterial.ImmersiveStyle.ULTRA_THIN);
  }
  static searchField(): uiMaterial.Material | undefined {
    return MaterialGate.createImmersiveMaterial(uiMaterial.ImmersiveStyle.THIN);
  }
  static sheet(): uiMaterial.Material | undefined {
    return MaterialGate.createImmersiveMaterial(uiMaterial.ImmersiveStyle.REGULAR);
  }
  static menu(): uiMaterial.Material | undefined {
    return MaterialGate.createImmersiveMaterial(uiMaterial.ImmersiveStyle.THICK);
  }
  static dialog(): uiMaterial.Material | undefined {
    return MaterialGate.createImmersiveMaterial(uiMaterial.ImmersiveStyle.ULTRA_THICK);
  }

  /** 当前应用级材质状态（读取 entry 模块 metadata ohos.arkui.UIMaterial.state 的生效结果） */
  static materialInfo(): uiMaterial.MaterialInfo | undefined {
    if (!MaterialGate.canUseUiMaterial()) {
      return undefined;
    }
    try {
      return uiMaterial.getMaterialInfo(); // { state: DEFAULT|ENABLE|DISABLE, type }
    } catch (_e) {
      return undefined;
    }
  }
}

// ============================================================================
// 用法 A：HdsTabs 悬浮玻璃底栏
// ----------------------------------------------------------------------------
// HdsTabs({ controller: this.tabController }) { /* TabContent... */ }
//   .barOverlap(true).barPosition(BarPosition.End).vertical(false)   // 浮起三条件
//   .barFloatingStyle({
//     barBottomMargin: this.bottomInset, barSideMargin: 16,
//     lightColor: $r('app.color.brand_primary'),
//     gradientMask: { maskColor: '#00000000', maskHeight: 92 },       // 显式透明防黑矩形
//     thermoCtrl: true,
//     systemMaterialEffect: MaterialGate.systemMaterialEffect(),      // undefined=默认渲染
//   } as HdsTabsFloatingStyle)
//
// 用法 B：普通按钮材质（API 26）/ 旧版模糊降级（AttributeModifier 双分支）
// ----------------------------------------------------------------------------
// class GlassButtonModifier implements AttributeModifier<ButtonAttribute> {
//   applyNormalAttribute(instance: ButtonAttribute): void {
//     const m = MaterialGate.topBar();
//     if (m) {
//       instance.systemMaterial(m);   // 材质会接管 backgroundColor/border/shadow
//     } else {
//       instance.backgroundColor('#54ffffff')
//         .backgroundBlurStyle(BlurStyle.COMPONENT_THICK)
//         .border({ width: 0.5, color: $r('sys.color.comp_divider'), radius: 16 })
//         .shadow({ radius: 32, color: '#25000000', offsetX: 3, offsetY: 6 });
//     }
//   }
// }
// Button('x').attributeModifier(new GlassButtonModifier())
//
// 用法 C：bindSheet 半模态（官方示例形态）
// ----------------------------------------------------------------------------
// bindSheet(this.isShow, () => { /* 内容 */ }, {
//   backgroundColor: Color.Transparent,        // 必须透明，材质才可见
//   systemMaterial: MaterialGate.sheet(),
//   // maskColor / blurStyle 与材质叠加时自行取舍
// })
//
// module.json5（entry 模块）：metadata [{ name: 'ohos.arkui.UIMaterial.state', value: 'enable' }]
//   default：普通组件可主动设置材质；enable：更多系统组件自动用材质；
//   disable：整个应用材质关闭（主动设置也失效）。
// ============================================================================
