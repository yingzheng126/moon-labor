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
