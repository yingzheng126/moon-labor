///|
/// 未签书面劳动合同二倍工资差额的可主张月数：
/// 自用工之日起超过一个月不满一年未签的，按月数减 1 计算，
/// 最多 11 个月。`months_employed` 为未签合同期间的用工月数。
pub fn no_contract_payable_months(months_employed : Int32) -> Int32 {
  if months_employed <= 1 {
    return 0
  }
  let payable = months_employed - 1
  if payable < 0 {
    0
  } else if payable > 11 {
    11
  } else {
    payable
  }
}

///|
/// 未签书面劳动合同的二倍工资差额（分）= 月工资 × 可主张月数。
/// 实际主张时各月工资不同，应逐月计算后相加；本函数适用于月工资
/// 相对固定的测算。
pub fn no_contract_double_wage(
  monthly_wage_cents : Int64,
  months_employed : Int32,
) -> Int64 {
  mul_sat_non_negative(
    clamp_non_negative(monthly_wage_cents),
    no_contract_payable_months(months_employed).to_int64(),
  )
}

///|
/// 竞业限制经济补偿的月下限（分）：双方未约定时，按解除/终止前
/// 十二个月平均工资的 30% 支付，且不低于劳动合同履行地最低工资标准
/// （最低工资需调用方另行比较）。
pub fn non_compete_monthly_floor(avg_monthly_cents : Int64) -> Int64 {
  div_round(
    mul_sat_non_negative(clamp_non_negative(avg_monthly_cents), 3L),
    10L,
  )
}
