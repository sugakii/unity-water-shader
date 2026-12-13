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

阶段 05 已实现岸边接触泡沫与波高门槛控制的浪尖白沫，对应分支 stage/05-shore-crest-foam。

- Appearance/WaterDepth.hlsl 统一深度采样、世界坐标重建与接触距离。折射和泡沫共同依赖它，泡沫不依赖折射模块。
- Appearance/WaterFoam.hlsl 负责泡沫分布、程序化气泡孔洞、斑块聚散和预乘颜色合成。
- WaterColorTypes.hlsl 的 WaterFoamParameters 保存材质输入，WaterFoamSurface 接收形状层的原始数据。
- WaterMacroWaves.hlsl 提供负高度拉普拉斯与其方差。已有宏观高度、坡度、输运逻辑保持原公式，旧接口保留兼容重载。
- WaterAppearance.hlsl 负责协调深度、折射和泡沫模块，WaterSurface.shader 只组装输入与传递数据。

浪尖白沫使用宏观波浪瞬时位移作为必要门槛。位移沿物体局部 Y 轴换算为世界空间单位，相对平均水面衡量，移动整个水面不会改变触发条件。默认 Minimum Crest Height Above Mean 为 0.2，Crest Height Transition 为 0.12。低于或等于高度门槛时浪尖覆盖为零，超过后平滑增强。

没有独立风速门槛。风速继续通过 Phillips 波谱影响各模态振幅，多个模态相干叠加后的局部波高决定是否达到生成条件。相同风速下，波峰可以在不同时间跨越门槛。

为定位波顶，再乘以归一化的负拉普拉斯条件。单波 h=A*sin(phase) 的负拉普拉斯为 k*k*h，各波累加。对应 RMS 参考量由 0.5*sum((A*k*k)^2) 估计，默认曲率代理门槛为 0.65。它是小坡度高度场的波顶形态代理，没有计算真实破碎波判据。

岸边泡沫独立使用未折射的屏幕深度，按水面点到背景点的距离衰减，默认接触距离 0.6、强度 0.9。无背景深度时不生成岸边泡沫。该距离是当前视线下的屏幕空间接触距离，斜视与垂直俯视时覆盖宽度可能不同，竖直池壁的背面和屏幕外几何无法由此重建。

泡沫图案使用整数格点随机值生成蜂窝孔洞，叠加两个低频值噪声场控制局部斑块。时间只驱动平流与连续混合，不会每帧更换随机种子。图案沿用宏观输运坐标，并增加可调漂移。远距离孔洞会趋向平均覆盖，以减弱采样闪烁。风向仅影响漂移方向，不作为生成门槛。

泡沫覆盖用于替换对应比例的水体反射与透射，并向不透明漫反射过渡，避免把白沫无条件加亮到原高光上。关闭两种 Foam Strength 后恢复第四阶段外观。Debug View 12 显示最终泡沫覆盖，13 显示岸边生成条件，14 显示浪尖生成条件，条件视图不包含气泡图案。

阶段 05 在 Unity MCP 中通过 Shader 编译与 13 组 HDR 渲染检查，包括实际第四阶段源码回归、关闭泡沫、时间 100000、零 / 负岸边宽度、零波高过渡、零图案尺度、零风向、关闭折射、零宏观频谱、极高波高门槛、零曲率门槛及正交相机。关闭泡沫时相对第四阶段的 HDR RGB 最大误差为零。

专项验证使用真实 Phillips 参数，风速 9.5、波谱强度 0.00125、随机种子 2、波高门槛 0.2。9.5 低于此前讨论的风速参照值 10，但代码中没有该风速判断。同一采样位置在 0.5 秒时高度约 0.09739，最终白沫覆盖为零；1 秒时高度约 0.21198，最终覆盖约 0.001079；1.5 秒时高度降至 0.07926，覆盖归零。该弱覆盖符合刚超过波高门槛时的平滑过渡。检查了 47495 个未达到波高门槛的采样值，没有发现浪尖白沫。风速 20 但宏观频谱为零时，浪尖白沫也为零。

另外通过 500 组宏观负拉普拉斯有限差分检查，最大绝对误差约 7.84e-7，以及 10000 组低于波高阈值的零覆盖检查。完成 32 帧连续画面检查，岸边条带与浪尖生成条件均随宏观波运动变化。

本阶段只实现表面白沫，没有飞溅水滴、真实破碎波或泡沫历史缓存。泡沫不会在生成条件消失后保留独立的输运寿命。临时遮挡物也可能形成屏幕空间接触泡沫，但没有加入物体碰撞、入水响应等交互逻辑。极端镜头和 GPU 耗时仍需后续验证。Presets/FoamStage05.json 保存本轮参数。

共享深度重建参考 Unity URP 文档。
https://docs.unity.cn/Manual/urp/writing-shaders-urp-reconstruct-world-position.html

后续阶段推进非交互水花、阳光碎闪及性能评估。外部物体入水、碰撞、浮力与交互波纹仍留到下一轮。
