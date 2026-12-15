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
