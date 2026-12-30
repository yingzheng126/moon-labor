// ---------------------------------------------------------------------------
// 年终奖分摊（《劳动合同法实施条例》第二十七条）
// ---------------------------------------------------------------------------

///|
/// 把一笔期间性奖金（如年终奖）按比例分摊到解除/终止前十二个月
/// 的窗口内，返回应计入该窗口工资总额的部分（分）。
///
/// 经济补偿的月工资是解除/终止前十二个月的平均工资，包括奖金等
/// 货币性收入。年终奖对应的是一个完整考核期：若考核期只有一部分
/// 落在前十二个月窗口内，只应把落在窗口内的份额计入，避免整笔
/// 奖金抬高或漏计平均工资。
///
/// - `bonus_cents`：奖金总额（分）。
/// - `bonus_period_months`：奖金对应的考核期月数（年终奖通常为 12）。
/// - `months_in_window`：考核期中落在前十二个月窗口内的月数；
///   超过考核期时按考核期封顶（即整笔计入）。
///
/// 考核期非正、奖金或月数为负时返回 0；结果四舍五入到分。
pub fn prorated_bonus_cents(
  bonus_cents : Int64,
  bonus_period_months : Int32,
  months_in_window : Int32,
) -> Int64 {
  if bonus_period_months <= 0 || months_in_window <= 0 {
    return 0L
  }
  let in_window = if months_in_window > bonus_period_months {
    bonus_period_months
  } else {
    months_in_window
  }
  div_round(
    mul_sat_non_negative(clamp_non_negative(bonus_cents), in_window.to_int64()),
    bonus_period_months.to_int64(),
  )
}

///|
/// 计入期间性奖金分摊后的前十二个月平均工资（分）：
/// （窗口内各月应发工资之和 + 分摊进窗口的奖金份额）÷ 实际月数。
///
/// `monthly_wages_cents` 为实际月份的应发工资（不含该笔奖金，
/// 按时间先后传入；超过 12 个月时只取最近 12 个月，与
/// `average_monthly_wage` 一致，单个负工资按 0 处理），
/// 其余参数同 `prorated_bonus_cents`。工资数组为空时返回 0
/// （没有可平均的月份，分摊份额无从落位）。
pub fn average_monthly_wage_with_bonus(
  monthly_wages_cents : Array[Int64],
  bonus_cents : Int64,
  bonus_period_months : Int32,
  months_in_window : Int32,
) -> Int64 {
  let (quotient_sum, remainder_sum, window) = recent_wages_parts(
    monthly_wages_cents,
  )
  if window == 0 {
    return 0L
  }
  let divisor = window.to_int64()
  let bonus_share = prorated_bonus_cents(
    bonus_cents, bonus_period_months, months_in_window,
  )
  // 奖金份额同样做商余分解，极端大额下求和不溢出
  add_sat_non_negative(
    add_sat_non_negative(quotient_sum, bonus_share / divisor),
    div_round(remainder_sum + bonus_share % divisor, divisor),
  )
}
