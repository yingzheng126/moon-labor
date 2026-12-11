# MoonLabor — 中国劳动权益金额计算库

纯 MoonBit 实现、零外部依赖的劳动权益金额测算库。覆盖《劳动合同法》下最常见的几笔钱：解除/终止劳动合同的经济补偿（N、N+1、2N）、加班费、带薪年休假天数与未休年假折算工资、试用期工资下限、未签书面劳动合同的二倍工资差额、竞业限制补偿下限、产假与生育津贴。

所有金额一律以「分」为单位用 `Int64` 表示，避免浮点误差；除法结果四舍五入到分。

> 本库只做金额测算，不构成法律意见。具体个案请咨询专业人士；各地最低工资、上年度职工月平均工资等地方参数需由调用方传入。

## 真实使用场景

- **劳动者**：离职谈判前先算清自己应得的 N / N+1 / 2N、未休年假折算和加班费，心里有底再谈。
- **HR / 财务**：批量测算解除成本、核对工资单里的加班费与年假折算是否算对。
- **开发者**：给薪酬系统、HR SaaS、法律咨询工具嵌入确定性的计算内核，而不是在业务代码里散落公式。

## 快速开始

```bash
moon test          # 运行全部单元测试
moon run cmd/main  # 运行示例：三种解除情形测算 + 加班费 + 未休年假
```

示例输出（节选）：

```text
# 解除/终止劳动合同金额测算

- 情形：无过失性辞退未提前通知（N+1）
- 入职日期：2020-03-01，最后工作日：2023-08-31
- 工作年限：4 个月补偿基数（完整月数 42 个月）
- 前十二个月平均工资：10,000.00 元

| 项目 | 金额（元） |
| --- | ---: |
| 经济补偿 | 40,000.00 |
| 代通知金 | 10,000.00 |
| **合计** | **50,000.00** |
```

在自己的代码中使用：

```moonbit
let start = @labor.parse_date("2020-03-01").unwrap()
let end = @labor.parse_date("2023-08-31").unwrap()
let avg = @labor.average_monthly_wage([1000000L, 1000000L, 1000000L]) // 分
let estimate = @labor.estimate_termination(
  NoFaultNotice, start, end, avg, 0L, avg,
)
println(@labor.format_yuan(estimate.total_cents)) // "50,000.00"
```

## 功能与规则依据

### 经济补偿（第四十六条、第四十七条、第八十七条）

- `service_months(start, end)`：工作年限折算的完整月数。`end` 为最后工作日（含当日）。
- `compensation_months_x2(start, end)`：补偿月数 × 2（半个月为 1）。每满一年一个月；六个月以上不满一年按一年；不满六个月半个月。
- `average_monthly_wage(wages)`：前十二个月平均工资；不满十二个月按实际月数平均。
- `severance(start, end, avg, local_avg)`：经济补偿。平均工资高于本地区上年度职工月平均工资三倍时，按三倍支付且年限最高十二年（`local_avg` 传 0 表示不做封顶判断）。
- `estimate_termination(kind, ...)`：按情形测算，`kind` 取值：
  - `Negotiated` 协商一致解除（用人单位提出）：N
  - `NoFaultNotice` 无过失性辞退未提前三十日通知：N + 代通知金（按上一个月工资）
  - `EconomicLayoff` 经济性裁员：N
  - `ContractExpiry` 合同期满用人单位不续订：N
  - `Unlawful` 违法解除：赔偿金 2N（不再另付经济补偿）
- `render_termination_report(...)`：把测算结果渲染为 Markdown 报告。

### 加班费（第四十四条，月计薪天数 21.75 天）

- `daily_wage_cents(monthly)` / `hourly_wage_cents(monthly)`：日工资、小时工资。
- `overtime_pay(monthly, weekday_minutes, rest_day_minutes, holiday_minutes)`：工作日 150%、休息日 200%、法定节假日 300%，时长以分钟计，三档分开列示。

### 带薪年休假（《职工带薪年休假条例》及实施办法）

- `annual_leave_days(cumulative_service_months)`：累计工作满 1 年不满 10 年 5 天，满 10 年不满 20 年 10 天，满 20 年 15 天。
- `annual_leave_prorated(entitlement, calendar_days, taken)`：入职/离职当年折算，（已过日历天数 ÷ 365）× 全年应休，不足 1 整天不享受。
- `unused_leave_pay(monthly, unused_days_x2)`：未休年假按日工资 300% 支付，含正常工资；`additional_cents` 为另行支付的 200% 部分。

### 产假与生育津贴（《女职工劳动保护特别规定》第七条、《社会保险法》第五十六条）

- `maternity_leave_days(difficult_birth, extra_babies, local_extra_days)`：产假天数。正常 98 天，难产 +15 天，多胞胎每多 1 个婴儿 +15 天；各地延长产假（奖励假）天数由调用方以 `local_extra_days` 传入。
- `miscarriage_leave_days(pregnancy_months)`：流产产假，怀孕未满 4 个月 15 天，满 4 个月 42 天。
- `maternity_allowance_cents(employer_avg_monthly, leave_days)`：生育津贴 = 用人单位上年度职工月平均工资 ÷ 30 × 产假天数。
- `maternity_pay(employer_avg_monthly, own_monthly_wage, leave_days)`：产假期间待遇，津贴低于本人工资标准时分开列示单位补足差额。

### 其他下限与差额

- `probation_wage_floor(contract_wage, local_minimum_wage)`：试用期工资不低于约定工资 80% 且不低于当地最低工资。
- `no_contract_payable_months(months)` / `no_contract_double_wage(wage, months)`：未签书面劳动合同二倍工资差额，自用工满一个月起算，最多 11 个月。
- `non_compete_monthly_floor(avg)`：竞业限制补偿未约定时按平均工资 30% 的月下限（还需与当地最低工资比较）。

### 日期与金额工具

- `parse_date` / `Date::to_string` / `days_between` / `Date::add_days` / `Date::add_months`
- `format_yuan(cents)` / `parse_yuan(s)`：分与元字符串互转，支持千分位、`¥` 前缀、负数。
- `format_yuan_uppercase(cents)`：中文大写金额（如 `壹万贰仟叁佰肆拾伍元陆角柒分`），供解除协议、收据等财务场景使用。
- `div_round(numerator, denominator)`：整数除法四舍五入。

## 设计约定

- **金额用分、时长用分钟、天数用半天单位**：全程整数运算，结果可复现、可审计。
- **边界输入钳制**：工资、天数、分钟数等负数输入统一按 0 处理，不会算出负的应付金额；入职当天离职按不满六个月计半个月补偿，超长工龄在三倍封顶时年限最高十二年。
- **地方参数外置**：最低工资、当地平均工资由调用方传入，库内不硬编码任何城市数据。
- **分项列示**：测算结果把经济补偿、代通知金、赔偿金分开返回，便于核对而不是只给一个总数。

## 限制

- 不处理社保、公积金、个税的计算；平均工资应为应发工资口径，由调用方确认。
- 不判断解除情形本身是否合法（如是否构成违法解除），只按给定情形测算金额。
- 未签劳动合同二倍工资按固定月工资测算；各月工资不同时应逐月计算相加。
- 年休假折算按实施办法的 365 天公式；各地执行口径如有差异，以当地规定为准。

## 许可证

MIT。原创实现，规则依据《中华人民共和国劳动合同法》《职工带薪年休假条例》《企业职工带薪年休假实施办法》及相关司法解释的公开条文。
