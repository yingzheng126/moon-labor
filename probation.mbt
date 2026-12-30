// ---------------------------------------------------------------------------
// 其他常见下限与差额
// ---------------------------------------------------------------------------

///|
/// 试用期工资下限（分）：不得低于本单位相同岗位最低档工资或者
/// 劳动合同约定工资的 80%，并不得低于用人单位所在地的最低工资标准。
/// 本函数取约定工资 80% 与当地最低工资两者中的较高者；
/// 同岗位最低档工资更高时，调用方应另行比较。
pub fn probation_wage_floor(
  contract_wage_cents : Int64,
  local_minimum_wage_cents : Int64,
) -> Int64 {
  let eighty_percent = div_round(
    mul_sat_non_negative(clamp_non_negative(contract_wage_cents), 4L),
    5L,
  )
  let minimum = clamp_non_negative(local_minimum_wage_cents)
  if eighty_percent > minimum {
    eighty_percent
  } else {
    minimum
  }
}

///|
/// 试用期期限上限（月），《劳动合同法》第十九条：
/// 以完成一定工作任务为期限或者劳动合同期限不满三个月的，
/// 不得约定试用期；劳动合同期限三个月以上不满一年的，
/// 试用期不得超过一个月；一年以上不满三年的，不得超过二个月；
/// 三年以上固定期限和无固定期限的，不得超过六个月。
///
/// `contract_months` 为劳动合同期限（月）；无固定期限合同传 36
/// 或更大值即可。`task_based` 为 true 表示以完成一定工作任务
/// 为期限，此时一律返回 0。负数期限按不满三个月处理，返回 0。
/// 注意同一用人单位与同一劳动者只能约定一次试用期，
/// 是否构成二次约定需调用方自行判断，本函数不处理。
pub fn probation_max_months(
  contract_months : Int32,
  task_based : Bool,
) -> Int32 {
  if task_based || contract_months < 3 {
    0
  } else if contract_months < 12 {
    1
  } else if contract_months < 36 {
    2
  } else {
    6
  }
}

///|
/// 违法约定试用期的超期测算结果，各项分开列示便于核对。
#derive(Eq, Debug)
pub(all) struct ProbationOverrunResult {
  /// 法定试用期上限（月），见 `probation_max_months`
  max_probation_months : Int32
  /// 约定试用期超过法定上限的部分 × 2（半个月为 1），最低为 0
  excess_months_x2 : Int32
  /// 超期赔偿金（分）：超期部分按转正月工资标准支付
  compensation_cents : Int64
}

///|
/// 违法约定试用期且已履行的超期赔偿测算（《劳动合同法》第八十三条）：
/// 用人单位以劳动者试用期满月工资为标准，按已经履行的超过
/// 法定试用期的期间向劳动者支付赔偿金。
///
/// - `contract_months` / `task_based`：同 `probation_max_months`，
///   先据此确定法定上限。
/// - `agreed_probation_months_x2`：双方约定（且已履行）的试用期
///   长度 × 2，半个月为 1（如约定 3 个月传 6、2.5 个月传 5）。
///   实际超期天数如何折算为半月单位，各地与个案口径不一，
///   本库不做天数折算，由调用方按实际履行期间折算后传入。
/// - `regular_monthly_wage_cents`：试用期满后的月工资（分）。
///
/// 约定未超上限时超期与赔偿均为 0；负数参数按 0 处理，
/// 极端大额工资下金额饱和到 Int64 上限、不回绕为负。
pub fn probation_overrun(
  contract_months : Int32,
  task_based : Bool,
  agreed_probation_months_x2 : Int32,
  regular_monthly_wage_cents : Int64,
) -> ProbationOverrunResult {
  let max_months = probation_max_months(contract_months, task_based)
  let agreed_x2 = clamp_non_negative_int(agreed_probation_months_x2)
  let excess_x2 = if agreed_x2 > max_months * 2 {
    agreed_x2 - max_months * 2
  } else {
    0
  }
  let compensation = div_round(
    mul_sat_non_negative(
      clamp_non_negative(regular_monthly_wage_cents),
      excess_x2.to_int64(),
    ),
    2L,
  )
  {
    max_probation_months: max_months,
    excess_months_x2: excess_x2,
    compensation_cents: compensation,
  }
}

///|
