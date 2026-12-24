///|
/// MoonLabor: 中国劳动权益金额计算库。
///
/// 覆盖《劳动合同法》下最常见的几笔钱：解除/终止劳动合同时的经济补偿
/// （N、N+1、2N）、加班费、带薪年休假天数与未休年假折算工资、
/// 试用期工资下限与期限上限、未签书面劳动合同的二倍工资差额、
/// 竞业限制补偿下限、病假工资下限、产假与生育津贴。
///
/// 所有金额一律以「分」为单位用 Int64 表示，避免浮点误差；
/// 除法结果四舍五入到分。日期用本库的 `Date` 类型（公历）。
///
/// 本库只做金额测算，不构成法律意见；具体个案请咨询专业人士，
/// 各地社保基数、最低工资等地方参数需由调用方传入。

// ---------------------------------------------------------------------------
// 日期
// ---------------------------------------------------------------------------

///|
/// 公历日期。
#derive(Eq, Debug)
pub(all) struct Date {
  year : Int32
  month : Int32
  day : Int32
}

///|
/// 是否为闰年。
pub fn is_leap_year(year : Int32) -> Bool {
  (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

///|
/// 某年某月的天数；月份非法时返回 0。
pub fn days_in_month(year : Int32, month : Int32) -> Int32 {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if is_leap_year(year) { 29 } else { 28 }
    _ => 0
  }
}

///|
/// 日期是否合法（月份 1-12、日在当月范围内、年份为正）。
pub fn Date::is_valid(self : Date) -> Bool {
  self.year > 0 &&
  self.month >= 1 &&
  self.month <= 12 &&
  self.day >= 1 &&
  self.day <= days_in_month(self.year, self.month)
}

///|
fn is_digit(c : Char) -> Bool {
  c >= '0' && c <= '9'
}

///|
fn digits_to_int(chars : Array[Char], start : Int32, count : Int32) -> Int32 {
  let mut value = 0
  for i in 0..<count {
    value = value * 10 + (chars[start + i].to_int() - '0'.to_int())
  }
  value
}

///|
/// 解析 `YYYY-MM-DD` 格式日期；格式不对或日期不合法时返回 None。
pub fn parse_date(s : String) -> Date? {
  let chars = s.to_array()
  if chars.length() != 10 || chars[4] != '-' || chars[7] != '-' {
    return None
  }
  for i in [0, 1, 2, 3, 5, 6, 8, 9] {
    if !is_digit(chars[i]) {
      return None
    }
  }
  let date = {
    year: digits_to_int(chars, 0, 4),
    month: digits_to_int(chars, 5, 2),
    day: digits_to_int(chars, 8, 2),
  }
  if date.is_valid() {
    Some(date)
  } else {
    None
  }
}

///|
fn pad2(n : Int32) -> String {
  let value = n.to_int64()
  let abs_value = if value < 0L { -value } else { value }
  let body = if abs_value < 10L {
    "0" + abs_value.to_string()
  } else {
    abs_value.to_string()
  }
  if value < 0L {
    "-" + body
  } else {
    body
  }
}

///|
/// 格式化为 `YYYY-MM-DD`。年份不足四位时补零；年份为负时带负号
/// （如 `-0001-12-31`），月份/日非法时也按带符号的补零形式输出，
/// 不会拼出 `00-5` 这类残缺字符串。注意 `parse_date` 只接受
/// 正年份的合法日期，负年份字符串不能反向解析。
pub fn Date::to_string(self : Date) -> String {
  let year_value = self.year.to_int64()
  let abs_year = if year_value < 0L { -year_value } else { year_value }
  let mut year_str = abs_year.to_string()
  while year_str.length() < 4 {
    year_str = "0" + year_str
  }
  if year_value < 0L {
    year_str = "-" + year_str
  }
  year_str + "-" + pad2(self.month) + "-" + pad2(self.day)
}

///|
/// 比较两个日期：self 在 other 之前返回 -1，相同返回 0，之后返回 1。
pub fn Date::compare(self : Date, other : Date) -> Int32 {
  if self.year != other.year {
    if self.year < other.year {
      -1
    } else {
      1
    }
  } else if self.month != other.month {
    if self.month < other.month {
      -1
    } else {
      1
    }
  } else if self.day != other.day {
    if self.day < other.day {
      -1
    } else {
      1
    }
  } else {
    0
  }
}

///|
/// 向下取整除法（除数须为正）。MoonBit 的 `/` 向零截断，
/// 负数时与向下取整相差 1，跨公元元年的日期换算必须用这个。
fn floor_div(a : Int64, b : Int64) -> Int64 {
  let q = a / b
  if a % b != 0L && a < 0L {
    q - 1L
  } else {
    q
  }
}

///|
/// 把 Int64 年份钳制到 Int32 可表示范围，避免极端输入回绕。
fn clamp_year(year : Int64) -> Int32 {
  if year > 2147483647L {
    2147483647
  } else if year < -2147483648L {
    -2147483647 - 1
  } else {
    year.to_int()
  }
}

///|
/// 距公元 1 年 1 月 1 日的天数序号（该日为 0），用于日期差计算。
/// 月份超出 1-12 时按年月归一化（如 13 月视为下一年 1 月），
/// 日超出当月天数时顺延到下月，与 `add_days` 的归一化口径一致；
/// 年份为 0 或负数时按天文纪年（有公元 0 年）推算，保证
/// 跨元年加减天数/月份前后一致。
fn day_number(d : Date) -> Int64 {
  let total_months = d.year.to_int64() * 12L + (d.month.to_int64() - 1L)
  let year = floor_div(total_months, 12L)
  let month = (total_months - year * 12L + 1L).to_int()
  let y = year - 1L
  let mut days = y * 365L +
    floor_div(y, 4L) -
    floor_div(y, 100L) +
    floor_div(y, 400L)
  let mut m = 1
  while m < month {
    days += days_in_month(clamp_year(year), m).to_int64()
    m += 1
  }
  days + (d.day.to_int64() - 1L)
}

///|
/// 从 start 到 end 的天数差（end - start）；同一天为 0，
/// end 早于 start 时为负数。
pub fn days_between(start : Date, end : Date) -> Int64 {
  day_number(end) - day_number(start)
}

///|
/// 天数序号换算回日期（`day_number` 的逆运算），
/// 用 400 年周期（146097 天）做常数时间换算，
/// 加减任意天数都不会逐月循环。
fn date_from_day_number(z : Int64) -> Date {
  // 改以公元 0 年 3 月 1 日为原点，闰日落在周期末尾便于整除
  let shifted = z + 306L
  let era = floor_div(shifted, 146097L)
  let doe = shifted - era * 146097L
  let yoe = (doe - doe / 1460L + doe / 36524L - doe / 146096L) / 365L
  let doy = doe - (365L * yoe + yoe / 4L - yoe / 100L)
  let mp = (5L * doy + 2L) / 153L
  let day = doy - (153L * mp + 2L) / 5L + 1L
  let month = if mp < 10L { mp + 3L } else { mp - 9L }
  let year = yoe + era * 400L + (if month <= 2L { 1L } else { 0L })
  { year: clamp_year(year), month: month.to_int(), day: day.to_int(), }
}

///|
/// 日期加 n 天（n 可为负）。跨年、跨闰年 2 月 29 日均按公历推算；
/// 结果早于公元 1 年时年份为 0 或负数（天文纪年），
/// 此时 `is_valid` 为 false，但加减运算本身前后一致。
pub fn Date::add_days(self : Date, n : Int32) -> Date {
  date_from_day_number(day_number(self) + n.to_int64())
}

///|
/// 日期加 n 个月；目标月没有对应日时取当月最后一天（如 1 月 31 日加
/// 1 个月为 2 月 28/29 日）。n 可为负，跨公元元年时月份始终落在
/// 1-12（如公元 1 年 1 月减 1 个月为公元 0 年 12 月）。
/// 注意月末钳制使加法不可逆：1 月 31 日加 1 个月再加 1 个月
/// 得到 3 月 28 日而非 3 月 31 日。
pub fn Date::add_months(self : Date, n : Int32) -> Date {
  let total = self.year.to_int64() * 12L +
    (self.month.to_int64() - 1L) +
    n.to_int64()
  let year = floor_div(total, 12L)
  let month = (total - year * 12L + 1L).to_int()
  let max_day = days_in_month(clamp_year(year), month)
  let day = if self.day > max_day {
    max_day
  } else if self.day < 1 {
    1
  } else {
    self.day
  }
  { year: clamp_year(year), month, day, }
}

// ---------------------------------------------------------------------------
// 金额（分）
// ---------------------------------------------------------------------------

///|
/// 整数除法四舍五入（除数须为正，除数非正时返回 0）：
/// 结果向最近的整数取整，恰为一半时向远离零的方向取整。
/// 用商和余数实现，分子取 Int64 极值时也不会溢出回绕。
pub fn div_round(numerator : Int64, denominator : Int64) -> Int64 {
  if denominator <= 0L {
    return 0L
  }
  let quotient = numerator / denominator
  let remainder = numerator % denominator
  let abs_remainder = if remainder < 0L { -remainder } else { remainder }
  // abs_remainder < denominator，比较 2*abs_remainder 与 denominator
  // 改写为 abs_remainder >= denominator - abs_remainder 防溢出
  if abs_remainder >= denominator - abs_remainder {
    if numerator < 0L {
      quotient - 1L
    } else {
      quotient + 1L
    }
  } else {
    quotient
  }
}

///|
/// 非负 Int64 饱和乘法：结果超过 Int64 上限时钳制到上限，
/// 而不是回绕成负数。金额测算的乘数都先钳制为非负，
/// 极端大额输入下应付金额饱和、不为负。
fn mul_sat_non_negative(a : Int64, b : Int64) -> Int64 {
  if a <= 0L || b <= 0L {
    return 0L
  }
  if a > 9223372036854775807L / b {
    9223372036854775807L
  } else {
    a * b
  }
}

///|
/// 非负 Int64 饱和加法，口径同 `mul_sat_non_negative`。
fn add_sat_non_negative(a : Int64, b : Int64) -> Int64 {
  let x = if a < 0L { 0L } else { a }
  let y = if b < 0L { 0L } else { b }
  if x > 9223372036854775807L - y {
    9223372036854775807L
  } else {
    x + y
  }
}

///|
/// 负数按 0 处理：工资、天数、分钟数等测算输入不应为负，
/// 传入负数时统一钳制为 0，避免算出负的应付金额。
fn clamp_non_negative(value : Int64) -> Int64 {
  if value < 0L {
    0L
  } else {
    value
  }
}

///|
fn clamp_non_negative_int(value : Int32) -> Int32 {
  if value < 0 {
    0
  } else {
    value
  }
}

///|
/// 把分格式化为元字符串，带千分位和两位小数，如 `12,345.67`、`-500.00`。
pub fn format_yuan(cents : Int64) -> String {
  let negative = cents < 0L
  // 分别对元和分取绝对值，避免 cents 为 Int64 最小值时取负溢出
  let yuan = if negative { -(cents / 100L) } else { cents / 100L }
  let frac = if negative { -(cents % 100L) } else { cents % 100L }
  let digits = yuan.to_string().to_array()
  let sb = StringBuilder()
  if negative {
    sb.write_string("-")
  }
  for i in 0..<digits.length() {
    if i > 0 && (digits.length() - i) % 3 == 0 {
      sb.write_char(',')
    }
    sb.write_char(digits[i])
  }
  sb.write_char('.')
  if frac < 10L {
    sb.write_char('0')
  }
  sb.write_string(frac.to_string())
  sb.to_string()
}

///|
/// 解析元金额字符串为分。接受可选的正负号与 `¥`/`￥` 前缀
/// （符号可在货币符号前或后，如 `-¥500`、`¥-500`）、千分位逗号
/// 和最多两位小数，如 `¥12,345.67`、`8000`、`-500.5`、`.5`；
/// 首尾空格/制表符忽略。千分位逗号必须按三位一组正确分组
/// （`1,23`、`,100`、`100,` 都不合法）；金额超出 Int64 分
/// 可表示范围时返回 None，不回绕。格式不合法时返回 None。
pub fn parse_yuan(s : String) -> Int64? {
  let chars = s.to_array()
  let mut i = 0
  while i < chars.length() && (chars[i] == ' ' || chars[i] == '\t') {
    i += 1
  }
  let mut negative = false
  let mut seen_sign = false
  if i < chars.length() && (chars[i] == '-' || chars[i] == '+') {
    negative = chars[i] == '-'
    seen_sign = true
    i += 1
  }
  if i < chars.length() && (chars[i] == '¥' || chars[i] == '￥') {
    i += 1
    if !seen_sign && i < chars.length() && (chars[i] == '-' || chars[i] == '+') {
      negative = chars[i] == '-'
      i += 1
    }
  }
  // 整数部分：数字与千分位逗号，逗号分组必须合法，元数不得溢出
  let mut yuan : Int64 = 0L
  let mut seen_digit = false
  let mut seen_comma = false
  let mut group_len = 0
  let mut first_group = true
  while i < chars.length() && (is_digit(chars[i]) || chars[i] == ',') {
    if chars[i] == ',' {
      if group_len == 0 {
        return None
      }
      if first_group {
        if group_len > 3 {
          return None
        }
        first_group = false
      } else if group_len != 3 {
        return None
      }
      seen_comma = true
      group_len = 0
    } else {
      seen_digit = true
      group_len += 1
      let digit = (chars[i].to_int() - '0'.to_int()).to_int64()
      // 分的上限对应元上限 92233720368547758，超过即溢出
      if yuan > (92233720368547758L - digit) / 10L {
        return None
      }
      yuan = yuan * 10L + digit
    }
    i += 1
  }
  if seen_comma && group_len != 3 {
    return None
  }
  let mut frac : Int64 = 0L
  if i < chars.length() && chars[i] == '.' {
    i += 1
    let mut frac_digits = 0
    while i < chars.length() && is_digit(chars[i]) {
      frac_digits += 1
      if frac_digits > 2 {
        return None
      }
      frac = frac * 10L + (chars[i].to_int() - '0'.to_int()).to_int64()
      i += 1
    }
    if frac_digits == 0 {
      return None
    }
    seen_digit = true
    if frac_digits == 1 {
      frac *= 10L
    }
  }
  if !seen_digit {
    return None
  }
  while i < chars.length() && (chars[i] == ' ' || chars[i] == '\t') {
    i += 1
  }
  if i != chars.length() {
    return None
  }
  // 元数恰为上限时，分不得超过正数 7 分 / 负数 8 分（Int64 边界）
  if yuan == 92233720368547758L {
    if negative && frac > 8L {
      return None
    }
    if !negative && frac > 7L {
      return None
    }
  }
  let cents = yuan * 100L
  Some(if negative { -cents - frac } else { cents + frac })
}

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

// ---------------------------------------------------------------------------
// 报告渲染
// ---------------------------------------------------------------------------

///|
/// 把「月数 × 2」格式化为可读月数，如 8 -> `4`，7 -> `3.5`。
/// 负数保留负号，如 -1 -> `-0.5`，-7 -> `-3.5`。
pub fn format_months_x2(months_x2 : Int32) -> String {
  let value = months_x2.to_int64()
  let sign = if value < 0L { "-" } else { "" }
  let abs_x2 = if value < 0L { -value } else { value }
  if abs_x2 % 2L == 0L {
    sign + (abs_x2 / 2L).to_string()
  } else {
    sign + (abs_x2 / 2L).to_string() + ".5"
  }
}

///|
/// 把解除/终止测算结果渲染为 Markdown 报告，便于贴到沟通记录或工单中。
/// 报告展示测算实际采用的补偿月数与工资基数：触发三倍封顶时
/// 月数已按十二年截断、基数已按当地平均工资三倍封顶，报告会
/// 单独列出封顶后基数，不会拿未封顶的平均工资和年限误导核对；
/// 违法解除时展示赔偿金月数（2N）。金额为 0 的项目也列示，
/// 便于审计。日期不合法或最后工作日早于入职日期时附核对提醒。
/// 报告末尾附免责声明。
pub fn render_termination_report(
  estimate : TerminationEstimate,
  start : Date,
  end : Date,
  avg_monthly_cents : Int64,
) -> String {
  let sb = StringBuilder()
  sb.write_string("# 解除/终止劳动合同金额测算\n\n")
  sb.write_string("- 情形：" + estimate.kind.label() + "\n")
  sb.write_string(
    "- 入职日期：" +
    start.to_string() +
    "，最后工作日：" +
    end.to_string() +
    "\n",
  )
  sb.write_string(
    "- 工作年限完整月数：" +
    service_months(start, end).to_string() +
    " 个月\n",
  )
  if estimate.kind == Unlawful {
    sb.write_string(
      "- 赔偿金月数：" +
      format_months_x2(estimate.months_x2) +
      " 个月（2N）\n",
    )
  } else {
    sb.write_string(
      "- 补偿月数：" + format_months_x2(estimate.months_x2) + " 个月\n",
    )
  }
  sb.write_string(
    "- 前十二个月平均工资：" +
    format_yuan(clamp_non_negative(avg_monthly_cents)) +
    " 元\n",
  )
  if estimate.capped {
    sb.write_string(
      "- 已触发三倍封顶：封顶后基数 " +
      format_yuan(estimate.base_cents) +
      " 元/月，年限最高按十二年计算\n",
    )
  } else {
    sb.write_string(
      "- 测算基数：" + format_yuan(estimate.base_cents) + " 元/月\n",
    )
  }
  if !start.is_valid() || !end.is_valid() || end.compare(start) < 0 {
    sb.write_string(
      "- 注意：日期不合法或最后工作日早于入职日期，请核对日期后重新测算\n",
    )
  }
  sb.write_string("\n| 项目 | 金额（元） |\n| --- | ---: |\n")
  match estimate.kind {
    Unlawful =>
      sb.write_string(
        "| 违法解除赔偿金 | " +
        format_yuan(estimate.damages_cents) +
        " |\n",
      )
    NoFaultNotice => {
      sb.write_string(
        "| 经济补偿 | " + format_yuan(estimate.compensation_cents) + " |\n",
      )
      sb.write_string(
        "| 代通知金 | " + format_yuan(estimate.notice_pay_cents) + " |\n",
      )
    }
    _ =>
      sb.write_string(
        "| 经济补偿 | " + format_yuan(estimate.compensation_cents) + " |\n",
      )
  }
  sb.write_string(
    "| **合计** | **" + format_yuan(estimate.total_cents) + "** |\n",
  )
  sb.write_string(
    "\n> 本测算仅供参考，不构成法律意见；实际金额以劳动合同、工资记录" +
    "及当地政策为准。\n",
  )
  sb.to_string()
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

// ---------------------------------------------------------------------------
// 中文大写金额（财务票据场景）
// ---------------------------------------------------------------------------

///|
/// 把分格式化为中文大写金额，如 1234567 分 ->
/// `壹万贰仟叁佰肆拾伍元陆角柒分`，供解除协议、收据、工资条等
/// 需要大写金额的财务场景使用，避免涂改。
///
/// 写法约定：整数部分按四位分级（万、亿、兆、京），连续的零只写
/// 一个「零」，级末的零不写；角、分都为零时以「整」结尾，角为零
/// 而分不为零时写「零」再写分。负数以「负」开头。
pub fn format_yuan_uppercase(cents : Int64) -> String {
  let digit_names = [
    "零", "壹", "贰", "叁", "肆", "伍", "陆", "柒", "捌", "玖",
  ]
  let small_units = ["", "拾", "佰", "仟"]
  let section_units = ["", "万", "亿", "兆", "京"]
  let negative = cents < 0L
  // 分别对元、角、分取绝对值，避免 cents 为 Int64 最小值时取负溢出
  let yuan = if negative { -(cents / 100L) } else { cents / 100L }
  let jiao = (if negative { -(cents % 100L / 10L) } else { cents % 100L / 10L }).to_int()
  let fen = (if negative { -(cents % 10L) } else { cents % 10L }).to_int()
  let sb = StringBuilder()
  if negative {
    sb.write_string("负")
  }
  if yuan == 0L {
    sb.write_string("零")
  } else {
    let digits = yuan.to_string().to_array()
    let mut zero_pending = false
    let mut section_nonzero = false
    for i in 0..<digits.length() {
      let pos = digits.length() - 1 - i
      let digit = digits[i].to_int() - '0'.to_int()
      if digit == 0 {
        zero_pending = true
      } else {
        if zero_pending {
          sb.write_string("零")
          zero_pending = false
        }
        sb.write_string(digit_names[digit])
        sb.write_string(small_units[pos % 4])
        section_nonzero = true
      }
      if pos % 4 == 0 && pos > 0 {
        if section_nonzero {
          sb.write_string(section_units[pos / 4])
        }
        section_nonzero = false
      }
    }
  }
  sb.write_string("元")
  if jiao == 0 && fen == 0 {
    sb.write_string("整")
  } else {
    if jiao > 0 {
      sb.write_string(digit_names[jiao] + "角")
    } else {
      sb.write_string("零")
    }
    if fen > 0 {
      sb.write_string(digit_names[fen] + "分")
    } else {
      sb.write_string("整")
    }
  }
  sb.to_string()
}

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
