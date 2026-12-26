水面 Shader 阶段记录

起点为 main 提交 091b055，保留宏观与微观波浪、坐标输运和三种镜面模型。后续阶段使用独立 GitHub 分支保存，只跟踪 Assets/Shader 下的代码、文档及 Unity 元数据。

阶段 01 已实现屏幕空间折射与深度保护，对应分支 stage/01-refraction-depth-protection。

- 新增 Appearance/WaterRefraction.hlsl，采样 URP 的不透明颜色和深度纹理。
- 通过视空间法线偏差生成折射偏移，浅水和屏幕边缘平滑减弱偏移。
- 偏移位置采样到前景、天空、屏幕外或无效深度时回退原始 UV。
- 预乘透明混合支持关闭折射时的原有外观，开启时在 Shader 内合成背景、反射与直接高光。
- 关闭 Refraction Enabled 可检查旧透明路径，Refraction Strength 为 0 可检查无扭曲合成。
- Debug View 7 显示光程，8 显示偏移是否通过深度检查。

运行需要 URP Opaque Texture 与 Depth Texture。两项在当前 PC_RPAsset 中已开启，阶段代码不会自动修改渲染管线。平台目标为当前 Windows DX12 与 Unity 6000.5.6f1 / URP 17.5.0。

阶段 01 在 Unity MCP 中完成 Shader 编译、固定时间透视与正交渲染、临时穿水物体和最大偏移 0.15 的测试，Shader 无编译错误。测试物体与相机均已销毁，没有写入场景。

折射采用屏幕空间 UV 偏移近似，只能看到颜色纹理内的不透明物体。它无法重建屏幕外物体、处理透明物体的正确层次，也没有模拟严格的 Snell 光线追踪。深度保护使用当前水面点的视深度作为近似参照，极端掠射和遮挡变化仍可能产生回退接缝。XR、移动端与动态分辨率尚未验收。

调试截图保存在开发机的 Codex visualizations 目录，不上传到源码分支。材质与场景延续项目既有约定，不上传 GitHub，新增参数的默认值保存在 WaterSurface.shader 中。

阶段 02 已实现基于光程的 RGB 消光与水体颜色，对应分支 stage/02-depth-absorption，在阶段 01 上继续开发。

- 新增 Appearance/WaterAbsorption.hlsl，使用 T=exp(-extinction*depth) 计算各颜色通道透射率。
- 默认 RGB 消光系数为 (0.45, 0.16, 0.08)，单位为世界空间单位的倒数。这是美术起点，没有针对某种真实水样标定。
- Deep Water Scattering Color 默认 (0.02, 0.16, 0.20)，通过主光与环境颜色得到均匀介质的散射颜色近似。
- 开启 Depth Absorption 后，Base Color alpha 不再控制透射率，水中光程与消光系数共同控制。关闭吸收可恢复阶段 01 的常量染色。
- 关闭 Refraction Enabled 可回到早期透明路径。Debug View 9 显示 RGB 透射率，白色表示完整透射。
- 折射位移后的采样点到水面点之间的距离作为光程近似。它包含视角变化，不等同于垂直水深。
- 未采样到有效背景深度时，光程为零，避免把天空错误解释为无限深的水。

阶段 02 通过 Unity MCP 的 12 组 HDR 渲染边界检查，所有读取的像素均为有限值。覆盖关闭折射、偏移为零、偏移 0.15、消光为零、消光为 100、负消光、零浅水衰减距离、负深度保护间距、正交相机、零微波振幅、零宏观频谱及时间 100000 秒。透视和正交画面、光程与透射率调试画面均已检查。

有限像素检查只验证数值稳定性，不代表已通过所有镜头的视觉验收。单一散射颜色不包含多重散射、体积光和焦散。水下视角、XR 与移动端仍需单独开发和验证。

阶段 01 与 02 的默认参数在 Shader 中，开发现场的微波材质参数延续上一轮最终值。Presets/OpticsStage02.json 记录本次预览参数，可用于后续复现，代码不会自动加载该文件。

阶段 03 已实现可选平面反射、环境贴图回退与反射探针混合 / 盒投影变体，对应分支 stage/03-environment-reflections。

- Runtime/WaterPlanarReflectionMath.cs 负责反射矩阵与裁剪平面计算。
- Runtime/WaterPlanarReflection.cs 负责相机、HDR 纹理、刷新节流、按相机绑定与资源释放。
- Appearance/WaterPlanarReflection.hlsl 负责平面倒影采样、法线扰动、粗糙度 mip 与屏幕边缘回退。
- WaterEnvironment.hlsl 整合天空盒 / 探针与平面倒影。WaterAppearance.hlsl 继续负责 Fresnel 和最终颜色合成，新增组件不修改光吸收与波浪算法。
- Editor/WaterReflectionSetup.cs 只提供配置菜单。选择水面后，执行 Tools > Water > Enable Planar Reflection 即可添加组件。也可以手动添加 WaterPlanarReflection。
- Shader 中 Planar Reflection Strength 为 0 时使用天空盒 / 探针路径。缺少组件、采集失败、相机在水下或不支持的相机也会回退。
- Debug View 10 显示当前相机是否有有效的平面倒影。Debug View 4 继续显示最终参与合成的反射颜色。
- 视线方向统一使用 URP 的 GetWorldSpaceNormalizeViewDir，修正正交相机原先被当作透视相机处理的问题。

默认每个受支持相机以 30 Hz、半分辨率采集，最长边限制为 1024。反射相机关闭后处理、阴影、MSAA、Opaque Texture 与 Depth Texture。游戏视图默认采集 Camera.main，也可以在组件中指定相机。编辑模式下预览 Camera.main 与当前 Scene View，相机各自保存一份 HDR 纹理。

采集使用 UniversalRenderPipeline.SingleCameraRequest，并在渲染循环外通过 RenderPipeline.SubmitRenderRequest 发起。beginCameraRendering 只负责绑定已有纹理，不递归渲染。镜像相机隐藏且关闭自身自动渲染，水面 Renderer 在采集期间临时排除，GL.invertCulling 与 Renderer 状态在 finally 中恢复。

阶段 03 的 Unity MCP 测试使用临时红色 / 黄色物体验证倒影方向与法线扰动。5 组 HDR 场景覆盖透视、正交、倾斜平面、水下回退、组件禁用回退，所有像素为有限值。测试确认无关 MaterialPropertyBlock 属性保留、分辨率上限生效，以及禁用后反射相机和 RenderTexture 均释放。另有 500 组反射矩阵数值检查，覆盖平面点不变、两次反射恢复原点和有符号距离翻转。测试过程发现的纹理 Y 翻转与组件初始化问题已修正。

阶段 03 仍有以下限制。

- 以物体局部 XZ 的平均平面为反射面，宏观起伏通过微观 / 宏观最终法线扰动倒影近似。它不是完整的起伏水面光线追踪。
- 粗糙度使用普通 mip 近似，不是 GGX 卷积预过滤。反射阴影关闭可能使倒影中的受阴影物体偏亮。
- 平面反射增加场景渲染成本。节流、相机分辨率上限和 Reflection Layers 可控，但尚未完成目标硬件 GPU 毫秒预算验收。
- MaterialPropertyBlock 为每个水面 / 相机绑定纹理，可能影响该 Renderer 的 SRP Batcher 路径，需要后续性能阶段衡量。
- 当前不支持 XR、多层水面的互相反射与水下倒影。游戏运行默认只为指定相机采集，相机堆叠和分屏需单独配置 / 验收。
- 反射缓存会随采集更新，快速移动时可能有最多一个采集间隔的延迟。平均水面裁剪也可能省略低于平面的局部波峰附近物体。

组件附加在本地场景中用于预览，场景文件继续不上传。其他机器检出阶段 03 后，需要通过配置菜单附加组件。Presets/ReflectionsStage03.json 记录默认采集与材质设置，不会自动加载。

接口参考 Unity 6 RenderPipeline.SubmitRenderRequest 文档。
https://docs.unity.com/en-us/engine/6000.0/script-reference/unityengine/rendering/renderpipeline/submitrenderrequest

阶段 04 已实现局部自然涟漪，对应分支 stage/04-natural-ripples。

- Shape/WaterRipples.hlsl 负责局部环形波包、生命周期、解析坡度与屏幕空间过滤。
- Shape/WaterRandom.hlsl 新增按波源编号、代次和通道取样的整数随机函数，保留原有宏观与微波序列。
- Shape/WaterShapeTypes.hlsl 保存 RippleParameters 输入配置，求值输出复用 WaveResult 与细节方差结构。
- WaterWaves.hlsl 的 EvaluateWaterDetails 整合原微波和自然涟漪，再沿用宏观输运、链式求导及高度调制。
- WaterSurface.shader 只新增材质参数装配、调用与 Debug View 11，未加入波源生成或环形波数学计算。

每个波源生成一个向外传播的高斯包络环形波包，传播相位为 k*(r-speed*age)。空间梯度同时包含波形、径向包络、源点平滑衰减和方向包络的导数。生命周期首尾用 smoothstep 平滑渐入渐出，波源位置仅在旧事件完全消失后重新随机生成。

固定 8 个候选波源，通过 Ripple Activity 控制事件活跃概率，各波源错峰生成。默认 Activity 为 0.6，生命周期为 4 秒，每代间隔为生命周期的 1.6 倍。8 个波源不会始终同时出现，也没有逐帧随机重置。默认波幅 0.012、频率 2.2 周期 / 物体空间单位、扩散速度 0.45 单位 / 秒、波包宽度 0.24。

Ripple Area 为物体空间 XZ 中心和区域长宽，默认 (0,0,10,10)，匹配当前 10x10 水面。放大水域或修改 Mesh 时需要相应设置该参数。涟漪在宏观反向输运坐标中求值，保留随宏观波运动和局部伸缩的效果，不依赖世界坐标高度。

涟漪只参与片元法线，不直接改变 Mesh 高度。Normal Source 的数值 2 仍表示细节法线，其显示名称从 MicroOnly 改为 DetailOnly，包含微波与涟漪。Debug View 11 单独显示涟漪在输运坐标中的坡度大小，已乘以 12 方便查看。Ripple Amplitude 或 Ripple Activity 设为 0 可关闭本阶段效果。

阶段 04 通过 Unity MCP 编译、15 组 HDR 渲染边界检查及 36 帧生命周期渲染。边界覆盖关闭振幅、零 / 高频率、零 / 全活跃、零速度、零生命周期、零宽度、零区域、时间 0 与 100000 秒，以及负种子和大种子，并补充了正交相机检查。所有读取的像素均为有限值。关闭涟漪与实际第三阶段源码对比的 HDR 最大 RGB 误差约为 1.91e-6。另有 1000 组解析坡度数值求导检查，最大绝对误差约 4.74e-10，源点处高度与坡度均为零，生命周期边界连续性检查通过。

本阶段属于美术可控的程序化表面细节。它没有模拟真实波源力、毛细 / 重力色散、岸壁反弹或物体交互。单个源仍具有环形结构，自然程度来自局部包络、方向强弱、错峰生成、多源叠加和宏观输运。正常着色中的可见程度依赖环境反射内容与光照角度，调试视图中的高对比圆环不代表最终画面亮度。

屏幕空间过滤针对环形载波，相位过滤掉的方差继续传递到现有高光抗锯齿。非常小的包络或远距离镜头仍需后续采样与性能验收。新增 8 个候选源会增加片元计算成本，尚未测量目标设备上的 GPU 毫秒开销。Presets/RipplesStage04.json 保存本轮参数。

阶段 05 波峰飞溅

当前分支 `stage/05-crest-spray-v2` 基于初版 `stage/05-crest-spray` 的 33138f6。两版均沿用阶段 04 的水面，不包含已放弃的表面白沫分支。

在 Unity 中选择水面对象，执行 Tools/Water/Enable Crest Spray 并保存场景。组件引用 WaterCrestSpray.compute 和 WaterSpray.shader，关闭 Water Crest Spray 即可单独关闭飞溅。仓库只包含 Assets/Shader，场景和材质需在本地配置。

旧场景的序列化参数会保留。将 Water Crest Spray 的 Minimum Height 设为 0.26 米，Vertical Speed Limit 设为 1.65 米/秒，Drop Radius 设为 0.012 米。新组件默认使用这组值。原有 launchSpeed 字段仅限制竖直速度上限。

- WaterMacroWaves.hlsl 在同一波谱上求水平轨道速度 Σ(ω h d)、竖直速度、凸性和水平压缩量 Σ(k h)。飞溅继承局部水流，风速只参与波谱计算。
- WaterCrestSpray.compute 的 DetectCrests 用 16×16 个带抖动的探测点检查瞬时高度和凸性。压缩量大于 0.06、沿水流的绝对坡度小于 0.095 且接近浪峰时才触发。每点冷却 0.85 秒，需回落或失去凸性后才能再次触发。这些是为当前波谱选的视觉近似。
- LaunchDrop 在横跨水流的弧线上重新检查每个出生点。令 h 为高于静水面的高度，初始竖直速度满足 v²/(2g) ≤ min(0.75 × (h − Minimum Height), 0.32 × h)。这限制了水滴从出生位置继续上升的高度。SimulateDrops 施加阻力与重力，触水、越界或超时即回收。每个探测点有 12 个槽位，合计 3072 个，运行时无需 CPU 回读。
- WaterSpray.shader 用相邻水滴的短轨迹生成薄水片，按间距和年龄撕开，最长持续 0.14 秒。离散水滴与雾滴继续飞行。WaterCrestSpray.cs 管理 GPU 资源和相机绘制。

当前目标为支持 Compute Shader 的桌面平台，水面为局部 Y=0、水平放置的矩形。水滴与解析波面相交时回收，未实现物体碰撞、回落涟漪或水体体积遮挡。停顿超过 0.25 秒重置粒子。GPU 耗时仍需在目标设备测量。

Unity GPU 回读测试采用 10×10 水面、风向 (1,1)、波谱强度 0.00125、网格步长 (0.5,0.5) 和种子 2。每组从空缓冲开始，首帧步长为零，包含首尾帧。以下为 30 Hz 数据，记录单颗水滴相对出生中心的最大上升值。不同时间窗不可直接用于比较风速效应。

| 风速 | 采样时间（秒） | 出生水滴数 | 最大上升 |
| --- | --- | --- | --- |
| 4 | 200–203 | 0 | — |
| 4.5 | 200–203 | 26 | 0.007 米 |
| 9.5 | 100–103 | 328 | 0.101 米 |
| 20 | 200–203 | 250 | 0.070 米 |
| 20，零波谱强度 | 200–203 | 0 | — |

风速 4.5 的出生高度约 0.261–0.277 米。15、30、60 Hz 下以上各组均未发现越过竖直能量上限或低于门槛发射的情况。离散检测会遗漏短峰，风速 9.5 的三组分别记录到 277、328、333 颗水滴。

阶段 06 浪尖白沫和岸边冲刷

分支 `stage/06-shore-crest-foam` 从第五阶段 f409913 开始。第五阶段继续负责空中的水片、水滴和雾滴，本阶段负责留在水面上的白沫。

### 场景接入

1. 选择水平矩形水面，运行 Tools/Water/Enable Surface Foam。首次运行会收集同场景附近无刚体、非触发器的 Collider。检查 Water Foam 的 Static Shores 列表，只留下实际接触水面的静态岸坡、岩石或池壁，保存场景。后续执行菜单会保留手工选择。
2. 改动岸线几何后，在 Water Foam 组件菜单执行 Rebuild Shore Heights。浅水范围 Shallow Depth 默认 0.20 米，白沫半衰期 Half Life 默认 0.52 秒。存在 Water Crest Spray 时共用 Minimum Height，否则使用 Standalone Crest Height。
3. 材质的 Whitecap Strength 和 Shore Foam Strength 分别控制两个来源。默认 0.78 和 0.88，细节单块宽度默认 1.85 个物体空间单位。两项强度都为零时停止更新。Debug View 12、13、14 分别显示浪尖历史、岸边历史和最终覆盖率。

### 实现与边界

- WaterShoreHeight 以静水面为零点，在水域外额外采样 8 格。每个位置只记录最高交点，桥梁和悬空物体需要从列表排除。没有岸线时仍可生成浪尖白沫。
- WaterSimulationInputs 与 WaterSimulation.hlsl 统一两套模拟的波谱输入。WaterFoam.compute 根据局部波高、压缩量、凸性和竖直速度生成浪尖泡沫。水深和邻近障碍物决定冲刷范围，上升与迎岸流速决定生成强度，退浪将残沫带回水中。
- WaterFoam 使用两张 128×128 RGHalf 贴图交替读写。每次更新沿水流反向采样历史，岸边半衰期为 Half Life / 0.68。约 30 Hz 更新，时间倒退或间隔超过 0.25 秒会清空历史。静态高度图和可平铺细节贴图在初始化时生成。WaterFoam.hlsl 负责细节和光照合成，保留原有预乘透明与折射输出。
- 当前针对 10×10 的水平水面和支持 RGHalf 随机写入的桌面 GPU。近岸回流为视觉近似。未模拟湿沙、水体体积守恒、岩石反射波或动态物体碰撞。大海面需要分块或多级采样，远距离和目标设备性能仍待验证。

### 验证

在 Unity 编辑器用临时斜坡与球形障碍测试，沿用第五阶段波谱，风速 20，30 Hz。静水初始两个通道均为零。造浪后，探测区内岸边泡沫前沿从局部 Z 2.93 移到 2.38，随后回到 2.85（选取 X 1–2、绿色通道大于 0.12）。远离岸线的 Z 小于 −2 区域未测到岸边来源。关闭波谱后 16 步，浪尖通道总量由 414.72 衰减到 202.56。检查帧的数值均在 0–1 内。

复测第五阶段相同时间窗和风速 4、4.5、9.5、20，出生水滴数仍为 0、26、328、250。临时测试几何与相机不保存在 SampleScene 中。

### 设计参考

[Crest 的 UpdateFoam.compute](https://github.com/wave-harmonic/crest/blob/master/crest/Assets/Crest/Crest/Shaders/Resources/UpdateFoam.compute) 提供了历史输运、衰减及区分浅水和浪尖来源的思路。[Unity BoatAttack 的 WaterCommon.hlsl](https://github.com/Unity-Technologies/BoatAttack/blob/master/Packages/com.verasl.water-system/Shaders/WaterCommon.hlsl) 展示了多来源覆盖率、纹理和光照合成。本工程用解析轨道速度、静态碰撞体高度和程序化细节独立实现。

### 阶段 06 补充 · 宏观波浪运动

分支 `stage/06-macro-wave-motion`，基于 a54cd6a。保持材质参数、波浪数量、重力色散关系和白沫生成阈值不变。

- WaterSpectrum 在 Phillips 谱上增加针对有限波数范围的经验风速增益，强风时提高短波占比。正反波按顺风偏好分配同一对波的能量。风速控制波谱，不直接乘到时间上，也没有独立的起浪风速门槛。
- WaterMacroWaves 为水平轨道按 min(1, 1/k) 分配权重，限制短波对网格挤压的贡献。用位移梯度上界的最大特征值限制整体变形。WaterOrbit 在池边平滑收住垂直于池壁的水平分量，保留沿岸和竖直运动。
- WaterSurface 的网格点从 q 移至 x = q + D。坡度用逆转置雅可比变换。白沫历史与满输运的细纹在 q 上采样，岸边高度在 x 上采样。飞溅从 x 发射，回落时反求水滴正下方的网格点，最多算三次波场。白沫和飞溅仍可使用限幅前的入射流速。

Unity GPU 验证使用 10×10 水面、101×101 采样点、风向 (1,1)、波谱强度 0.00125、波数步长 (0.5,0.5)、种子 2。时间 100–110 秒，步长 0.1 秒。各列依次为高度均方根、竖直速度均方根、水平位移均方根和最高波峰，单位为米和米每秒。

| 波谱 | 风速 | 高度 RMS | 竖直速度 RMS | 水平位移 RMS | 最高波峰 |
|---|---:|---:|---:|---:|---:|
| 原版 | 20 | 0.1261 | 0.3161 | 0 | 0.459 |
| 原版 | 100 | 0.1262 | 0.3164 | 0 | 0.460 |
| 新版 | 0 | 0 | 0 | 0 | 0 |
| 新版 | 4 | 0.0499 | 0.1451 | 0.0407 | 0.177 |
| 新版 | 10 | 0.0997 | 0.2641 | 0.0821 | 0.334 |
| 新版 | 20 | 0.1213 | 0.3311 | 0.0984 | 0.419 |
| 新版 | 50 | 0.1520 | 0.4378 | 0.1200 | 0.547 |
| 新版 | 100 | 0.1721 | 0.5142 | 0.1330 | 0.633 |

测试中最小水平雅可比行列式为 0.554，池壁法向位移小于 1e−6 米。另对风速 20 和 100 每隔 0.5 秒复核一次反求高度，与解析波面最大偏差小于 0.000013 米，不含网格三角形插值误差。

适用于当前矩形水面。未提供白沫模拟区域时，顶点着色器按居中、与世界轴对齐的水面估算局部边界。测试时间窗内的峰值不代表永久上限。仍未模拟浅水增陡、破碎、冲岸和反射回浪。

### 阶段 07 · 开阔海面与沙质海床

分支 `stage/07-open-sea` 基于 49d552c。场景与烘焙资源保存在本地。复现时在原测试场景副本中运行 `Tools/Water/Build Open Sea In Current Scene`，再保存场景。工具沿用 Water Surface 的材质副本、反射、飞溅和白沫组件，停用小水面及测试池，在 Assets 下创建 OpenSeaAssets 资源目录，并调整主镜头。调整风速时使用新对象上的 OpenSea 材质。

- OpenSeaMesh 在编辑器生成 1024×1024 米的连续网格，共 263169 个顶点和 524288 个三角形。中心 24×24 米间距为 0.125 米，外侧逐级放宽。在距原点 44–80 米处淡出宏观几何位移，远处保留微观法线和海平线。中心区域固定，不跟随相机。
- 仅开启 Open Sea Grid 时，将相反波向量成对偏转以打散规则波谱的周期重复。渲染与计算着色器使用相同波向，保留各分量的波长和色散。模拟窗口边缘不作为实体池壁。
- 白沫模拟使用中心 40×40 米、256×256 纹素，接近边界时淡出。飞溅采样范围为中心 20×20 米。海床是有起伏的独立不透明网格，使用 URP Lit 与烘焙的沙纹，深度约 1.56–15.68 米。海床参与折射和吸收，未参与浅水动力学。
- Unity 编辑器中检查了主镜头、俯视图、透射率和光程，并验证模拟纹理正常更新。此布局针对中心观景区，尚未实现无限海面或跟随相机移动的分块模拟。

### 阶段 08 · 浅水增陡与破碎白沫

分支 `stage/08-shoaling-breakers` 基于 5c6ccc1。本地场景为 OpenSeaBreakers，主材质为 Breakers。复现时复制阶段 07 的场景和水面材质，将材质副本赋给 Water Surface，然后运行 `Tools/Water/Bake Shallow Water From Seabed`。海底形状或相对位置改变后需要重新烘焙。

- WaterShelfSetup 将 Seabed 三角形投到水面局部 XZ，覆盖中心 64×64 米。每个纹素存储静水深度和两个水平偏导。当前 256×256 个采样没有缺口，最浅约 1.55 米。网格和材质以单位缩放为准。
- WaterShoaling.hlsl 按位移后的水平位置读取水深。浅于 3.5 米时平滑增加波高，用含二次项的形状函数收尖波峰，并根据峰高与水深的比值限制过高的波峰。水面坡度和竖直速度同步修正。Debug View 15 显示浅水权重，16 显示破碎倾向，12 可单独看浪尖白沫历史。Shoaling Strength 设为 0 可回到第七阶段的计算。
- 通过沿流向坡度与上升速度筛选波峰，离开浪尖后加快白沫衰减。飞溅沿用原高度门槛和升高上限，破碎倾向只增强临界浪尖的喷溅强度。没有额外风速门槛。
- 这是局部波形与破碎外观近似。传播仍按原色散关系计算，未求解变水深传播、翻卷、冲滩和回流。白沫与飞溅仍在阶段 07 的固定窗口内模拟。

#### Unity GPU 测试

风向 (1,1)，风速 100，波谱强度 0.00125，种子 2。在 40×40 米的 256×256 网格上，以 30 Hz 更新，预热 28 步，在 100.0–102.9 秒间每 0.1 秒统计一次。水深不超过 2.3 米的采样中，最高波峰从 0.6313 米升至 0.7492 米，沿流向坡度 RMS 从 0.1439 升至 0.1693。水深至少 3.5 米的采样中，最高波峰均为 0.6752 米。

用高度至少 0.26 米且沿流向坡度绝对值小于 0.20 标记浪尖附近的样本。浅水区红通道白沫总量中，这些样本的占比从 24.5% 升至 55.3%，全浅水区白沫通道均值从 0.05887 降至 0.02436。该统计量反映模拟缓存，不等同于最终像素覆盖率。

独立测试飞溅 120 步（100 秒开始，30 Hz）。风速 0、4、4.5、5、20、100 的出生数分别为 0、0、0、10、623、1410。风速 5 时最低出生点扣除水滴半径后约 0.2615 米。

### 阶段 08 补充 · 贴水视角浪花

- 开阔海面的 40×40 米白沫窗口和 20×20 米飞溅窗口随视点移动，沿镜头朝向预留窗口边长的 22%。窗口中心按网格对齐并限制在原点周围的完整波形区内。设有固定岸线碰撞体时，白沫窗口仍与烘焙岸线对齐。
- 白沫按新旧窗口原点差回采历史。飞溅使用环形索引保留重叠探针的位置和冷却时间。Scene View 和 Game View 各用一套状态，同类多相机仍共享状态。每套最多 3072 个水滴。
- 抬升、凸起且受压的波峰前沿开始积累白沫。贴水角度对已有浪尖白沫补偿覆盖率，飞溅水片沿浪尖展开。保留 0.26 米起溅高度与原始速度上限。

#### 贴水视角复测

场景 OpenSeaBreakers，镜头位于 (3.04, 1.33, 20.85)，俯角约 5.9°。飞溅窗口的 Z 范围从 [−10, 10] 移到 [6.25, 26.25]，白沫窗口从 [−20, 20] 移到 [−7.66, 32.34]。

沿用上面的风向、波谱强度、种子和 120 步测试，在新飞溅窗口内，风速 0、4、4.5、5、20、100 的出生数分别为 0、0、0、0、338、1056。最低出生点扣除半径后约 0.26005 米。出生数受采样位置与时间影响，不能用来推断固定风速门槛。

飞溅窗口沿 X、Z 各移动一格，重叠区 225 个探针的位置全部保持不变。白沫窗口移动 (+1, −1) 个纹素，在无流动、零时间步下，历史标记由 (128, 128) 移到 (127, 129)，原位置的白沫值归零。

### 阶段 08 补充 · 惯性破碎浪

分支 `stage/08-inertial-crest-breaks` 基于 `7d8cc2f`。沿用 OpenSeaBreakers、Breakers 材质和已烘焙海床。无需修改场景、重新烘焙或调整材质。飞溅须启用 Water Crest Spray，白沫反馈还需要 Water Foam 和大于零的 Crest Foam Strength。

#### 运动与反馈

- `WaterCrestShape.hlsl` 根据原始波高、谱分量的局部压缩与上升速度修正高浪的前后坡。对同一表达式求空间和时间偏导，顶点、白沫和飞溅碰撞共用修正后的波面。保留宏观波谱、频率、随机种子与微波参数。
- `WaterBreaking.hlsl` 用水平位移雅可比行列式、波峰凸起程度、压缩及近期抬升速度筛选强浪。原来的水平应变限制仍生效，不要求网格发生翻折。保留逐点最低浪高检查，无独立风速门槛。
- `WaterCrestSpray.compute` 从局部高峰沿浪脊两侧错时释放水片，延迟期间发射点顺水移动，每个位置重新检查波面。顶端继承水平运动和部分抬升速度，根部采样动态海面。水滴受重力和阻力作用，回落时记录网格坐标、撞击权重和时间。
- `WaterSpray.shader` 连接相邻水滴形成弯曲水片，逐步撕开并转成细雾。飞沫细节与主水滴共享运动和碰撞。每个视图保留 3072 个水滴槽位，每槽由 12 增至 24 个绘制顶点。此效果属于解析波面上的视觉近似，未求解体积翻卷、质量守恒或水花对宏观波谱的反作用。
- `WaterFoam.compute` 的 CollectImpacts 将新落点写入 3×3 邻域，同一位置的事件累加后由 UpdateFoam 一次性消费，超过 0.25 秒的旧事件丢弃。运行时无需 CPU 回读。游戏和场景各自保存冲击记录。

#### Unity 验证

风向 (1,1)，波谱强度 0.00125，种子 2。飞溅窗口左下角 (−7.5, 6.25)，边长 20 米，模拟从 100 秒开始，共 4 秒。强飞溅统计使用单滴 burst > 0.5，数量按新生水滴计。

| 风速 | 更新频率 | 新生水滴 | 强飞溅水滴 | 回落记录 | 最大初始竖直速度 |
|---|---|---|---|---|---|
| 0、4、4.5、5 | 30 Hz | 0 | 0 | 0 | — |
| 20 | 30 Hz | 358 | 45 | 138 | 1.26 m/s |
| 100 | 20 Hz | 991 | 455 | 609 | 1.55 m/s |
| 100 | 30 Hz | 1065 | 488 | 637 | 1.55 m/s |
| 100 | 60 Hz | 1142 | 514 | 697 | 1.55 m/s |

回落记录还包括 burst 在 0.05 至 0.5 的水滴。风速 100、30 Hz 时，488 个强飞溅水滴中没有触及 1.65 m/s 上限的样本，最大离开出生点的竖直升高约 0.107 米。采样时刻影响临界触发，跨帧率结果仍有差异。目标硬件 GPU 毫秒开销尚未测量。

将飞溅窗口移回原点，30 Hz 下风速 4.5、5、5.5 分别产生 0、10、27 个水滴，均未形成强水片。风速 5 的最低起点扣除半径后约 0.26083 米。无风测试中给同一纹素写入两个权重 0.5 的落点和一个过期事件，合并权重为 1，下一步新增权重为 0，白沫红通道读数从约 0.57 降至 0.46。

### 09.1 · 连续海床与沙滩地形

分支 `stage/09-1-beach-terrain`，基于 `9e7b889`。打开已保存的 OpenSeaBreakers 单场景，运行 `Tools/Water/Create Beach Scene Copy`。工具在 Assets/Scenes 生成独立场景，在 Assets/BeachAssets 生成沙地网格、沙纹、材质和水深贴图。重名时使用新路径。场景和烘焙产物沿用本地保存方式。

- BeachProfile 保留离岸深处的海床，将近岸连续抬升到陆地。局部 +Z 向岸，静水岸线约在 Z=6 米，两侧沿 X 起伏。后续沿海岸布置道路时可用 Z=22 米附近作为陆侧参考。
- WaterShelfSetup 在中心 64×64 米烘焙 256×256 RGBAHalf 贴图。R 是静水深度，正值在水下，负值在陆地，GB 是 XZ 方向深度偏导。此图未存储岸线距离。修改地形后重新烘焙。
- WaterShoaling 将浅水增陡权重在最后 0.65 米水深内平滑降至零，同步修正导数。保留原有入射波与折射。此阶段未模拟真实冲滩、回流、湿沙或沿岸传播。
- Unity 6000.5.6f1 实测水深范围 −2.104 至 5.859 米，每列均有一次静水面交点，无缺失采样。

### 09.2 近岸传播

- 打开已保存的 09.1 Beach 场景，执行 Tools/Water/Create Shallow Propagation Copy，生成独立场景和材质。用材质 _PropagationStrength 在 0 与 1 之间对比。海床变化后以 1 重新烘焙。
- 固定入射角频率，按静水深求解 k tanh(kh) = k0。沿局部 +Z 积分三个波数的额外相位路径，供水面、泡沫和飞溅共用。适合当前直岸，斜入射使用近似权重，未模拟冲滩及回流。
- 读取生成场景的两张烘焙贴图，路径值均有限，水深 ≥3.5 米时额外路径为零。中心列 X=0.125 米，正向入射 k0=0.5 rad/m 的单一分量从 Z=−11.875 到 4.125 米的计算时间约为 5.56 秒，关闭时约 3.61 秒。

### 09.3 近岸破碎

- 沿用 BeachPropagation 和独立材质，保持 Shallow Propagation 和 Shoaling Strength 为 1。Surf Breaking 默认为 1，设为 0 可对照 09.2。未启用浅水传播的旧材质不会增加此效果。
- WaterShoaling 以限高前的峰高与静水深度之比 0.26–0.46 平滑开启浪尖前倾，依据入射垂直速度抬升前沿、压低后侧，同步求导。新增高度修正不超过 0.065 个物体空间单位。水深 ≤0.12 或 ≥3.5 时关闭。
- 向浅水运动且凸起、受压的浪头可以向岸输送白沫，飞溅保留实际浪高与上升历史限制，不设独立风速门槛。高度场不能表现真正翻卷的空腔，冲滩和回流仍待后续处理。
- Unity 6000.5.6f1 在临时副本中用 256×256 网格、0.125 米间距，分别在 100–105.5 秒每隔 0.5 秒采样。开关两组的最大高度差约 0.060 米，关闭时新增破碎权重为零。

### 09.4 冲滩与回流

- 在已保存的 BeachPropagation 场景运行 Tools/Water/Create Swash Copy。WaterSwash 统一推进场景与游戏相机共用的物体空间水层，禁用组件可对照旧效果。
- 仅适用于当前 64 米、256² 水深图和 +Z 海岸。256×96 网格覆盖 X ±32 米，Z −6 到 18 米。0.25 米网格、1/72 秒固定步长，每次最多 8 步，超时跳步，停顿超过 0.6 秒恢复静水。侧边与远处回到原波形。
- 采用静水重构和局部 Lax–Friedrichs 通量。入射带由宏观波驱动，滩面通过重力与阻力自然回流，速度限制 2.8 m/s。薄水层输运独立泡沫，喷溅在水层控制区停止发射。开边界、限速与干湿阈值用于视觉稳定，不保证全域严格守恒。

### 09.5 退水湿润痕迹

- 退水后保留水层的缓慢记忆，用于降低岸线颜色和保留残余泡沫。湿润权重只作用于水线附近，干沙和深水均为零。
- 当前实现把湿润痕迹作为水面材质的视觉层，尚未改写 Seabed 的 URP Lit 材质。这避免给海底材质引入第二套光照模型，后续可按场景需要扩展为独立湿沙材质。

### 10.1 湿沙法线与冲刷沉积

- WaterWetSand.shader 作为独立海底材质读取冲滩水层。湿润区域降低漫反射颜色并提高湿沙高光。
- WaterSwash.compute 新增独立 RFloat 沉积历史。流速较高、浅水且靠近岸线时累积沉积，按固定速率缓慢衰减，和泡沫历史分离。
- 湿沙片元着色器用沉积纹理的中心差分生成 XZ 法线扰动，并叠加低幅度沙粒细节。沉积量同时调制颜色和局部高光。
- Unity MCP 验证通过。湿沙 Shader 导入成功，C# 编译成功，Console 无错误或警告，BeachSwash 场景实际画面可见湿润边界和细节纹理。

### 10.2 湿沙细节完善

- 沉积累积加入低频方向性条带和单元噪声，避免多次冲刷只产生均匀色块。
- 湿沙法线由沉积中心差分、两组交叉沙纹和微小颗粒扰动共同构成。沉积越明显，法线细节越强。
- 新增 Sediment Normal Strength 和 Sand Ripple Strength，默认分别为 1 和 0.35。

### 10.3 湿润范围扩散与干燥过渡

- `WaterSwash.compute` 新增独立湿润度 RFloat 历史场。湿润度沿当前水流方向输运，并通过四邻域扩散到相邻浅滩像素。
- 湿润度在有水覆盖时补充，在无水覆盖时蒸发衰减。可湿润范围限制在静水深度约 −0.30 到 0.08 米的岸线附近，避免整块陆地变湿。
- 湿沙材质使用湿润度历史，而不是只读取当前水厚度。水退后颜色、高光和沉积颜色会连续过渡到干燥状态。
- Unity MCP 重新导入后编译成功，Console 没有错误或警告，并在 BeachSwash 场景中观察到连续湿润边界。

### 11.1 岸线过渡层

- 新增 `CoastDepthMask`，根据静水深度连续计算浅水岸线权重。
- 水面边缘透明度会同时参考水层厚度和岸线权重，浅水薄层逐渐淡出，避免水面和湿沙形成硬切线。
- 浅水颜色和岸线泡沫的过渡使用同一套权重。新增 `Shore Transition Strength`，默认值为 0.75。

### 11.2 水下沙色与湿润边界

- 海床补齐 URP 深度、法线和投影通道，沉积历史绑定到 Seabed，材质参数不再每帧被覆盖。通过物体空间坐标和边界淡出限制湿润范围。
- 水面从不透明颜色读取实际沙色，移除对反射和高光的重复染色。旧场景不启用冲滩时不使用岸线遮罩。

### 11.3 岸线泡沫输运

- 使用限速和入射修正后的流向回溯泡沫。退水时降低消散速度，岸上以两次错相采样平滑移动泡孔。调试模式 13 显示混合后的岸边泡沫场，14 显示覆盖率。

### 11.4 Shallow optics

Limit refraction and optical path by swash thickness. Visibility scale divides RGB extinction. 11.1–11.4 are shoreline extensions. The original roadmap is resumed below.

### 10 underwater caustics

Screen-space receiver, world-space animated folds, light projection, depth and footprint fade. Requires opaque and depth textures. Procedural approximation, no ray tracing.

### 11 crest scattering

Debug 17 caustics, 18 crest light. Approximate single scattering with a variance-normalized crest, estimated thickness, RGB attenuation and forward lobe. Composed under foam and reflection.

### 12 dynamic contact wakes

WaterInteraction on the surface accepts collider sources or Emit(worldPoint,strength). Horizontal mean level, 12 events, two seconds, analytic slope only. No buoyancy or collision solver.

### 13 adaptive ocean

Open BeachSwash and run Tools/Water/Create Ocean Showcase Copy. In Play mode use the unit-scale horizontal ocean with 513/257/129 grids. Camera-relative sampling, fixed world wave coordinates, finite local shore. Assign moving colliders to WaterInteraction.sources.

### 14 performance and visual audit

Unity 6.5 / URP, RTX 4060 Laptop. Skip full spectrum beyond the flat horizon, branch offshore swash forcing, attenuate subpixel sand detail. Final material defaults _CrestLightScale 0.42 and _CausticScale 0.38.

- Isolated BeachPropagation → BeachSwash → OceanShowcase, 960×540, camera (-6,4,10), Euler (27,142,0). Temporary fixed simulation clock at 30 Hz starting at 100 s. Warm 60 frames then capture 120. Camera.Render + synchronous ReadPixels excluding PNG. Median / p95 7.76 / 9.25 ms vs 11.1 7.42 / 8.49 ms. Includes new features and changed depth path, no isolated GPU speedup claim.
- Probe 256×96 swash every 30 frames. Finite, height in [0,4], foam in [0,1], forward and return flows detected. Debug 17/18 isolate lighting.
- Editor batch invoked runtime callbacks directly. Sphere contact, movement by 1 m and lift by 5 m produced 1, 2, 2 active pulses. At 0.5 s the pulse changed 4207 normal-view pixels. At (900,h,-900), h=5/32/80, measured 263169/66049/16641 vertices. No long-duration Player, mobile, multi-camera or floating-origin validation.
- Generated scenes stay local. Use Tools/Water/Create Ocean Showcase Copy on a saved BeachSwash scene. Assign sources to WaterInteraction for Play mode. LOD and contact components run in Play mode only.
