///|
test "parse and format dates" {
  let d = @moon_labor.parse_date("2026-12-09").unwrap()
  assert_eq(d.year, 2026)
  assert_eq(d.month, 12)
  assert_eq(d.day, 9)
  assert_eq(d.to_string(), "2026-12-09")
  assert_eq(@moon_labor.parse_date("2026-02-29"), None)
  assert_true(@moon_labor.parse_date("2024-02-29") is Some(_))
  assert_eq(@moon_labor.parse_date("2026/12/09"), None)
  assert_eq(@moon_labor.parse_date(""), None)
}

///|
test "date arithmetic" {
  let start = @moon_labor.parse_date("2020-03-01").unwrap()
  let end = @moon_labor.parse_date("2023-08-31").unwrap()
  assert_eq(@moon_labor.days_between(start, end), 1278L)
  assert_eq(start.add_days(1).to_string(), "2020-03-02")
  assert_eq(end.add_days(1).to_string(), "2023-09-01")
  assert_eq(
    @moon_labor.parse_date("2026-01-31").unwrap().add_months(1).to_string(),
    "2026-02-28",
  )
  assert_eq(
    @moon_labor.parse_date("2024-01-31").unwrap().add_months(1).to_string(),
    "2024-02-29",
  )
  assert_eq(start.add_months(42).to_string(), "2023-09-01")
  assert_true(start.compare(end) < 0)
  assert_eq(start.compare(start), 0)
}

///|
test "format and parse yuan" {
  assert_eq(@moon_labor.format_yuan(1234567L), "12,345.67")
  assert_eq(@moon_labor.format_yuan(0L), "0.00")
  assert_eq(@moon_labor.format_yuan(5L), "0.05")
  assert_eq(@moon_labor.format_yuan(-50000L), "-500.00")
  assert_eq(@moon_labor.format_yuan(100000000L), "1,000,000.00")
  assert_eq(@moon_labor.parse_yuan("¥12,345.67"), Some(1234567L))
  assert_eq(@moon_labor.parse_yuan("8000"), Some(800000L))
  assert_eq(@moon_labor.parse_yuan("-500.5"), Some(-50050L))
  assert_eq(@moon_labor.parse_yuan("12.345"), None)
  assert_eq(@moon_labor.parse_yuan("abc"), None)
  assert_eq(@moon_labor.parse_yuan(""), None)
}

///|
test "div_round" {
  assert_eq(@moon_labor.div_round(10L, 3L), 3L)
  assert_eq(@moon_labor.div_round(11L, 3L), 4L)
  assert_eq(@moon_labor.div_round(5L, 2L), 3L)
  assert_eq(@moon_labor.div_round(-5L, 2L), -3L)
  assert_eq(@moon_labor.div_round(100L, 0L), 0L)
}

///|
test "service months and compensation months" {
  let start = @moon_labor.parse_date("2020-03-01").unwrap()
  // 3 年 6 个月 -> 4 个月补偿
  assert_eq(
    @moon_labor.service_months(
      start,
      @moon_labor.parse_date("2023-08-31").unwrap(),
    ),
    42,
  )
  assert_eq(
    @moon_labor.compensation_months_x2(
      start,
      @moon_labor.parse_date("2023-08-31").unwrap(),
    ),
    8,
  )
  // 3 年 5 个月 -> 3.5 个月
  assert_eq(
    @moon_labor.compensation_months_x2(
      start,
      @moon_labor.parse_date("2023-07-31").unwrap(),
    ),
    7,
  )
  // 不满六个月 -> 半个月
  assert_eq(
    @moon_labor.compensation_months_x2(
      start,
      @moon_labor.parse_date("2020-07-31").unwrap(),
    ),
    1,
  )
  // 恰满六个月 -> 一个月
  assert_eq(
    @moon_labor.compensation_months_x2(
      start,
      @moon_labor.parse_date("2020-08-31").unwrap(),
    ),
    2,
  )
  // 恰满一年 -> 一个月
  assert_eq(
    @moon_labor.compensation_months_x2(
      start,
      @moon_labor.parse_date("2021-02-28").unwrap(),
    ),
    2,
  )
}

///|
test "average monthly wage" {
  assert_eq(
    @moon_labor.average_monthly_wage([1000000L, 1000000L, 1000000L]),
    1000000L,
  )
  assert_eq(@moon_labor.average_monthly_wage([]), 0L)
  assert_eq(@moon_labor.average_monthly_wage([100L, 101L]), 101L)
}

///|
test "severance without cap" {
  let start = @moon_labor.parse_date("2020-03-01").unwrap()
  let end = @moon_labor.parse_date("2023-08-31").unwrap()
  // 平均工资 10000 元，4 个月 -> 40000 元
  let result = @moon_labor.severance(start, end, 1000000L, 0L)
  assert_eq(result.months_x2, 8)
  assert_eq(result.capped, false)
  assert_eq(result.amount_cents, 4000000L)
}

///|
test "severance with three-times cap and twelve-year limit" {
  let start = @moon_labor.parse_date("2005-01-01").unwrap()
  let end = @moon_labor.parse_date("2025-12-31").unwrap()
  // 平均工资 60000 元，当地平均 10000 元 -> 基数封顶 30000 元，年限封顶 12 年
  let result = @moon_labor.severance(start, end, 6000000L, 1000000L)
  assert_eq(result.capped, true)
  assert_eq(result.base_cents, 3000000L)
  assert_eq(result.months_x2, 24)
  assert_eq(result.amount_cents, 36000000L)
  // 未超三倍时不封顶，年限也不截断
  let uncapped = @moon_labor.severance(start, end, 2000000L, 1000000L)
  assert_eq(uncapped.capped, false)
  assert_eq(uncapped.months_x2, 42)
}

///|
test "termination estimates N, N+1, 2N" {
  let start = @moon_labor.parse_date("2020-03-01").unwrap()
  let end = @moon_labor.parse_date("2023-08-31").unwrap()
  let negotiated = @moon_labor.estimate_termination(
    Negotiated,
    start,
    end,
    1000000L,
    0L,
    0L,
  )
  assert_eq(negotiated.total_cents, 4000000L)
  let notice = @moon_labor.estimate_termination(
    NoFaultNotice,
    start,
    end,
    1000000L,
    0L,
    1100000L,
  )
  assert_eq(notice.compensation_cents, 4000000L)
  assert_eq(notice.notice_pay_cents, 1100000L)
  assert_eq(notice.total_cents, 5100000L)
  let unlawful = @moon_labor.estimate_termination(
    Unlawful,
    start,
    end,
    1000000L,
    0L,
    0L,
  )
  assert_eq(unlawful.compensation_cents, 0L)
  assert_eq(unlawful.damages_cents, 8000000L)
  assert_eq(unlawful.total_cents, 8000000L)
  assert_eq(unlawful.months_x2, 16)
}

///|
test "daily and hourly wage" {
  // 月工资 8700 元 -> 日工资 400 元，小时工资 50 元
  assert_eq(@moon_labor.daily_wage_cents(870000L), 40000L)
  assert_eq(@moon_labor.hourly_wage_cents(870000L), 5000L)
}

///|
test "overtime pay at 150, 200 and 300 percent" {
  // 月工资 8700 元，小时工资 50 元：
  // 工作日加班 2 小时 = 150 元，休息日 8 小时 = 800 元，节假日 8 小时 = 1200 元
  let result = @moon_labor.overtime_pay(870000L, 120, 480, 480)
  assert_eq(result.weekday_cents, 15000L)
  assert_eq(result.rest_day_cents, 80000L)
  assert_eq(result.holiday_cents, 120000L)
  assert_eq(result.total_cents, 215000L)
  assert_eq(@moon_labor.overtime_pay(870000L, 0, 0, 0).total_cents, 0L)
}

///|
test "annual leave entitlement by cumulative service" {
  assert_eq(@moon_labor.annual_leave_days(11), 0)
  assert_eq(@moon_labor.annual_leave_days(12), 5)
  assert_eq(@moon_labor.annual_leave_days(119), 5)
  assert_eq(@moon_labor.annual_leave_days(120), 10)
  assert_eq(@moon_labor.annual_leave_days(239), 10)
  assert_eq(@moon_labor.annual_leave_days(240), 15)
  assert_eq(@moon_labor.annual_leave_days(480), 15)
}

///|
test "annual leave prorated in joining or leaving year" {
  // 全年应休 10 天，在本单位已过 182 天 -> 折算 4 天（1820/365=4.98 取整）
  assert_eq(@moon_labor.annual_leave_prorated(10, 182, 0), 4)
  assert_eq(@moon_labor.annual_leave_prorated(10, 182, 3), 1)
  assert_eq(@moon_labor.annual_leave_prorated(10, 182, 9), 0)
  assert_eq(@moon_labor.annual_leave_prorated(5, 365, 0), 5)
}

///|
test "unused annual leave payout" {
  // 月工资 8700 元，日工资 400 元，未休 5 天：
  // 总额 300% = 6000 元，另行支付 200% = 4000 元
  let result = @moon_labor.unused_leave_pay(870000L, 10)
  assert_eq(result.total_cents, 600000L)
  assert_eq(result.additional_cents, 400000L)
  // 未休半天
  let half = @moon_labor.unused_leave_pay(870000L, 1)
  assert_eq(half.total_cents, 60000L)
  assert_eq(half.additional_cents, 40000L)
}

///|
test "probation floor, no-contract double wage, non-compete floor" {
  // 约定工资 10000 元的 80% = 8000 元，高于最低工资 2500 元
  assert_eq(@moon_labor.probation_wage_floor(1000000L, 250000L), 800000L)
  // 约定工资 3000 元的 80% = 2400 元，低于最低工资 2500 元，取 2500 元
  assert_eq(@moon_labor.probation_wage_floor(300000L, 250000L), 250000L)
  assert_eq(@moon_labor.no_contract_payable_months(1), 0)
  assert_eq(@moon_labor.no_contract_payable_months(8), 7)
  assert_eq(@moon_labor.no_contract_payable_months(24), 11)
  assert_eq(@moon_labor.no_contract_double_wage(1000000L, 8), 7000000L)
  assert_eq(@moon_labor.non_compete_monthly_floor(1000000L), 300000L)
}

///|
test "render termination report" {
  let start = @moon_labor.parse_date("2020-03-01").unwrap()
  let end = @moon_labor.parse_date("2023-08-31").unwrap()
  let estimate = @moon_labor.estimate_termination(
    NoFaultNotice,
    start,
    end,
    1000000L,
    0L,
    1000000L,
  )
  let report = @moon_labor.render_termination_report(
    estimate, start, end, 1000000L,
  )
  assert_true(report.contains("协商") == false)
  assert_true(report.contains("无过失性辞退"))
  assert_true(report.contains("40,000.00"))
  assert_true(report.contains("50,000.00"))
  assert_eq(@moon_labor.format_months_x2(8), "4")
  assert_eq(@moon_labor.format_months_x2(7), "3.5")
}

///|
test "sick leave pay floor" {
  // 月工资 10000 元按 60% 计为 6000 元，高于最低工资 2500 元的 80%
  assert_eq(@moon_labor.sick_leave_pay_floor(1000000L, 60L, 250000L), 600000L)
  // 月工资 3000 元按 60% 计为 1800 元，低于 2500 元的 80%（2000 元），取 2000 元
  assert_eq(@moon_labor.sick_leave_pay_floor(300000L, 60L, 250000L), 200000L)
}

///|
test "compensation months with partial month remainder" {
  // 入职 15 天：不足六个月，半个月补偿
  let start = @moon_labor.parse_date("2026-12-01").unwrap()
  let end = @moon_labor.parse_date("2026-12-15").unwrap()
  assert_eq(@moon_labor.compensation_months_x2(start, end), 1)
  // 平均月薪 1 万元、单位提出协商解除：经济补偿 5000 元
  let estimate = @moon_labor.estimate_termination(
    Negotiated,
    start,
    end,
    1000000L,
    0L,
    1000000L,
  )
  assert_eq(estimate.total_cents, 500000L)
  // 满 3 年又多 15 天：3.5 个月
  let start2 = @moon_labor.parse_date("2020-03-01").unwrap()
  let end2 = @moon_labor.parse_date("2023-03-15").unwrap()
  assert_eq(@moon_labor.compensation_months_x2(start2, end2), 7)
  // 恰好满 3 年整：3 个月
  let end3 = @moon_labor.parse_date("2023-02-28").unwrap()
  assert_eq(@moon_labor.compensation_months_x2(start2, end3), 6)
}

///|
test "maternity leave days" {
  // 正常产假 98 天；难产 +15；双胞胎 +15；难产且三胞胎 +15+30
  assert_eq(@moon_labor.maternity_leave_days(false, 0, 0), 98)
  assert_eq(@moon_labor.maternity_leave_days(true, 0, 0), 113)
  assert_eq(@moon_labor.maternity_leave_days(false, 1, 0), 113)
  assert_eq(@moon_labor.maternity_leave_days(true, 2, 0), 143)
  // 地方延长产假由调用方传入，如延长 60 天
  assert_eq(@moon_labor.maternity_leave_days(false, 0, 60), 158)
  // 负数参数按 0 处理
  assert_eq(@moon_labor.maternity_leave_days(false, -1, -30), 98)
  // 流产产假：未满 4 个月 15 天，满 4 个月 42 天
  assert_eq(@moon_labor.miscarriage_leave_days(3), 15)
  assert_eq(@moon_labor.miscarriage_leave_days(4), 42)
  assert_eq(@moon_labor.miscarriage_leave_days(0), 0)
}

///|
test "maternity allowance and employer top-up" {
  // 单位上年度月平均工资 9000 元，产假 98 天：
  // 津贴 = 9000 ÷ 30 × 98 = 29400 元
  assert_eq(@moon_labor.maternity_allowance_cents(900000L, 98), 2940000L)
  assert_eq(@moon_labor.maternity_allowance_cents(0L, 98), 0L)
  assert_eq(@moon_labor.maternity_allowance_cents(900000L, 0), 0L)
  // 本人工资 12000 元高于津贴基数：应得 39200 元，单位补足 9800 元
  let result = @moon_labor.maternity_pay(900000L, 1200000L, 98)
  assert_eq(result.leave_days, 98)
  assert_eq(result.allowance_cents, 2940000L)
  assert_eq(result.wage_equivalent_cents, 3920000L)
  assert_eq(result.top_up_cents, 980000L)
  assert_eq(result.total_cents, 3920000L)
  // 本人工资 8000 元低于津贴基数：不补足，合计即津贴
  let no_top_up = @moon_labor.maternity_pay(900000L, 800000L, 98)
  assert_eq(no_top_up.top_up_cents, 0L)
  assert_eq(no_top_up.total_cents, 2940000L)
}

///|
test "format yuan in Chinese uppercase" {
  assert_eq(@moon_labor.format_yuan_uppercase(0L), "零元整")
  assert_eq(@moon_labor.format_yuan_uppercase(100L), "壹元整")
  assert_eq(@moon_labor.format_yuan_uppercase(1000L), "壹拾元整")
  assert_eq(
    @moon_labor.format_yuan_uppercase(1234567L),
    "壹万贰仟叁佰肆拾伍元陆角柒分",
  )
  // 角分写法：只有角、只有分
  assert_eq(@moon_labor.format_yuan_uppercase(150L), "壹元伍角整")
  assert_eq(@moon_labor.format_yuan_uppercase(105L), "壹元零伍分")
  assert_eq(@moon_labor.format_yuan_uppercase(50L), "零元伍角整")
  assert_eq(@moon_labor.format_yuan_uppercase(5L), "零元零伍分")
  // 零的读法：级内连续零只写一个，级末零不写，跨级补零
  assert_eq(
    @moon_labor.format_yuan_uppercase(1001000L),
    "壹万零壹拾元整",
  )
  assert_eq(
    @moon_labor.format_yuan_uppercase(10100000L),
    "壹拾万零壹仟元整",
  )
  assert_eq(
    @moon_labor.format_yuan_uppercase(100100000L),
    "壹佰万零壹仟元整",
  )
  assert_eq(
    @moon_labor.format_yuan_uppercase(10001000000L),
    "壹亿零壹万元整",
  )
  assert_eq(
    @moon_labor.format_yuan_uppercase(10000000100L),
    "壹亿零壹元整",
  )
  // 经济补偿常见金额与负数
  assert_eq(@moon_labor.format_yuan_uppercase(5000000L), "伍万元整")
  assert_eq(@moon_labor.format_yuan_uppercase(-50000L), "负伍佰元整")
}

///|
test "boundary: hired and left on the same day" {
  let day = @moon_labor.parse_date("2026-12-11").unwrap()
  assert_eq(@moon_labor.service_months(day, day), 0)
  assert_eq(@moon_labor.days_between(day, day), 0L)
  // 工作不满六个月，经济补偿为半个月工资
  assert_eq(@moon_labor.compensation_months_x2(day, day), 1)
  let result = @moon_labor.severance(day, day, 1000000L, 0L)
  assert_eq(result.amount_cents, 500000L)
  // 离职日早于入职日：年限与补偿均为 0，不产生负数
  let earlier = @moon_labor.parse_date("2026-12-01").unwrap()
  assert_eq(@moon_labor.service_months(day, earlier), 0)
  assert_eq(@moon_labor.compensation_months_x2(day, earlier), 0)
  assert_eq(@moon_labor.severance(day, earlier, 1000000L, 0L).amount_cents, 0L)
}

///|
test "boundary: zero wage" {
  let start = @moon_labor.parse_date("2020-03-01").unwrap()
  let end = @moon_labor.parse_date("2023-08-31").unwrap()
  assert_eq(@moon_labor.severance(start, end, 0L, 0L).amount_cents, 0L)
  assert_eq(@moon_labor.daily_wage_cents(0L), 0L)
  assert_eq(@moon_labor.hourly_wage_cents(0L), 0L)
  assert_eq(@moon_labor.overtime_pay(0L, 480, 480, 480).total_cents, 0L)
  assert_eq(@moon_labor.unused_leave_pay(0L, 10).additional_cents, 0L)
  assert_eq(@moon_labor.average_monthly_wage([0L, 0L, 0L]), 0L)
  assert_eq(@moon_labor.non_compete_monthly_floor(0L), 0L)
  assert_eq(@moon_labor.no_contract_double_wage(0L, 8), 0L)
  // 工资为 0 时，下限类规则仍按当地最低工资兜底
  assert_eq(@moon_labor.probation_wage_floor(0L, 250000L), 250000L)
  assert_eq(@moon_labor.sick_leave_pay_floor(0L, 60L, 250000L), 200000L)
}

///|
test "boundary: very long service and the twelve-year cap" {
  let start = @moon_labor.parse_date("1986-01-01").unwrap()
  let end = @moon_labor.parse_date("2025-12-31").unwrap()
  // 工龄 40 年，未封顶时补偿月数为 40 个月
  assert_eq(@moon_labor.compensation_months_x2(start, end), 80)
  let uncapped = @moon_labor.severance(start, end, 1000000L, 0L)
  assert_eq(uncapped.capped, false)
  assert_eq(uncapped.amount_cents, 40000000L)
  // 平均工资恰为当地平均三倍：不封顶（高于三倍才封顶）
  let exactly = @moon_labor.severance(start, end, 3000000L, 1000000L)
  assert_eq(exactly.capped, false)
  assert_eq(exactly.months_x2, 80)
  // 高于三倍一分钱：基数封顶三倍、年限封顶十二年
  let capped = @moon_labor.severance(start, end, 3000001L, 1000000L)
  assert_eq(capped.capped, true)
  assert_eq(capped.base_cents, 3000000L)
  assert_eq(capped.months_x2, 24)
  assert_eq(capped.amount_cents, 36000000L)
  // 超长工龄下年休假仍封顶 15 天，未签合同二倍工资仍封顶 11 个月
  assert_eq(@moon_labor.annual_leave_days(480), 15)
  assert_eq(@moon_labor.no_contract_payable_months(480), 11)
}

///|
test "boundary: negative inputs are clamped to zero" {
  let start = @moon_labor.parse_date("2020-03-01").unwrap()
  let end = @moon_labor.parse_date("2023-08-31").unwrap()
  assert_eq(@moon_labor.severance(start, end, -1000000L, 0L).amount_cents, 0L)
  assert_eq(@moon_labor.overtime_pay(870000L, -120, -480, -480).total_cents, 0L)
  assert_eq(@moon_labor.overtime_pay(-870000L, 120, 480, 480).total_cents, 0L)
  assert_eq(@moon_labor.unused_leave_pay(870000L, -10).total_cents, 0L)
  assert_eq(@moon_labor.annual_leave_prorated(-10, 365, 0), 0)
  assert_eq(@moon_labor.annual_leave_prorated(10, -365, 0), 0)
  assert_eq(@moon_labor.daily_wage_cents(-870000L), 0L)
  assert_eq(@moon_labor.no_contract_double_wage(-1000000L, 8), 0L)
  assert_eq(@moon_labor.non_compete_monthly_floor(-1000000L), 0L)
  assert_eq(@moon_labor.probation_wage_floor(-1000000L, -250000L), 0L)
  assert_eq(@moon_labor.sick_leave_pay_floor(-1000000L, 60L, -250000L), 0L)
}

///|
test "year-end bonus proration into average wage" {
  // 年终奖 12 万元、考核期 12 个月，整期落在窗口内：整笔计入
  assert_eq(@moon_labor.prorated_bonus_cents(12000000L, 12, 12), 12000000L)
  // 只有 6 个月落在窗口内：计入一半
  assert_eq(@moon_labor.prorated_bonus_cents(12000000L, 12, 6), 6000000L)
  // 窗口月数超过考核期：按考核期封顶，不会超额计入
  assert_eq(@moon_labor.prorated_bonus_cents(12000000L, 12, 18), 12000000L)
  // 季度奖考核期 3 个月、1 个月在窗口内：计入三分之一，四舍五入到分
  assert_eq(@moon_labor.prorated_bonus_cents(100L, 3, 1), 33L)
  assert_eq(@moon_labor.prorated_bonus_cents(101L, 2, 1), 51L)
  // 边界：考核期非正、窗口为 0、负奖金都返回 0
  assert_eq(@moon_labor.prorated_bonus_cents(12000000L, 0, 12), 0L)
  assert_eq(@moon_labor.prorated_bonus_cents(12000000L, 12, 0), 0L)
  assert_eq(@moon_labor.prorated_bonus_cents(-12000000L, 12, 12), 0L)
  // 月薪 1 万元 × 12 + 年终奖 12 万元整笔计入：平均工资 2 万元
  let wages = [
    1000000L, 1000000L, 1000000L, 1000000L, 1000000L, 1000000L, 1000000L, 1000000L,
    1000000L, 1000000L, 1000000L, 1000000L,
  ]
  assert_eq(
    @moon_labor.average_monthly_wage_with_bonus(wages, 12000000L, 12, 12),
    2000000L,
  )
  // 年终奖只有半年落在窗口内：(12 万 + 6 万) ÷ 12 = 1.5 万元
  assert_eq(
    @moon_labor.average_monthly_wage_with_bonus(wages, 12000000L, 12, 6),
    1500000L,
  )
  // 无奖金时与 average_monthly_wage 一致；空数组返回 0
  assert_eq(
    @moon_labor.average_monthly_wage_with_bonus(wages, 0L, 12, 12),
    @moon_labor.average_monthly_wage(wages),
  )
  assert_eq(
    @moon_labor.average_monthly_wage_with_bonus([], 12000000L, 12, 12),
    0L,
  )
}

///|
test "annual leave carryover across years" {
  // 应休 5 天（10）、上年结转 2 天（4）、已休 4 天（8）：剩余 3 天（6）
  let balance = @moon_labor.annual_leave_balance(10, 4, 8, true)
  assert_eq(balance.remaining_x2, 6)
  assert_eq(balance.carryover_x2, 6)
  assert_eq(balance.expired_x2, 0)
  // 不允许跨年：剩余 3 天当年到期，应折算工资而非结转
  let no_carry = @moon_labor.annual_leave_balance(10, 4, 8, false)
  assert_eq(no_carry.remaining_x2, 6)
  assert_eq(no_carry.carryover_x2, 0)
  assert_eq(no_carry.expired_x2, 6)
  // 半天粒度：应休 5 天、已休 4.5 天，剩余半天
  assert_eq(@moon_labor.annual_leave_remaining_x2(10, 0, 9), 1)
  // 恰好休完：剩余 0，结转与作废都为 0
  let exact = @moon_labor.annual_leave_balance(10, 4, 14, true)
  assert_eq(exact.remaining_x2, 0)
  assert_eq(exact.carryover_x2, 0)
  // 已休超过可用（多休）：剩余钳制为 0，不倒扣下一年
  assert_eq(@moon_labor.annual_leave_remaining_x2(10, 0, 16), 0)
  // 负数输入按 0 处理
  let negative = @moon_labor.annual_leave_balance(-10, -4, -8, true)
  assert_eq(negative.remaining_x2, 0)
  assert_eq(@moon_labor.annual_leave_remaining_x2(10, -4, -2), 10)
  // 结转链：今年结转的 3 天成为明年的 carried_in，
  // 明年应休 5 天、已休 8 天后恰好休完
  let next_year = @moon_labor.annual_leave_balance(
    10,
    balance.carryover_x2,
    16,
    true,
  )
  assert_eq(next_year.remaining_x2, 0)
}

///|
test "boundary: negative wages in average wage and notice pay" {
  // 单个负工资按 0 处理，不拉低平均工资到负数
  assert_eq(@moon_labor.average_monthly_wage([-1000000L]), 0L)
  assert_eq(@moon_labor.average_monthly_wage([-1000000L, 1000000L]), 500000L)
  assert_eq(@moon_labor.average_monthly_wage([-1000000L, -2000000L]), 0L)
  // 带奖金版同样钳制负工资
  assert_eq(
    @moon_labor.average_monthly_wage_with_bonus(
      [-1000000L, 1000000L],
      0L,
      12,
      12,
    ),
    500000L,
  )
  let start = @moon_labor.parse_date("2020-03-01").unwrap()
  let end = @moon_labor.parse_date("2023-08-31").unwrap()
  // 平均工资为负且未传上月工资：代通知金按 0，合计不为负
  let negative_avg = @moon_labor.estimate_termination(
    NoFaultNotice,
    start,
    end,
    -1000000L,
    0L,
    0L,
  )
  assert_eq(negative_avg.compensation_cents, 0L)
  assert_eq(negative_avg.notice_pay_cents, 0L)
  assert_eq(negative_avg.total_cents, 0L)
  // 上月工资为正时照常支付，不受负平均工资影响
  let with_last = @moon_labor.estimate_termination(
    NoFaultNotice,
    start,
    end,
    -1000000L,
    0L,
    1100000L,
  )
  assert_eq(with_last.notice_pay_cents, 1100000L)
  assert_eq(with_last.total_cents, 1100000L)
  // 上月工资传负数视为未传，用平均工资代替
  let negative_last = @moon_labor.estimate_termination(
    NoFaultNotice,
    start,
    end,
    1000000L,
    0L,
    -1100000L,
  )
  assert_eq(negative_last.notice_pay_cents, 1000000L)
  assert_eq(negative_last.total_cents, 5000000L)
  // 违法解除在负平均工资下赔偿金也不为负
  let unlawful = @moon_labor.estimate_termination(
    Unlawful,
    start,
    end,
    -1000000L,
    0L,
    0L,
  )
  assert_eq(unlawful.damages_cents, 0L)
  assert_eq(unlawful.total_cents, 0L)
}

///|
test "boundary: average wage uses only the most recent twelve months" {
  let twelve = [
    1000000L, 1000000L, 1000000L, 1000000L, 1000000L, 1000000L, 1000000L, 1000000L,
    1000000L, 1000000L, 1000000L, 1000000L,
  ]
  // 恰好 12 个月：全部计入
  assert_eq(@moon_labor.average_monthly_wage(twelve), 1000000L)
  // 13 个月：最早一个月（13 万元）不计入，只平均最近 12 个月
  let thirteen = [
    13000000L, 1000000L, 1000000L, 1000000L, 1000000L, 1000000L, 1000000L, 1000000L,
    1000000L, 1000000L, 1000000L, 1000000L, 1000000L,
  ]
  assert_eq(@moon_labor.average_monthly_wage(thirteen), 1000000L)
  // 24 个月：前 12 个月月薪 2 万元、最近 12 个月月薪 1 万元，取最近一年
  let twenty_four = [
    2000000L, 2000000L, 2000000L, 2000000L, 2000000L, 2000000L, 2000000L, 2000000L,
    2000000L, 2000000L, 2000000L, 2000000L, 1000000L, 1000000L, 1000000L, 1000000L,
    1000000L, 1000000L, 1000000L, 1000000L, 1000000L, 1000000L, 1000000L, 1000000L,
  ]
  assert_eq(@moon_labor.average_monthly_wage(twenty_four), 1000000L)
  // 带奖金版同样只取最近 12 个月，且除数是窗口月数 12 不是数组长度 13：
  // (最近 12 个月工资 12 万元 + 年终奖 12 万元) ÷ 12 = 2 万元
  assert_eq(
    @moon_labor.average_monthly_wage_with_bonus(thirteen, 12000000L, 12, 12),
    2000000L,
  )
  // 不满 12 个月仍按实际月数平均
  assert_eq(
    @moon_labor.average_monthly_wage_with_bonus(
      [1000000L, 1000000L],
      1200000L,
      12,
      2,
    ),
    1100000L,
  )
}

///|
test "boundary: prorated annual leave capped at full entitlement" {
  // 日历天数超过 365 封顶：折算不超过全年应休天数
  assert_eq(@moon_labor.annual_leave_prorated(10, 366, 0), 10)
  assert_eq(@moon_labor.annual_leave_prorated(10, 730, 0), 10)
  assert_eq(@moon_labor.annual_leave_prorated(5, 10000, 0), 5)
  // 封顶后再减已休天数
  assert_eq(@moon_labor.annual_leave_prorated(5, 10000, 2), 3)
  assert_eq(@moon_labor.annual_leave_prorated(10, 730, 12), 0)
  // 恰好 365 天照常折算满额
  assert_eq(@moon_labor.annual_leave_prorated(10, 365, 0), 10)
}

///|
test "boundary: illegal inputs never produce negative payable amounts" {
  // README 承诺：负数输入统一按 0 处理，不会算出负的应付金额
  assert_eq(@moon_labor.div_round(100L, -3L), 0L)
  assert_eq(@moon_labor.annual_leave_days(-12), 0)
  assert_eq(@moon_labor.no_contract_payable_months(-5), 0)
  assert_eq(@moon_labor.no_contract_double_wage(1000000L, -5), 0L)
  assert_eq(@moon_labor.maternity_allowance_cents(-900000L, 98), 0L)
  assert_eq(@moon_labor.maternity_allowance_cents(900000L, -98), 0L)
  let maternity = @moon_labor.maternity_pay(-900000L, -1200000L, -98)
  assert_eq(maternity.leave_days, 0)
  assert_eq(maternity.allowance_cents, 0L)
  assert_eq(maternity.top_up_cents, 0L)
  assert_eq(maternity.total_cents, 0L)
  // 病假比例为负时按 0 计，仍由最低工资 80% 兜底
  assert_eq(@moon_labor.sick_leave_pay_floor(1000000L, -60L, 250000L), 200000L)
  assert_eq(@moon_labor.hourly_wage_cents(-870000L), 0L)
  assert_eq(@moon_labor.unused_leave_pay(-870000L, 10).total_cents, 0L)
  assert_eq(
    @moon_labor.average_monthly_wage_with_bonus([1000000L], -12000000L, 12, 12),
    1000000L,
  )
}

///|
test "format months x2 including negatives" {
  assert_eq(@moon_labor.format_months_x2(0), "0")
  assert_eq(@moon_labor.format_months_x2(1), "0.5")
  assert_eq(@moon_labor.format_months_x2(7), "3.5")
  assert_eq(@moon_labor.format_months_x2(8), "4")
  // 负数保留负号，不能把 -0.5 显示成 0.5
  assert_eq(@moon_labor.format_months_x2(-1), "-0.5")
  assert_eq(@moon_labor.format_months_x2(-7), "-3.5")
  assert_eq(@moon_labor.format_months_x2(-8), "-4")
}

///|
test "date arithmetic across era, leap day and large offsets" {
  // 跨公元元年：公元 1 年 1 月减 1 个月为公元 0 年 12 月，月份不越界
  let jan_year_one = @moon_labor.parse_date("0001-01-15").unwrap()
  assert_eq(jan_year_one.add_months(-1).to_string(), "0000-12-15")
  assert_eq(jan_year_one.add_months(-13).to_string(), "-0001-12-15")
  assert_eq(jan_year_one.add_months(12).to_string(), "0002-01-15")
  // 跨元年加减天数：公元 1 年 1 月 1 日减 1 天为公元 0 年 12 月 31 日
  let first_day = @moon_labor.parse_date("0001-01-01").unwrap()
  assert_eq(first_day.add_days(-1).to_string(), "0000-12-31")
  // 公元 0 年为闰年，减 366 天回到公元 0 年 1 月 1 日
  assert_eq(first_day.add_days(-366).to_string(), "0000-01-01")
  assert_eq(first_day.add_days(-1).add_days(1).to_string(), "0001-01-01")
  // 闰年 2 月 29 日前后
  let leap_day = @moon_labor.parse_date("2024-02-29").unwrap()
  assert_eq(leap_day.add_days(1).to_string(), "2024-03-01")
  assert_eq(leap_day.add_days(-1).to_string(), "2024-02-28")
  assert_eq(leap_day.add_months(12).to_string(), "2025-02-28")
  assert_eq(leap_day.add_months(48).to_string(), "2028-02-29")
  assert_eq(
    @moon_labor.parse_date("2024-03-01").unwrap().add_days(-1).to_string(),
    "2024-02-29",
  )
  assert_eq(
    @moon_labor.parse_date("2023-03-01").unwrap().add_days(-1).to_string(),
    "2023-02-28",
  )
  // 大偏移常数时间换算：2020-01-01 加 3653 天为 2030-01-01
  // （2020、2024、2028 三个闰年），反向减回
  let start = @moon_labor.parse_date("2020-01-01").unwrap()
  assert_eq(start.add_days(3653).to_string(), "2030-01-01")
  assert_eq(start.add_days(3653).add_days(-3653).to_string(), "2020-01-01")
  assert_eq(start.add_months(120).to_string(), "2030-01-01")
  assert_eq(start.add_months(-120).to_string(), "2010-01-01")
  // 日期差反向为负，跨闰日正确
  assert_eq(
    @moon_labor.days_between(
      @moon_labor.parse_date("2024-03-01").unwrap(),
      @moon_labor.parse_date("2024-02-01").unwrap(),
    ),
    -29L,
  )
  // 月末钳制不可逆是已记录的口径：1 月 31 日逐月加两次到 3 月 28 日
  let jan31 = @moon_labor.parse_date("2023-01-31").unwrap()
  assert_eq(jan31.add_months(1).add_months(1).to_string(), "2023-03-28")
  assert_eq(jan31.add_months(2).to_string(), "2023-03-31")
  // 非法日期字符串与非法结构体日期
  assert_eq(@moon_labor.parse_date("0000-01-01"), None)
  assert_eq(@moon_labor.parse_date("2023-02-29"), None)
  assert_eq(@moon_labor.parse_date("2023-13-01"), None)
  assert_eq(@moon_labor.parse_date("2023-00-10"), None)
  assert_eq(@moon_labor.parse_date("2023-04-31"), None)
  let invalid : @moon_labor.Date = { year: 2023, month: 2, day: 30, }
  assert_eq(invalid.is_valid(), false)
  assert_eq(@moon_labor.service_months(invalid, start), 0)
  assert_eq(@moon_labor.compensation_months_x2(invalid, start), 0)
  assert_eq(@moon_labor.service_months(start, invalid), 0)
}

///|
test "parse yuan strict grouping, signs and overflow" {
  assert_eq(@moon_labor.parse_yuan("1,234,567.89"), Some(123456789L))
  assert_eq(@moon_labor.parse_yuan("¥-500"), Some(-50000L))
  assert_eq(@moon_labor.parse_yuan("-¥500"), Some(-50000L))
  assert_eq(@moon_labor.parse_yuan("+500"), Some(50000L))
  assert_eq(@moon_labor.parse_yuan(".5"), Some(50L))
  assert_eq(@moon_labor.parse_yuan(" 8000 "), Some(800000L))
  assert_eq(@moon_labor.parse_yuan("0008000.50"), Some(800050L))
  // 千分位分组不合法一律拒绝，不猜测用户意图
  assert_eq(@moon_labor.parse_yuan("1,23"), None)
  assert_eq(@moon_labor.parse_yuan(",100"), None)
  assert_eq(@moon_labor.parse_yuan("100,"), None)
  assert_eq(@moon_labor.parse_yuan("1,,000"), None)
  assert_eq(@moon_labor.parse_yuan("1234,567"), None)
  assert_eq(@moon_labor.parse_yuan("500."), None)
  assert_eq(@moon_labor.parse_yuan("¥"), None)
  assert_eq(@moon_labor.parse_yuan("-"), None)
  assert_eq(@moon_labor.parse_yuan("--500"), None)
  assert_eq(@moon_labor.parse_yuan("5 000"), None)
  // 超出 Int64 分范围返回 None，不回绕成负数或小额
  assert_eq(@moon_labor.parse_yuan("99999999999999999999"), None)
  assert_eq(@moon_labor.parse_yuan("92233720368547758.08"), None)
  assert_eq(@moon_labor.parse_yuan("-92233720368547758.09"), None)
  // Int64 边界值可往返
  assert_eq(
    @moon_labor.parse_yuan("92233720368547758.07"),
    Some(9223372036854775807L),
  )
  assert_eq(
    @moon_labor.parse_yuan("-92233720368547758.08"),
    Some(-9223372036854775807L - 1L),
  )
  assert_eq(
    @moon_labor.format_yuan(-9223372036854775807L - 1L),
    "-92,233,720,368,547,758.08",
  )
  assert_eq(
    @moon_labor.parse_yuan(@moon_labor.format_yuan(-9223372036854775807L - 1L)),
    Some(-9223372036854775807L - 1L),
  )
  assert_eq(
    @moon_labor.parse_yuan(@moon_labor.format_yuan(9223372036854775807L)),
    Some(9223372036854775807L),
  )
}

///|
test "div_round and money extremes never wrap negative" {
  let max_cents = 9223372036854775807L
  let min_cents = -9223372036854775807L - 1L
  assert_eq(@moon_labor.div_round(max_cents, 2L), 4611686018427387904L)
  assert_eq(@moon_labor.div_round(min_cents, 2L), -4611686018427387904L)
  assert_eq(@moon_labor.div_round(min_cents, 1L), min_cents)
  assert_eq(@moon_labor.div_round(1L, 2L), 1L)
  assert_eq(@moon_labor.div_round(-1L, 2L), -1L)
  assert_eq(@moon_labor.div_round(3L, 2L), 2L)
  assert_eq(@moon_labor.div_round(-3L, 2L), -2L)
  // 平均工资极值精确：每月都是上限，平均仍为上限
  assert_eq(@moon_labor.average_monthly_wage([max_cents, max_cents]), max_cents)
  assert_eq(
    @moon_labor.average_monthly_wage([
      max_cents, max_cents, max_cents, max_cents, max_cents, max_cents, max_cents,
      max_cents, max_cents, max_cents, max_cents, max_cents,
    ]),
    max_cents,
  )
  // 应付金额极端输入饱和到上限，不回绕为负
  let start = @moon_labor.parse_date("2020-03-01").unwrap()
  let end = @moon_labor.parse_date("2023-08-31").unwrap()
  assert_true(
    @moon_labor.severance(start, end, max_cents, 0L).amount_cents > 0L,
  )
  assert_true(
    @moon_labor.overtime_pay(max_cents, 480, 480, 480).total_cents > 0L,
  )
  assert_true(@moon_labor.unused_leave_pay(max_cents, 10).total_cents > 0L)
  assert_true(@moon_labor.probation_wage_floor(max_cents, 0L) > 0L)
  assert_true(@moon_labor.non_compete_monthly_floor(max_cents) > 0L)
  assert_true(@moon_labor.no_contract_double_wage(max_cents, 12) > 0L)
  assert_true(@moon_labor.maternity_allowance_cents(max_cents, 98) > 0L)
  assert_true(@moon_labor.prorated_bonus_cents(max_cents, 12, 12) > 0L)
  assert_true(@moon_labor.daily_wage_cents(max_cents) > 0L)
  // 当地平均工资极值时三倍封顶计算不溢出、不误判封顶
  let huge_local = @moon_labor.severance(start, end, 1000000L, max_cents)
  assert_eq(huge_local.capped, false)
  assert_eq(huge_local.amount_cents, 4000000L)
  // 大写金额极值不溢出
  assert_true(
    @moon_labor.format_yuan_uppercase(min_cents).contains("负玖京"),
  )
  assert_true(@moon_labor.format_yuan_uppercase(max_cents).contains("玖京"))
}

///|
test "annual leave carryover expires after one year" {
  // 先休上年结转：应休 5 天（10）、结转 2 天（4）、只休 1 天（2），
  // 结转还剩 1 天到期作废，应休 5 天全部可结转，剩余共 6 天
  let balance = @moon_labor.annual_leave_balance(10, 4, 2, true)
  assert_eq(balance.remaining_x2, 12)
  assert_eq(balance.carryover_x2, 10)
  assert_eq(balance.expired_x2, 2)
  // 一天没休：结转 2 天全部到期，应休 5 天结转下一年
  let untouched = @moon_labor.annual_leave_balance(10, 4, 0, true)
  assert_eq(untouched.remaining_x2, 14)
  assert_eq(untouched.carryover_x2, 10)
  assert_eq(untouched.expired_x2, 4)
  // 休满结转再休应休：应休 5 天、结转 2 天、已休 4 天，
  // 结转休完、应休剩 3 天全部结转，无到期
  let fifo = @moon_labor.annual_leave_balance(10, 4, 8, true)
  assert_eq(fifo.carryover_x2, 6)
  assert_eq(fifo.expired_x2, 0)
  // 不允许结转时全部剩余到期
  let no_carry = @moon_labor.annual_leave_balance(10, 4, 2, false)
  assert_eq(no_carry.carryover_x2, 0)
  assert_eq(no_carry.expired_x2, 12)
  // 结转链不能无限续转：今年结转的应休明年成为 carried_in，
  // 明年没休则到期，而不是再结转到下下年
  let next_year = @moon_labor.annual_leave_balance(
    10,
    balance.carryover_x2,
    0,
    true,
  )
  assert_eq(next_year.expired_x2, 10)
  assert_eq(next_year.carryover_x2, 10)
  // 天数极值不回绕为负
  let huge = @moon_labor.annual_leave_balance(2147483647, 2147483647, 0, true)
  assert_true(huge.remaining_x2 > 0)
  assert_true(huge.carryover_x2 > 0)
  assert_eq(@moon_labor.annual_leave_prorated(2147483647, 365, 0), 2147483647)
}

///|
test "capped report shows capped base and months" {
  let start = @moon_labor.parse_date("2005-01-01").unwrap()
  let end = @moon_labor.parse_date("2025-12-31").unwrap()
  // 平均工资 60000 元、当地平均 10000 元：基数封顶 30000 元、年限 12 年
  let estimate = @moon_labor.estimate_termination(
    Negotiated,
    start,
    end,
    6000000L,
    1000000L,
    0L,
  )
  assert_eq(estimate.capped, true)
  assert_eq(estimate.base_cents, 3000000L)
  assert_eq(estimate.months_x2, 24)
  let report = @moon_labor.render_termination_report(
    estimate, start, end, 6000000L,
  )
  assert_true(report.contains("封顶后基数 30,000.00"))
  assert_true(report.contains("补偿月数：12 个月"))
  assert_true(report.contains("360,000.00"))
  // 未封顶报告展示实际基数
  let start2 = @moon_labor.parse_date("2020-03-01").unwrap()
  let end2 = @moon_labor.parse_date("2023-08-31").unwrap()
  let normal = @moon_labor.estimate_termination(
    Negotiated,
    start2,
    end2,
    1000000L,
    0L,
    0L,
  )
  assert_eq(normal.base_cents, 1000000L)
  let normal_report = @moon_labor.render_termination_report(
    normal, start2, end2, 1000000L,
  )
  assert_true(normal_report.contains("测算基数：10,000.00"))
  assert_true(normal_report.contains("补偿月数：4 个月"))
  // 违法解除报告展示赔偿金月数 2N
  let unlawful = @moon_labor.estimate_termination(
    Unlawful,
    start2,
    end2,
    1000000L,
    0L,
    0L,
  )
  let unlawful_report = @moon_labor.render_termination_report(
    unlawful, start2, end2, 1000000L,
  )
  assert_true(unlawful_report.contains("赔偿金月数：8 个月（2N）"))
  assert_true(unlawful_report.contains("违法解除赔偿金"))
  // 工资为 0 时金额行也列示，便于审计
  let zero = @moon_labor.estimate_termination(
    Negotiated,
    start2,
    end2,
    0L,
    0L,
    0L,
  )
  let zero_report = @moon_labor.render_termination_report(
    zero, start2, end2, 0L,
  )
  assert_true(zero_report.contains("| 经济补偿 | 0.00 |"))
  // 日期逆序附核对提醒
  let reversed = @moon_labor.estimate_termination(
    Negotiated,
    end2,
    start2,
    1000000L,
    0L,
    0L,
  )
  let reversed_report = @moon_labor.render_termination_report(
    reversed, end2, start2, 1000000L,
  )
  assert_true(reversed_report.contains("请核对日期"))
  assert_eq(reversed.total_cents, 0L)
}

///|
test "more illegal and extreme inputs" {
  // 病假比例超过 100% 按 100% 封顶，下限不超过本人工资
  assert_eq(@moon_labor.sick_leave_pay_floor(1000000L, 200L, 250000L), 1000000L)
  assert_eq(@moon_labor.sick_leave_pay_floor(1000000L, 100L, 250000L), 1000000L)
  // 产假天数极端参数不回绕
  assert_true(
    @moon_labor.maternity_leave_days(true, 2147483647, 2147483647) > 98,
  )
  assert_eq(@moon_labor.miscarriage_leave_days(-3), 0)
  assert_eq(@moon_labor.miscarriage_leave_days(100), 42)
  // 未签合同月数极端负数不溢出
  assert_eq(@moon_labor.no_contract_payable_months(-2147483647 - 1), 0)
  assert_eq(@moon_labor.format_months_x2(-2147483647 - 1), "-1073741824")
  // 年休假天数极端工龄与负工龄
  assert_eq(@moon_labor.annual_leave_days(2147483647), 15)
  assert_eq(@moon_labor.annual_leave_days(-2147483647 - 1), 0)
  // 加班分钟极值不回绕为负
  assert_true(
    @moon_labor.overtime_pay(870000L, 2147483647, 0, 0).weekday_cents > 0L,
  )
  // 空数组与全负数组平均工资为 0
  assert_eq(@moon_labor.average_monthly_wage([]), 0L)
  assert_eq(
    @moon_labor.average_monthly_wage_with_bonus([], 1000000L, 12, 12),
    0L,
  )
}

///|
test "month-end service period and odd-cent rounding" {
  // 月末入职的期间计算：8 月 31 日入职、次年 2 月 27 日为最后工作日，
  // 六个月期间在 2 月末到期，完整月数按 6 个月计，补偿按一年计
  let aug31 = @moon_labor.parse_date("2020-08-31").unwrap()
  let feb27 = @moon_labor.parse_date("2021-02-27").unwrap()
  assert_eq(@moon_labor.service_months(aug31, feb27), 6)
  assert_eq(@moon_labor.compensation_months_x2(aug31, feb27), 2)
  // 2 月 29 日入职、次年 2 月 27 日离职：满一年期间在 2 月末到期
  let leap_start = @moon_labor.parse_date("2024-02-29").unwrap()
  assert_eq(
    @moon_labor.compensation_months_x2(
      leap_start,
      @moon_labor.parse_date("2025-02-27").unwrap(),
    ),
    2,
  )
  // 差一天满一年仍是十一个月零头，按六个月以上不满一年计一年
  assert_eq(
    @moon_labor.compensation_months_x2(
      leap_start,
      @moon_labor.parse_date("2025-02-26").unwrap(),
    ),
    2,
  )
  // 不满六个月差一天：半个月
  assert_eq(
    @moon_labor.compensation_months_x2(
      leap_start,
      @moon_labor.parse_date("2024-08-27").unwrap(),
    ),
    1,
  )
  // 奇数分四舍五入：基数 100.01 元、半个月补偿 = 50.005 元 -> 50.01 元
  let day = @moon_labor.parse_date("2026-12-11").unwrap()
  assert_eq(@moon_labor.severance(day, day, 10001L, 0L).amount_cents, 5001L)
  // 加班费逐档手算：月工资 1000 元，每档 1 分钟
  let overtime = @moon_labor.overtime_pay(100000L, 1, 1, 1)
  assert_eq(overtime.weekday_cents, 14L)
  assert_eq(overtime.rest_day_cents, 19L)
  assert_eq(overtime.holiday_cents, 29L)
  // 未休年假半天手算：月工资 1000 元
  let leave = @moon_labor.unused_leave_pay(100000L, 1)
  assert_eq(leave.total_cents, 6897L)
  assert_eq(leave.additional_cents, 4598L)
  assert_eq(@moon_labor.daily_wage_cents(100000L), 4598L)
  assert_eq(@moon_labor.hourly_wage_cents(100000L), 575L)
  assert_eq(@moon_labor.probation_wage_floor(99999L, 0L), 79999L)
  assert_eq(@moon_labor.non_compete_monthly_floor(99999L), 30000L)
  assert_eq(@moon_labor.maternity_allowance_cents(100000L, 98), 326667L)
}

///|
test "uppercase across sections and round trips" {
  assert_eq(@moon_labor.format_yuan_uppercase(10000000000L), "壹亿元整")
  assert_eq(
    @moon_labor.format_yuan_uppercase(10010010000L),
    "壹亿零壹拾万零壹佰元整",
  )
  assert_eq(@moon_labor.format_yuan_uppercase(100000000000L), "壹拾亿元整")
  assert_eq(@moon_labor.format_yuan_uppercase(100000000000000L), "壹兆元整")
  assert_eq(
    @moon_labor.format_yuan_uppercase(10101010101L),
    "壹亿零壹佰零壹万零壹佰零壹元零壹分",
  )
  assert_eq(
    @moon_labor.format_yuan_uppercase(1000000000000000000L),
    "壹京元整",
  )
  // 日期加减往返与天数差互逆
  let base = @moon_labor.parse_date("2023-06-15").unwrap()
  for n in [0, 1, 30, 365, 366, 3653, -1, -365, -3653] {
    assert_eq(base.add_days(n).add_days(-n).to_string(), "2023-06-15")
    assert_eq(@moon_labor.days_between(base, base.add_days(n)), n.to_int64())
  }
  // 金额格式化与解析往返
  for cents in [0L, 1L, 99L, 100L, 123456789L, -1L, -123456789L] {
    assert_eq(
      @moon_labor.parse_yuan(@moon_labor.format_yuan(cents)),
      Some(cents),
    )
  }
}

///|
test "probation duration cap and overrun compensation" {
  // 第十九条：不满三个月或以完成任务为期限不得约定试用期
  assert_eq(@moon_labor.probation_max_months(2, false), 0)
  assert_eq(@moon_labor.probation_max_months(0, false), 0)
  assert_eq(@moon_labor.probation_max_months(-12, false), 0)
  assert_eq(@moon_labor.probation_max_months(36, true), 0)
  // 三个月以上不满一年不超过一个月
  assert_eq(@moon_labor.probation_max_months(3, false), 1)
  assert_eq(@moon_labor.probation_max_months(11, false), 1)
  // 一年以上不满三年不超过二个月
  assert_eq(@moon_labor.probation_max_months(12, false), 2)
  assert_eq(@moon_labor.probation_max_months(35, false), 2)
  // 三年以上及无固定期限不超过六个月
  assert_eq(@moon_labor.probation_max_months(36, false), 6)
  assert_eq(@moon_labor.probation_max_months(120, false), 6)
  // 一年期合同（上限 2 个月）约定 3 个月试用期、转正月薪 10000 元：
  // 超期 1 个月，赔偿 10000 元
  let overrun = @moon_labor.probation_overrun(12, false, 6, 1000000L)
  assert_eq(overrun.max_probation_months, 2)
  assert_eq(overrun.excess_months_x2, 2)
  assert_eq(overrun.compensation_cents, 1000000L)
  // 不满三个月的合同约定 1 个月试用期：整段都是超期
  let no_probation = @moon_labor.probation_overrun(2, false, 2, 800000L)
  assert_eq(no_probation.max_probation_months, 0)
  assert_eq(no_probation.excess_months_x2, 2)
  assert_eq(no_probation.compensation_cents, 800000L)
  // 约定未超上限：无超期、无赔偿
  let lawful = @moon_labor.probation_overrun(36, false, 12, 1000000L)
  assert_eq(lawful.excess_months_x2, 0)
  assert_eq(lawful.compensation_cents, 0L)
  // 超期半个月按转正月薪一半赔偿，奇数分四舍五入
  let half = @moon_labor.probation_overrun(12, false, 5, 999999L)
  assert_eq(half.excess_months_x2, 1)
  assert_eq(half.compensation_cents, 500000L)
  // 负数参数钳制为 0，不产生负赔偿
  let negative = @moon_labor.probation_overrun(12, false, -6, -1000000L)
  assert_eq(negative.excess_months_x2, 0)
  assert_eq(negative.compensation_cents, 0L)
  let negative_wage = @moon_labor.probation_overrun(12, false, 6, -1000000L)
  assert_eq(negative_wage.compensation_cents, 0L)
  // 极端大额工资下饱和不回绕为负
  let extreme = @moon_labor.probation_overrun(
    12, false, 2147483647, 9223372036854775807L,
  )
  assert_true(extreme.compensation_cents > 0L)
}

///|
test "property: yuan round trip and date inverse over sweeps" {
  // 金额格式化与解析往返：正负扫一遍，含 Int64 两端
  let mut cents = -100000L
  while cents <= 100000L {
    assert_eq(
      @moon_labor.parse_yuan(@moon_labor.format_yuan(cents)),
      Some(cents),
    )
    cents += 997L
  }
  for
    extreme in [
      9223372036854775807L,
      -9223372036854775807L - 1L,
      9223372036854775800L,
      -9223372036854775800L,
    ] {
    assert_eq(
      @moon_labor.parse_yuan(@moon_labor.format_yuan(extreme)),
      Some(extreme),
    )
  }
  // 日期加减互逆且与 days_between 一致，跨闰年 2024-02-29 前后扫
  let base = @moon_labor.parse_date("2023-12-15").unwrap()
  let mut offset = -800
  while offset <= 800 {
    assert_eq(base.add_days(offset).add_days(-offset).to_string(), "2023-12-15")
    assert_eq(
      @moon_labor.days_between(base, base.add_days(offset)),
      offset.to_int64(),
    )
    offset += 1
  }
  // parse_date 与 to_string 往返（含闰日与月末）
  for
    text in [
      "2024-02-29", "2023-02-28", "2000-02-29", "1900-02-28", "2026-01-31", "2026-12-31",
      "0001-01-01", "9999-12-31",
    ] {
    assert_eq(@moon_labor.parse_date(text).unwrap().to_string(), text)
  }
}

///|
test "property: monotonicity and leave balance invariants" {
  // 补偿月数与经济补偿随离职日推后单调不减
  let start = @moon_labor.parse_date("2020-01-15").unwrap()
  let mut prev_months_x2 = -1
  let mut prev_amount = -1L
  let mut offset = 0
  while offset < 3650 {
    let end = start.add_days(offset)
    let months_x2 = @moon_labor.compensation_months_x2(start, end)
    let amount = @moon_labor.severance(start, end, 1000000L, 0L).amount_cents
    assert_true(months_x2 >= prev_months_x2)
    assert_true(amount >= prev_amount)
    prev_months_x2 = months_x2
    prev_amount = amount
    offset += 7
  }
  // 试用期上限随合同期限单调不减
  let mut prev_cap = -1
  let mut contract = 0
  while contract <= 60 {
    let cap = @moon_labor.probation_max_months(contract, false)
    assert_true(cap >= prev_cap)
    prev_cap = cap
    contract += 1
  }
  // 年休假结转不变量：剩余 = 结转 + 到期，各项非负且不超可用总量
  let mut entitlement = 0
  while entitlement <= 30 {
    let mut carried = 0
    while carried <= 20 {
      let mut taken = 0
      while taken <= 40 {
        for allow in [true, false] {
          let balance = @moon_labor.annual_leave_balance(
            entitlement, carried, taken, allow,
          )
          assert_eq(
            balance.remaining_x2,
            balance.carryover_x2 + balance.expired_x2,
          )
          assert_true(balance.remaining_x2 >= 0)
          assert_true(balance.carryover_x2 >= 0)
          assert_true(balance.expired_x2 >= 0)
          assert_true(balance.remaining_x2 <= entitlement + carried)
          if !allow {
            assert_eq(balance.carryover_x2, 0)
          }
        }
        taken += 3
      }
      carried += 2
    }
    entitlement += 2
  }
}
