// ---------------------------------------------------------------------------
// 加班费（《劳动合同法》第四十四条；月计薪天数 21.75 天）
// ---------------------------------------------------------------------------

///|
/// 日工资（分）= 月工资 ÷ 21.75，四舍五入到分。
pub fn daily_wage_cents(monthly_wage_cents : Int64) -> Int64 {
  div_round(
    mul_sat_non_negative(clamp_non_negative(monthly_wage_cents), 4L),
    87L,
  )
}

///|
/// 小时工资（分）= 月工资 ÷ 21.75 ÷ 8，四舍五入到分。
pub fn hourly_wage_cents(monthly_wage_cents : Int64) -> Int64 {
  div_round(clamp_non_negative(monthly_wage_cents), 174L)
}

///|
/// 加班费测算结果，三个档位分开列示。
#derive(Eq, Debug)
pub(all) struct OvertimeResult {
  /// 工作日延长工作时间：150%
  weekday_cents : Int64
  /// 休息日工作又不能安排补休：200%
  rest_day_cents : Int64
  /// 法定休假日工作：300%
  holiday_cents : Int64
  total_cents : Int64
}

///|
/// 加班费测算。时长以分钟计，避免浮点。
/// 各档位分别按精确公式计算后四舍五入到分：
/// 工作日 = 月工资 × 分钟 ÷ 6960，休息日 ÷ 5220，法定节假日 ÷ 3480
/// （由月工资 ÷ 21.75 ÷ 8 ÷ 60 × 150%/200%/300% 化简得到）。
pub fn overtime_pay(
  monthly_wage_cents : Int64,
  weekday_minutes : Int32,
  rest_day_minutes : Int32,
  holiday_minutes : Int32,
) -> OvertimeResult {
  let wage = clamp_non_negative(monthly_wage_cents)
  let weekday = div_round(
    mul_sat_non_negative(
      wage,
      clamp_non_negative_int(weekday_minutes).to_int64(),
    ),
    6960L,
  )
  let rest_day = div_round(
    mul_sat_non_negative(
      wage,
      clamp_non_negative_int(rest_day_minutes).to_int64(),
    ),
    5220L,
  )
  let holiday = div_round(
    mul_sat_non_negative(
      wage,
      clamp_non_negative_int(holiday_minutes).to_int64(),
    ),
    3480L,
  )
  {
    weekday_cents: weekday,
    rest_day_cents: rest_day,
    holiday_cents: holiday,
    total_cents: add_sat_non_negative(
      add_sat_non_negative(weekday, rest_day),
      holiday,
    ),
  }
}
