// ---------------------------------------------------------------------------
// 带薪年休假（《职工带薪年休假条例》《企业职工带薪年休假实施办法》）
// ---------------------------------------------------------------------------

///|
/// 全年应休年休假天数，按累计工作年限（月）：
/// 不满 1 年 0 天；满 1 年不满 10 年 5 天；满 10 年不满 20 年 10 天；
/// 满 20 年 15 天。国家法定休假日、休息日不计入年休假。
pub fn annual_leave_days(cumulative_service_months : Int32) -> Int32 {
  if cumulative_service_months < 12 {
    0
  } else if cumulative_service_months < 120 {
    5
  } else if cumulative_service_months < 240 {
    10
  } else {
    15
  }
}

///|
/// 入职或离职当年的年休假折算天数：
/// （当年度在本单位已过日历天数 ÷ 365）× 全年应休天数，折算后不足
/// 1 整天的部分不享受年休假；再减去当年已休天数，最低为 0。
/// 日历天数按 365 封顶（闰年传 366 或误传多年天数时，折算结果
/// 不超过全年应休天数）。
pub fn annual_leave_prorated(
  entitlement_days : Int32,
  calendar_days_in_period : Int32,
  taken_days : Int32,
) -> Int32 {
  let calendar_days = clamp_non_negative_int(calendar_days_in_period)
  let capped_days = if calendar_days > 365 { 365 } else { calendar_days }
  // 用 Int64 计算，应休天数取 Int32 极值时也不溢出
  let accrued = capped_days.to_int64() *
    clamp_non_negative_int(entitlement_days).to_int64() /
    365L
  let remaining = accrued - clamp_non_negative_int(taken_days).to_int64()
  if remaining < 0L {
    0
  } else {
    remaining.to_int()
  }
}

///|
/// 未休年休假工资报酬测算结果。
#derive(Eq, Debug)
pub(all) struct UnusedLeaveResult {
  /// 按日工资 300% 计算的总额（分），含正常工作期间的工资收入
  total_cents : Int64
  /// 在正常工资之外另行支付的部分（分），即 200% 部分
  additional_cents : Int64
}

///|
/// 未休年休假工资报酬：用人单位未安排年休假的，按日工资的 300%
/// 支付，其中包含正常工作期间的工资收入，即另行支付 200%。
/// `unused_days_x2` 为未休天数 × 2（支持半天）。
/// 日工资 = 月工资 ÷ 21.75。
pub fn unused_leave_pay(
  monthly_wage_cents : Int64,
  unused_days_x2 : Int32,
) -> UnusedLeaveResult {
  let wage = clamp_non_negative(monthly_wage_cents)
  let days_x2 = clamp_non_negative_int(unused_days_x2).to_int64()
  {
    total_cents: div_round(
      mul_sat_non_negative(mul_sat_non_negative(wage, days_x2), 2L),
      29L,
    ),
    additional_cents: div_round(
      mul_sat_non_negative(mul_sat_non_negative(wage, days_x2), 4L),
      87L,
    ),
  }
}

///|
/// 病假工资下限（分）：病假工资的支付比例由各地规定（常见为本人工资的
/// 60%–100%，与医疗期长短和工龄有关），由调用方以百分比传入；
/// 同时不得低于当地最低工资标准的 80%。
pub fn sick_leave_pay_floor(
  monthly_wage_cents : Int64,
  ratio_percent : Int64,
  local_minimum_wage_cents : Int64,
) -> Int64 {
  // 支付比例超过 100% 没有意义，按 100% 封顶，避免误传算出超工资的下限
  let ratio = if ratio_percent > 100L {
    100L
  } else {
    clamp_non_negative(ratio_percent)
  }
  let by_ratio = div_round(
    mul_sat_non_negative(clamp_non_negative(monthly_wage_cents), ratio),
    100L,
  )
  let floor = div_round(
    mul_sat_non_negative(clamp_non_negative(local_minimum_wage_cents), 4L),
    5L,
  )
  if by_ratio > floor {
    by_ratio
  } else {
    floor
  }
}

// ---------------------------------------------------------------------------
// 年休假跨年结转（《职工带薪年休假条例》第五条）
// ---------------------------------------------------------------------------

///|
/// 年休假结转测算结果，天数一律以半天为 1 个单位（×2），支持半天。
#derive(Eq, Debug)
pub(all) struct AnnualLeaveBalance {
  /// 当年应休天数 ×2
  entitlement_x2 : Int32
  /// 上年结转到当年的天数 ×2
  carried_in_x2 : Int32
  /// 当年已休天数 ×2
  taken_x2 : Int32
  /// 当年剩余天数 ×2（最低为 0，已休超过可用时不产生负数）
  remaining_x2 : Int32
  /// 可结转到下一年的天数 ×2
  carryover_x2 : Int32
  /// 当年到期作废（或应折算工资）的天数 ×2
  expired_x2 : Int32
}

///|
/// 年休假剩余与跨年结转测算。
///
/// 年休假可以集中、分段或者跨 1 个年度安排。已休天数按
/// 「先休上年结转、再休当年应休」的顺序抵扣（先到期先休），
/// 因此上年结转部分当年没休完的到期作废、不能再结转到下下年，
/// 只有当年应休未休完的部分可以跨年：
/// - `allow_carryover` 为 true 时，当年应休剩余结转下一年
///   （`carryover_x2`），上年结转剩余列为到期（`expired_x2`），
///   到期部分应按未休年休假折算工资；
/// - 为 false 时，全部剩余当年到期（`expired_x2`），无结转。
///
/// 三个天数参数均为半天单位（×2，如 5 天传 10、4.5 天传 9），
/// 负数按 0 处理；已休超过「应休 + 结转」时剩余为 0，不倒扣下一年。
/// 天数取 Int32 极值时内部用 Int64 计算、结果钳制到 Int32 上限，
/// 不回绕为负数。
pub fn annual_leave_balance(
  entitlement_days_x2 : Int32,
  carried_in_days_x2 : Int32,
  taken_days_x2 : Int32,
  allow_carryover : Bool,
) -> AnnualLeaveBalance {
  let entitlement = clamp_non_negative_int(entitlement_days_x2).to_int64()
  let carried_in = clamp_non_negative_int(carried_in_days_x2).to_int64()
  let taken = clamp_non_negative_int(taken_days_x2).to_int64()
  let available = entitlement + carried_in
  let remaining = if taken >= available { 0L } else { available - taken }
  // 先休上年结转：结转剩余到期，应休剩余才可结转
  let carried_remaining = if taken >= carried_in {
    0L
  } else {
    carried_in - taken
  }
  let entitlement_remaining = remaining - carried_remaining
  let carryover = if allow_carryover { entitlement_remaining } else { 0L }
  let expired = remaining - carryover
  let clamp_i32 = fn(value : Int64) -> Int32 {
    if value > 2147483647L {
      2147483647
    } else {
      value.to_int()
    }
  }

  {
    entitlement_x2: clamp_i32(entitlement),
    carried_in_x2: clamp_i32(carried_in),
    taken_x2: clamp_i32(taken),
    remaining_x2: clamp_i32(remaining),
    carryover_x2: clamp_i32(carryover),
    expired_x2: clamp_i32(expired),
  }
}

///|
/// 当年剩余年休假天数（半天单位 ×2）= 应休 + 上年结转 − 已休，
/// 最低为 0。只需剩余天数、不关心结转去向时用这个简版。
pub fn annual_leave_remaining_x2(
  entitlement_days_x2 : Int32,
  carried_in_days_x2 : Int32,
  taken_days_x2 : Int32,
) -> Int32 {
  annual_leave_balance(
    entitlement_days_x2, carried_in_days_x2, taken_days_x2, true,
  ).remaining_x2
}
