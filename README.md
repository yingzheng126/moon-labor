# MoonLabor — 中国劳动权益金额计算库

纯 MoonBit 实现、零外部依赖的劳动权益金额测算库。覆盖《劳动合同法》下最常见的几笔钱：解除/终止劳动合同的经济补偿（N、N+1、2N）、加班费、带薪年休假天数与未休年假折算工资、试用期工资下限与试用期期限上限及超期赔偿、未签书面劳动合同的二倍工资差额、竞业限制补偿下限、病假工资下限、产假与生育津贴。

所有金额一律以「分」为单位用 `Int64` 表示，避免浮点误差；除法结果四舍五入到分。

> 本库只做金额测算，不构成法律意见。具体个案请咨询专业人士；各地最低工资、上年度职工月平均工资等地方参数需由调用方传入。

## 安装

需要 MoonBit 工具链（moonc 不低于 1.0.0-rc3）。作为依赖加入自己的模块：

```bash
moon add yingzheng126/moon_labor
```

或克隆源码直接运行测试与示例：

```bash
git clone https://github.com/yingzheng126/moon-labor.git
cd moon-labor
moon test
moon run cmd/main
```

## 真实使用场景

- **劳动者**：离职谈判前先算清自己应得的 N / N+1 / 2N、未休年假折算和加班费，心里有底再谈。
- **HR / 财务**：批量测算解除成本、核对工资单里的加班费与年假折算是否算对。
- **开发者**：给薪酬系统、HR SaaS、法律咨询工具嵌入确定性的计算内核，而不是在业务代码里散落公式。

## 快速开始

```bash
moon test          # 运行全部单元测试
moon run cmd/main  # 运行示例：三种解除情形测算 + 加班费 + 未休年假
```

`cmd/main` 同时是命令行工具，子命令按参数测算，`--json` 输出机器可读结果，
`--help` 查看全部选项：

```bash
moon run cmd/main -- termination --kind no-fault --start 2020-03-01 --end 2023-08-31 --avg 10000
moon run cmd/main -- overtime --wage 10000 --weekday-min 120 --rest-min 480 --json
moon run cmd/main -- leave --wage 10000 --unused-days 5 --service-months 120
moon run cmd/main -- probation --contract-months 12 --agreed-months 3 --wage 10000
```

示例输出（节选）：

```text
# 解除/终止劳动合同金额测算

- 情形：无过失性辞退未提前通知（N+1）
- 入职日期：2020-03-01，最后工作日：2023-08-31
- 工作年限完整月数：42 个月
- 补偿月数：4 个月
- 前十二个月平均工资：10,000.00 元
- 测算基数：10,000.00 元/月

| 项目 | 金额（元） |
| --- | ---: |
| 经济补偿 | 40,000.00 |
| 代通知金 | 10,000.00 |
| **合计** | **50,000.00** |
```

在自己的代码中使用：先在 `moon.pkg` 里导入本包并起别名 `@labor`
（不起别名时默认别名是 `@moon_labor`，把下面代码里的 `@labor`
换成 `@moon_labor` 即可）：

```text
import {
  "yingzheng126/moon_labor" @labor,
}
```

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
- `average_monthly_wage(wages)`：前十二个月平均工资，工资数组按时间先后传入，超过十二个月只取最近十二个月；不满十二个月按实际月数平均；单个负工资按 0 处理。
- `prorated_bonus_cents(bonus, period_months, months_in_window)` / `average_monthly_wage_with_bonus(wages, bonus, period_months, months_in_window)`：年终奖等期间性奖金按考核期落在前十二个月窗口内的比例分摊计入平均工资（《劳动合同法实施条例》第二十七条，平均工资包括奖金等货币性收入）。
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
- `annual_leave_prorated(entitlement, calendar_days, taken)`：入职/离职当年折算，（已过日历天数 ÷ 365）× 全年应休，不足 1 整天不享受；日历天数按 365 封顶，折算不超过全年应休。
- `unused_leave_pay(monthly, unused_days_x2)`：未休年假按日工资 300% 支付，含正常工资；`additional_cents` 为另行支付的 200% 部分。
- `annual_leave_balance(entitlement_x2, carried_in_x2, taken_x2, allow_carryover)` / `annual_leave_remaining_x2(...)`：年休假剩余与跨年结转（条例第五条，年休假可跨 1 个年度安排）；天数以半天为单位（×2）。已休天数先抵扣上年结转（先到期先休），上年结转当年未休完的部分到期作废、不能再结转到下下年，只有当年应休剩余可结转；到期部分应按未休年休假折算工资。不允许结转时全部剩余当年到期。

### 产假与生育津贴（《女职工劳动保护特别规定》第七条、《社会保险法》第五十六条）

- `maternity_leave_days(difficult_birth, extra_babies, local_extra_days)`：产假天数。正常 98 天，难产 +15 天，多胞胎每多 1 个婴儿 +15 天；各地延长产假（奖励假）天数由调用方以 `local_extra_days` 传入。
- `miscarriage_leave_days(pregnancy_months)`：流产产假，怀孕未满 4 个月 15 天，满 4 个月 42 天。
- `maternity_allowance_cents(employer_avg_monthly, leave_days)`：生育津贴 = 用人单位上年度职工月平均工资 ÷ 30 × 产假天数。
- `maternity_pay(employer_avg_monthly, own_monthly_wage, leave_days)`：产假期间待遇，津贴低于本人工资标准时分开列示单位补足差额。

### 其他下限与差额

- `probation_wage_floor(contract_wage, local_minimum_wage)`：试用期工资不低于约定工资 80% 且不低于当地最低工资（第二十条）。
- `probation_max_months(contract_months, task_based)`：试用期期限上限（第十九条）。以完成一定工作任务为期限或合同期限不满三个月不得约定试用期（返回 0）；三个月以上不满一年不超过一个月；一年以上不满三年不超过二个月；三年以上固定期限和无固定期限不超过六个月（无固定期限传 36 或更大值）。
- `probation_overrun(contract_months, task_based, agreed_probation_months_x2, regular_monthly_wage)`：违法约定试用期且已履行的超期赔偿（第八十三条），超过法定上限的部分按试用期满月工资标准支付；约定试用期长度以半个月为单位传入（×2，如 3 个月传 6），实际超期天数折算为半月单位的口径各地与个案不一，由调用方折算后传入，本库不做天数折算。结果分开列示法定上限、超期半月数与赔偿金额。
- `no_contract_payable_months(months)` / `no_contract_double_wage(wage, months)`：未签书面劳动合同二倍工资差额，自用工满一个月起算，最多 11 个月。
- `non_compete_monthly_floor(avg)`：竞业限制补偿未约定时按平均工资 30% 的月下限（还需与当地最低工资比较）。
- `sick_leave_pay_floor(monthly, ratio_percent, local_minimum)`：病假工资下限。支付比例由各地规定（常见 60%–100%），以百分比传入，超过 100% 按 100% 封顶；同时不得低于当地最低工资标准的 80%，取两者较高者。

### 日期与金额工具

- `parse_date` / `Date::to_string` / `days_between` / `Date::add_days` / `Date::add_months`
- `format_yuan(cents)` / `parse_yuan(s)`：分与元字符串互转，支持千分位、`¥` 前缀、负数；`parse_yuan` 要求千分位按三位一组正确分组，超出 Int64 分范围返回 `None` 不回绕。
- `format_yuan_uppercase(cents)`：中文大写金额（如 `壹万贰仟叁佰肆拾伍元陆角柒分`），供解除协议、收据等财务场景使用。
- `div_round(numerator, denominator)`：整数除法四舍五入。

## API 速查表

金额参数与返回值均为分（`Int64`），天数带 `_x2` 后缀的以半天为 1 个单位。

| 函数 | 用途 | 返回 |
| --- | --- | --- |
| `service_months(start, end)` | 工作年限完整月数 | `Int32` |
| `compensation_months_x2(start, end)` | 经济补偿月数 ×2 | `Int32` |
| `average_monthly_wage(wages)` | 前十二个月平均工资 | 分 |
| `prorated_bonus_cents(bonus, period, in_window)` | 奖金分摊进窗口的份额 | 分 |
| `average_monthly_wage_with_bonus(wages, bonus, period, in_window)` | 含奖金分摊的平均工资 | 分 |
| `severance(start, end, avg, local_avg)` | 经济补偿（N） | `SeveranceResult` |
| `estimate_termination(kind, start, end, avg, local_avg, last_wage)` | 按情形测算 N / N+1 / 2N | `TerminationEstimate` |
| `render_termination_report(estimate, start, end, avg)` | Markdown 测算报告 | `String` |
| `daily_wage_cents(monthly)` / `hourly_wage_cents(monthly)` | 日工资 / 小时工资 | 分 |
| `overtime_pay(monthly, weekday_min, rest_min, holiday_min)` | 加班费三档 | `OvertimeResult` |
| `annual_leave_days(service_months)` | 全年应休年假天数 | `Int32` |
| `annual_leave_prorated(entitlement, calendar_days, taken)` | 入职/离职当年折算 | `Int32` |
| `annual_leave_balance(ent_x2, carried_x2, taken_x2, allow_carryover)` | 剩余与跨年结转 | `AnnualLeaveBalance` |
| `annual_leave_remaining_x2(ent_x2, carried_x2, taken_x2)` | 剩余年假（半天单位） | `Int32` |
| `unused_leave_pay(monthly, unused_days_x2)` | 未休年假 300% 折算 | `UnusedLeaveResult` |
| `probation_wage_floor(contract, local_minimum)` | 试用期工资下限 | 分 |
| `probation_max_months(contract_months, task_based)` | 试用期期限上限 | `Int32`（月） |
| `probation_overrun(contract_months, task_based, agreed_x2, regular_wage)` | 试用期超期赔偿（上限/超期/金额分开列示） | `ProbationOverrunResult` |
| `no_contract_payable_months(months)` | 未签合同二倍工资可主张月数（最多 11） | `Int32` |
| `no_contract_double_wage(monthly, months)` | 未签合同二倍工资差额 | 分 |
| `non_compete_monthly_floor(avg)` | 竞业补偿月下限 | 分 |
| `sick_leave_pay_floor(monthly, ratio_percent, local_minimum)` | 病假工资下限 | 分 |
| `maternity_leave_days(difficult, extra_babies, local_extra)` | 产假天数 | `Int32` |
| `miscarriage_leave_days(pregnancy_months)` | 流产产假天数 | `Int32` |
| `maternity_allowance_cents(employer_avg, leave_days)` | 生育津贴（月平均工资 ÷ 30 × 天数） | 分 |
| `maternity_pay(employer_avg, own_wage, leave_days)` | 产假津贴与单位补差 | `MaternityPayResult` |
| `format_months_x2(months_x2)` | 补偿月数格式化（如 7 -> `3.5`） | `String` |
| `format_yuan(cents)` / `parse_yuan(s)` | 分与元字符串互转 | `String` / `Int64?` |
| `format_yuan_uppercase(cents)` | 中文大写金额 | `String` |
| `parse_date(s)` / `days_between(a, b)` | 日期解析与差 | `Date?` / `Int64` |

## 更多示例

年终奖只有半年落在前十二个月窗口内时，平均工资不能把整笔奖金都算进去：

```moonbit
let wages = [1000000L, 1000000L, 1000000L, 1000000L, 1000000L, 1000000L,
             1000000L, 1000000L, 1000000L, 1000000L, 1000000L, 1000000L]
// 月薪 1 万元，年终奖 12 万元（考核期 12 个月，6 个月在窗口内）
let avg = @labor.average_monthly_wage_with_bonus(wages, 12000000L, 12, 6)
println(@labor.format_yuan(avg)) // "15,000.00"，不是整笔计入的 20,000.00
```

年休假跨年结转（天数以半天为单位，5 天传 10）：

```moonbit
// 应休 5 天、上年结转 2 天、已休 4 天，允许跨年安排
// 已休先抵扣上年结转，剩余 3 天都是当年应休，可全部结转
let balance = @labor.annual_leave_balance(10, 4, 8, true)
println(balance.remaining_x2) // 6，即剩余 3 天
println(balance.carryover_x2) // 6，全部结转下一年
println(balance.expired_x2)   // 0
// 若只休 1 天：上年结转还剩 1 天到期作废（expired_x2 为 2），
// 当年应休 5 天结转（carryover_x2 为 10），到期部分应折算工资
let partial = @labor.annual_leave_balance(10, 4, 2, true)
println(partial.expired_x2)   // 2
println(partial.carryover_x2) // 10
```

加班费与产假津贴：

```moonbit
// 月薪 8700 元，工作日加班 10 小时、休息日 8 小时、法定节假日 8 小时
let overtime = @labor.overtime_pay(870000L, 600, 480, 480)
println(@labor.format_yuan(overtime.total_cents))
// 产假 98 天 + 当地延长 60 天，单位上年度月平均工资 8000 元、本人月薪 12000 元
let days = @labor.maternity_leave_days(false, 0, 60)
let pay = @labor.maternity_pay(800000L, 1200000L, days)
println(@labor.format_yuan(pay.allowance_cents)) // 生育津贴
println(@labor.format_yuan(pay.top_up_cents))    // 单位补足差额
```


## 设计约定

- **金额用分、时长用分钟、天数用半天单位**：全程整数运算，结果可复现、可审计。
- **边界输入钳制**：工资、天数、分钟数等负数输入统一按 0 处理，不会算出负的应付金额（平均工资里的单个负工资、代通知金同样钳制）；入职当天离职按不满六个月计半个月补偿，超长工龄在三倍封顶时年限最高十二年；平均工资传入超过十二个月只取最近十二个月，年休假折算的日历天数按 365 封顶，病假支付比例按 100% 封顶。极端大额输入下金额乘加饱和到 Int64 上限、不回绕为负，平均工资用商余分解保持精确；日期加减跨公元元年、跨闰日均按公历推算，非法日期（如 2 月 30 日）的工龄与补偿为 0。以上每条都有对应边界测试。
- **地方参数外置**：最低工资、当地平均工资由调用方传入，库内不硬编码任何城市数据。
- **分项列示**：测算结果把经济补偿、代通知金、赔偿金分开返回，便于核对而不是只给一个总数。

## 限制

- 不处理社保、公积金、个税的计算；平均工资应为应发工资口径，由调用方确认。
- 不判断解除情形本身是否合法（如是否构成违法解除），只按给定情形测算金额；试用期同理，不判断是否构成二次约定试用期（第十九条同一用人单位与同一劳动者只能约定一次），只按合同期限算上限与超期赔偿。
- 未签劳动合同二倍工资按固定月工资测算；各月工资不同时应逐月计算相加。
- 年休假折算按实施办法的 365 天公式；各地执行口径如有差异，以当地规定为准。
- 年休假结转按「先休上年结转」的抵扣顺序测算；单位内部规定不同抵扣顺序时，结果需按其规定调整。
- 金额极端大到超出 Int64 分表示范围时饱和到上限，不再精确；正常工资量级不受影响。

## English summary

MoonLabor is a pure-MoonBit, zero-dependency library for calculating
amounts owed under Chinese labor law: severance pay for termination of
an employment contract (N, N+1 and 2N under the Labor Contract Law),
overtime pay (150% / 200% / 300%), paid annual leave entitlement and
payout for unused leave, probation wage floors, probation duration
caps with compensation for unlawfully long probation already served,
double-wage liability
for failing to sign a written contract, non-compete compensation
floors, sick-leave pay floors, and maternity leave days with maternity
allowance and employer top-up. It also formats amounts in Chinese
financial uppercase characters for receipts and settlement agreements.

All money is represented in fen (cents) as `Int64` to avoid floating
point error, and divisions round to the nearest fen. Local parameters
such as the local minimum wage and the previous year's average wage
are passed in by the caller; the library hard-codes no city data.
Results itemize each component (severance, notice pay, damages) so
they can be audited rather than trusted as a single total.

This library only computes amounts; it is not legal advice. Run
`moon test` for the test suite and `moon run cmd/main` for a runnable
example.

## 许可证

MIT。原创实现，规则依据《中华人民共和国劳动合同法》《职工带薪年休假条例》《企业职工带薪年休假实施办法》及相关司法解释的公开条文。
