// ---------------------------------------------------------------------------
// 经济补偿（《劳动合同法》第四十六条、第四十七条、第八十七条）
// ---------------------------------------------------------------------------

///|
/// 工作年限折算的完整月数。start 为入职日，end 为最后工作日（含当日）。
/// 例：2020-03-01 入职、2023-08-31 离职，完整月数为 42。
/// end 早于 start 时返回 0。
pub fn service_months(start : Date, end : Date) -> Int32 {
  if !start.is_valid() || !end.is_valid() || end.compare(start) < 0 {
    return 0
  }
  let end_exclusive = end.add_days(1)
  let mut months = (end_exclusive.year.to_int64() - start.year.to_int64()) * 12L +
    (end_exclusive.month.to_int64() - start.month.to_int64())
  if months > 2147483647L {
    return 2147483647
  }
  if start.add_months(months.to_int()).compare(end_exclusive) > 0 {
    months -= 1L
  }
  if months < 0L {
    0
  } else if months > 2147483647L {
    2147483647
  } else {
    months.to_int()
  }
}

///|
/// 经济补偿的月数（以半个月为 1 个单位返回，避免浮点）：
/// 每满一年支付一个月工资；六个月以上不满一年的，按一年计算；
/// 不满六个月的，支付半个月工资。
/// 例：工作 3 年 6 个月返回 8（即 4 个月）；工作 5 个月返回 1（半个月）。
pub fn compensation_months_x2(start : Date, end : Date) -> Int32 {
  if !start.is_valid() || !end.is_valid() || end.compare(start) < 0 {
    return 0
  }
  let months = service_months(start, end)
  // 不足整月的零头天数也算工作时间：如入职 15 天、或满 3 年又多 15 天，
  // 零头部分按「不满六个月支付半个月」处理，不能漏掉。
  let has_partial_month = start.add_months(months).compare(end.add_days(1)) < 0
  let years = months / 12
  let remainder = months % 12
  if remainder == 0 && !has_partial_month {
    years * 2
  } else if remainder >= 6 {
    (years + 1) * 2
  } else {
    years * 2 + 1
  }
}

///|
/// 前十二个月窗口内工资的商余分解：数组按时间先后传入，
/// 超过 12 个月时只取最近 12 个月（数组末尾 12 个），更早的月份
/// 不计入；单个负工资按 0 处理。返回（各月工资除以窗口月数的商之和、
/// 余数之和、窗口月数），平均工资 = 商之和 + 余数之和除以窗口月数
/// 四舍五入。这样即使每月工资都接近 Int64 上限，求和也不会溢出，
/// 平均值仍然精确。
fn recent_wages_parts(
  monthly_wages_cents : Array[Int64],
) -> (Int64, Int64, Int32) {
  let count = monthly_wages_cents.length()
  let window = if count > 12 { 12 } else { count }
  if window == 0 {
    return (0L, 0L, 0)
  }
  let divisor = window.to_int64()
  let mut quotient_sum : Int64 = 0L
  let mut remainder_sum : Int64 = 0L
  for i in (count - window)..<count {
    let wage = clamp_non_negative(monthly_wages_cents[i])
    quotient_sum += wage / divisor
    remainder_sum += wage % divisor
  }
  (quotient_sum, remainder_sum, window)
}

///|
/// 解除/终止劳动合同前十二个月的平均工资（分）。
/// 传入实际月份的应发工资数组（按时间先后）：满 12 个月取最近
/// 12 个月平均，传入超过 12 个月时更早的月份不计入；不满 12 个月
/// 按实际工作月数平均（与司法实践一致）。单个负工资按 0 处理。
/// 空数组返回 0。结果四舍五入到分，极端大额工资下也不溢出。
pub fn average_monthly_wage(monthly_wages_cents : Array[Int64]) -> Int64 {
  let (quotient_sum, remainder_sum, window) = recent_wages_parts(
    monthly_wages_cents,
  )
  if window == 0 {
    return 0L
  }
  quotient_sum + div_round(remainder_sum, window.to_int64())
}

///|
/// 经济补偿测算结果。
#derive(Eq, Debug)
pub(all) struct SeveranceResult {
  /// 补偿月数 × 2（半个月为 1）
  months_x2 : Int32
  /// 实际采用的月工资基数（分），可能已被三倍封顶
  base_cents : Int64
  /// 是否触发了「三倍封顶、年限最高十二年」
  capped : Bool
  /// 经济补偿金额（分）
  amount_cents : Int64
}

///|
/// 经济补偿测算。
///
/// - `avg_monthly_cents`：解除/终止前十二个月平均工资（分），
///   可用 `average_monthly_wage` 计算。
/// - `local_avg_monthly_cents`：本地区上年度职工月平均工资（分）；
///   传 0 表示不做封顶判断。平均工资高于其三倍时，按三倍数额支付，
///   且补偿年限最高不超过十二年。
pub fn severance(
  start : Date,
  end : Date,
  avg_monthly_cents : Int64,
  local_avg_monthly_cents : Int64,
) -> SeveranceResult {
  let mut months_x2 = compensation_months_x2(start, end)
  let mut base = clamp_non_negative(avg_monthly_cents)
  let mut capped = false
  let cap_base = mul_sat_non_negative(
    clamp_non_negative(local_avg_monthly_cents),
    3L,
  )
  if local_avg_monthly_cents > 0L && base > cap_base {
    base = cap_base
    capped = true
    if months_x2 > 24 {
      months_x2 = 24
    }
  }
  let amount = div_round(mul_sat_non_negative(base, months_x2.to_int64()), 2L)
  { months_x2, base_cents: base, capped, amount_cents: amount, }
}

///|
/// 解除/终止劳动合同的情形（决定按 N、N+1 还是 2N 测算）。
#derive(Eq, Debug)
pub(all) enum TerminationKind {
  /// 协商一致解除（用人单位提出）：N
  Negotiated
  /// 无过失性辞退（第四十条）未提前三十日通知：N + 代通知金
  NoFaultNotice
  /// 经济性裁员（第四十一条）：N
  EconomicLayoff
  /// 劳动合同期满用人单位不续订：N
  ContractExpiry
  /// 违法解除或终止：赔偿金 2N（不再另付经济补偿）
  Unlawful
}

///|
/// 情形的中文说明。
pub fn TerminationKind::label(self : TerminationKind) -> String {
  match self {
    Negotiated => "协商一致解除（N）"
    NoFaultNotice => "无过失性辞退未提前通知（N+1）"
    EconomicLayoff => "经济性裁员（N）"
    ContractExpiry => "合同期满用人单位不续订（N）"
    Unlawful => "违法解除（2N 赔偿金）"
  }
}

///|
/// 解除/终止劳动合同的金额测算结果，各项分开列示便于核对。
#derive(Eq, Debug)
pub(all) struct TerminationEstimate {
  kind : TerminationKind
  /// 补偿月数 × 2（半个月为 1）；违法解除时为赔偿金对应的月数 × 2。
  /// 触发三倍封顶时已按年限最高十二年截断
  months_x2 : Int32
  /// 实际采用的月工资基数（分）；触发三倍封顶时为当地平均工资三倍，
  /// 与传入的平均工资可能不同，报告中应展示这个数
  base_cents : Int64
  /// 是否触发三倍封顶
  capped : Bool
  /// 经济补偿（分）；违法解除时为 0
  compensation_cents : Int64
  /// 代通知金（分）；仅无过失性辞退未提前通知时非零
  notice_pay_cents : Int64
  /// 违法解除赔偿金（分）；仅违法解除时非零
  damages_cents : Int64
  /// 合计（分）
  total_cents : Int64
}

///|
/// 按情形测算解除/终止劳动合同应付金额。
///
/// - `last_month_wage_cents`：代通知金按上一个月工资标准支付；
///   传 0 或负数时用平均工资代替，平均工资为负时按 0 处理，
///   代通知金不会为负。仅 `NoFaultNotice` 情形用到。
/// - 其余参数同 `severance`。
pub fn estimate_termination(
  kind : TerminationKind,
  start : Date,
  end : Date,
  avg_monthly_cents : Int64,
  local_avg_monthly_cents : Int64,
  last_month_wage_cents : Int64,
) -> TerminationEstimate {
  let base_result = severance(
    start, end, avg_monthly_cents, local_avg_monthly_cents,
  )
  match kind {
    Negotiated | EconomicLayoff | ContractExpiry =>
      {
        kind,
        months_x2: base_result.months_x2,
        base_cents: base_result.base_cents,
        capped: base_result.capped,
        compensation_cents: base_result.amount_cents,
        notice_pay_cents: 0L,
        damages_cents: 0L,
        total_cents: base_result.amount_cents,
      }
    NoFaultNotice => {
      let notice = clamp_non_negative(
        if last_month_wage_cents > 0L {
          last_month_wage_cents
        } else {
          avg_monthly_cents
        },
      )
      {
        kind,
        months_x2: base_result.months_x2,
        base_cents: base_result.base_cents,
        capped: base_result.capped,
        compensation_cents: base_result.amount_cents,
        notice_pay_cents: notice,
        damages_cents: 0L,
        total_cents: add_sat_non_negative(base_result.amount_cents, notice),
      }
    }
    Unlawful => {
      let damages = mul_sat_non_negative(base_result.amount_cents, 2L)
      {
        kind,
        months_x2: base_result.months_x2 * 2,
        base_cents: base_result.base_cents,
        capped: base_result.capped,
        compensation_cents: 0L,
        notice_pay_cents: 0L,
        damages_cents: damages,
        total_cents: damages,
      }
    }
  }
}
