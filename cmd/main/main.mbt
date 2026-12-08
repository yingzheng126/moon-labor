///|
/// 可运行示例：一位员工 2020-03-01 入职、2023-08-31 离职，
/// 前十二个月平均工资 10000 元，测算不同解除情形下应付的金额，
/// 并演示加班费与未休年假折算。
fn main {
  let start = @labor.parse_date("2020-03-01").unwrap()
  let end = @labor.parse_date("2023-08-31").unwrap()
  let avg = @labor.parse_yuan("10000").unwrap()
  for kind in [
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
}
