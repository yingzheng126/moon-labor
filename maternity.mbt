// ---------------------------------------------------------------------------
// 产假与生育津贴（《女职工劳动保护特别规定》第七条；
// 《社会保险法》第五十六条）
// ---------------------------------------------------------------------------

///|
/// 产假天数：正常产假 98 天（其中产前可休 15 天）；难产的增加
/// 15 天；生育多胞胎的，每多生育 1 个婴儿增加 15 天。
/// 各省（区、市）普遍另有延长产假（奖励假）的规定，天数不一，
/// 由调用方以 `local_extra_days` 传入（如当地延长 60 天则传 60），
/// 本库不硬编码任何地方天数。负数参数按 0 处理。
pub fn maternity_leave_days(
  difficult_birth : Bool,
  extra_babies : Int32,
  local_extra_days : Int32,
) -> Int32 {
  let mut days : Int64 = 98L
  if difficult_birth {
    days += 15L
  }
  if extra_babies > 0 {
    days += extra_babies.to_int64() * 15L
  }
  if local_extra_days > 0 {
    days += local_extra_days.to_int64()
  }
  if days > 2147483647L {
    2147483647
  } else {
    days.to_int()
  }
}

///|
/// 流产产假天数：怀孕未满 4 个月流产的，享受 15 天产假；
/// 怀孕满 4 个月流产的，享受 42 天产假。
/// `pregnancy_months` 为流产时的怀孕月数；非正数返回 0。
pub fn miscarriage_leave_days(pregnancy_months : Int32) -> Int32 {
  if pregnancy_months <= 0 {
    0
  } else if pregnancy_months < 4 {
    15
  } else {
    42
  }
}

///|
/// 生育津贴金额（分）：按照职工所在用人单位上年度职工月平均工资
/// 计发，通行公式为月平均工资 ÷ 30 × 产假天数。
/// `employer_avg_monthly_cents` 为用人单位上年度职工月平均工资（分），
/// 由调用方按当地社保经办口径确认；结果四舍五入到分。
/// 负数参数按 0 处理。
pub fn maternity_allowance_cents(
  employer_avg_monthly_cents : Int64,
  leave_days : Int32,
) -> Int64 {
  if employer_avg_monthly_cents <= 0L || leave_days <= 0 {
    return 0L
  }
  div_round(
    mul_sat_non_negative(employer_avg_monthly_cents, leave_days.to_int64()),
    30L,
  )
}

///|
/// 产假期间待遇测算结果，津贴与单位补足差额分开列示。
#derive(Eq, Debug)
pub(all) struct MaternityPayResult {
  /// 产假天数
  leave_days : Int32
  /// 生育津贴（分），由生育保险基金支付
  allowance_cents : Int64
  /// 按本人工资标准折算的产假期间应得（分）：本人工资 ÷ 30 × 天数
  wage_equivalent_cents : Int64
  /// 单位补足差额（分）：津贴低于本人工资标准时补足的部分；
  /// 津贴不低于本人工资时为 0
  top_up_cents : Int64
  /// 产假期间合计（分）= 津贴 + 补足差额
  total_cents : Int64
}

///|
/// 产假期间待遇测算。多数地区规定生育津贴低于本人工资标准的，
/// 差额部分由用人单位补足；高于本人工资的，单位不再补足。
/// 本函数按此通行口径测算，`own_monthly_wage_cents` 为本人产假前
/// 工资标准（分）。当地口径不同时请以当地规定为准。
pub fn maternity_pay(
  employer_avg_monthly_cents : Int64,
  own_monthly_wage_cents : Int64,
  leave_days : Int32,
) -> MaternityPayResult {
  let allowance = maternity_allowance_cents(
    employer_avg_monthly_cents, leave_days,
  )
  let wage_equivalent = maternity_allowance_cents(
    own_monthly_wage_cents, leave_days,
  )
  let top_up = if wage_equivalent > allowance {
    wage_equivalent - allowance
  } else {
    0L
  }
  {
    leave_days: if leave_days > 0 {
      leave_days
    } else {
      0
    },
    allowance_cents: allowance,
    wage_equivalent_cents: wage_equivalent,
    top_up_cents: top_up,
    total_cents: add_sat_non_negative(allowance, top_up),
  }
}
