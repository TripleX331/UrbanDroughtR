# UrbanDroughtR

**城市气象干旱时空分析工具包（R）**

从站点 CSV / NetCDF 月降水数据出发，完成缺测处理、按日历月 Gamma 拟合的多尺度 SPI、干旱频率与事件统计、Mann-Kendall / Sen / Pettitt 检验、城市与周边区域对比，并输出统一风格的 300 dpi PNG 与矢量 PDF 图件。

> **在线 Shiny 应用**：[打开 UrbanDroughtR](https://01a2b25a-5639-c029-33f0-8551156b49a9.share.connect.posit.cloud/)
>
> **完整项目报告（30 页）**：[Word 版](docs/UrbanDroughtR_项目报告.docx) ｜ [PDF 版](docs/UrbanDroughtR_项目报告.pdf)
>
> **演示数据说明**：仓库中的 `data/raw/*` 是为演示流程生成的**合成数据**，不是真实观测。`CITY_01` 等站点、`Demo City` 边界和网格场均为模拟结果。用于论文或报告时，请替换为真实数据并重新运行。

---

## 1. 功能完成情况

| 模块 | 已实现内容 | 主要文件 |
|---|---|---|
| 数据读取 | 站点月降水 CSV；规则经纬度月降水 NetCDF；站点列名标准化；城市边界 CSV | `R/read_data.R` |
| 数据清洗 | 缺测/异常值转 NA、负值处理、单位换算、重复记录合并、补齐月序列、质量控制表 | `R/clean_data.R`、`R/utils.R` |
| 城市范围处理 | 城市边界多边形、点面判断、裁剪网格、城市/周边分区 | `R/city_mask.R` |
| 干旱指数 | 多时间尺度 SPI-3/6/12；Gamma 分布按日历月拟合；零降水概率校正；参考期校准 | `R/calc_spi.R` |
| 干旱统计 | 干旱等级频率、SPI≤-1 频率、年干旱月份、连续干旱事件（历时/强度/峰值） | `R/drought_stats.R` |
| 趋势与突变 | Mann-Kendall、Sen 斜率、Pettitt 突变点；支持分组/格点批量计算 | `R/trend_test.R` |
| 城市对比 | 年尺度配对比较（配对 t 检验、配对 Wilcoxon 检验）；网格城市/周边对比 | `R/compare_zones.R` |
| 可视化 | SPI 时间序列、干旱等级柱状图、空间分布图、趋势空间图、城市-周边对比图 | `R/plot_ts.R`、`R/plot_map.R` |
| 示例工程 | 一键运行、合成数据生成、Shiny 浏览界面、测试 | `run_demo.R`、`scripts/`、`app.R`、`tests/` |

**加分项完成情况**：函数化封装 ✅；`testthat` 单元测试（7 个测试文件、121 项断言）✅；Shiny 轻量界面 ✅；`renv` 暂未初始化（见第 9 节）。

---

## 2. 项目结构

```text
UrbanDroughtR/
├── app.R                               # 可选 Shiny 浏览器
├── run_demo.R                           # 一键运行站点 + 格点演示
├── manifest.json                        # Shiny 部署依赖清单
├── UrbanDroughtR.Rproj
├── README.md
├── R/
│   ├── load_all.R                      # 加载 dplyr/ggplot2 并 source 全部函数
│   ├── utils.R                         # 分类、配色、主题、单位、几何、工具
│   ├── read_data.R                     # CSV / NetCDF / 城市边界读取
│   ├── clean_data.R                    # 清洗、补齐、QC
│   ├── city_mask.R                     # 城市范围裁剪与分区
│   ├── calc_spi.R                      # Gamma 拟合与多尺度 SPI
│   ├── drought_stats.R                 # 频率、年统计、干旱事件
│   ├── trend_test.R                    # MK、Sen、Pettitt、年聚合
│   ├── compare_zones.R                 # 城市与周边区域比较
│   ├── plot_ts.R                       # 时间序列与频率图
│   └── plot_map.R                      # 空间分布与趋势图
├── data/
│   ├── raw/
│   │   ├── stations_monthly_demo.csv   # 4 站 × 30 年合成月降水
│   │   ├── demo_grid_monthly.nc        # 41 × 41 格点 × 30 年合成月降水
│   │   └── demo_city_boundary.csv      # 合成城市边界
│   └── processed/                      # 清洗后的站点/SPI/格点 SPI（RDS/CSV）
├── scripts/
│   ├── generate_demo_data.R             # 复现合成演示数据
│   ├── make_workflow_diagram.py         # 报告技术路线图
│   ├── build_project_report.py          # 生成 Word 项目报告
│   └── deploy_connectcloud.R            # 重新部署 Shiny 应用
├── docs/
│   ├── UrbanDroughtR_项目报告.docx      # 完整项目报告（Word）
│   ├── UrbanDroughtR_项目报告.pdf       # 完整项目报告（PDF）
│   └── assets/                          # 报告图表与目录页码映射
├── output/
│   ├── figures/                        # 7 组 PNG（300 dpi）+ PDF
│   └── tables/                         # 统计表、趋势表、QC、session info
└── tests/
    ├── testthat.R
    └── testthat/                       # 7 个测试文件
```

---

## 3. 快速开始

### 3.1 依赖

- R ≥ 4.1（建议 R ≥ 4.3）
- 必需：`dplyr`、`ggplot2`、`ncdf4`、`testthat`
- 可选：`shiny`（运行 `app.R` 时）

```r
install.packages(c("dplyr", "ggplot2", "ncdf4", "testthat", "shiny"))
```

如果只做站点 CSV 分析，可以暂时不安装 `ncdf4`；格点演示和 NetCDF 测试需要它。

### 3.2 运行演示

在 `UrbanDroughtR` 项目根目录（或打开 `UrbanDroughtR.Rproj`）执行：

```r
source("run_demo.R")
```

演示流程会：

1. 读取并清洗 4 个站点；
2. 计算 SPI-3/6/12、干旱等级频率和干旱事件；
3. 运行 Mann-Kendall、Sen 和 Pettitt 检验；
4. 读取 NetCDF 网格，按城市范围裁剪并标注城市/周边；
5. 计算网格 SPI-12、年降水与 SPI 趋势；
6. 生成全部图件和表格。

完整输出已经随项目提供；重复运行会覆盖它们。也可以先重新生成合成数据：

```r
source("scripts/generate_demo_data.R")
source("run_demo.R")
```

### 3.3 运行测试

```bash
Rscript tests/testthat.R
```

当前 7 个测试文件、121 项断言全部通过，覆盖清洗、单位换算、Gamma 拟合、多尺度 SPI、MK/Sen/Pettitt、干旱频率/事件、城市掩膜、NetCDF 读取和图形构建。

### 3.4 启动 Shiny 浏览器

```r
shiny::runApp(".")
```

界面支持选择站点、SPI 时间尺度（3/6/12 个月）、图形样式，并显示等级频率表和当前 SPI 的 CSV 下载。

### 3.5 在线应用与重新部署

公开应用地址：[https://01a2b25a-5639-c029-33f0-8551156b49a9.share.connect.posit.cloud/](https://01a2b25a-5639-c029-33f0-8551156b49a9.share.connect.posit.cloud/)

应用已部署到 Posit Connect Cloud，当前为手动发布。本机授权过一次 Connect Cloud 账号后，可在项目根目录重新部署：

```powershell
Rscript scripts/deploy_connectcloud.R
```

首次部署或更换机器时，先运行 `rsconnect::connectCloudUser()` 完成浏览器授权。

---

## 4. 数据格式

### 4.1 站点 CSV

标准列名（常见别名会自动标准化）：

| 列 | 说明 |
|---|---|
| `station` | 站点 ID，也支持 `station_id`、`site`、`stn` |
| `date` | 月份日期；也支持 `year` + `month` 组合 |
| `precip` | 月降水量，默认单位 mm；也支持 `precipitation`、`prcp`、`rain`、`pr` |
| `lon`, `lat` | 站点经纬度（用于城市分区和空间输出） |
| `site_type` | 可选的站点类型（urban/suburban/rural） |
| `zone` 等 | 其他站点级元数据会保留 |

处理规则：

- `NA`、空字符串、`-999`、`-999.9`、`-9999`、`9999`、`32700`、负值都会转成 `NA`；
- 重复的站点-月份记录默认取降水均值并提示；
- 缺失月份按站点首末日期补成 `NA`，保证滚动窗口不会错位；
- 默认单位为 mm；`clean_monthly(precip_unit = "cm")` 可转换 cm、m、inch；如果给的是月通量（如 mm/day、kg m-2 s-1），需要提供月度日期以换算为 mm/month；
- 站点级元数据（经纬度、`site_type`、`city_zone` 等）会随清洗结果保留。

### 4.2 NetCDF 网格

`read_nc_precip()` 面向**规则经纬度网格的月降水**：

- 变量名可为 `precip`、`precipitation`、`pr`、`prcp`、`prec`、`rain`、`rainfall`、`tp`；如果变量名不标准，会尝试根据 `standard_name` / `long_name` 中包含 `precip` 或 `rain` 的变量识别；
- 维度需包含经度、纬度、时间，支持 `lon/lat/time` 常见命名和单位（`degrees_east`、`degrees_north`、`since`）；
- 时间支持 CF 风格 `days/hours/minutes/seconds/weeks/months/years since ...`；
- 支持原生单位换算：mm、cm、m、inch、kg m-2、mm/day、mm/s、kg m-2 s-1 等；
- 多余的维度仅当长度为 1 时允许；不支持非规则网格、曲线网格或超过三个非退化维度的变量；
- 当前实现会先把变量读入内存，再按 `bbox` / `lon_range` / `lat_range` 裁剪。**非常大的 NetCDF 建议先在外部按区域/时间裁剪，或后续改用 `terra` 的延迟读取**；
- 输出的长表包含 `station`（自动生成的格点 ID，如 `G00001`）、`lon`、`lat`、`date`、`precip`。

示例：

```r
source("R/load_all.R")

city <- list(
  name = "My City",
  lon = 117, lat = 32,
  bbox = c(115.8, 118.2, 30.8, 33.2),
  boundary = read_city_boundary("data/raw/demo_city_boundary.csv")
)

grid <- read_nc_precip(
  "data/raw/demo_grid_monthly.nc",
  bbox = city$bbox
)
grid <- clean_monthly(grid, verbose = FALSE)
grid <- add_city_zone(grid, city)
spi_grid <- calc_spi(grid, scales = 12)
```

### 4.3 城市配置

城市对象是一个普通 R 列表，最少需要能够确定范围并区分城市：

```r
city <- list(
  name = "My City",
  lon = 117, lat = 32,
  bbox = c(lon_min, lon_max, lat_min, lat_max),
  boundary = read_city_boundary("path/to/boundary.csv")
)
```

- 有 `boundary` 时：多边形内为 `urban`，外部为 `surrounding`；`add_city_zone()` 会同时计算到市中心的距离；
- 没有边界时：可提供 `urban_radius_km`，按到 `city$lon/city$lat` 的距离划分；
- `bbox` 用于裁剪网格；没有 `bbox` 时可由边界或 `study_radius_km` 推导；
- 城市边界 CSV 需要 `lon`、`lat` 两列，至少 3 个顶点，首尾不闭合时会自动补齐。

---

## 5. 方法说明

### 5.1 SPI

对每个站点 / 网格单元、每个时间尺度 \(k\)：

1. 计算 \(k\) 个月滚动降水总量；**窗口必须完整**，前 \(k-1\) 个月和含缺测的窗口记为 `NA`；
2. 默认按日历月分别拟合 Gamma 分布（`by_month = TRUE`），避免季节循环污染分布拟合；
3. 使用极大似然估计形状和速率参数，失败时回退到矩估计（`method = "mom"` 或 MLE 失败时）；
4. 对零降水使用零概率校正：

\[
H(x) = p_0 + (1-p_0) F_\Gamma(x), \quad SPI = \Phi^{-1}(H(x))
\]

其中 \(p_0\) 为拟合期零降水比例，`pgamma` 只对正降水拟合；概率截断到 \([10^{-6}, 1-10^{-6}]\) 后再做正态分位数变换；
5. 支持 `calibration = c(start, end)` 固定参考期：分布只用参考期估计，但 SPI 对全部时段计算。默认使用全部时段；
6. 默认每个日历月至少 10 个有效观测、至少 4 个非零值；业务分析建议使用 20–30 年以上资料。

分级阈值（`spi_category()`）：

| SPI | 等级（英文输出） |
|---|---|
| ≤ -2.0 | Extreme drought |
| (-2.0, -1.5] | Severe drought |
| (-1.5, -1.0] | Moderate drought |
| (-1.0, -0.5] | Mild drought |
| (-0.5, 0.5) | Near normal |
| [0.5, 1.0) | Mild wet |
| [1.0, 1.5) | Moderate wet |
| [1.5, 2.0) | Severe wet |
| ≥ 2.0 | Extreme wet |

“干旱月份”默认阈值是 `SPI <= -1`（中度及以上干旱），可通过 `threshold` 修改。

### 5.2 年聚合

为避免月尺度季节性和强自相关带来的虚假显著性：

- SPI 趋势/突变检验使用**年均 SPI**；一年内至少 6 个月有值才纳入年序列；
- 降水趋势使用**年降水总量**；要求 12 个月完整。

这仍不能完全消除年际自相关，正式发表时建议补充预白化或块自举检验。

### 5.3 Mann-Kendall、Sen 和 Pettitt

- Mann-Kendall：标准 S 统计量、结值（ties）方差修正、连续性校正、双侧 p 值和 Kendall tau；
- Sen 斜率：所有点对斜率的中位数，单位为“每年”；
- Pettitt 突变检验：秩统计量 \(U_t\)、\(K=\max|U_t|\)、近似 p 值 \(2\exp[-6K^2/(n^3+n^2)]\)；`change_time` 为变化前最后一个年份（例如 `2007` 表示 2007/2008 之间出现突变）。

### 5.4 城市与周边比较

`compare_zones()` 对两个区域的年序列做**按年份配对**的差值检验：

- 配对 t 检验（均值差及置信区间）；
- 配对 Wilcoxon 符号秩检验（稳健性检查）。

本演示中静态城市降水差异用**年降水**比较。需要特别注意：**局地 SPI 会在每个位置/日历月单独标准化，长期均值接近 0 是方法本身的必然结果**，因此不能用“城市年均 SPI 的长期均值”来判断城市是否更干（本演示中该检验 p≈0.99，正是这一性质）。如果要比较城市与周边的绝对干旱发生频率，建议使用共同的区域参考分布、降水百分位阈值或原始降水指标，并在论文中明确说明参考期。

---

## 6. 演示结果

演示数据：4 个站点，1991–2020 年共 360 个月；3 个站点各 1 个缺测月；原始数据中人为加入 1 条重复记录和 2 个 `-9999`。网格为 41 × 41 = 1681 个单元、360 个月；其中 64 个城市单元、1617 个周边单元，缺测约 0.08%–0.10%。

> 为控制演示运行时间，格点只计算 SPI-12；`calc_spi(grid, scales = c(3, 6, 12))` 可直接扩展到多尺度格点 SPI。

### 6.1 数据质量

- 站点清洗后均为 360 个月，缺测站点各 1 个月；重复记录已合并；
- 网格清洗后仍为 1681 个单元，城市单元 64 个、周边单元 1617 个。

### 6.2 主要结果

- `RURAL_02` 的 SPI-12 呈显著下降趋势（Sen 斜率约 -0.076/年，p = 0.00063），Pettitt 检测到 2007 年附近突变（p = 0.00097），对应模拟数据在 2008 年设置的水平下降；
- `SUBURB_01` 的 SPI-12 和 SPI-6 也呈显著下降趋势（p = 0.019 和 0.030）；
- `CITY_01` 站点尺度的 SPI-12 趋势不显著（p = 0.61），但网格尺度上城市单元的平均 Sen 斜率约为 -0.057/年，92.2% 的城市单元在 p < 0.05 水平显著；周边单元平均约 -0.029/年，34.9% 显著；
- 城市年降水量均值约 1145 mm，周边约 1362 mm，差值约 -217 mm；配对 t 检验 p < 0.001，配对 Wilcoxon p = 1.8×10⁻⁶；
- 2019-12 是记录中城市平均 SPI-12 最低的月份，映射图中城市均值 -1.92，周边 -1.81；
- 年均 SPI 的城市/周边比较 p≈0.99，说明局地 SPI 已消去长期平均降水差异。

### 6.3 图件

所有图件同时输出 300 dpi PNG 和 PDF。统一使用 `theme_urd()`、干旱等级色 `URD_CATEGORY_COLORS`、`save_figure()`。

#### 图 1：SPI 时间序列（城市站，多尺度）

![SPI time series at urban station](output/figures/fig1_spi_timeseries_city.png)

#### 图 2：四个站点的 SPI-12 对比

![SPI-12 at all stations](output/figures/fig2_spi12_stations.png)

#### 图 3：SPI 等级频率柱状图

![SPI category frequency](output/figures/fig3_drought_frequency_spi12.png)

#### 图 4：年平均降水量空间分布

![Mean annual precipitation map](output/figures/fig4_mean_precip_map.png)

#### 图 5：2019-12 SPI-12 空间分布

![SPI-12 drought map](output/figures/fig5_spi12_drought_map.png)

#### 图 6：年平均 SPI-12 的 Sen 趋势空间图

![SPI-12 trend map](output/figures/fig6_spi12_trend_map.png)

#### 图 7：城市与周边年降水对比

![Urban vs surrounding precipitation](output/figures/fig7_urban_rural_precip.png)

> 图中灰色网格表示缺测；趋势图黑色圆点表示 Mann-Kendall p < 0.05；黑色轮廓为城市边界；地图带比例尺和指北针。

---

## 7. 自定义分析流程

```r
source("R/load_all.R")

city <- list(
  name = "My City",
  lon = 117, lat = 32,
  bbox = c(115.8, 118.2, 30.8, 33.2),
  boundary = read_city_boundary("data/raw/demo_city_boundary.csv")
)

# 站点
station_raw <- read_station_csv("data/raw/stations_monthly_demo.csv")
station <- clean_monthly(station_raw, precip_unit = "mm")
station <- add_city_zone(station, city)

spi <- calc_spi(
  station,
  scales = c(3, 6, 12),
  by_month = TRUE,
  method = "mle",
  calibration = c("1991-01-01", "2010-12-31")  # 可选的固定参考期
)

freq <- drought_frequency(spi)
events <- drought_events(spi, threshold = -1)

annual_spi <- annualize(spi, "spi", c("station", "scale"),
                        fun = "mean", min_months = 6)
mk <- run_trend_tests(annual_spi, "annual_value", c("station", "scale"))
pettitt <- run_pettitt_tests(annual_spi, "annual_value", c("station", "scale"))

p <- plot_spi_ts(station, stations = "CITY_01", scales = c(3, 6, 12))
save_figure(p, "output/figures/my_spi", width = 10, height = 8.5)

# 格点
grid <- read_nc_precip("data/raw/demo_grid_monthly.nc", bbox = city$bbox)
grid <- clean_monthly(grid, verbose = FALSE)
grid <- add_city_zone(grid, city)
spi_grid <- calc_spi(grid, scales = 12)

map <- plot_spi_map(spi_grid, scale = 12, date = as.Date("2019-12-01"),
                    city = city)
save_figure(map, "output/figures/my_spi_map", width = 7.4, height = 6.2)
```

可用函数：

- `read_station_csv()` / `read_nc_precip()` / `read_city_boundary()` / `read_monthly_precip()`（兼容别名）
- `clean_monthly()` / `quality_summary()` / `add_city_zone()` / `crop_city_extent()` / `mask_city_grid()`
- `calc_spi()` / `spi_standardize()` / `roll_sum_complete()` / `rolling_precip()`（兼容别名）
- `drought_frequency()` / `dry_frequency()` / `drought_annual_summary()` / `drought_events()`
- `mann_kendall()` / `sens_slope()` / `trend_test()` / `run_trend_tests()`
- `pettitt_test()` / `run_pettitt_tests()` / `annualize()`
- `zone_mean_ts()` / `compare_zones()`
- `plot_spi_ts()` / `plot_spi()`（别名） / `plot_drought_frequency()` / `plot_zone_comparison()`
- `plot_spatial_grid()` / `plot_spi_map()` / `plot_trend_map()` / `plot_drought_frequency_map()`

---

## 8. 输出说明

### 图件

`output/figures/` 中每个图件都有 `.png` 和 `.pdf`；PNG 为 300 dpi（示例尺寸约 3000 × 2550 px），PDF 为矢量。

### 表格

主要 CSV：

- `station_quality.csv`、`grid_quality_by_zone.csv`：缺测与范围检查；
- `station_spi_3_6_12.csv`：站点多尺度 SPI 全表；
- `drought_category_frequency_station.csv`：9 个 SPI 等级频率；
- `dry_frequency_station.csv`：SPI≤-1 月份比例；
- `drought_annual_station.csv`：逐年干旱月数与平均/最小/最大 SPI；
- `drought_events_station.csv`：连续干旱事件历时、严重度、强度、峰值；
- `mann_kendall_spi_station.csv`、`mann_kendall_precip_station.csv`：站点趋势；
- `pettitt_change_spi_station.csv`、`pettitt_change_precip_station.csv`：站点突变；
- `mann_kendall_spi_grid.csv`、`mann_kendall_precip_grid.csv`：格点趋势；
- `grid_mean_annual_precip.csv`、`grid_spi_12_drought_month.csv`：空间制图数据；
- `urban_rural_*`：城市与周边年降水/年 SPI 的对比表；
- `session_info.txt`：R 与包版本。

### 处理后数据

`data/processed/`：

- `stations_clean.csv` / `.rds`：清洗后的站点月数据；
- `spi_station.rds`：站点 SPI-3/6/12；
- `spi_grid_12.rds`：格点 SPI-12（605,160 行，约 7 MB）。

---

## 9. 限制与后续

1. **当前只实现 SPI**。项目规格中的 SPEI 需要气温数据和潜在蒸散模型（如 Thornthwaite 或 Penman-Monteith）；可在 `calc_spi.R` 旁新增 `calc_spei()`，复用相同的“滚动累计—分布拟合—标准化”框架。
2. **NetCDF 读取为内存型**：适合区域尺度月网格；全球高分辨率文件应先裁剪，或改用 `terra`/`stars` 的块读取。
3. **未实现多重检验校正**：格点 MK 图上的 p < 0.05 是单点检验，未做 FDR 校正；正式发表时建议补充。
4. **年聚合并未完全消除自相关**：可在 `mann_kendall()` 外层增加预白化或块自举。
5. **Spearman/Pearson 相关、NDVI、气温、城市热岛**等备选方向尚未纳入；数据清洗框架已可复用。
6. **未初始化 renv**：当前依赖由 `README` 和 `output/tables/session_info.txt` 记录。若需要严格锁定环境，可在项目根目录执行 `renv::init()` 后重新快照；核心依赖只有 `dplyr`、`ggplot2`、`ncdf4`、`testthat`（Shiny 为可选）。
7. **Shiny 仅做站点级浏览**，不包含格点地图或参数编辑；格点地图建议使用 `run_demo.R` 生成后查看。

---

## 10. 简历表述

可直接使用或根据实际经历调整：

> 基于 R 独立开发城市干旱时空分析工具包 UrbanDroughtR，支持站点 CSV 与 NetCDF 格点月降水数据读取和清洗、按日历月 Gamma 拟合的多尺度 SPI 计算、Mann-Kendall/Sen 趋势检验与 Pettitt 突变检验、城市与周边区域对比；使用 ggplot2 输出统一配色与 300 dpi/矢量图件，使用 testthat 编写 121 项断言，并提供 Shiny 交互浏览界面。

如果希望保留用户最初的版本：

> 基于 R 开发城市干旱时空分析项目，实现气象站点数据清洗、多尺度 SPI 计算、Mann-Kendall 趋势检验及空间可视化，支持 NetCDF 格点数据处理，输出标准化统计表格与论文级图件。

---

## 11. 参考

- McKee, T. B., Doesken, N. J., & Kleist, J. (1993). The relationship of drought frequency and duration to time scales. *Proceedings of the 8th Conference on Applied Climatology*, 179–184.
- Mann, H. B. (1945). Nonparametric tests against trend. *Econometrica*, 13(3), 245–259.
- Kendall, M. G. (1975). *Rank Correlation Methods*. Griffin.
- Sen, P. K. (1968). Estimates of the regression coefficient based on Kendall's tau. *Journal of the American Statistical Association*, 63(324), 1379–1389.
- Pettitt, A. N. (1979). A non-parametric approach to the change-point problem. *Applied Statistics*, 28(2), 126–135.
- Edwards, D. C., & McKee, T. B. (1997). *Characteristics of 20th century drought in the United States at multiple time scales*. Climatology Report 97-2, Colorado State University.
