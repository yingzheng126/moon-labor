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
