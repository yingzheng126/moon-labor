///|
/// 可运行示例：一位员工 2020-03-01 入职、2023-08-31 离职，
/// 前十二个月平均工资 10000 元，测算不同解除情形下应付的金额，
/// 并演示加班费与未休年假折算。
fn run_demo() -> Unit {
  let start = @labor.parse_date("2020-03-01").unwrap()
  let end = @labor.parse_date("2023-08-31").unwrap()
  let avg = @labor.parse_yuan("10000").unwrap()
  for
    kind in [
      @labor.TerminationKind::Negotiated,
      @labor.TerminationKind::NoFaultNotice,
      @labor.TerminationKind::Unlawful,
    ] {
    let estimate = @labor.estimate_termination(kind, start, end, avg, 0L, avg)
    println(@labor.render_termination_report(estimate, start, end, avg))
  }
  let overtime = @labor.overtime_pay(avg, 120, 480, 480)
  println(
    "加班费示例（月工资 10000 元：工作日 2 小时、休息日 8 小时、" +
    "法定节假日 8 小时）：合计 " +
    @labor.format_yuan(overtime.total_cents) +
    " 元",
  )
  let leave = @labor.unused_leave_pay(avg, 10)
  println(
    "未休年假示例（未休 5 天）：另行支付 " +
    @labor.format_yuan(leave.additional_cents) +
    " 元（含正常工资的 300% 总额为 " +
    @labor.format_yuan(leave.total_cents) +
    " 元）",
  )
  // 病假工资下限：月工资 10000 元、当地比例 60%、当地最低工资 2000 元，
  // 取比例金额与最低工资 80% 中的较高者。
  let sick_floor = @labor.sick_leave_pay_floor(avg, 60L, 200000L)
  println(
    "病假工资下限示例（月工资 10000 元、比例 60%、最低工资 2000 元）：" +
    @labor.format_yuan(sick_floor) +
    " 元/月",
  )
  // 产假与生育津贴：正常产假 98 天 + 当地延长 60 天；单位上年度
  // 职工月平均工资 8000 元，本人工资 10000 元，差额由单位补足。
  let maternity_days = @labor.maternity_leave_days(false, 0, 60)
  let maternity = @labor.maternity_pay(800000L, avg, maternity_days)
  println(
    "产假示例（98 天 + 当地延长 60 天 = " +
    maternity_days.to_string() +
    " 天）：生育津贴 " +
    @labor.format_yuan(maternity.allowance_cents) +
    " 元，单位补足 " +
    @labor.format_yuan(maternity.top_up_cents) +
    " 元，合计 " +
    @labor.format_yuan(maternity.total_cents) +
    " 元",
  )
  // 试用期超期赔偿：一年期合同法定上限 2 个月，约定了 3 个月，
  // 超出的 1 个月按转正月薪 10000 元赔偿。
  let probation = @labor.probation_overrun(12, false, 6, avg)
  println(
    "试用期超期示例（一年期合同约定试用期 3 个月，上限 " +
    probation.max_probation_months.to_string() +
    " 个月）：超期赔偿 " +
    @labor.format_yuan(probation.compensation_cents) +
    " 元",
  )
  // 中文大写金额：解除协议、收据等财务票据场景防涂改。
  println(
    "大写金额示例（50,000.00 元）：" +
    @labor.format_yuan_uppercase(5000000L),
  )
}

// ---------------------------------------------------------------------------
// 命令行接口
//
// 无参数：运行上面的演示（与旧版输出兼容）。
// 子命令：termination / overtime / leave / probation，金额参数以元传入，
// 日期为 YYYY-MM-DD；加 --json 输出机器可读 JSON（金额同时给分与元）。
// ---------------------------------------------------------------------------

///|
fn print_help() -> Unit {
  println(
    "MoonLabor — 中国劳动权益金额计算命令行工具\n" +
    "\n" +
    "用法：\n" +
    "  moon run cmd/main                     无参数运行演示\n" +
    "  moon run cmd/main -- <子命令> [选项]   按参数测算\n" +
    "\n" +
    "子命令：\n" +
    "  termination  解除/终止劳动合同补偿（N / N+1 / 2N）\n" +
    "    --kind <negotiated|no-fault|layoff|expiry|unlawful>  解除情形（默认 negotiated）\n" +
    "    --start <YYYY-MM-DD>   入职日期（必填）\n" +
    "    --end <YYYY-MM-DD>     最后工作日（必填）\n" +
    "    --avg <元>             前十二个月平均工资（必填）\n" +
    "    --last <元>            上一个月工资，代通知金用（默认同 --avg）\n" +
    "    --local-avg <元>       本地区上年度职工月平均工资，三倍封顶用（默认不封顶）\n" +
    "  overtime     加班费（工作日 150% / 休息日 200% / 法定节假日 300%）\n" +
    "    --wage <元>            月工资（必填）\n" +
    "    --weekday-min <分钟>   工作日加班分钟数（默认 0）\n" +
    "    --rest-min <分钟>      休息日加班分钟数（默认 0）\n" +
    "    --holiday-min <分钟>   法定节假日加班分钟数（默认 0）\n" +
    "  leave        未休年休假工资报酬（300%，另行支付 200%）\n" +
    "    --wage <元>            月工资（必填）\n" +
    "    --unused-days <天>     未休天数，可为半天如 2.5（必填）\n" +
    "    --service-months <月>  累计工作月数，给出时附带全年应休天数\n" +
    "  probation    试用期期限上限与超期赔偿（劳动合同法第十九、八十三条）\n" +
    "    --contract-months <月> 劳动合同期限（必填）\n" +
    "    --agreed-months <月>   约定试用期，可为半月如 2.5（必填）\n" +
    "    --wage <元>            试用期满月工资（必填）\n" +
    "    --task-based           以完成一定工作任务为期限（不得约定试用期）\n" +
    "\n" +
    "通用选项：\n" +
    "  --json       输出 JSON（金额字段 *_cents 为分，*_yuan 为元字符串）\n" +
    "  --help, -h   显示本帮助\n" +
    "\n" +
    "示例：\n" +
    "  moon run cmd/main -- termination --kind no-fault --start 2020-03-01 --end 2023-08-31 --avg 10000\n" +
    "  moon run cmd/main -- overtime --wage 10000 --weekday-min 120 --rest-min 480 --json\n" +
    "  moon run cmd/main -- leave --wage 10000 --unused-days 5 --service-months 120\n" +
    "\n" +
    "本工具只做金额测算，不构成法律意见。",
  )
}

///|
/// 取 `--name value` 形式的选项值；不存在返回 None。
fn opt_value(args : Array[String], name : String) -> String? {
  for i in 0..<args.length() {
    if args[i] == name && i + 1 < args.length() {
      return Some(args[i + 1])
    }
  }
  None
}

///|
fn has_flag(args : Array[String], name : String) -> Bool {
  for arg in args {
    if arg == name {
      return true
    }
  }
  false
}

///|
/// 解析十进制整数（可带正负号）；非法返回 None。
fn parse_int(s : String) -> Int32? {
  let chars = s.to_array()
  if chars.length() == 0 {
    return None
  }
  let mut i = 0
  let mut sign = 1
  if chars[0] == '-' || chars[0] == '+' {
    if chars[0] == '-' {
      sign = -1
    }
    i = 1
  }
  if i >= chars.length() {
    return None
  }
  let mut value = 0
  while i < chars.length() {
    let c = chars[i]
    if c < '0' || c > '9' {
      return None
    }
    value = value * 10 + (c.to_int() - '0'.to_int())
    i = i + 1
  }
  Some(sign * value)
}

///|
/// 解析以 0.5 为最小单位的十进制数并返回 ×2 的整数（如 "2.5" -> 5）；
/// 不是 0.5 的整数倍时返回 None。复用金额解析：值 ×100 后须能被 50 整除。
fn parse_x2(s : String) -> Int32? {
  match @labor.parse_yuan(s) {
    Some(cents) =>
      if cents % 50L == 0L {
        Some((cents / 50L).to_int())
      } else {
        None
      }
    None => None
  }
}

///|
fn fail(message : String) -> Unit {
  println("错误：" + message)
  println("运行 --help 查看用法。")
  @env.exit(2)
}

///|
fn required_money(args : Array[String], name : String) -> Int64 {
  match opt_value(args, name) {
    Some(text) =>
      match @labor.parse_yuan(text) {
        Some(cents) => cents
        None => {
          fail(name + " 不是合法金额：" + text)
          0L
        }
      }
    None => {
      fail("缺少必填选项 " + name)
      0L
    }
  }
}

///|
fn optional_money(
  args : Array[String],
  name : String,
  fallback : Int64,
) -> Int64 {
  match opt_value(args, name) {
    Some(text) =>
      match @labor.parse_yuan(text) {
        Some(cents) => cents
        None => {
          fail(name + " 不是合法金额：" + text)
          fallback
        }
      }
    None => fallback
  }
}

///|
fn required_date(args : Array[String], name : String) -> @labor.Date {
  match opt_value(args, name) {
    Some(text) =>
      match @labor.parse_date(text) {
        Some(date) => date
        None => {
          fail(name + " 不是合法日期（应为 YYYY-MM-DD）：" + text)
          { year: 1970, month: 1, day: 1, }
        }
      }
    None => {
      fail("缺少必填选项 " + name)
      { year: 1970, month: 1, day: 1, }
    }
  }
}

///|
fn optional_int(args : Array[String], name : String, fallback : Int32) -> Int32 {
  match opt_value(args, name) {
    Some(text) =>
      match parse_int(text) {
        Some(value) => value
        None => {
          fail(name + " 不是合法整数：" + text)
          fallback
        }
      }
    None => fallback
  }
}

///|
fn bool_json(value : Bool) -> String {
  if value {
    "true"
  } else {
    "false"
  }
}

///|
fn run_termination(args : Array[String]) -> Unit {
  let kind_text = opt_value(args, "--kind").unwrap_or("negotiated")
  let kind = match kind_text {
    "negotiated" => @labor.TerminationKind::Negotiated
    "no-fault" => @labor.TerminationKind::NoFaultNotice
    "layoff" => @labor.TerminationKind::EconomicLayoff
    "expiry" => @labor.TerminationKind::ContractExpiry
    "unlawful" => @labor.TerminationKind::Unlawful
    _ => {
      fail(
        "--kind 只能是 negotiated/no-fault/layoff/expiry/unlawful：" +
        kind_text,
      )
      @labor.TerminationKind::Negotiated
    }
  }
  let start = required_date(args, "--start")
  let end = required_date(args, "--end")
  let avg = required_money(args, "--avg")
  let last = optional_money(args, "--last", 0L)
  let local_avg = optional_money(args, "--local-avg", 0L)
  let estimate = @labor.estimate_termination(
    kind, start, end, avg, local_avg, last,
  )
  if has_flag(args, "--json") {
    println(
      "{\"command\":\"termination\",\"kind\":\"" +
      kind_text +
      "\",\"label\":\"" +
      kind.label() +
      "\",\"start\":\"" +
      start.to_string() +
      "\",\"end\":\"" +
      end.to_string() +
      "\",\"service_months\":" +
      @labor.service_months(start, end).to_string() +
      ",\"months_x2\":" +
      estimate.months_x2.to_string() +
      ",\"base_cents\":" +
      estimate.base_cents.to_string() +
      ",\"capped\":" +
      bool_json(estimate.capped) +
      ",\"compensation_cents\":" +
      estimate.compensation_cents.to_string() +
      ",\"notice_pay_cents\":" +
      estimate.notice_pay_cents.to_string() +
      ",\"damages_cents\":" +
      estimate.damages_cents.to_string() +
      ",\"total_cents\":" +
      estimate.total_cents.to_string() +
      ",\"total_yuan\":\"" +
      @labor.format_yuan(estimate.total_cents) +
      "\"}",
    )
  } else {
    println(@labor.render_termination_report(estimate, start, end, avg))
  }
}

///|
fn run_overtime(args : Array[String]) -> Unit {
  let wage = required_money(args, "--wage")
  let weekday = optional_int(args, "--weekday-min", 0)
  let rest = optional_int(args, "--rest-min", 0)
  let holiday = optional_int(args, "--holiday-min", 0)
  let result = @labor.overtime_pay(wage, weekday, rest, holiday)
  if has_flag(args, "--json") {
    println(
      "{\"command\":\"overtime\",\"wage_cents\":" +
      wage.to_string() +
      ",\"weekday_minutes\":" +
      weekday.to_string() +
      ",\"rest_minutes\":" +
      rest.to_string() +
      ",\"holiday_minutes\":" +
      holiday.to_string() +
      ",\"weekday_cents\":" +
      result.weekday_cents.to_string() +
      ",\"rest_cents\":" +
      result.rest_day_cents.to_string() +
      ",\"holiday_cents\":" +
      result.holiday_cents.to_string() +
      ",\"total_cents\":" +
      result.total_cents.to_string() +
      ",\"total_yuan\":\"" +
      @labor.format_yuan(result.total_cents) +
      "\"}",
    )
  } else {
    println(
      "加班费测算（月工资 " + @labor.format_yuan(wage) + " 元）",
    )
    println(
      "  工作日 " +
      weekday.to_string() +
      " 分钟（150%）：" +
      @labor.format_yuan(result.weekday_cents) +
      " 元",
    )
    println(
      "  休息日 " +
      rest.to_string() +
      " 分钟（200%）：" +
      @labor.format_yuan(result.rest_day_cents) +
      " 元",
    )
    println(
      "  法定节假日 " +
      holiday.to_string() +
      " 分钟（300%）：" +
      @labor.format_yuan(result.holiday_cents) +
      " 元",
    )
    println("  合计：" + @labor.format_yuan(result.total_cents) + " 元")
  }
}

///|
fn run_leave(args : Array[String]) -> Unit {
  let wage = required_money(args, "--wage")
  let unused_x2 = match opt_value(args, "--unused-days") {
    Some(text) =>
      match parse_x2(text) {
        Some(value) => value
        None => {
          fail("--unused-days 应为 0.5 的整数倍：" + text)
          0
        }
      }
    None => {
      fail("缺少必填选项 --unused-days")
      0
    }
  }
  let result = @labor.unused_leave_pay(wage, unused_x2)
  let service = optional_int(args, "--service-months", -1)
  if has_flag(args, "--json") {
    let annual = if service >= 0 {
      ",\"annual_leave_days\":" + @labor.annual_leave_days(service).to_string()
    } else {
      ""
    }
    println(
      "{\"command\":\"leave\",\"wage_cents\":" +
      wage.to_string() +
      ",\"unused_days_x2\":" +
      unused_x2.to_string() +
      annual +
      ",\"additional_cents\":" +
      result.additional_cents.to_string() +
      ",\"total_cents\":" +
      result.total_cents.to_string() +
      ",\"additional_yuan\":\"" +
      @labor.format_yuan(result.additional_cents) +
      "\",\"total_yuan\":\"" +
      @labor.format_yuan(result.total_cents) +
      "\"}",
    )
  } else {
    if service >= 0 {
      println(
        "全年应休年休假：" +
        @labor.annual_leave_days(service).to_string() +
        " 天",
      )
    }
    println(
      "未休年休假 " +
      @labor.format_months_x2(unused_x2) +
      " 天：另行支付 " +
      @labor.format_yuan(result.additional_cents) +
      " 元（含正常工资的 300% 总额为 " +
      @labor.format_yuan(result.total_cents) +
      " 元）",
    )
  }
}

///|
fn run_probation(args : Array[String]) -> Unit {
  let contract = optional_int(args, "--contract-months", -1)
  if contract < 0 {
    fail("缺少必填选项 --contract-months")
  }
  let agreed_x2 = match opt_value(args, "--agreed-months") {
    Some(text) =>
      match parse_x2(text) {
        Some(value) => value
        None => {
          fail("--agreed-months 应为 0.5 的整数倍：" + text)
          0
        }
      }
    None => {
      fail("缺少必填选项 --agreed-months")
      0
    }
  }
  let wage = required_money(args, "--wage")
  let task_based = has_flag(args, "--task-based")
  let result = @labor.probation_overrun(contract, task_based, agreed_x2, wage)
  if has_flag(args, "--json") {
    println(
      "{\"command\":\"probation\",\"contract_months\":" +
      contract.to_string() +
      ",\"task_based\":" +
      bool_json(task_based) +
      ",\"agreed_months_x2\":" +
      agreed_x2.to_string() +
      ",\"max_probation_months\":" +
      result.max_probation_months.to_string() +
      ",\"excess_months_x2\":" +
      result.excess_months_x2.to_string() +
      ",\"compensation_cents\":" +
      result.compensation_cents.to_string() +
      ",\"compensation_yuan\":\"" +
      @labor.format_yuan(result.compensation_cents) +
      "\"}",
    )
  } else {
    println(
      "试用期上限 " +
      result.max_probation_months.to_string() +
      " 个月，约定 " +
      @labor.format_months_x2(agreed_x2) +
      " 个月，超期 " +
      @labor.format_months_x2(result.excess_months_x2) +
      " 个月，超期赔偿 " +
      @labor.format_yuan(result.compensation_cents) +
      " 元",
    )
  }
}

///|
fn main {
  let argv = @env.args()
  // argv[0] 为可执行文件路径；moon run 时其后才是用户参数。
  let args = if argv.length() > 1 { argv[1:].to_owned() } else { [] }
  if args.length() == 0 {
    run_demo()
    return
  }
  match args[0] {
    "--help" | "-h" | "help" => print_help()
    "termination" => run_termination(args)
    "overtime" => run_overtime(args)
    "leave" => run_leave(args)
    "probation" => run_probation(args)
    other => fail("未知子命令：" + other)
  }
}
