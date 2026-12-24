///|
/// 可运行示例：一位员工 2020-03-01 入职、2023-08-31 离职，
/// 前十二个月平均工资 10000 元，测算不同解除情形下应付的金额，
/// 并演示加班费与未休年假折算。
fn main {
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
